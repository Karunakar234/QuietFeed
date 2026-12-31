import SwiftUI

/// Home's neon palette, taken from the app icon. Theme.swift is generated from design tokens,
/// so these live here rather than there.
enum Neon {
    static let teal = Color(red: 0.36, green: 0.95, blue: 0.85)
    static let violet = Color(red: 0.45, green: 0.25, blue: 0.95)
    static let blue = Color(red: 0.15, green: 0.35, blue: 0.95)
    static let magenta = Color(red: 0.85, green: 0.25, blue: 0.75)
    static let orange = Color(red: 0.98, green: 0.55, blue: 0.35)
    static let red = Color(red: 0.95, green: 0.25, blue: 0.30)
    static let navy = Color(red: 0.03, green: 0.04, blue: 0.12)
    static let deepViolet = Color(red: 0.06, green: 0.03, blue: 0.17)

    /// The accent for icons, numbers and text that sit on the screen or on glass. Sapphire: this is the
    /// shared Sapphire blue (the simulator pass found teal icons and insight numbers left on Home).
    /// Fixed dark artwork (the Focus hero, recommendation art) still uses `teal`.
    static let glow = ObsidianGlass.cyan
}

extension Color {
    /// A colour that follows the current appearance, as the generated Theme colours do.
    static func adaptive(light: Color, dark: Color) -> Color {
        #if canImport(UIKit)
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light) })
        #elseif canImport(AppKit)
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(dark) : NSColor(light)
        })
        #endif
    }
}

// MARK: - Background

/// A pearlescent backdrop with two low-cost atmospheric highlights.
/// The static shapes avoid continuous animation and keep scrolling GPU work bounded.
struct ObsidianAmbientBackground: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var glowScale: Double { reduceTransparency ? 0 : 1 }

    var body: some View {
        LinearGradient(
            colors: [ObsidianGlass.raisedBackground, ObsidianGlass.background, ObsidianGlass.background],
            startPoint: .top,
            endPoint: .bottom
        )
        .overlay {
            ZStack {
                glow(ObsidianGlass.cyan, opacity: 0.10 * glowScale, width: 480, height: 160, x: 120, y: -330)
                glow(ObsidianGlass.electricBlue, opacity: 0.10 * glowScale, width: 360, height: 700, x: -230, y: 20)
                glow(ObsidianGlass.purple, opacity: 0.11 * glowScale, width: 300, height: 620, x: 260, y: 260)
                AmbientLightWave()
                    .stroke(
                        LinearGradient(colors: [.clear, ObsidianGlass.cyan.opacity(0.65 * glowScale), .clear], startPoint: .leading, endPoint: .trailing),
                        style: StrokeStyle(lineWidth: 1.2, lineCap: .round)
                    )
                    .frame(height: 110)
                    .blur(radius: 0.8)
                    .offset(y: -300)
            }
        }
        .clipped()
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func glow(_ color: Color, opacity: Double, width: CGFloat, height: CGFloat, x: CGFloat, y: CGFloat) -> some View {
        Ellipse()
            .fill(color.opacity(opacity))
            .frame(width: width, height: height)
            .blur(radius: 100)
            .offset(x: x, y: y)
    }
}

/// Backward-compatible name used across existing screens.
typealias ObsidianGlassBackground = ObsidianAmbientBackground

private struct AmbientLightWave: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX - 20, y: rect.midY + 18))
        path.addCurve(
            to: CGPoint(x: rect.maxX + 20, y: rect.midY - 12),
            control1: CGPoint(x: rect.width * 0.28, y: rect.minY - 4),
            control2: CGPoint(x: rect.width * 0.62, y: rect.maxY + 8)
        )
        return path
    }
}

// MARK: - Shared app screen

struct GlassScreen<Content: View>: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let symbol: String
    let content: Content

    init(
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s24) {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(Theme.color.textMuted)
                    content
                }
                .padding(.horizontal, Layout.screenPadding)
                .padding(.top, Space.s16)
                .padding(.bottom, UnifiedFooterMetrics.scrollContentClearance)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .inactiveTabAccessibilityGate()
            .background { ObsidianGlassBackground() }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.large)
        }
    }
}

struct GlassSectionCard<Content: View>: View {
    let title: LocalizedStringKey?
    let symbol: String?
    let content: Content

    init(
        _ title: LocalizedStringKey? = nil,
        symbol: String? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        ObsidianGlassCard {
            VStack(alignment: .leading, spacing: Space.s12) {
                if let title {
                    Label(title, systemImage: symbol ?? "circle")
                        .font(TypeRole.headline)
                        .foregroundStyle(ObsidianGlass.primaryText)
                        .accessibilityAddTraits(.isHeader)
                }
                content
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

// MARK: - Focus hero

struct FocusModeHero: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s16) {
                VStack(alignment: .leading, spacing: Space.s8) {
                    Label("Focus Mode", systemImage: "leaf.fill")
                        .font(TypeRole.title3)
                        .foregroundStyle(ObsidianGlass.primaryText)

                    Text("Distraction-free watching and listening")
                        .font(TypeRole.footnote)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: Space.s8)

                Image(systemName: "play.fill")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 52, height: 52)
                    .background(
                        LinearGradient(
                            colors: [Neon.teal, Color(red: 0.02, green: 0.55, blue: 0.56)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: Circle()
                    )
                    .overlay {
                        Circle().stroke(.white.opacity(0.55), lineWidth: 1)
                    }
                    .shadow(color: Neon.teal.opacity(0.65), radius: 16)
                    .accessibilityHidden(true)
            }
            .padding(Space.s20)
            .frame(maxWidth: .infinity, minHeight: 138, alignment: .leading)
            .background {
                FocusAuroraArtwork()
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: Radius.lg))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: [Neon.teal.opacity(0.75), .white.opacity(0.12), Neon.violet.opacity(0.65)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: Neon.teal.opacity(0.18), radius: 18, y: 8)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Focus Mode")
        .accessibilityHint("Opens focus session controls")
    }
}

private struct FocusAuroraArtwork: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack {
                // Pale sapphire sky to match the Home theme (a dark navy block clashed on device).
                LinearGradient(
                    colors: [Color(red: 0.93, green: 0.95, blue: 1.0), Color(red: 0.86, green: 0.91, blue: 1.0),
                             Color(red: 0.92, green: 0.88, blue: 1.0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                Ellipse()
                    .fill(Neon.teal.opacity(0.28))
                    .frame(width: proxy.size.width * 0.7, height: 80)
                    .blur(radius: 32)
                    .rotationEffect(.degrees(-10))
                    .offset(x: proxy.size.width * 0.2, y: -36)

                Ellipse()
                    .fill(Neon.violet.opacity(0.26))
                    .frame(width: proxy.size.width * 0.55, height: 72)
                    .blur(radius: 30)
                    .rotationEffect(.degrees(12))
                    .offset(x: -proxy.size.width * 0.25, y: -42)

                MountainSilhouette()
                    .fill(ObsidianGlass.electricBlue.opacity(0.14))
                    .frame(height: proxy.size.height * 0.58)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct MountainSilhouette: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.height * 0.66))
        path.addLine(to: CGPoint(x: rect.width * 0.16, y: rect.height * 0.46))
        path.addLine(to: CGPoint(x: rect.width * 0.28, y: rect.height * 0.58))
        path.addLine(to: CGPoint(x: rect.width * 0.44, y: rect.height * 0.22))
        path.addLine(to: CGPoint(x: rect.width * 0.58, y: rect.height * 0.50))
        path.addLine(to: CGPoint(x: rect.width * 0.72, y: rect.height * 0.30))
        path.addLine(to: CGPoint(x: rect.width * 0.86, y: rect.height * 0.57))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.height * 0.42))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - Platform cards

/// How each platform's Home card looks. Home only; the rest of the app uses the plain platform data.
/// Highlights use a non-breaking space before each bullet so a wrapped line never starts with one.
struct PlatformArt {
    let highlights: String
    let iconColor: Color
    let artColors: [Color]

