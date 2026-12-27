import SwiftUI
#if os(iOS)
import UIKit
#endif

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
                        shape.inset(by: 1.5).strokeBorder(SpatialCard.spectrum, lineWidth: 1.25)
                            .opacity(contrast == .increased ? 0.35 : 0.86)
                        shape.inset(by: 3.5).strokeBorder(
                            LinearGradient(colors: [.white.opacity(0.8), tint.opacity(0.25), ObsidianGlass.electricBlue.opacity(0.25)],
                                           startPoint: .top, endPoint: .bottom), lineWidth: 0.6)
                    }
                }
                .allowsHitTesting(false)
            }
            .shadow(color: plain ? .clear : ObsidianGlass.electricBlue.opacity(0.14), radius: 7, y: 5)
            .modifier(CrystalResponse(radius: cornerRadius, tint: tint, tile: true, plain: plain))
    }
}

#if os(iOS)
/// Coordinates stay on the face. Once scrolling starts, stay neutral until the next touch.
struct CrystalContact: Equatable {
    let x: CGFloat
    let y: CGFloat

    init?(point: CGPoint, size: CGSize) {
        guard size.width > 0, size.height > 0, size.width.isFinite, size.height.isFinite,
              point.x.isFinite, point.y.isFinite else { return nil }
        x = min(1, max(0, point.x / size.width))
        y = min(1, max(0, point.y / size.height))
    }

    var horizontal: CGFloat { 2 * x - 1 }
    var vertical: CGFloat { 2 * y - 1 }

    static func isSwipe(_ delta: CGSize) -> Bool {
        delta.width * delta.width + delta.height * delta.height >= 100
    }
}

/// Observe only the attached control. Never recognize or delay a button, menu or scroll.
private final class CrystalObserver: UIGestureRecognizer {
    var report: ((Bool) -> Void)?
    private var origin: CGPoint?

    override func canPrevent(_ other: UIGestureRecognizer) -> Bool { false }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard origin == nil, touches.count == 1, let touch = touches.first else {
            finish()
            return
        }
        origin = touch.location(in: nil)
        report?(true)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let origin, let point = touches.first?.location(in: nil) else { return }
        // Window coordinates keep the threshold independent of the moving face.
        if CrystalContact.isSwipe(CGSize(width: point.x - origin.x, height: point.y - origin.y)) {
            finish()
        } else {
            report?(true)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { finish() }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { finish() }

    private func finish() {
        clearContact()
        state = .failed
    }

    private func clearContact() {
        guard origin != nil else { return }
        origin = nil
        report?(false)
    }

    override func reset() {
        clearContact()
        super.reset()
    }
}

private struct CrystalTracking: UIGestureRecognizerRepresentable {
    @Binding var contact: CrystalContact?
    let size: CGSize
    let enabled: Bool

    func makeUIGestureRecognizer(context: Context) -> CrystalObserver {
        let observer = CrystalObserver(target: nil, action: nil)
        observer.cancelsTouchesInView = false
        observer.delaysTouchesBegan = false
        observer.delaysTouchesEnded = false
        updateUIGestureRecognizer(observer, context: context)
        return observer
    }

    func updateUIGestureRecognizer(_ observer: CrystalObserver, context: Context) {
        observer.report = { [converter = context.converter] active in
            contact = active && enabled ? CrystalContact(point: converter.localLocation, size: size) : nil
        }
    }

    func handleUIGestureRecognizerAction(_ recognizer: CrystalObserver, context: Context) {}
}
#endif

/// Keep the input plane fixed while the front face and refracted rear edge tilt together.
private struct CrystalResponse: ViewModifier {
    let radius: CGFloat
    let tint: Color
    let tile: Bool
    let plain: Bool
    #if os(iOS)
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var size = CGSize.zero
    @State private var contact: CrystalContact?
    #endif

