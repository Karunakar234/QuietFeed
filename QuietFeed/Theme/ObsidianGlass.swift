import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum ObsidianGlass {
    static let background = Color.black
    static let raisedBackground = Color(red: 0.025, green: 0.045, blue: 0.075)
    static let panel = Color(red: 0.055, green: 0.085, blue: 0.125)
    static let cyan = Color(red: 0.25, green: 0.88, blue: 0.94)
    static let electricBlue = Color(red: 0.20, green: 0.56, blue: 1.0)
    static let indigo = Color(red: 0.28, green: 0.25, blue: 0.62)
    static let primaryText = Color.white
    static let secondaryText = Color.white.opacity(0.68)
    static let hairline = Color.white.opacity(0.13)
    static let selectedHairline = cyan.opacity(0.72)
    static let restrainedShadow = Color.black.opacity(0.28)
}

struct ObsidianGlassCard<Content: View>: View {
    var isSelected = false
    let content: Content

    init(isSelected: Bool = false, @ViewBuilder content: () -> Content) {
        self.isSelected = isSelected
        self.content = content()
    }

    var body: some View {
        content
            .padding(Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ObsidianGlass.panel.opacity(0.48), in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .glassEffect(
                isSelected ? .regular.tint(ObsidianGlass.cyan.opacity(0.12)) : .regular,
                in: .rect(cornerRadius: Radius.lg)
            )
            .overlay {
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .strokeBorder(isSelected ? ObsidianGlass.selectedHairline : ObsidianGlass.hairline)
                    .allowsHitTesting(false)
            }
            .shadow(color: ObsidianGlass.restrainedShadow, radius: 12, y: 6)
    }
}

struct PlatformGlassTile: View {
    let name: String
    let symbol: String
    var isSelected = false
    let action: () -> Void

    var body: some View {
        Button {
            QuietHaptics.selection()
            action()
        } label: {
            VStack(spacing: Space.s8) {
                Image(systemName: symbol)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(isSelected ? ObsidianGlass.background : ObsidianGlass.cyan)
                    .frame(width: 46, height: 46)
                    .background(
                        isSelected ? ObsidianGlass.cyan : ObsidianGlass.panel,
                        in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    )
                Text(name)
                    .font(TypeRole.footnote.weight(.semibold))
                    .foregroundStyle(ObsidianGlass.primaryText)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 94)
            .contentShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}

struct PlaybackProgressView: View {
    let progress: Double

    var body: some View {
        ProgressView(value: min(max(progress, 0), 1))
            .tint(ObsidianGlass.cyan)
            .accessibilityLabel("Playback progress")
            .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
    }
}

struct GlassLoadingSkeleton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBright = false

    var body: some View {
        RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
            .fill(ObsidianGlass.panel)
            .opacity(isBright ? 0.8 : 0.42)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.85).repeatForever(autoreverses: true), value: isBright)
            .onAppear { isBright = true }
            .accessibilityHidden(true)
    }
}

struct ObsidianGlassButtonStyle: ButtonStyle {
    var emphasized = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(emphasized ? ObsidianGlass.background : ObsidianGlass.primaryText)
            .padding(.horizontal, Space.s12)
            .frame(minHeight: Layout.minTap)
            .background(emphasized ? ObsidianGlass.cyan : ObsidianGlass.panel.opacity(0.7), in: Capsule())
            .overlay {
                Capsule().strokeBorder(emphasized ? ObsidianGlass.selectedHairline : ObsidianGlass.hairline)
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(.easeOut(duration: Motion.fast), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == ObsidianGlassButtonStyle {
    static func obsidian(emphasized: Bool = false) -> ObsidianGlassButtonStyle {
        ObsidianGlassButtonStyle(emphasized: emphasized)
    }
}

enum QuietHaptics {
    static func selection() {
        #if canImport(UIKit)
        UISelectionFeedbackGenerator().selectionChanged()
        #endif
    }

    static func success() {
        #if canImport(UIKit)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}