    static func forPlatform(_ id: String) -> PlatformArt {
        switch id {
        case "instagram":
            return PlatformArt(highlights: "Photos & videos", iconColor: Neon.magenta,
                               artColors: [Neon.magenta, Neon.orange])
        case "youtube":
            return PlatformArt(highlights: "Videos & channels", iconColor: Neon.red,
                               artColors: [Neon.red, Neon.violet])
        case "youtube_music":
            return PlatformArt(highlights: "Music, mixes & radio", iconColor: Neon.red,
                               artColors: [Neon.red, Color(red: 0.42, green: 0.05, blue: 0.14)])
        case "netflix":
            return PlatformArt(highlights: "Movies\u{00A0}• Series", iconColor: Neon.red,
                               artColors: [Neon.red, Neon.navy])
        case "amazon_prime":
            return PlatformArt(highlights: "Movies\u{00A0}• Series", iconColor: Neon.blue,
                               artColors: [Neon.blue, Neon.teal])
        case "spotify":
            return PlatformArt(highlights: "Music & podcasts", iconColor: Neon.glow,
                               artColors: [Neon.teal, Neon.navy])
        case "reddit":
            return PlatformArt(highlights: "Communities & discussions", iconColor: Neon.orange,
                               artColors: [Neon.orange, Neon.navy])
        case "facebook":
            return PlatformArt(highlights: "Friends & videos", iconColor: Neon.blue,
                               artColors: [Neon.blue, Neon.navy])
        case "x":
            return PlatformArt(highlights: "Posts & news", iconColor: Neon.glow,
                               artColors: [Neon.navy, Neon.blue])
        case "threads":
            return PlatformArt(highlights: "Conversations", iconColor: Neon.magenta,
                               artColors: [Neon.violet, Neon.navy])
        case "tiktok":
            return PlatformArt(highlights: "Short videos", iconColor: Neon.magenta,
                               artColors: [Neon.magenta, Neon.teal])
        case "linkedin":
            return PlatformArt(highlights: "Jobs & network", iconColor: Neon.blue,
                               artColors: [Neon.blue, Neon.teal])
        case "pandora":
            return PlatformArt(highlights: "Music & radio", iconColor: Neon.blue,
                               artColors: [Neon.blue, Neon.teal])
        case "hbo_max":
            return PlatformArt(highlights: "HBO\u{00A0}• Max Originals", iconColor: Neon.violet,
                               artColors: [Neon.violet, Neon.navy])
        case "disney_plus":
            return PlatformArt(highlights: "Disney\u{00A0}• Marvel", iconColor: Neon.blue,
                               artColors: [Neon.blue, Neon.navy])
        case "hulu":
            return PlatformArt(highlights: "Shows\u{00A0}• Movies", iconColor: Neon.glow,
                               artColors: [Neon.glow, Neon.teal])
        case "paramount_plus":
            return PlatformArt(highlights: "Movies\u{00A0}• Live TV", iconColor: Neon.blue,
                               artColors: [Neon.blue, Neon.violet])
        case "peacock":
            return PlatformArt(highlights: "Shows\u{00A0}• Sports", iconColor: Neon.orange,
                               artColors: [Neon.orange, Neon.violet])
        case "aha":
            return PlatformArt(highlights: "Telugu\u{00A0}• Tamil", iconColor: Neon.orange,
                               artColors: [Neon.orange, Neon.red])
        case "etv_win":
            return PlatformArt(highlights: "Telugu movies\u{00A0}• Shows", iconColor: Neon.red,
                               artColors: [Neon.red, Neon.navy])
        case "sun_nxt":
            return PlatformArt(highlights: "South Indian\u{00A0}• Live TV", iconColor: Neon.orange,
                               artColors: [Neon.orange, Neon.violet])
        case "apple_tv":
            return PlatformArt(highlights: "Movies\u{00A0}• Originals", iconColor: Neon.glow,
                               artColors: [Neon.navy, Neon.blue])
        case "tubi":
            return PlatformArt(highlights: "Free movies\u{00A0}• TV", iconColor: Neon.orange,
                               artColors: [Neon.orange, Neon.violet])
        case "pluto_tv":
            return PlatformArt(highlights: "Free live TV", iconColor: Neon.glow,
                               artColors: [Neon.violet, Neon.navy])
        case "zee5":
            return PlatformArt(highlights: "Indian movies\u{00A0}• Shows", iconColor: Neon.violet,
                               artColors: [Neon.violet, Neon.magenta])
        case "amazon_music":
            return PlatformArt(highlights: "Music & podcasts", iconColor: Neon.teal,
                               artColors: [Neon.teal, Neon.blue])
        case "twitch":
            return PlatformArt(highlights: "Live streams", iconColor: Neon.violet,
                               artColors: [Neon.violet, Neon.navy])
        case "crunchyroll":
            return PlatformArt(highlights: "Anime", iconColor: Neon.orange,
                               artColors: [Neon.orange, Neon.navy])
        case "dailymotion":
            return PlatformArt(highlights: "News\u{00A0}• Sports\u{00A0}• Music", iconColor: Neon.blue,
                               artColors: [Neon.blue, Neon.navy])
        default:
            return PlatformArt(highlights: "", iconColor: Neon.glow,
                               artColors: [Neon.violet, Neon.blue])
        }
    }
}

/// A compact Liquid Glass card that opens a platform: glowing icon, name and a short line of
/// highlights over a soft wash of the platform's colours. Several fit on a row, so Home shows
/// every service without much scrolling.
struct ServiceCard: View {
    let platform: Platform
    var isFavorite = false
    let action: () -> Void
    var toggleFavorite: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var art: PlatformArt { .forPlatform(platform.id) }
    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Radius.lg, style: .continuous) }
    private var cardTextLineLimit: Int { dynamicTypeSize.isAccessibilitySize ? 2 : 1 }
    private var cardTextScale: CGFloat { dynamicTypeSize.isAccessibilitySize ? 1 : 0.75 }
    private var detailTextScale: CGFloat { dynamicTypeSize.isAccessibilitySize ? 1 : 0.8 }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s8) {
                PlatformBrandIcon(platformID: platform.id, size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(platform.name)
                        .font(TypeRole.footnote.weight(.semibold))
                        .foregroundStyle(Theme.color.text)
                        .lineLimit(cardTextLineLimit)
                        .minimumScaleFactor(cardTextScale)
                    Text(art.highlights)
                        .font(TypeRole.caption)
                        .foregroundStyle(Theme.color.textMuted)
                        .lineLimit(cardTextLineLimit)
                        .minimumScaleFactor(detailTextScale)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Space.s8)
            .frame(maxWidth: .infinity, minHeight: dynamicTypeSize.isAccessibilitySize ? 84 : 66)
            .obsidianGlassSurface(cornerRadius: Radius.lg, ambientColor: art.iconColor)
            .overlay(alignment: .topTrailing) {
                if isFavorite {
                    Image(systemName: "star.fill")
                        .font(.caption2)
                        .foregroundStyle(.yellow)
                        .padding(Space.s8)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(action: toggleFavorite) {
                Label(isFavorite ? "Remove from Favorites" : "Add to Favorites",
                      systemImage: isFavorite ? "star.slash" : "star")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(platform.name)
        .accessibilityValue(isFavorite ? "Favorite" : "")
        .accessibilityHint("Opens \(platform.name)")
        .accessibilityAction(named: isFavorite ? "Remove from Favorites" : "Add to Favorites", toggleFavorite)
    }
}

/// A small glass chip in Home's "Jump back in" row for a recently opened platform.
struct RecentChip: View {
    let platform: Platform
    var isSelected = false
    let action: () -> Void

    private var art: PlatformArt { .forPlatform(platform.id) }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s8) {
                PlatformBrandIcon(platformID: platform.id, size: 19)
                Text(platform.name)
                    .font(TypeRole.footnote.weight(.semibold))
                    .foregroundStyle(Theme.color.text)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.horizontal, Space.s12)
            .frame(height: 36)
            .contentShape(Capsule())
            .background(
                LinearGradient(colors: [ObsidianGlass.highlight.opacity(0.54), ObsidianGlass.panel.opacity(0.82)], startPoint: .top, endPoint: .bottom),
                in: Capsule()
            )
            .overlay {
                Capsule().strokeBorder(
                    isSelected ? ObsidianGlass.cyan.opacity(0.72) : .white.opacity(0.17),
                    lineWidth: isSelected ? 1.1 : 0.8
                )
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(platform.name)
        .accessibilityHint("Opens \(platform.name)")
    }
}

// MARK: - Recommendations

/// A calm starting point that opens a live search on the platform, so the results are real and current.
struct Recommendation: Identifiable {
    let id: String
    let title: String
    let platformID: String
    let query: String
    let symbol: String
    let colors: [Color]

    static let all: [Recommendation] = [
        Recommendation(id: "focus", title: "Focus Mix", platformID: "youtube_music", query: "focus mix",
                       symbol: "water.waves", colors: [Neon.orange.opacity(0.8), Neon.violet]),
        Recommendation(id: "nature", title: "Nature & Travel", platformID: "youtube", query: "nature travel 4k",
                       symbol: "moon.stars.fill", colors: [Neon.blue, Neon.deepViolet]),
        Recommendation(id: "vlogs", title: "Aesthetic Vlogs", platformID: "youtube", query: "aesthetic vlog",
                       symbol: "lamp.desk.fill", colors: [Neon.magenta.opacity(0.8), Neon.navy]),
        Recommendation(id: "lofi", title: "Lo-fi Beats", platformID: "youtube_music", query: "lofi beats",
                       symbol: "headphones", colors: [Neon.teal.opacity(0.7), Neon.blue]),
    ]

    /// The platform's own search page for this pick.
    func url(for platform: Platform) -> URL? {
        var parts = URLComponents(url: platform.baseUrl, resolvingAgainstBaseURL: false)
        if platformID == "youtube_music" {
            parts?.path = "/search"
            parts?.queryItems = [URLQueryItem(name: "q", value: query)]
        } else {
            parts?.path = "/results"
            parts?.queryItems = [URLQueryItem(name: "search_query", value: query)]
        }
        return parts?.url
    }
}

struct RecommendationCard: View {
    let pick: Recommendation
    let platformName: String
    let action: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Radius.md, style: .continuous) }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    LinearGradient(colors: pick.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: pick.symbol)
                        .font(.system(size: 40))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .frame(height: 92)
                .accessibilityHidden(true)
                HStack(spacing: Space.s8) {
                    Image(systemName: "play.fill")
                        .font(TypeRole.caption.weight(.bold))
                        .foregroundStyle(Theme.color.text)
                        .frame(width: 30, height: 30)
                        .background(Theme.color.text.opacity(0.12), in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(pick.title)
                            .font(TypeRole.footnote.weight(.semibold))
                            .foregroundStyle(Theme.color.text)
                        Text(platformName)
                            .font(TypeRole.caption)
                            .foregroundStyle(Theme.color.textMuted)
                    }
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                }
                .padding(Space.s8)
            }
            .frame(width: dynamicTypeSize.isAccessibilitySize ? 220 : 156)
            .clipShape(shape)
            .contentShape(shape)
            .glassEffect(.regular.interactive(), in: shape)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(pick.title), on \(platformName)")
        .accessibilityHint("Searches \(platformName)")
    }
}