    func body(content: Content) -> some View {
        #if os(iOS)
        let enabled = !plain && !reduceMotion && !voiceOver && contrast == .standard && phase == .active
        let point = enabled ? contact : nil
        let dx = point?.horizontal ?? 0
        let dy = point?.vertical ?? 0
        let angle: Double = tile ? 7 : 4
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let light = UnitPoint(x: point?.x ?? 0.5, y: point?.y ?? 0.5)
        content
            .overlay {
                if let point {
                    ZStack {
                        shape.fill(RadialGradient(colors: [.white.opacity(tile ? 0.46 : 0.25),
                            .cyan.opacity(0.10), .clear], center: light, startRadius: 0,
                            endRadius: max(1, size.width * 0.55)))
                        shape.strokeBorder(AngularGradient(colors: [.white, .cyan, .white, .pink, .white],
                            center: .center, angle: .degrees(Double(point.x + point.y) * 90)), lineWidth: 1.6)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .background {
                if enabled {
                    shape.fill(LinearGradient(colors: [tint.opacity(0.48), .white, .cyan.opacity(0.5),
                        .white, .pink.opacity(0.36)], startPoint: .leading, endPoint: .trailing))
                        .offset(x: -dx * 3, y: (tile ? 3 : 2) - dy * 2)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .rotation3DEffect(.degrees(-Double(dy) * angle), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
            .rotation3DEffect(.degrees(Double(dx) * angle), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .offset(y: point == nil || tile ? 0 : -3)
            .shadow(color: point == nil ? .clear : tint.opacity(0.24), radius: tile ? 6 : 10,
                    x: -dx * 4, y: 7 - dy * 3)
            .animation(enabled ? .spring(response: 0.24, dampingFraction: 0.79) : nil, value: point)
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .gesture(CrystalTracking(contact: $contact, size: size, enabled: enabled))
            .onChange(of: enabled) { _, active in if !active { contact = nil } }
            .onDisappear { contact = nil }
        #else
        content
        #endif
    }
}

/// Keep the press cue independent of the direction of the contact.
struct CrystalPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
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
/// and a ground reflection. Hit testing follows the projected shape; the outer edge stays anchored and the inner edge tilts toward the viewer (open book, 6 degrees).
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
                        if !reduceMotion {
                            LinearGradient(colors: [.clear, .white.opacity(0.28), .clear],
                                           startPoint: .leading, endPoint: .trailing)
                                .frame(width: 70)
                                .rotationEffect(.degrees(20))
                                .offset(x: sweep ? 260 : -260)
                                .blendMode(.plusLighter)
                        }
                        // Spectral crystal edge with a soft bloom.
                        shape.strokeBorder(Self.spectrum, lineWidth: 2.4).blur(radius: 3).opacity(0.7)
                        shape.strokeBorder(Self.spectrum, lineWidth: 1.2)
                        shape.inset(by: 2.5).strokeBorder(
                            LinearGradient(colors: [.white.opacity(0.85), .clear, tint.opacity(0.44), .white.opacity(0.75)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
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
            .modifier(CrystalResponse(radius: cornerRadius, tint: tint, tile: false, plain: plain))
            .rotation3DEffect(.degrees(-6 * side.sign), axis: (x: 0, y: 1, z: 0),
                              anchor: side == .leading ? .leading : .trailing, perspective: 0.45)
            .rotationEffect(.degrees(-2.2 * side.sign))
            .shadow(color: plain ? .clear : ObsidianGlass.purple.opacity(0.16), radius: 12, y: 8)
            .onChange(of: reduceMotion || plain, initial: true) { _, _ in
                sweep = false
                guard !reduceMotion, !plain else { return }
                withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) { sweep = true }
            }
    }

    static let spectrum = AngularGradient(colors: [
        .white, Color(red: 0.44, green: 0.91, blue: 1), .white, Color(red: 0.67, green: 0.5, blue: 1),
        Color(red: 1, green: 0.67, blue: 0.9), .white, Color(red: 1, green: 0.9, blue: 0.7), .white
    ], center: .center)
}

/// The static spectral crystal edge of `SpatialCard`, without tilt, sweep or reflection, for artwork
/// inside list rows where a perspective would break row alignment. Plain edge under reduced effects.
struct CrystalEdge: ViewModifier {
    var cornerRadius: CGFloat
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let plain = reducedEffects || reduceTransparency
        content
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(plain ? AnyShapeStyle(ObsidianGlass.hairline) : AnyShapeStyle(SpatialCard.spectrum),
                                   lineWidth: plain ? 1 : 1.2)
                    .allowsHitTesting(false)
            }
            .shadow(color: plain ? .clear : ObsidianGlass.purple.opacity(0.14), radius: 4, y: 2)
    }
}

/// A symbol on a small crystal tile, used by Library shortcuts and empty states.
struct CrystalSymbol: View {
    let symbol: String
    var tint: Color = ObsidianGlass.cyan
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .crystalTile(tint: tint, cornerRadius: size * 0.3)
            .accessibilityHidden(true)
    }
}

/// A 38 pt crystal disc behind a header control's icon: pearl face, white rim, top highlight and a soft
/// sapphire shadow. The caller keeps the 44 pt tap target.
struct CrystalCircle: ViewModifier {
    var enabled = true
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        if enabled {
            let plain = reducedEffects || reduceTransparency
            content
                .foregroundStyle(ObsidianGlass.primaryText)
                .frame(width: 38, height: 38)
                .background {
                    ZStack {
                        Circle().fill(plain ? AnyShapeStyle(ObsidianGlass.panel)
                                            : AnyShapeStyle(LinearGradient(colors: [.white.opacity(0.95), Color(red: 0.91, green: 0.93, blue: 1).opacity(0.85)],
                                                                           startPoint: .top, endPoint: .bottom)))
                        if !plain {
                            Ellipse().fill(.white.opacity(0.9)).frame(width: 20, height: 6).blur(radius: 2).offset(y: -12)
                        }
                    }
                }
                .overlay {
                    Circle().strokeBorder(contrast == .increased ? AnyShapeStyle(ObsidianGlass.primaryText)
                                                                  : AnyShapeStyle(LinearGradient(colors: [.white, ObsidianGlass.electricBlue.opacity(0.25)],
                                                                                                 startPoint: .top, endPoint: .bottom)),
                                          lineWidth: 1)
                }
                .shadow(color: plain ? .clear : ObsidianGlass.electricBlue.opacity(0.16), radius: 5, y: 3)
        } else {
            content
        }
    }
}

/// Text colour for a provider's name beside its symbol, close to each brand's own wordmark colour.
/// The name is set in the system font; no provider typeface or wordmark artwork is bundled.
enum ProviderWordmark {
    static func color(for platformID: String) -> Color {
        switch platformID {
        case "netflix": Color(red: 0.90, green: 0.04, blue: 0.08)
        case "hulu": Color(red: 0.07, green: 0.62, blue: 0.27)
        case "tubi": Color(red: 0.45, green: 0.07, blue: 0.94)
        case "amazon_prime", "amazon_music": Color(red: 0.05, green: 0.45, blue: 0.85)
        case "paramount_plus": Color(red: 0.0, green: 0.33, blue: 0.85)
        case "facebook": Color(red: 0.03, green: 0.40, blue: 1.0)
        case "hbo_max", "disney_plus": Color(red: 0.06, green: 0.08, blue: 0.40)
        default: ObsidianGlass.primaryText
        }
    }
}

/// The floating Sapphire navigation dock: pearl Liquid Glass with large rounded corners, a white upper
/// edge, a faint sapphire lower reflection and a soft lavender shadow. Live glass is fine here: there is
/// one dock per screen, not one per cell.
struct SapphireDock: ViewModifier {
    var cornerRadius: CGFloat = 28
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                if reduceTransparency {
                    shape.fill(ObsidianGlass.panel)
                } else {
                    shape.fill(LinearGradient(colors: [.white.opacity(0.55), ObsidianGlass.highlight.opacity(0.35)],
                                              startPoint: .top, endPoint: .bottom))
                }
            }
            .glassEffect(.regular.tint(ObsidianGlass.glassSurface.opacity(0.72)), in: shape)
            .overlay {
                ZStack {
                    shape.strokeBorder(contrast == .increased ? AnyShapeStyle(ObsidianGlass.primaryText)
                                                                : AnyShapeStyle(LinearGradient(colors: [.white, .white.opacity(0.4), ObsidianGlass.electricBlue.opacity(0.3)],
                                                                                               startPoint: .top, endPoint: .bottom)),
                                       lineWidth: 1)
                    if !reduceTransparency && contrast != .increased {
                        shape.inset(by: 1.5).strokeBorder(SpatialCard.spectrum, lineWidth: 1).opacity(0.72)
                    }
                }
                .allowsHitTesting(false)
            }
            .shadow(color: ObsidianGlass.purple.opacity(0.14), radius: 14, y: 6)
    }
}

/// The Blocking hero: a dimensional sapphire shield inside tilted orbit rings, with a progress arc that
/// reflects the real Focus state (`progress` is supplied by the caller from `FocusSessionStore`).
/// The rings turn slowly only while protection is active, and stay still under Reduce Motion or
/// QuietFeed's Reduced effects. Decorative; the adjacent text carries the state for VoiceOver.
struct SapphireShieldHero: View {
    var progress: Double
    var active: Bool
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var animates: Bool { active && !reduceMotion && !reducedEffects }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animates)) { timeline in
            let spin = animates ? timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 24) / 24 * 360 : 0
            ZStack {
                orbit(width: 92, height: 30, tilt: -18, spin: spin)
                orbit(width: 84, height: 26, tilt: 24, spin: -spin * 0.7)
                Circle().stroke(ObsidianGlass.hairline, lineWidth: 4).frame(width: 74, height: 74)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(AngularGradient(colors: [ObsidianGlass.cyan, ObsidianGlass.purple, ObsidianGlass.cyan], center: .center),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 74, height: 74)
                shield
            }
        }
        .frame(width: 96, height: 96)
        .accessibilityHidden(true)
    }

    private var shield: some View {
        let plain = reduceTransparency || reducedEffects
        return ZStack {
            Image(systemName: "shield.fill")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(LinearGradient(colors: [Color(red: 0.55, green: 0.70, blue: 1), ObsidianGlass.cyan, ObsidianGlass.purple],
                                                startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: plain ? .clear : ObsidianGlass.cyan.opacity(active ? 0.45 : 0.2), radius: active ? 10 : 5, y: 3)
            // Glass facet highlight on the upper-left of the shield.
            if !plain {
                Image(systemName: "shield.lefthalf.filled")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.22))
            }
            Image(systemName: active ? "checkmark" : "pause.fill")
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(.white)
                .opacity(progress > 0 ? 1 : 0.5)
        }
        .overlay {
            if contrast == .increased {
                Image(systemName: "shield").font(.system(size: 40, weight: .semibold)).foregroundStyle(ObsidianGlass.primaryText)
            }
        }
    }

    private func orbit(width: CGFloat, height: CGFloat, tilt: Double, spin: Double) -> some View {
        Ellipse()
            .stroke(AngularGradient(colors: [.white.opacity(0.9), ObsidianGlass.electricBlue.opacity(0.35),
                                             ObsidianGlass.purple.opacity(0.4), .white.opacity(0.9)],
                                    center: .center, angle: .degrees(spin)),
                    lineWidth: 1.2)
            .frame(width: width, height: height)
            .rotationEffect(.degrees(tilt))
            .opacity(reduceTransparency ? 0.6 : 1)
    }
}

