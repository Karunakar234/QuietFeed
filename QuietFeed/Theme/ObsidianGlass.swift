import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Obsidian Glass colour values, shared by the SwiftUI colours below and the provider web skin
/// (`ObsidianGlassWeb`), so the two cannot drift apart.
enum ObsidianGlassPalette {
    struct RGB: Equatable {
        let red: Int
        let green: Int
        let blue: Int

        var color: Color { Color(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255) }
        var css: String { "rgb(\(red), \(green), \(blue))" }
        func css(alpha: Double) -> String { "rgba(\(red), \(green), \(blue), \(alpha))" }
    }

    // Obsidian Liquid Glass palette (2026-12-18 Home redesign brief).
    static let background = RGB(red: 3, green: 8, blue: 15)            // #03080F
    static let raisedBackground = RGB(red: 7, green: 18, blue: 31)     // #07121F
    static let panel = RGB(red: 16, green: 29, blue: 44)               // #101D2C
    static let highlight = RGB(red: 38, green: 59, blue: 80)
    static let cyan = RGB(red: 0, green: 223, blue: 255)               // #00DFFF
    static let electricBlue = RGB(red: 22, green: 139, blue: 255)      // #168BFF
    static let purple = RGB(red: 139, green: 92, blue: 246)            // #8B5CF6
    static let primaryText = RGB(red: 245, green: 247, blue: 250)      // #F5F7FA
    static let secondaryText = RGB(red: 167, green: 179, blue: 197)    // #A7B3C5
    static let mutedText = RGB(red: 113, green: 128, blue: 150)        // #718096
    static let glassSurface = RGB(red: 20, green: 35, blue: 51)
    static let elevatedSurface = RGB(red: 28, green: 45, blue: 61)
    static let destructive = RGB(red: 255, green: 69, blue: 58)        // #FF453A
    static let success = RGB(red: 52, green: 211, blue: 153)           // #34D399
    static let warning = RGB(red: 251, green: 191, blue: 36)           // #FBBF24
}

enum ObsidianGlass {
    static let background = ObsidianGlassPalette.background.color
    static let raisedBackground = ObsidianGlassPalette.raisedBackground.color
    static let panel = ObsidianGlassPalette.panel.color
    static let highlight = ObsidianGlassPalette.highlight.color
    static let cyan = ObsidianGlassPalette.cyan.color
    static let electricBlue = ObsidianGlassPalette.electricBlue.color
    static let indigo = Color(red: 0.28, green: 0.25, blue: 0.62)
    static let primaryText = ObsidianGlassPalette.primaryText.color
    static let secondaryText = ObsidianGlassPalette.secondaryText.color
    static let hairline = Color.white.opacity(0.16)
    /// Header-spec tokens (QF-NATIVE-HEADER-003): glass and elevated surfaces, a destructive colour.
    static let glassSurface = ObsidianGlassPalette.glassSurface.color
    static let elevatedSurface = ObsidianGlassPalette.elevatedSurface.color
    static let destructive = ObsidianGlassPalette.destructive.color
    static let success = ObsidianGlassPalette.success.color
    static let warning = ObsidianGlassPalette.warning.color
    static let purple = ObsidianGlassPalette.purple.color
    static let mutedText = ObsidianGlassPalette.mutedText.color
    static let selectedHairline = cyan.opacity(0.72)
    static let restrainedShadow = Color.black.opacity(0.28)
}

/// Obsidian Glass as CSS custom properties for the provider skin (QF-PLATFORM-SKIN-002). The values
/// come from `ObsidianGlassPalette`, and the surface mirrors `ObsidianGlassSurface`. Glass is a
/// lightweight translucent gradient with a hairline border, never a backdrop blur.
enum ObsidianGlassWeb {
    static func tokenCSS(reduceTransparency: Bool, increaseContrast: Bool) -> String {
        let p = ObsidianGlassPalette.self
        let barAlpha = reduceTransparency ? 1.0 : 0.96
        let surface = reduceTransparency
            ? p.panel.css
            : "linear-gradient(135deg, \(p.highlight.css(alpha: 0.52)), \(p.panel.css(alpha: 0.82)) 50%, \(p.raisedBackground.css(alpha: 0.94)))"
        let tokens: [(String, String)] = [
            ("feed-bg", "rgb(8,10,14)"),
            ("feed-edge", increaseContrast ? "rgba(255,255,255,0.36)" : "rgba(255,255,255,0.09)"),
            ("feed-card", reduceTransparency ? "rgb(28,32,39)" : "linear-gradient(145deg, rgba(40,44,51,0.93), rgba(25,28,34,0.96))"),
            ("feed-accent", "rgb(255,0,51)"),
            ("bg", p.background.css),
            ("raised", p.raisedBackground.css),
            ("panel", p.panel.css),
            ("highlight", p.highlight.css),
            ("glass", p.glassSurface.css),
            ("elevated", p.elevatedSurface.css),
            ("cyan", p.cyan.css),
            ("blue", p.electricBlue.css),
            ("text", p.primaryText.css),
            ("text2", p.secondaryText.css),
            ("hairline", increaseContrast ? "rgba(255, 255, 255, 0.32)" : "rgba(255, 255, 255, 0.16)"),
            ("selected-hairline", p.cyan.css(alpha: 0.72)),
            // The cyan-tinted edge of `ObsidianGlassSurface` (0.22) and its selected glow.
            ("border", p.cyan.css(alpha: increaseContrast ? 0.45 : 0.22)),
            ("glow", p.cyan.css(alpha: 0.35)),
            ("selected-fill", p.cyan.css(alpha: 0.16)),
            ("pressed", p.cyan.css(alpha: 0.10)),
            ("chip", p.highlight.css(alpha: reduceTransparency ? 1 : 0.60)),
            ("shadow", "rgba(0, 0, 0, 0.28)"),
            ("surface", surface),
            ("bar", "linear-gradient(180deg, \(p.glassSurface.css(alpha: barAlpha)), \(p.raisedBackground.css(alpha: barAlpha)))"),
            ("sheet", "linear-gradient(180deg, \(p.elevatedSurface.css), \(p.glassSurface.css))"),
            ("radius", "16px"),
            ("radius-large", "24px"),
            ("radius-pill", "999px"),
            ("font", "-apple-system, BlinkMacSystemFont, \"SF Pro Text\", system-ui, sans-serif")
        ]
        return ":root{" + tokens.map { "--qf-\($0.0): \($0.1);" }.joined() + "}"
    }
}