// MARK: - Insights

struct InsightsCard: View {
    @Environment(WeeklyInsightsStore.self) private var insights

    /// Monday-first one-letter day names in the person's language.
    private var days: [String] {
        let symbols = Calendar.current.veryShortWeekdaySymbols
        return Array(symbols.dropFirst() + symbols.prefix(1))
    }

    var body: some View {
        let counts = insights.dailyCounts
        let highestCount = max(counts.max() ?? 0, 1)

        VStack(alignment: .leading, spacing: Space.s12) {
            Label {
                Text("Your Weekly Insights")
            } icon: {
                Image(systemName: "chart.bar.fill").foregroundStyle(Neon.glow)
            }
            .font(TypeRole.headline)
            .foregroundStyle(Theme.color.text)
            .accessibilityAddTraits(.isHeader)

            HStack(alignment: .bottom, spacing: Space.s16) {
                VStack(alignment: .leading, spacing: Space.s4) {
                    Text(insights.totalHidden, format: .number)
                        .font(TypeRole.display)
                        .foregroundStyle(Neon.glow)
                    Text(insights.totalHidden == 1 ? "item filtered this week" as LocalizedStringKey : "items filtered this week")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }

                Spacer(minLength: 0)

                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(counts.indices, id: \.self) { index in
                        VStack(spacing: Space.s4) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Neon.glow.opacity(counts[index] == 0 ? 0.18 : 0.85))
                                .frame(
                                    width: 18,
                                    height: max(4, 44 * CGFloat(counts[index]) / CGFloat(highestCount))
                                )
                            Text(days[index])
                                .font(TypeRole.caption)
                                .foregroundStyle(Theme.color.textMuted)
                                .lineLimit(1)
                                .fixedSize()
                        }
                    }
                }
                .frame(height: 64, alignment: .bottom)
                .accessibilityHidden(true)
            }
        }
        .padding(Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: Radius.lg))
        .task {
            insights.refresh()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(insights.totalHidden == 1 ? "1 item filtered this week" as LocalizedStringKey
                            : "\(insights.totalHidden) items filtered this week")
    }
}