/// A list label whose symbol is drawn in the Sapphire accent while the title keeps the primary text colour.
struct SapphireCheckLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        Label {
            configuration.title.foregroundStyle(ObsidianGlass.primaryText)
        } icon: {
            configuration.icon.foregroundStyle(ObsidianGlass.cyan)
        }
    }
}

/// Chart fills for recorded-usage charts: sapphire rising into violet.
enum SapphireChart {
    static let barFill = LinearGradient(colors: [ObsidianGlass.purple, ObsidianGlass.cyan], startPoint: .top, endPoint: .bottom)
}

extension View {
    func sapphireDock(cornerRadius: CGFloat = 28) -> some View {
        modifier(SapphireDock(cornerRadius: cornerRadius))
    }

    func crystalCircle(enabled: Bool = true) -> some View {
        modifier(CrystalCircle(enabled: enabled))
    }

    func crystalTile(tint: Color, cornerRadius: CGFloat = 17) -> some View {
        modifier(CrystalTile(tint: tint, cornerRadius: cornerRadius))
    }

    func crystalEdge(cornerRadius: CGFloat = 8) -> some View {
        modifier(CrystalEdge(cornerRadius: cornerRadius))
    }

    func spatialCard(_ side: SpatialCardSide, tint: Color = ObsidianGlass.electricBlue, cornerRadius: CGFloat = 20) -> some View {
        modifier(SpatialCard(side: side, tint: tint, cornerRadius: cornerRadius))
    }
}

