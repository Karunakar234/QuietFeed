import SwiftUI

// Dimensional Sapphire treatments shared by Home tiles and media cards. Drawn with gradients and strokes,
// not live blur, so they stay cheap inside scrolling rows. Reduced effects and Reduce Transparency fall
// back to a solid surface with a plain edge; Reduce Motion stops the light sweep.

/// A miniature glass app tile: pearl face, tinted interior, visible lower thickness, cyan and pink edge
/// reflections, a top specular highlight and a faint ground reflection in the provider's colour.
struct CrystalTile: ViewModifier {
    var tint: Color
    var cornerRadius: CGFloat = 17
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let plain = reducedEffects || reduceTransparency
        content
            .background {
                if plain {
                    shape.fill(ObsidianGlass.panel)
                } else {
                    ZStack {
                        // Lower glass thickness seen below the face.
                        shape.fill(LinearGradient(colors: [tint.opacity(0.35), ObsidianGlass.purple.opacity(0.25)],
                                                  startPoint: .top, endPoint: .bottom))
                            .offset(y: 3)
                        ZStack {
                            shape.fill(LinearGradient(colors: [.white.opacity(0.96), Color(red: 0.93, green: 0.94, blue: 1).opacity(0.9)],
                                                      startPoint: .top, endPoint: .bottom))
                            RadialGradient(colors: [tint.opacity(0.28), .clear], center: .bottom, startRadius: 0, endRadius: 46)
                            LinearGradient(colors: [Color(red: 0.45, green: 0.9, blue: 1).opacity(0.3), .clear],
                                           startPoint: .leading, endPoint: UnitPoint(x: 0.35, y: 0.5))
                            LinearGradient(colors: [.clear, Color(red: 1, green: 0.67, blue: 0.9).opacity(0.3)],
                                           startPoint: UnitPoint(x: 0.5, y: 0.6), endPoint: .bottom)
                            Capsule().fill(.white.opacity(0.9)).frame(height: 5).padding(.horizontal, 10)
                                .blur(radius: 2.5).frame(maxHeight: .infinity, alignment: .top).padding(.top, 3)
                        }
                        .clipShape(shape)
                    }
                    .background(alignment: .bottom) {
                        Ellipse().fill(tint.opacity(0.3)).frame(height: 10).padding(.horizontal, 6)
                            .blur(radius: 6).offset(y: 12)
                    }
                }
            }
            .overlay {
                ZStack {
                    shape.strokeBorder(contrast == .increased ? AnyShapeStyle(ObsidianGlass.primaryText)
                                                                : AnyShapeStyle(Color.white), lineWidth: 1.4)
                    if !plain {
                        shape.inset(by: 2.5).strokeBorder(
                            LinearGradient(colors: [.white.opacity(0.8), tint.opacity(0.25), ObsidianGlass.electricBlue.opacity(0.25)],
                                           startPoint: .top, endPoint: .bottom), lineWidth: 0.6)
                    }
                }
                .allowsHitTesting(false)
            }
            .shadow(color: plain ? .clear : ObsidianGlass.electricBlue.opacity(0.14), radius: 7, y: 5)
    }
}

/// Press response for crystal tiles: slight compression and a small perspective dip, then a spring release.
struct CrystalPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .rotation3DEffect(.degrees(configuration.isPressed && !reduceMotion ? 8 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
            .brightness(configuration.isPressed ? 0.04 : 0)
            .animation(.spring(response: 0.28, dampingFraction: 0.62), value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: configuration.isPressed) { _, pressed in pressed }
    }
}

/// Which side of an open-book pair a card sits on.
enum SpatialCardSide {
    case leading, trailing

    init(index: Int) { self = index.isMultiple(of: 2) ? .leading : .trailing }
    var sign: Double { self == .leading ? 1 : -1 }
}

/// Floats a media card in a subtle open-book perspective with a spectral crystal edge, a slow light sweep
/// and a ground reflection. Hit testing follows the projected shape; the tilt stays within a few degrees.
struct SpatialCard: ViewModifier {
    var side: SpatialCardSide
    var tint: Color = ObsidianGlass.electricBlue
    var cornerRadius: CGFloat = 20
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweep = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let plain = reducedEffects || reduceTransparency
        content
            .overlay {
                if !plain {
                    ZStack {
                        // Slow diagonal light sweep across the artwork.
                        LinearGradient(colors: [.clear, .white.opacity(0.28), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: 70)
                            .rotationEffect(.degrees(20))
                            .offset(x: sweep ? 260 : -260)
                            .blendMode(.plusLighter)
                        // Spectral crystal edge with a soft bloom.
                        shape.strokeBorder(Self.spectrum, lineWidth: 2.4).blur(radius: 3).opacity(0.7)
                        shape.strokeBorder(Self.spectrum, lineWidth: 1.2)
                    }
                    .clipShape(shape)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .background(alignment: .bottom) {
                if !plain {
                    shape.fill(tint.opacity(0.22)).frame(height: 18).padding(.horizontal, 14)
                        .blur(radius: 10).offset(y: 16)
                }
            }
            .rotation3DEffect(.degrees(4.5 * side.sign), axis: (x: 0, y: 1, z: 0),
                              anchor: side == .leading ? .leading : .trailing, perspective: 0.45)
            .rotationEffect(.degrees(-2.2 * side.sign))
            .shadow(color: plain ? .clear : ObsidianGlass.purple.opacity(0.16), radius: 12, y: 8)
            .onAppear {
                guard !reduceMotion, !plain else { return }
                withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) { sweep = true }
            }
            .onChange(of: reduceMotion) { _, reduced in if reduced { sweep = false } }
    }

    private static let spectrum = AngularGradient(colors: [
        .white, Color(red: 0.44, green: 0.91, blue: 1), .white, Color(red: 0.67, green: 0.5, blue: 1),
        Color(red: 1, green: 0.67, blue: 0.9), .white, Color(red: 1, green: 0.9, blue: 0.7), .white
    ], center: .center)
}

extension View {
    func crystalTile(tint: Color, cornerRadius: CGFloat = 17) -> some View {
        modifier(CrystalTile(tint: tint, cornerRadius: cornerRadius))
    }

    func spatialCard(_ side: SpatialCardSide, tint: Color = ObsidianGlass.electricBlue, cornerRadius: CGFloat = 20) -> some View {
        modifier(SpatialCard(side: side, tint: tint, cornerRadius: cornerRadius))
    }
}