#Preview("Service cards") {
    let platforms = [
        ("instagram", "Instagram", "camera"), ("youtube", "YouTube", "play.rectangle.fill"),
        ("youtube_music", "YouTube Music", "music.note"), ("netflix", "Netflix", "film"),
        ("amazon_prime", "Prime Video", "play.tv"), ("spotify", "Spotify", "waveform"),
    ].map { id, name, symbol in
        Platform(id: id, name: name, baseUrl: URL(string: "https://example.com")!, allowedHosts: [],
                 symbol: symbol, tagline: nil, isPro: false)
    }
    VStack(alignment: .leading, spacing: Space.s16) {
        WebTopBar(title: "YouTube", accountLabel: "Main", onClose: {}, onMinimize: {})
        HStack(spacing: Space.s8) {
            ForEach(platforms.prefix(2)) { RecentChip(platform: $0) {} }
        }
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: Space.s12)], spacing: Space.s12) {
            ForEach(platforms) { ServiceCard(platform: $0, isFavorite: $0.id == "youtube") {} }
        }
    }
    .padding(Layout.screenPadding)
    .background { ObsidianGlassBackground() }
}

// MARK: - Obsidian Liquid Glass Home (2026-12-18 redesign)

struct SelectAppTabAction {
    let select: @MainActor (AppTab) -> Void
    @MainActor func callAsFunction(_ tab: AppTab) { select(tab) }
}

/// Lets a Home control switch the main tab (the hero's protection page, dashboard cards). Set by `MainTabs`.
extension EnvironmentValues {
    @Entry var selectAppTab = SelectAppTabAction { _ in }
    /// False while a main tab's page stays alive behind another tab, so live renderers can pause
    /// (kept-alive pages get no `onDisappear`). Set by `MainTabs`.
    @Entry var isActiveAppTab = true
}

extension View {
    /// Apply to the root content inside a main tab's `NavigationStack`. Kept-alive tabs sit behind the active
    /// one, and `.accessibilityHidden` outside the stack does not reach its UIKit-hosted content or bar
    /// (simulator hierarchy, 2026-12-26), so this hides the whole navigation controller from VoiceOver.
    func inactiveTabAccessibilityGate() -> some View {
        modifier(InactiveTabAccessibilityGate())
    }
}

private struct InactiveTabAccessibilityGate: ViewModifier {
    @Environment(\.isActiveAppTab) private var isActive

    func body(content: Content) -> some View {
        #if os(iOS)
        // Inside the stack, SwiftUI's own flag reaches the content's hosting controller.
        content.accessibilityHidden(!isActive).background {
            NavigationAccessibilityGate(hidden: !isActive)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        #else
        content
        #endif
    }
}

#if os(iOS)
private struct NavigationAccessibilityGate: UIViewRepresentable {
    let hidden: Bool

    func makeUIView(context: Context) -> GateView { GateView() }

    func updateUIView(_ view: GateView, context: Context) {
        view.hidesNavigation = hidden
    }

    final class GateView: UIView {
        var hidesNavigation = false { didSet { if hidesNavigation != oldValue { apply() } } }

        override init(frame: CGRect) {
            super.init(frame: frame)
            isUserInteractionEnabled = false
        }

        required init?(coder: NSCoder) { nil }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        /// The nearest navigation controller up the responder chain owns both the content and the bar.
        /// `accessibilityElementsHidden` alone was ignored: SwiftUI's host still listed the stack's elements
        /// (simulator hierarchy), so the stack's view is also hidden. The page is already at zero opacity.
        private func apply() {
            var responder: UIResponder? = self
            while let current = responder {
                if let navigation = current as? UINavigationController {
                    navigation.view.isHidden = hidesNavigation
                    // SwiftUI's accessibility tree ignored the hidden flags on the hosted stack (simulator
                    // hierarchy listed its bar and Form rows), so the containers also vend no children.
                    let children: [Any]? = hidesNavigation ? [] : nil
                    for view in [navigation.view, navigation.view.superview, navigation.navigationBar] {
                        view?.accessibilityElementsHidden = hidesNavigation
                        view?.accessibilityElements = children
                    }
                    return
                }
                responder = current.next
            }
        }
    }
}
#endif

/// Filter protection across switched-on platforms, from the person's own filter switches. Text carries the
/// state, so it never depends on colour alone.
struct HomeProtectionSummary: Equatable {
    enum State: Equatable { case active, limited, off, noPlatforms }

    /// One entry per switched-on platform: how many of its filter switches are on, out of how many it offers.
    struct PlatformFilters: Equatable {
        let on: Int
        let total: Int
    }

    let state: State
    let protectedCount: Int
    let filterableCount: Int

    init(_ platforms: [PlatformFilters]) {
        let filterable = platforms.filter { $0.total > 0 }
        filterableCount = filterable.count
        protectedCount = filterable.count { $0.on > 0 }
        if filterable.isEmpty {
            state = .noPlatforms
        } else if protectedCount == 0 {
            state = .off
        } else {
            state = protectedCount == filterable.count ? .active : .limited
        }
    }

    var title: String {
        switch state {
        case .active: String(localized: "Active", comment: "Home protection status")
        case .limited: String(localized: "Limited", comment: "Home protection status")
        case .off: String(localized: "Off", comment: "Home protection status")
        case .noPlatforms: String(localized: "No platforms", comment: "Home protection status")
        }
    }

    /// Short card line. It counts apps with at least one QuietFeed filter switched on: configured filtering,
    /// not a claim that every advertisement is blocked.
    var detail: String {
        switch state {
        case .noPlatforms: String(localized: "No apps on", comment: "Home protection detail")
        default: String(localized: "\(protectedCount)/\(filterableCount) apps", comment: "Home protection detail: apps with filters on")
        }
    }

    /// The full sentence for VoiceOver.
    var accessibilityDetail: String {
        switch state {
        case .noPlatforms: String(localized: "Turn on a platform to use filters", comment: "Home protection VoiceOver")
        default: String(localized: "Filters on in \(protectedCount) of \(filterableCount) apps", comment: "Home protection VoiceOver")
        }
    }

    var symbol: String {
        switch state {
        case .active: "checkmark.shield.fill"
        case .limited: "shield.lefthalf.filled"
        case .off, .noPlatforms: "shield.slash"
        }
    }
}

/// The hero carousel's pages. Each opens a real destination; nothing here is an advertisement.
enum HomeHeroPage: String, CaseIterable, Identifiable {
    case explore, focus, protection, history

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .explore: "Your Media, Your Way"
        case .focus: "Stay Focused"
        case .protection: "Browse with Confidence"
        case .history: "Pick Up Where You Left Off"
        }
    }

    var subtitle: LocalizedStringKey {
        switch self {
        case .explore: "Watch • Listen • Browse • All in One"
        case .focus: "Reduce distractions and take control"
        case .protection: "Manage your privacy and protection"
        case .history: "Continue your favorite content"
        }
    }

    var actionLabel: String {
        switch self {
        case .explore: String(localized: "Explore platforms")
        case .focus: String(localized: "Open Focus Mode")
        case .protection: String(localized: "Open protection settings")
        case .history: String(localized: "Open playback history")
        }
    }

    var symbol: String {
        switch self {
        case .explore: "play.rectangle.on.rectangle.fill"
        case .focus: "moon.stars.fill"
        case .protection: "checkmark.shield.fill"
        case .history: "clock.arrow.circlepath"
        }
    }

    var colors: [Color] {
        switch self {
        case .explore: [ObsidianGlass.electricBlue, ObsidianGlass.purple]
        case .focus: [ObsidianGlass.purple, Color(red: 0.16, green: 0.1, blue: 0.4)]
        case .protection: [Color(red: 0.05, green: 0.45, blue: 0.4), ObsidianGlass.electricBlue]
        case .history: [ObsidianGlass.cyan.opacity(0.85), ObsidianGlass.purple]
        }
    }
}