extension View {
    /// A platform's floating capsule (header, footer, floating controls): clear glass with a border in
    /// that platform's own colour (YouTube red, Facebook blue, ...), so each app is recognisable
    /// while the page behind stays lightly visible.
    func platformTintedGlass<S: InsettableShape>(_ shape: S, accent: Color) -> some View {
        self
            // Apple's clear Liquid Glass: the page behind shows through, lightly refracted, with only a
            // faint dimming so white icons stay readable.
            .glassEffect(.clear.tint(.black.opacity(0.26)), in: shape)
            .overlay {
                shape.strokeBorder(accent, lineWidth: 1.5)
            }
            .shadow(color: accent.opacity(0.28), radius: 8, y: 3)
    }
}

/// Restrained provider identity used on top of the single Obsidian Glass appearance.
/// Accent colors never replace the app background and are intentionally kept to reflections,
/// borders, and small brand marks.
enum PlatformAccentProvider {
    static func color(for platformID: String) -> Color {
        switch platformID {
        case "youtube": return Color(red: 1, green: 0, blue: 0.20)
        case "youtube_music": return Color(red: 1, green: 0.09, blue: 0.27)
        case "spotify": return Color(red: 0.12, green: 0.84, blue: 0.38)
        case "instagram": return Color(red: 0.85, green: 0.27, blue: 0.94)
        case "facebook": return Color(red: 0.09, green: 0.47, blue: 0.95)
        case "reddit": return Color(red: 1, green: 0.27, blue: 0)
        case "x": return Color(red: 0.90, green: 0.92, blue: 0.95)
        case "threads": return Color(red: 0.90, green: 0.92, blue: 0.95)
        case "tiktok": return Color(red: 1, green: 0.17, blue: 0.40)
        case "linkedin": return Color(red: 0.04, green: 0.40, blue: 0.76)
        case "pandora": return Color(red: 0.21, green: 0.40, blue: 1)
        case "netflix": return Color(red: 0.90, green: 0.04, blue: 0.08)
        case "amazon_prime": return Color(red: 0.10, green: 0.66, blue: 0.94)
        case "hbo_max": return Color(red: 0.48, green: 0.31, blue: 0.95)
        case "disney_plus": return Color(red: 0.20, green: 0.48, blue: 1)
        case "hulu": return Color(red: 0.11, green: 0.90, blue: 0.40)
        case "paramount_plus": return Color(red: 0.16, green: 0.48, blue: 0.96)
        case "peacock": return Color(red: 0.97, green: 0.70, blue: 0.14)
        case "aha": return Color(red: 1, green: 0.40, blue: 0)
        case "etv_win": return Color(red: 0.93, green: 0.11, blue: 0.14)
        case "sun_nxt": return Color(red: 1, green: 0.55, blue: 0.05)
        case "apple_tv": return Color(red: 0.86, green: 0.88, blue: 0.92)
        case "tubi": return Color(red: 1, green: 0.84, blue: 0.10)
        case "pluto_tv": return Color(red: 0.98, green: 0.85, blue: 0.10)
        case "zee5": return Color(red: 0.51, green: 0.16, blue: 0.86)
        case "amazon_music": return Color(red: 0.15, green: 0.85, blue: 0.85)
        case "twitch": return Color(red: 0.57, green: 0.27, blue: 1)
        case "crunchyroll": return Color(red: 0.96, green: 0.46, blue: 0.13)
        default: return ObsidianGlass.cyan
        }
    }
}