#Preview("Sapphire provider headers") {
    VStack(spacing: 90) {
        WebTopBar(title: "Netflix", platformID: "netflix", showsTitle: false, showsAccountAvatar: false,
                  onClose: {}, onSearch: {}, showsInlineSearch: true, showsWordmark: true, integrated: false)
        WebTopBar(title: "Hulu", platformID: "hulu", showsTitle: false, showsAccountAvatar: false,
                  onClose: {}, onSearch: {}, showsInlineSearch: true, showsWordmark: true, integrated: true)
        WebTopBar(title: "YouTube", platformID: "youtube", showsTitle: false, showsAccountAvatar: false,
                  onClose: {}, onSearch: {}, showsInlineSearch: true, onProviderProfile: {},
                  showsWordmark: true, integrated: true)
        Spacer()
    }
    .padding(.top, 8)
    .background(ObsidianGlassBackground())
}

#Preview("Spatial cards open book") {
    // Two plain cards: an open book has the inner (centre) edges nearer, i.e. taller.
    HStack(spacing: 18) {
        RoundedRectangle(cornerRadius: 20).fill(.blue.gradient).aspectRatio(1.55, contentMode: .fit)
            .spatialCard(.leading)
        RoundedRectangle(cornerRadius: 20).fill(.purple.gradient).aspectRatio(1.55, contentMode: .fit)
            .spatialCard(.trailing)
    }
    .padding(26)
    .background(ObsidianGlassBackground())
}