/// The featured hero: swipeable pages over locally drawn atmospheric artwork (no downloaded images).
/// Optional rotation pauses while touched, in the background and under Reduce Motion.
struct HomeHeroCarousel: View {
    /// Pages to offer; Home drops History when nothing has been watched yet.
    var pages: [HomeHeroPage] = HomeHeroPage.allCases
    let action: (HomeHeroPage) -> Void
    @AppStorage("homeHeroAutoRotate") private var autoRotate = true
    @AppStorage("homeHeroCollapsed") private var collapsed = false
    @State private var page: HomeHeroPage = .explore
    @State private var interactedAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var rotates: Bool { autoRotate && !reduceMotion && scenePhase == .active && !collapsed && pages.count > 1 }

    /// About 120 pt on iPhone; taller at large text so two title lines and the subtitle still fit.
    static func height(for size: DynamicTypeSize) -> CGFloat {
        if size.isAccessibilitySize { return 200 }
        return size >= .xxLarge ? 144 : 120
    }

    var body: some View {
        Group {
            if collapsed {
                collapsedRow
            } else {
                VStack(spacing: Space.s8) {
                    TabView(selection: $page) {
                        ForEach(pages) { item in
                            HomeHeroCard(page: item, action: { action(item) }, collapse: collapse)
                                .tag(item)
                                .padding(.horizontal, 1)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    .frame(height: Self.height(for: dynamicTypeSize))
                    .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { _ in interactedAt = .now })
                    if pages.count > 1 { pageDots }
                }
            }
        }
        .onAppear { if !pages.contains(page), let first = pages.first { page = first } }
        .onChange(of: pages) { _, now in if !now.contains(page), let first = now.first { page = first } }
        .task(id: rotates) {
            guard rotates else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(7))
                guard !Task.isCancelled else { return }
                // Wait a full interval after the last touch before moving on.
                if let interactedAt, Date.now.timeIntervalSince(interactedAt) < 7 { continue }
                let next = pages[((pages.firstIndex(of: page) ?? 0) + 1) % pages.count]
                withAnimation(.easeInOut(duration: 0.3)) { page = next }
            }
        }
    }

    private func collapse() {
        withAnimation(reduceMotion ? nil : Motion.gentle) { collapsed = true }
    }

    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(pages) { item in
                Capsule(style: .continuous)
                    .fill(item == page ? ObsidianGlass.cyan : ObsidianGlass.mutedText.opacity(0.5))
                    .frame(width: item == page ? 16 : 6, height: 6)
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85), value: page)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \((pages.firstIndex(of: page) ?? 0) + 1) of \(pages.count)")
    }

    private var collapsedRow: some View {
        Button {
            withAnimation(reduceMotion ? nil : Motion.gentle) { collapsed = false }
        } label: {
            HStack(spacing: Space.s8) {
                Image(systemName: "sparkles").foregroundStyle(ObsidianGlass.cyan)
                Text("Highlights").font(TypeRole.footnote.weight(.semibold))
                Spacer(minLength: 0)
                Image(systemName: "chevron.down").font(.caption.weight(.bold))
            }
            .foregroundStyle(ObsidianGlass.secondaryText)
            .padding(.horizontal, Space.s16)
            .frame(minHeight: Layout.minTap)
            .obsidianGlassSurface(cornerRadius: 16, ambientColor: ObsidianGlass.cyan)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Show highlights")
    }
}

/// Purpose-drawn atmospheric artwork for a hero page: a deep blue-to-purple sky, soft light, a horizon of
/// layered ridges and a glowing light source. Static shapes only, so it costs nothing while scrolling.
private struct HomeHeroArtwork: View {
    let page: HomeHeroPage

    private var lights: (Color, Color) {
        switch page {
        case .explore: (ObsidianGlass.electricBlue, ObsidianGlass.purple)
        case .focus: (ObsidianGlass.purple, Color(red: 0.95, green: 0.55, blue: 0.75))
        case .protection: (ObsidianGlass.success, ObsidianGlass.electricBlue)
        case .history: (ObsidianGlass.cyan, ObsidianGlass.purple)
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                LinearGradient(
                    colors: [Color(red: 0.04, green: 0.07, blue: 0.18), Color(red: 0.09, green: 0.06, blue: 0.24)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Ellipse()
                    .fill(lights.0.opacity(0.55))
                    .frame(width: size.width * 0.75, height: size.height * 0.9)
                    .blur(radius: 36)
                    .offset(x: size.width * 0.28, y: -size.height * 0.35)
                Ellipse()
                    .fill(lights.1.opacity(0.45))
                    .frame(width: size.width * 0.55, height: size.height * 0.8)
                    .blur(radius: 32)
                    .offset(x: size.width * 0.05, y: -size.height * 0.1)
                // A moon-like light source behind the ridges.
                Circle()
                    .fill(.white.opacity(0.85))
                    .frame(width: size.height * 0.18)
                    .blur(radius: 1.5)
                    .shadow(color: lights.0.opacity(0.9), radius: 14)
                    .offset(x: size.width * 0.22, y: -size.height * 0.20)
                HeroRidge(peaks: [0.55, 0.30, 0.48, 0.22, 0.40, 0.18, 0.36])
                    .fill(Color(red: 0.12, green: 0.10, blue: 0.30).opacity(0.85))
                    .frame(height: size.height * 0.62)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                HeroRidge(peaks: [0.40, 0.62, 0.38, 0.58, 0.30, 0.55, 0.42])
                    .fill(Color(red: 0.03, green: 0.04, blue: 0.11))
                    .frame(height: size.height * 0.42)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .frame(width: size.width, height: size.height)
        }
        .accessibilityHidden(true)
    }
}

/// A smooth ridge line through evenly spaced peaks (each a fraction of the height from the top).
private struct HeroRidge: Shape {
    let peaks: [CGFloat]

    func path(in rect: CGRect) -> Path {
        var path = Path()
        guard peaks.count > 1 else { return path }
        let step = rect.width / CGFloat(peaks.count - 1)
        let points = peaks.enumerated().map { CGPoint(x: CGFloat($0.offset) * step, y: rect.height * $0.element) }
        path.move(to: CGPoint(x: 0, y: rect.maxY))
        path.addLine(to: points[0])
        // Curve through each peak toward the midpoint of the next segment, so the line stays smooth.
        for index in 1..<points.count {
            let previous = points[index - 1], point = points[index]
            let mid = CGPoint(x: (previous.x + point.x) / 2, y: (previous.y + point.y) / 2)
            if index == 1 { path.addLine(to: mid) } else { path.addQuadCurve(to: mid, control: previous) }
        }
        path.addLine(to: points[points.count - 1])
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct HomeHeroCard: View {
    let page: HomeHeroPage
    let action: () -> Void
    let collapse: () -> Void

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 22, style: .continuous) }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            HomeHeroArtwork(page: page)
            // Readability: dark on the text side only, so the artwork stays visible on the right.
            LinearGradient(colors: [.black.opacity(0.72), .black.opacity(0.35), .clear],
                           startPoint: .leading, endPoint: .trailing)
            HStack(alignment: .bottom, spacing: Space.s12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(page.title)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(ObsidianGlass.primaryText)
                        .lineLimit(2)
                    Text(page.subtitle)
                        .font(.footnote)
                        .foregroundStyle(ObsidianGlass.primaryText.opacity(0.8))
                        .lineLimit(2)
                }
                .minimumScaleFactor(0.9)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                Button(action: action) {
                    Image(systemName: "arrow.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(ObsidianGlass.primaryText)
                        .frame(width: 36, height: 36)
                        .glassEffect(.regular.tint(ObsidianGlass.cyan.opacity(0.25)).interactive(), in: .circle)
                        .frame(width: Layout.minTap, height: Layout.minTap)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(page.actionLabel)
            }
            .padding(.leading, Space.s16)
            .padding(.trailing, Space.s8)
            .padding(.bottom, Space.s8)
        }
        .overlay(alignment: .topTrailing) {
            Button(action: collapse) {
                Image(systemName: "chevron.up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ObsidianGlass.primaryText.opacity(0.75))
                    .frame(width: Layout.minTap, height: Layout.minTap)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hide highlights")
        }
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.22), .white.opacity(0.04)],
                                              startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
        }
        .contentShape(shape)
        .onTapGesture(perform: action)
        .accessibilityElement(children: .contain)
    }
}