/// Person-chosen Home appearance (Settings ▸ Appearance). Stored in `UserDefaults` so every surface reads one value.
enum HomeAppearance {
    static let glassIntensityKey = "glassIntensity"
    static let reducedEffectsKey = "reducedVisualEffects"
    static let platformLayoutKey = "homePlatformLayout"

    enum GlassIntensity: String, CaseIterable, Identifiable {
        case subtle, moderate, strong
        var id: Self { self }
        var title: LocalizedStringKey {
            switch self {
            case .subtle: "Subtle"
            case .moderate: "Moderate"
            case .strong: "Strong"
            }
        }
        /// How much of the panel colour the surface carries; the rest is the backdrop showing through.
        var fillOpacity: Double {
            switch self {
            case .subtle: 0.46
            case .moderate: 0.62
            case .strong: 0.78
            }
        }
        /// Strength of the brand-coloured radial light inside the surface.
        var glowOpacity: Double {
            switch self {
            case .subtle: 0.10
            case .moderate: 0.16
            case .strong: 0.24
            }
        }
    }

    /// Home's All Platforms layout: a compact app-launcher grid (default) or the older two-column cards.
    enum PlatformLayout: String, CaseIterable, Identifiable {
        case grid, detailed
        var id: Self { self }
        var title: LocalizedStringKey {
            switch self {
            case .grid: "Compact Grid"
            case .detailed: "Detailed Cards"
            }
        }
        var symbol: String {
            switch self {
            case .grid: "square.grid.3x3.fill"
            case .detailed: "rectangle.grid.2x2.fill"
            }
        }
    }
}

/// One continuous glass surface: a single translucent fill with a soft brand-coloured radial light and a faint
/// top sheen, all clipped to the same shape, plus a thin reflective edge. No stacked bands or coloured strips.
/// Cards in scrolling lists use this drawn surface rather than live `glassEffect` blur, which is reserved for
/// floating controls (header buttons, chips, the dock) to keep scrolling cheap.
struct ObsidianGlassSurface: ViewModifier {
    let cornerRadius: CGFloat
    var ambientColor: Color = ObsidianGlass.cyan
    var isSelected = false
    @AppStorage(HomeAppearance.glassIntensityKey) private var intensity = HomeAppearance.GlassIntensity.moderate.rawValue
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let level = HomeAppearance.GlassIntensity(rawValue: intensity) ?? .moderate
        let plain = reducedEffects || reduceTransparency
        content
            .background {
                ZStack {
                    shape.fill(ObsidianGlass.panel.opacity(plain ? 1 : level.fillOpacity))
                    if !plain {
                        RadialGradient(
                            colors: [ambientColor.opacity(level.glowOpacity * (isSelected ? 1.6 : 1)), .clear],
                            center: .topLeading,
                            startRadius: 0,
                            endRadius: 160
                        )
                        LinearGradient(colors: [.white.opacity(0.07), .clear], startPoint: .top, endPoint: .center)
                    }
                }
                .clipShape(shape)
            }
            .overlay {
                shape.strokeBorder(
                    isSelected
                        ? AnyShapeStyle(ambientColor.opacity(0.6))
                        : AnyShapeStyle(LinearGradient(
                            colors: [.white.opacity(contrast == .increased ? 0.4 : 0.18), .white.opacity(0.04)],
                            startPoint: .top,
                            endPoint: .bottom
                        )),
                    lineWidth: isSelected ? 1 : 0.75
                )
                .allowsHitTesting(false)
            }
            .shadow(color: plain ? .clear : ObsidianGlass.restrainedShadow, radius: 8, y: 4)
    }
}

extension View {
    func obsidianGlassSurface(
        cornerRadius: CGFloat = 16,
        ambientColor: Color = ObsidianGlass.cyan,
        isSelected: Bool = false
    ) -> some View {
        modifier(ObsidianGlassSurface(cornerRadius: cornerRadius, ambientColor: ambientColor, isSelected: isSelected))
    }
}

/// The one place provider logos come from. A licensed logo added to the asset catalog as
/// `ProviderLogo-<platformID>` (for example `ProviderLogo-facebook`, with dark/light variants in the image set)
/// is used as-is; otherwise QuietFeed draws its own brand-coloured mark, and unknown providers get a neutral tile.
/// No provider artwork is downloaded at run time.
enum ProviderLogoRegistry {
    static func assetName(for platformID: String) -> String { "ProviderLogo-\(platformID)" }

    /// Providers with a purpose-drawn mark below; everything else falls back to the neutral tile.
    static let drawnMarks: Set<String> = [
        "youtube", "youtube_music", "spotify", "instagram", "reddit", "facebook", "x", "threads", "tiktok",
        "linkedin", "pandora", "netflix", "amazon_prime", "hbo_max", "disney_plus", "hulu", "paramount_plus",
        "peacock", "aha", "etv_win", "sun_nxt", "apple_tv", "tubi", "pluto_tv", "zee5", "amazon_music",
        "twitch", "crunchyroll"
    ]

    static func hasBundledAsset(_ platformID: String) -> Bool {
        #if canImport(UIKit)
        UIImage(named: assetName(for: platformID)) != nil
        #else
        false
        #endif
    }
}

