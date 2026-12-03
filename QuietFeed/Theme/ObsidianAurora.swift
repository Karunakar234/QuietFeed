import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

enum QuietAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark
    case amoled

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        case .amoled: "AMOLED"
        }
    }

    var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max.fill"
        case .dark: "moon.fill"
        case .amoled: "circle.fill"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark, .amoled: .dark
        }
    }
}

enum ObsidianAurora {
    static let midnight = Color(red: 0.025, green: 0.035, blue: 0.075)
    static let navy = Color(red: 0.025, green: 0.075, blue: 0.14)
    static let cyan = Color(red: 0.20, green: 0.82, blue: 0.90)
    static let purple = Color(red: 0.38, green: 0.27, blue: 0.72)
    static let hairline = Color.white.opacity(0.12)
}

struct QuietGlassCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(Space.s16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: .rect(cornerRadius: Radius.lg))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .strokeBorder(ObsidianAurora.hairline)
                    .allowsHitTesting(false)
            }
    }
}

struct PlatformIconView: View {
    let name: String
    let symbol: String
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.44, weight: .semibold))
            .foregroundStyle(Theme.color.accent)
            .frame(width: size, height: size)
            .background(Theme.color.accentSoft, in: RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            .accessibilityLabel(name)
    }
}

struct PlaybackProgressView: View {
    let progress: Double

    var body: some View {
        ProgressView(value: min(max(progress, 0), 1))
            .tint(Theme.color.accent)
            .accessibilityLabel("Playback progress")
            .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
    }
}

struct SkeletonLoadingView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBright = false

    var body: some View {
        RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
            .fill(Theme.color.surface)
            .opacity(isBright ? 0.9 : 0.48)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: isBright)
            .onAppear { isBright = true }
            .accessibilityHidden(true)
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