/// Four compact status cards under the hero. Every value is read from QuietFeed's own stores.
/// One row of four where it fits; two by two on narrow windows and at large text sizes.
struct QuickStatusDashboard: View {
    let protection: HomeProtectionSummary
    let savedCount: Int
    let hiddenThisWeek: Int
    let openProtection: () -> Void
    let openFocus: () -> Void
    let openSaved: () -> Void
    let openStats: () -> Void
    @Environment(FocusSessionStore.self) private var focus
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        if dynamicTypeSize >= .xxLarge {
            grid(columns: 2)
        } else {
            ViewThatFits(in: .horizontal) {
                grid(columns: 4).frame(minWidth: 4 * StatusCard.minWidth + 3 * Space.s8)
                grid(columns: 2)
            }
        }
    }

    private func grid(columns: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.s8), count: columns), spacing: Space.s8) {
            StatusCard(title: "Protection", symbol: protection.symbol, accent: ObsidianGlass.success,
                       value: Text(protection.title), detail: Text(protection.detail),
                       accessibilityDetail: Text(protection.accessibilityDetail), action: openProtection)
            focusCard
            StatusCard(title: "Watchlist", symbol: "bookmark.fill", accent: ObsidianGlass.cyan,
                       value: Text(savedCount, format: .number), detail: Text("saved"),
                       accessibilityDetail: Text(savedCount == 1 ? "1 saved item" : "\(savedCount) saved items"),
                       action: openSaved)
            // Elements QuietFeed's filters hid, not verified blocked advertisements.
            StatusCard(title: "Stats", symbol: "chart.bar.fill", accent: ObsidianGlass.electricBlue,
                       value: Text(hiddenThisWeek, format: .number), detail: Text("hidden · 7d"),
                       accessibilityDetail: Text("\(hiddenThisWeek) feed items hidden by filters in the last 7 days"),
                       action: openStats)
        }
    }

    private var focusCard: some View {
        let value: Text = if focus.isActive, let end = focus.endDate {
            Text(end, style: .timer)
        } else if focus.isPaused {
            Text("Paused")
        } else {
            Text("Off")
        }
        let detail: Text = focus.isActive ? Text("left") : (focus.isEnabled ? Text("Tap to start") : Text("Set up"))
        return StatusCard(title: "Focus", symbol: "moon.fill", accent: ObsidianGlass.purple, value: value,
                          detail: detail, accessibilityDetail: detail, action: openFocus)
            .contextMenu {
                if focus.isEnabled && !focus.isActive {
                    Button("Work · 50 min", systemImage: "briefcase") { Task { await focus.start(minutes: 50) } }
                    Button("Study · 25 min", systemImage: "book") { Task { await focus.start(minutes: 25) } }
                    Button("Relax · 15 min", systemImage: "leaf") { Task { await focus.start(minutes: 15) } }
                }
                if focus.isActive {
                    Button("Pause", systemImage: "pause") { focus.pause() }
                    Button("End session", systemImage: "stop", role: .destructive) { focus.stop() }
                }
                Button("Focus settings", systemImage: "slider.horizontal.3", action: openFocus)
            }
    }
}

/// A compact status tile: small icon and title on one line, the value large below, a short detail under it.
private struct StatusCard: View {
    static let minWidth: CGFloat = 76

    let title: LocalizedStringKey
    let symbol: String
    let accent: Color
    let value: Text
    let detail: Text
    let accessibilityDetail: Text
    let action: () -> Void
    /// The icon disc grows with the text so the symbol never spills over the title.
    @ScaledMetric(relativeTo: .caption2) private var iconSize: CGFloat = 18

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 4) {
                    Image(systemName: symbol)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(accent)
                        .frame(width: iconSize, height: iconSize)
                        .background(accent.opacity(0.16), in: Circle())
                        .accessibilityHidden(true)
                    Text(title)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ObsidianGlass.secondaryText)
                }
                value
                    .font(.headline.weight(.bold).monospacedDigit())
                    .foregroundStyle(ObsidianGlass.primaryText)
                detail
                    .font(.caption2)
                    .foregroundStyle(ObsidianGlass.mutedText)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .topLeading)
            .padding(.horizontal, Space.s8)
            .padding(.vertical, 7)
            .obsidianGlassSurface(cornerRadius: 16, ambientColor: accent)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text("\(value), \(accessibilityDetail)"))
        .accessibilityHint("Opens \(Text(title))")
    }
}