/// A provider's app-icon-style mark: every mark is a rounded square of the same size so grids line up.
struct PlatformBrandIcon: View {
    let platformID: String
    var size: CGFloat = 28

    var body: some View {
        Group {
            if ProviderLogoRegistry.hasBundledAsset(platformID) {
                Image(ProviderLogoRegistry.assetName(for: platformID))
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
            } else {
                icon
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous))
        .accessibilityHidden(true)
    }

    private var tile: RoundedRectangle { RoundedRectangle(cornerRadius: size * 0.24, style: .continuous) }

    @ViewBuilder
    private var icon: some View {
        switch platformID {
        case "youtube":
            ZStack {
                tile.fill(Color(red: 1, green: 0, blue: 0))
                RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
                    .fill(.white)
                    .frame(width: size * 0.62, height: size * 0.44)
                Image(systemName: "play.fill").font(.system(size: size * 0.22)).foregroundStyle(Color(red: 1, green: 0, blue: 0))
                    .offset(x: size * 0.015)
            }
        case "youtube_music":
            ZStack {
                tile.fill(Color(red: 0.06, green: 0.06, blue: 0.06))
                Circle().fill(Color(red: 1, green: 0, blue: 0)).padding(size * 0.12)
                Circle().stroke(.white, lineWidth: max(1, size * 0.045)).padding(size * 0.28)
                Image(systemName: "play.fill").font(.system(size: size * 0.18)).foregroundStyle(.white).offset(x: size * 0.015)
            }
        case "spotify":
            ZStack {
                tile.fill(.black)
                Circle().fill(Color(red: 0.12, green: 0.84, blue: 0.38)).padding(size * 0.14)
                VStack(spacing: size * 0.06) {
                    ForEach([0.42, 0.36, 0.28], id: \.self) { width in
                        Capsule().fill(.black).frame(width: size * width, height: max(1, size * 0.055))
                    }
                }
                .rotationEffect(.degrees(-6))
            }
        case "instagram":
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.25)
                    .fill(LinearGradient(colors: [.purple, .pink, .orange], startPoint: .topLeading, endPoint: .bottomTrailing))
                RoundedRectangle(cornerRadius: size * 0.19).stroke(.white, lineWidth: max(1, size * 0.07)).padding(size * 0.19)
                Circle().stroke(.white, lineWidth: max(1, size * 0.06)).padding(size * 0.34)
                Circle().fill(.white).frame(width: size * 0.09, height: size * 0.09).offset(x: size * 0.20, y: -size * 0.20)
            }
        case "reddit":
            redditMark
        case "facebook":
            // White "f" set low in a blue tile, as on Facebook's own app icon.
            ZStack(alignment: .bottom) {
                tile.fill(Color(red: 0.03, green: 0.40, blue: 1))
                Text(verbatim: "f")
                    .font(.system(size: size * 0.86, weight: .heavy))
                    .foregroundStyle(.white)
                    .offset(x: size * 0.08, y: size * 0.16)
            }
        case "x":
            ZStack {
                tile.fill(.black)
                tile.strokeBorder(.white.opacity(0.18), lineWidth: max(0.5, size * 0.015))
                // The X wordmark is a double-struck X; U+1D54F renders it from the system font.
                Text(verbatim: "\u{1D54F}")
                    .font(.system(size: size * 0.56, weight: .bold))
                    .foregroundStyle(.white)
            }
        case "threads":
            ZStack {
                tile.fill(.black)
                tile.strokeBorder(.white.opacity(0.18), lineWidth: max(0.5, size * 0.015))
                // Threads' mark is a single-stroke at-sign; drawn heavier and taller than a typed "@".
                Text(verbatim: "@")
                    .font(.system(size: size * 0.66, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .scaleEffect(x: 0.92, y: 1.08)
                    .offset(y: -size * 0.03)
            }
        case "tiktok":
            // The note with TikTok's cyan and red offset echoes.
            ZStack {
                tile.fill(.black)
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.52, weight: .black))
                    .foregroundStyle(Color(red: 0.15, green: 0.96, blue: 0.94))
                    .offset(x: -size * 0.025, y: -size * 0.025)
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.52, weight: .black))
                    .foregroundStyle(Color(red: 1, green: 0.17, blue: 0.33))
                    .offset(x: size * 0.025, y: size * 0.025)
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.52, weight: .black))
                    .foregroundStyle(.white)
            }
        case "linkedin":
            ZStack(alignment: .bottomTrailing) {
                tile.fill(Color(red: 0.04, green: 0.40, blue: 0.76))
                Text(verbatim: "in")
                    .font(.system(size: size * 0.54, weight: .heavy))
                    .foregroundStyle(.white)
                    .padding(.trailing, size * 0.14)
                    .padding(.bottom, size * 0.06)
            }
        case "pandora":
            brandLetter("P", color: Color(red: 0.05, green: 0.55, blue: 0.95))
        case "netflix":
            brandLetter("N", color: Color(red: 0.90, green: 0.04, blue: 0.08), background: .black)
        case "amazon_prime":
            brandLetter("prime", color: Color(red: 0.10, green: 0.66, blue: 0.94), fontScale: 0.28)
        // Lettermarks in each service's colour; no provider logo artwork is bundled.
        case "hbo_max":
            brandLetter("HBO", color: .white, background: .black, fontScale: 0.33)
        case "disney_plus":
            brandLetter("D+", color: .white, background: Color(red: 0.01, green: 0.29, blue: 0.34), fontScale: 0.48)
        case "hulu":
            brandLetter("hulu", color: Color(red: 0.11, green: 0.91, blue: 0.52), background: .black, fontScale: 0.34)
        case "paramount_plus":
            brandLetter("P+", color: .white, background: Color(red: 0, green: 0.35, blue: 1), fontScale: 0.48)
        case "peacock":
            VStack(spacing: size * 0.05) {
                Text("P").font(.system(size: size * 0.52, weight: .black)).foregroundStyle(.white)
                HStack(spacing: size * 0.03) {
                    ForEach([Color.yellow, .orange, .red, .purple, .blue, .green], id: \.self) { tint in
                        Circle().fill(tint).frame(width: size * 0.09, height: size * 0.09)
                    }
                }
            }
            .frame(width: size, height: size)
            .background(.black, in: RoundedRectangle(cornerRadius: size * 0.24))
        case "aha":
            brandLetter("aha", color: .white, background: Color(red: 1, green: 0.40, blue: 0), fontScale: 0.34)
        case "etv_win":
            brandLetter("ETV", color: .white, background: Color(red: 0.93, green: 0.11, blue: 0.14), fontScale: 0.32)
        case "sun_nxt":
            brandLetter("SUN", color: .white, background: Color(red: 1, green: 0.55, blue: 0.05), fontScale: 0.30)
        case "apple_tv":
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.24).fill(.black)
                Image(systemName: "appletv.fill").font(.system(size: size * 0.46)).foregroundStyle(.white)
            }
        case "tubi":
            brandLetter("tubi", color: .black, background: Color(red: 1, green: 0.84, blue: 0.10), fontScale: 0.32)
        case "pluto_tv":
            brandLetter("P", color: .black, background: Color(red: 0.98, green: 0.85, blue: 0.10))
        case "zee5":
            brandLetter("Z5", color: .white, background: Color(red: 0.51, green: 0.16, blue: 0.86), fontScale: 0.42)
        case "amazon_music":
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.24).fill(Color(red: 0.05, green: 0.10, blue: 0.20))
                Image(systemName: "music.note").font(.system(size: size * 0.50, weight: .bold))
                    .foregroundStyle(Color(red: 0.15, green: 0.85, blue: 0.85))
            }
        case "twitch":
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.24).fill(Color(red: 0.57, green: 0.27, blue: 1))
                Image(systemName: "bubble.left.fill").font(.system(size: size * 0.46)).foregroundStyle(.white)
            }
        case "crunchyroll":
            brandLetter("CR", color: .white, background: Color(red: 0.96, green: 0.46, blue: 0.13), fontScale: 0.42)
        default:
            // Neutral fallback for a provider without a mark or bundled logo.
            ZStack {
                tile.fill(ObsidianGlass.highlight)
                Image(systemName: "globe")
                    .font(.system(size: size * 0.48, weight: .medium))
                    .foregroundStyle(ObsidianGlass.secondaryText)
            }
        }
    }

    /// Reddit's alien: white head with orange eyes, ears and antenna on an orange tile.
    private var redditMark: some View {
        ZStack {
            tile.fill(Color(red: 1, green: 0.27, blue: 0))
            Group {
                // Antenna and its tip.
                Capsule().fill(.white).frame(width: size * 0.045, height: size * 0.16)
                    .rotationEffect(.degrees(18)).offset(x: size * 0.03, y: -size * 0.22)
                Circle().fill(.white).frame(width: size * 0.12).offset(x: size * 0.10, y: -size * 0.30)
                // Ears.
                Circle().fill(.white).frame(width: size * 0.14).offset(x: -size * 0.24, y: -size * 0.02)
                Circle().fill(.white).frame(width: size * 0.14).offset(x: size * 0.24, y: -size * 0.02)
                // Head.
                Ellipse().fill(.white).frame(width: size * 0.58, height: size * 0.40).offset(y: size * 0.08)
                // Eyes.
                Circle().fill(Color(red: 1, green: 0.27, blue: 0)).frame(width: size * 0.10).offset(x: -size * 0.11, y: size * 0.05)
                Circle().fill(Color(red: 1, green: 0.27, blue: 0)).frame(width: size * 0.10).offset(x: size * 0.11, y: size * 0.05)
                // Smile.
                Capsule().fill(Color(red: 1, green: 0.27, blue: 0)).frame(width: size * 0.20, height: max(1, size * 0.035))
                    .offset(y: size * 0.18)
            }
        }
    }

    private func brandLetter(
        _ value: String,
        color: Color,
        background: Color = .white,
        fontScale: CGFloat = 0.62
    ) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.24).fill(background)
            Text(value).font(.system(size: size * fontScale, weight: .black, design: .rounded)).foregroundStyle(color)
        }
    }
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
            .obsidianGlassSurface(cornerRadius: Radius.lg, isSelected: isSelected)
    }
}

struct GlassEmptyState: View {
    let symbol: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    var body: some View {
        VStack(spacing: Space.s12) {
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(ObsidianGlass.cyan)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
                .foregroundStyle(ObsidianGlass.primaryText)
            Text(message)
                .font(.footnote)
                .foregroundStyle(ObsidianGlass.secondaryText)
                .multilineTextAlignment(.center)
        }
        .padding(Space.s24)
        .frame(maxWidth: .infinity)
        .obsidianGlassSurface(cornerRadius: Radius.lg)
        .accessibilityElement(children: .combine)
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

struct ObsidianHomeHeader: View {
    let isSearching: Bool
    @Binding var search: String
    let searchFocused: FocusState<Bool>.Binding
    let toggleSearch: () -> Void
    var openNotifications: (() -> Void)? = nil
    /// Shows a dot on the bell. Only pass true when a real unread count exists.
    var hasUnreadNotifications = false
    let openProfile: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The reference header: the play-mark logo in a thin cyan ring, the wordmark and its subtitle, then
    /// compact glass Search, Notifications and Profile buttons. At accessibility sizes the wordmark gets its own row.
    private var topRow: some View {
        HStack(spacing: Space.s8) {
            Image("BrandMark")
                .resizable()
                .scaledToFit()
                .frame(width: 30, height: 30)
                .frame(width: 42, height: 42)
                .background(ObsidianGlass.panel.opacity(0.7), in: Circle())
                .overlay { Circle().strokeBorder(ObsidianGlass.cyan.opacity(0.55), lineWidth: 1) }
                .accessibilityHidden(true)
            if !titleOnOwnRow { title.padding(.leading, 2) }
            Spacer(minLength: 0)
            GlassEffectContainer(spacing: Space.s4) {
                HStack(spacing: Space.s4) {
                    circleButton(isSearching ? "xmark" : "magnifyingglass",
                                 label: isSearching ? "Close search" : "Search QuietFeed", action: toggleSearch)
                    if let openNotifications {
                        circleButton("bell", label: "Notifications", action: openNotifications)
                            .overlay(alignment: .topTrailing) {
                                if hasUnreadNotifications {
                                    Circle().fill(ObsidianGlass.destructive).frame(width: 9, height: 9)
                                        .offset(x: -9, y: 9)
                                        .accessibilityHidden(true)
                                }
                            }
                            .accessibilityValue(hasUnreadNotifications ? Text("Unread") : Text(""))
                    }
                    circleButton("person.crop.circle", label: "Profile", action: openProfile)
                }
            }
        }
    }

    /// From XXL text the wordmark and subtitle no longer fit beside three buttons, so they get their own row.
    private var titleOnOwnRow: Bool { dynamicTypeSize >= .xxLarge }

    /// A 38 pt glass disc inside a 44 pt touch target.
    private func circleButton(_ symbol: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ObsidianGlass.primaryText)
                .frame(width: 38, height: 38)
                .glassEffect(.regular.tint(ObsidianGlass.panel.opacity(0.5)).interactive(), in: .circle)
                .frame(width: Layout.minTap, height: Layout.minTap)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("QuietFeed")
                .font(.system(.title, design: .default, weight: .bold))
                .foregroundStyle(ObsidianGlass.primaryText)
            Text("Private • Focused • Connected")
                .font(.caption)
                .foregroundStyle(ObsidianGlass.secondaryText)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    var body: some View {
        VStack(spacing: Space.s12) {
            topRow
            if titleOnOwnRow {
                title.frame(maxWidth: .infinity, alignment: .leading)
            }
            if isSearching {
                HStack(spacing: Space.s8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(ObsidianGlass.secondaryText)
                    TextField("Search QuietFeed", text: $search)
                        .focused(searchFocused)
                        .submitLabel(.search)
                    #if os(iOS)
                    VoiceSearchButton(query: $search)
                    #endif
                }
                .padding(.horizontal, Space.s12)
                .frame(minHeight: 44)
                .background(ObsidianGlass.panel.opacity(0.72), in: Capsule())
                .overlay { Capsule().strokeBorder(ObsidianGlass.hairline) }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.top, Space.s8)
        .background(alignment: .top) {
            Capsule()
                .fill(ObsidianGlass.cyan.opacity(0.18))
                .frame(width: 260, height: 3)
                .blur(radius: 12)
                .offset(y: 40)
                .accessibilityHidden(true)
        }
    }
}

struct ObsidianSectionHeader: View {
    let title: LocalizedStringKey
    let symbol: String
    var actionTitle: LocalizedStringKey?
    var action: () -> Void = {}

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ObsidianGlass.cyan)
                .accessibilityHidden(true)
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(ObsidianGlass.primaryText)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Space.s8)
            if let actionTitle {
                Button(actionTitle, action: action)
                    .font(.subheadline)
                    .foregroundStyle(ObsidianGlass.cyan)
            }
        }
    }
}