/// Category capsules for All Platforms. Only categories that hold a switched-on platform are offered.
/// Translucent glass chips; the selected one takes a cyan tint rather than a solid fill.
struct PlatformCategorySelector: View {
    let categories: [PlatformCategory]
    @Binding var selection: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: 6) {
                    HStack(spacing: 6) {
                        capsule(id: "all", title: String(localized: "All", comment: "Platform category filter"))
                        ForEach(categories) { category in
                            capsule(id: category.rawValue, title: category.title)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            // Brings a partly hidden capsule fully into view once chosen, and the saved choice on appear.
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { _, id in
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { proxy.scrollTo(id, anchor: .center) }
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func capsule(id: String, title: String) -> some View {
        let selected = selection == id
        return Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.85)) { selection = id }
        } label: {
            Text(title)
                .font(.subheadline.weight(selected ? .semibold : .medium))
                .foregroundStyle(selected ? ObsidianGlass.cyan : ObsidianGlass.primaryText.opacity(0.85))
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .glassEffect(
                    selected ? .regular.tint(ObsidianGlass.cyan.opacity(0.22)).interactive()
                             : .regular.tint(ObsidianGlass.panel.opacity(0.35)).interactive(),
                    in: .capsule
                )
                .overlay {
                    if selected { Capsule().strokeBorder(ObsidianGlass.cyan.opacity(0.45), lineWidth: 0.75) }
                }
                // 36 pt chip inside a 44 pt touch target.
                .padding(.vertical, 4)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .id(id)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A compact app-launcher tile for the All Platforms grid: the provider's icon with its name underneath.
struct PlatformAppTile: View {
    let platform: Platform
    var isFavorite = false
    let action: () -> Void
    var toggleFavorite: () -> Void = {}
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                // The provider's mark on a Sapphire crystal tile tinted with its brand colour.
                PlatformBrandIcon(platformID: platform.id, size: 40)
                    .frame(width: 60, height: 60)
                    .crystalTile(tint: PlatformAccentProvider.color(for: platform.id))
                    .overlay(alignment: .topTrailing) {
                        if isFavorite {
                            Image(systemName: "star.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(ObsidianGlass.warning)
                                .padding(3)
                                .background(ObsidianGlass.background.opacity(0.85), in: Circle())
                                .offset(x: 5, y: -5)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.bottom, 4)
                Text(platform.name)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(ObsidianGlass.primaryText.opacity(0.92))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(CrystalPressStyle())
        .contextMenu {
            Button(action: toggleFavorite) {
                Label(isFavorite ? "Remove from Favorites" : "Add to Favorites",
                      systemImage: isFavorite ? "star.slash" : "star")
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(platform.name)
        .accessibilityValue(isFavorite ? "Favorite" : "")
        .accessibilityHint("Opens \(platform.name)")
        .accessibilityAction(named: isFavorite ? "Remove from Favorites" : "Add to Favorites", toggleFavorite)
    }
}

/// A wide brand-coloured glass card for the Favorites row.
struct FavoriteBrandCard: View {
    let platform: Platform
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var accent: Color { PlatformAccentProvider.color(for: platform.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            PlatformBrandIcon(platformID: platform.id, size: 34)
            Spacer(minLength: 0)
            Text(platform.name)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ObsidianGlass.primaryText)
                .lineLimit(dynamicTypeSize >= .xxLarge ? 2 : 1)
                .minimumScaleFactor(0.8)
        }
        .padding(10)
        .frame(width: dynamicTypeSize.isAccessibilitySize ? 150 : (dynamicTypeSize >= .xxLarge ? 124 : 110),
               height: dynamicTypeSize.isAccessibilitySize ? 120 : (dynamicTypeSize >= .xxLarge ? 100 : 85),
               alignment: .leading)
        .background {
            // The provider's colour as a soft diagonal wash, inside the one glass surface.
            LinearGradient(colors: [accent.opacity(0.32), accent.opacity(0.06)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .obsidianGlassSurface(cornerRadius: 18, ambientColor: accent)
    }
}

/// Header bell: the signed-in providers' own notification pages. QuietFeed has no notification feed of its own
/// and does not read provider counts, so no unread badge is shown.
struct HomeNotificationsSheet: View {
    struct Entry: Identifiable, Equatable {
        let platform: Platform
        let title: String
        let url: URL
        var id: String { platform.id }
    }

    /// Each switched-on platform that has a notifications or activity page QuietFeed already knows.
    static func entries(for platforms: [Platform]) -> [Entry] {
        platforms.compactMap { platform in
            let tabs = PlatformTabs.tabs(for: platform.id, includeCandidates: true)
            guard let tab = tabs.first(where: { $0.id == "notifications" || $0.id == "activity" }) else { return nil }
            return Entry(platform: platform, title: tab.title, url: tab.url)
        }
    }

    let entries: [Entry]
    let open: (Entry) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if entries.isEmpty {
                    GlassEmptyState(symbol: "bell.slash", title: "No Notification Pages",
                                    message: "Turn on Facebook, X, Reddit, Threads or LinkedIn to check their notifications here.")
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                } else {
                    ThemedSection("Notification pages",
                                  footer: "Opens each app's own notifications in its signed-in session.") {
                        ForEach(entries) { entry in
                            Button {
                                open(entry)
                                dismiss()
                            } label: {
                                HStack(spacing: Space.s12) {
                                    PlatformBrandIcon(platformID: entry.platform.id, size: 26)
                                        .frame(width: 40, height: 40)
                                        .crystalTile(tint: PlatformAccentProvider.color(for: entry.platform.id), cornerRadius: 12)
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(entry.platform.name).font(.body.weight(.semibold))
                                        Text(entry.title).font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.forward").font(.caption.weight(.semibold))
                                        .foregroundStyle(ObsidianGlass.mutedText)
                                        .accessibilityHidden(true)
                                }
                                .foregroundStyle(ObsidianGlass.primaryText)
                            }
                            .accessibilityLabel("\(entry.platform.name) \(entry.title)")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ObsidianGlassBackground())
            .navigationTitle("Notifications")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// The header's profile sheet: QuietFeed's own account and app areas. Provider sign-ins stay in their
/// sites' sessions; nothing here reads or changes them.
struct HomeProfileSheet: View {
    /// Where the person chose to go. Home acts on it after the sheet has dismissed, so a second sheet or a
    /// tab change never races this one's dismissal.
    enum Destination: Equatable { case editHome, library, tab(AppTab) }

    @Binding var choice: Destination?
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: Space.s12) {
                        SapphireProfileBadge(diameter: 44)
                        VStack(alignment: .leading) {
                            Text("QuietFeed").font(.headline)
                            Text("On this device").font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
                        }
                    }
                }
                .listRowBackground(ObsidianGlass.panel.opacity(0.82))
                ThemedSection("Home") {
                    row("Edit Home", "rectangle.3.group", .editHome)
                    row("Saved Library", "books.vertical", .library)
                }
                ThemedSection("Manage") {
                    row("Accounts & Appearance", "person.crop.circle", .tab(.settings))
                    row("Filters", "slider.horizontal.3", .tab(.filters))
                    row("Blocking & Focus", "shield.lefthalf.filled", .tab(.blocking))
                    row("Statistics", "chart.bar.fill", .tab(.stats))
                }
                Section {
                    LabeledContent("Version", value: version)
                }
                .listRowBackground(ObsidianGlass.panel.opacity(0.82))
            }
            .scrollContentBackground(.hidden)
            .background(ObsidianGlassBackground())
            .navigationTitle("Profile")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func row(_ title: LocalizedStringKey, _ symbol: String, _ destination: Destination) -> some View {
        Button {
            choice = destination
            dismiss()
        } label: {
            Label {
                Text(title).foregroundStyle(ObsidianGlass.primaryText)
            } icon: {
                CrystalSymbol(symbol: symbol, size: 30)
            }
        }
    }
}

/// Favourite reordering for drag and drop, kept pure so it can be tested.
enum HomeFavoriteOrder {
    /// `ids` with `moving` placed where `target` was. Unknown IDs leave the order unchanged; IDs stay unique.
    static func reordered(_ ids: [String], moving: String, to target: String) -> [String] {
        guard moving != target, let from = ids.firstIndex(of: moving), let to = ids.firstIndex(of: target) else { return ids }
        var result = ids
        result.remove(at: from)
        result.insert(moving, at: to)
        return result
    }
}

/// Read-only history progress. Seeking remains with the provider player. With `rim` (normalized points
/// from `SapphireRimProjection`) the track runs along the live platform's front rim; otherwise it is a
/// shallow curve under the still artwork.
private struct SapphireOrbitTrack: Shape {
    var rim: [CGPoint]? = nil

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if let rim, rim.count > 1 {
            path.addLines(rim.map { SapphireRimGeometry.place($0, in: rect) })
            return path
        }
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                          control: CGPoint(x: rect.midX, y: rect.maxY * 2))
        return path
    }
}

private struct SapphireScrubHitArea: Shape {
    var rim: [CGPoint]?

    func path(in rect: CGRect) -> Path {
        guard rim != nil else { return Path(rect) }
        return SapphireOrbitTrack(rim: rim).path(in: rect).strokedPath(StrokeStyle(lineWidth: 44, lineCap: .round))
    }
}

/// Arc-length helpers so the pearl sits where `trim` ends and drags map onto the rim.
enum SapphireRimGeometry {
    static func place(_ point: CGPoint, in rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + point.x * rect.width, y: rect.minY + point.y * rect.height)
    }

    private static func lengths(_ points: [CGPoint]) -> [CGFloat] {
        var total: CGFloat = 0
        return [0] + zip(points, points.dropFirst()).map { a, b in
            total += hypot(b.x - a.x, b.y - a.y)
            return total
        }
    }

    /// The point at `fraction` of the polyline's length.
    static func point(at fraction: CGFloat, along points: [CGPoint]) -> CGPoint {
        guard let first = points.first, points.count > 1 else { return points.first ?? .zero }
        let lengths = lengths(points)
        let target = min(1, max(0, fraction)) * (lengths.last ?? 0)
        for index in 1..<points.count where lengths[index] >= target {
            let span = lengths[index] - lengths[index - 1]
            let t = span > 0 ? (target - lengths[index - 1]) / span : 0
            let a = points[index - 1], b = points[index]
            return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }
        return points.last ?? first
    }

    /// The length fraction of the rim point whose x is closest to `x` (the front arc runs left to right).
    static func fraction(forX x: CGFloat, along points: [CGPoint]) -> Double {
        guard points.count > 1 else { return 0 }
        let lengths = lengths(points)
        guard let total = lengths.last, total > 0 else { return 0 }
        guard x.isFinite, x > points[0].x else { return 0 }
        for index in 1..<points.count where points[index].x >= x {
            let left = points[index - 1].x
            let width = points[index].x - left
            guard width > 0 else { continue }
            let t = (x - left) / width
            let distance = lengths[index - 1] + t * (lengths[index] - lengths[index - 1])
            return Double(distance / total)
        }
        return 1
    }
}

/// Stage a resume point. Only the existing Play action may open the provider.
struct SapphireScrubber: View {
    let value: Double
    var rim: [CGPoint]? = nil
    let select: (Double) -> Void

    var body: some View {
        GeometryReader { bounds in
            let width = max(1, bounds.size.width)
            SapphireOrbit(progress: value, rim: rim)
                .frame(maxHeight: .infinity)
                // On the rim only a 44 pt band along the track takes drags; the rest of the hero keeps its tap ripple.
                .contentShape(SapphireScrubHitArea(rim: rim))
                .simultaneousGesture(DragGesture(minimumDistance: 6).onChanged { drag in
                    guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
                    if let rim {
                        let rect = CGRect(origin: .zero, size: bounds.size)
                        select(SapphireRimGeometry.fraction(forX: drag.location.x,
                                                            along: rim.map { SapphireRimGeometry.place($0, in: rect) }))
                    } else {
                        select(min(1, max(0, Double(drag.location.x / width))))
                    }
                })
        }
        .frame(height: rim == nil ? 44 : nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Resume position")
        .accessibilityValue(Text(value, format: .percent.precision(.fractionLength(0))))
        .accessibilityHint("Choose a position, then press Play to resume.")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: select(min(1, value + 0.05))
            case .decrement: select(max(0, value - 0.05))
            @unknown default: break
            }
        }
    }
}

struct SapphireOrbit: View {
    let progress: Double
    var rim: [CGPoint]? = nil

    var body: some View {
        let fraction = CGFloat(min(1, max(0, progress)))
        ZStack {
            // The unplayed part stays visible on the pale sky: a tinted glass groove with a white glint
            // (plain white disappeared on device, so the arc read as a short stub).
            SapphireOrbitTrack(rim: rim).stroke(ObsidianGlass.electricBlue.opacity(0.22), lineWidth: 7)
            SapphireOrbitTrack(rim: rim).stroke(.white.opacity(0.9), lineWidth: 2)
            SapphireOrbitTrack(rim: rim).trim(from: 0, to: fraction)
                .stroke(LinearGradient(colors: [.blue, ObsidianGlass.cyan, .purple], startPoint: .leading, endPoint: .trailing), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            GeometryReader { proxy in
                // Pearl scrubber, as in the reference.
                Circle()
                    .fill(RadialGradient(colors: [.white, Color(red: 0.86, green: 0.88, blue: 1.0)],
                                         center: .init(x: 0.35, y: 0.3), startRadius: 1, endRadius: 11))
                    .frame(width: 20, height: 20)
                    .overlay { Circle().strokeBorder(.white, lineWidth: 1.5) }
                    .shadow(color: ObsidianGlass.electricBlue.opacity(0.45), radius: 5, y: 2)
                    .position(pearl(in: proxy.size, fraction: fraction))
            }
        }
        .frame(height: rim == nil ? 18 : nil)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback progress")
        .accessibilityValue(Text(progress, format: .percent.precision(.fractionLength(0))))
    }

    private func pearl(in size: CGSize, fraction: CGFloat) -> CGPoint {
        if let rim {
            // Interpolate in view points so the pearl sits exactly where `trim` ends.
            let rect = CGRect(origin: .zero, size: size)
            return SapphireRimGeometry.point(at: fraction, along: rim.map { SapphireRimGeometry.place($0, in: rect) })
        }
        return CGPoint(x: size.width * fraction, y: 4 * size.height * fraction * (1 - fraction))
    }
}

#if DEBUG
#Preview("Sapphire app tiles") {
    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.s16), count: 4), spacing: Space.s16) {
        ForEach(Array(PreviewSupport.rules.platforms.prefix(8))) { platform in
            PlatformAppTile(platform: platform, isFavorite: platform.id == "youtube", action: {})
        }
    }
    .padding(Space.s12)
    .obsidianGlassSurface(cornerRadius: Radius.lg)
    .padding()
    .background(ObsidianGlassBackground())
}
#endif

#if DEBUG
#Preview("Sapphire profile sheet") {
    @Previewable @State var choice: HomeProfileSheet.Destination?
    HomeProfileSheet(choice: $choice).previewEnvironment()
}

#Preview("Sapphire notifications sheet") {
    HomeNotificationsSheet(entries: HomeNotificationsSheet.entries(for: PreviewSupport.rules.platforms)) { _ in }
        .previewEnvironment()
}
#endif