struct ObsidianContinueWatchingCard: View {
    let title: String
    let creator: String?
    let platformName: String
    let platformID: String
    let platformSymbol: String
    let thumbnailURL: URL?
    let progress: Double?
    let remainingDuration: TimeInterval?
    let resume: () -> Void
    let restart: () -> Void
    let remove: () -> Void
    /// Adds the video to Watch Later; nil when it is already saved or can't be saved.
    var addToWatchlist: (() -> Void)? = nil

    var body: some View {
        Button(action: resume) {
            VStack(alignment: .leading, spacing: 0) {
                mediaArtwork
                VStack(alignment: .leading, spacing: Space.s4) {
                    HStack(alignment: .top, spacing: Space.s8) {
                        PlatformBrandIcon(platformID: platformID, size: 22)
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ObsidianGlass.primaryText)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                        Image(systemName: "ellipsis")
                            .foregroundStyle(ObsidianGlass.secondaryText)
                            .accessibilityHidden(true)
                    }
                    Text(creator.flatMap { $0.isEmpty ? nil : "\(platformName) · \($0)" } ?? platformName)
                        .font(.caption)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                        .lineLimit(1)
                }
                .padding(Space.s8)
            }
            .frame(width: 212, alignment: .leading)
            .obsidianGlassSurface(cornerRadius: 16, ambientColor: PlatformArt.forPlatform(platformID).iconColor)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Resume playback", systemImage: "play.fill", action: resume)
            Button("Watch from beginning", systemImage: "backward.end.fill", action: restart)
            if let addToWatchlist {
                Button("Add to Watchlist", systemImage: "bookmark", action: addToWatchlist)
            }
            Button("Remove from history", systemImage: "trash", role: .destructive, action: remove)
        }
        .accessibilityLabel("\(title), \(platformName)")
        .accessibilityHint("Resumes playback")
    }

    private var mediaArtwork: some View {
        ZStack(alignment: .bottom) {
            Group {
                if let thumbnailURL {
                    AsyncImage(url: thumbnailURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: { fallbackArtwork }
                } else {
                    fallbackArtwork
                }
            }
            .frame(width: 232, height: 130)
            .clipped()
            if let progress {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(ObsidianGlass.cyan)
                        .frame(width: proxy.size.width * min(max(progress, 0), 1), height: 4)
                }
                .frame(height: 4)
            }
            if let remainingDuration {
                Text(Duration.seconds(remainingDuration), format: .time(pattern: .minuteSecond))
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 3)
                    .background(.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 5))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(6)
            }
        }
        .frame(height: 130)
    }

    private var fallbackArtwork: some View {
        ZStack {
            LinearGradient(colors: [ObsidianGlass.panel, ObsidianGlass.raisedBackground], startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: platformSymbol)
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(ObsidianGlass.cyan)
        }
    }
}

struct ObsidianWatchLaterCard: View {
    let title: String
    let platformName: String
    let platformID: String
    let platformSymbol: String
    let thumbnailURL: URL?
    let duration: TimeInterval?
    let open: () -> Void
    let remove: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// At accessibility text sizes the thumbnail moves above the text so the title keeps the card's width.
    private var layout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s8))
            : AnyLayout(HStackLayout(spacing: Space.s8))
    }

    var body: some View {
        Button(action: open) {
            layout {
                ZStack(alignment: .bottomTrailing) {
                    Group {
                        if let thumbnailURL {
                            AsyncImage(url: thumbnailURL) { image in
                                image.resizable().scaledToFill()
                            } placeholder: { fallbackArtwork }
                        } else { fallbackArtwork }
                    }
                    .frame(width: 138, height: 78)
                    .clipped()
                    if let duration {
                        Text(Duration.seconds(duration), format: .time(pattern: .minuteSecond))
                            .font(.caption2.monospacedDigit().weight(.semibold))
                            .padding(4)
                            .background(.black.opacity(0.78), in: RoundedRectangle(cornerRadius: 4))
                            .padding(4)
                            // The badge sits on a fixed-size thumbnail; larger text would cover the artwork.
                            .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    }
                }
                HStack(spacing: Space.s8) {
                    VStack(alignment: .leading, spacing: Space.s4) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ObsidianGlass.primaryText)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                        HStack(spacing: Space.s4) {
                            PlatformBrandIcon(platformID: platformID, size: 16)
                            Text(platformName).lineLimit(1)
                        }
                        .font(.caption)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "ellipsis").foregroundStyle(ObsidianGlass.secondaryText)
                }
            }
            .padding(6)
            // Grows with Dynamic Type instead of clipping, and never exceeds a narrow window (slim split
            // view, Slide Over, compact iPhone): the next card still peeks in so the row reads as scrollable.
            .frame(minHeight: 92)
            .containerRelativeFrame(.horizontal) { length, _ in min(350, length * 0.88) }
            .obsidianGlassSurface(cornerRadius: 16, ambientColor: PlatformArt.forPlatform(platformID).iconColor)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Open", systemImage: "play.fill", action: open)
            Button("Remove from Watch Later", systemImage: "trash", role: .destructive, action: remove)
        }
    }

    private var fallbackArtwork: some View {
        ZStack {
            ObsidianGlass.raisedBackground
            Image(systemName: platformSymbol)
                .font(.title2)
                .foregroundStyle(ObsidianGlass.cyan)
        }
    }
}

#Preview("Watch Later card in a narrow window") {
    let row = ScrollView(.horizontal) {
        LazyHStack(spacing: Space.s8) {
            ForEach(0..<3, id: \.self) { index in
                ObsidianWatchLaterCard(
                    title: "A long saved video title that needs two lines \(index + 1)",
                    platformName: "YouTube", platformID: "youtube", platformSymbol: "play.rectangle.fill",
                    thumbnailURL: nil, duration: 754, open: {}, remove: {}
                )
            }
        }
        .padding(.horizontal, Space.s16)
    }
    .scrollIndicators(.hidden)
    VStack(alignment: .leading, spacing: Space.s24) {
        row
        row.dynamicTypeSize(.accessibility3)
    }
    .frame(width: 320)
    .padding(.vertical, Space.s16)
    .background(ObsidianGlass.background)
}

#Preview("Home header at narrow and wide widths") {
    @Previewable @State var search = ""
    @Previewable @FocusState var focused: Bool
    VStack(spacing: Space.s32) {
        ForEach([320.0, 680.0], id: \.self) { width in
            ObsidianHomeHeader(isSearching: false, search: $search, searchFocused: $focused,
                               toggleSearch: {}, openProfile: {})
                .frame(width: width)
        }
    }
    .padding()
    .background(ObsidianGlass.background)
}




/// Shared by Settings and the active platform's Filters sheet.
struct PlaybackSleepTimerSection: View {
    @Environment(PlayerSession.self) private var session

    var body: some View {
        Section {
            Menu {
                ForEach([5, 10, 15, 30, 45, 60, 90], id: \.self) { minutes in
                    Button("\(minutes) min") { session.startSleepTimer(minutes: minutes) }
                }
            } label: {
                HStack {
                    Label("Sleep timer", systemImage: "moon.zzz")
                    Spacer()
                    if let deadline = session.sleepDeadline {
                        Text(deadline, style: .timer).monospacedDigit().fixedSize()
                    } else {
                        Text("Off").foregroundStyle(.secondary)
                    }
                }
            }
            .disabled(session.platform == nil)
            if session.sleepDeadline != nil {
                Button("Cancel timer", role: .cancel) { session.cancelSleepTimer() }
            }
        } footer: {
            if let platform = session.platform {
                Text("Pauses \(platform.name) when time runs out. Closing the page or switching accounts cancels the timer. If iOS suspends QuietFeed, the pause may be delayed.")
            } else {
                Text("Open a platform to set a sleep timer.")
            }
        }
    }
}

/// Obsidian Glass filter chips: separate glass capsules in one row. The selected chip has a cyan border, a
/// subtle cyan fill and white text. Used for provider views that map to real pages (Facebook Groups' Feed,
/// Your groups, Discover). Every chip keeps a 44 pt touch target and scales with Dynamic Type.
struct GlassSegmentedControl: View {
    struct Segment: Identifiable, Equatable {
        let id: String
        let title: String
        var symbol: String? = nil
    }

    let segments: [Segment]
    let selection: String?
    let onSelect: (String) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // Accessibility sizes stack the chips so long titles are never truncated.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Space.s8)) : AnyLayout(HStackLayout(spacing: Space.s8))
        layout {
            ForEach(segments) { segment in
                let selected = segment.id == selection
                Button {
                    onSelect(segment.id)
                } label: {
                    HStack(spacing: 6) {
                        if let symbol = segment.symbol {
                            Image(systemName: symbol).accessibilityHidden(true)
                        }
                        Text(segment.title).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .font(.subheadline.weight(selected ? .semibold : .medium))
                    .foregroundStyle(selected ? Color.white : ObsidianGlass.primaryText.opacity(0.85))
                    .padding(.horizontal, Space.s12)
                    .frame(maxWidth: .infinity, minHeight: Layout.minTap)
                    .background(Capsule(style: .continuous)
                        .fill(selected ? ObsidianGlass.cyan.opacity(0.2) : Color(red: 0.094, green: 0.137, blue: 0.184).opacity(0.92)))
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(selected ? ObsidianGlass.cyan.opacity(0.85) : .white.opacity(0.1), lineWidth: selected ? 1.5 : 1)
                    }
                    .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(segment.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.82), value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// A round Obsidian Glass control for overlays on video (Reels play/pause, ±10 s, mute).
struct GlassCircleButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 48
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: size, height: size)
                .glassEffect(.clear.tint(.black.opacity(0.32)), in: Circle())
                .overlay { Circle().strokeBorder(.white.opacity(0.18), lineWidth: 1) }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
