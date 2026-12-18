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

    /// Teal for icons, numbers and text that sit on the screen or on glass. The bright neon
    /// teal can't be read on a light background, so Light mode uses the darker accent teal
    /// from the design tokens; Dark mode keeps the neon. Fixed dark artwork (the Focus hero,
    /// recommendation art) still uses `teal`.
    static let glow = Color.adaptive(light: Color(red: 0.055, green: 0.420, blue: 0.439), dark: teal)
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

/// A restrained black backdrop with two low-cost atmospheric highlights.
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
                glow(ObsidianGlass.cyan, opacity: 0.17 * glowScale, width: 480, height: 160, x: 120, y: -330)
                glow(ObsidianGlass.electricBlue, opacity: 0.10 * glowScale, width: 360, height: 700, x: -230, y: 20)
                glow(ObsidianGlass.electricBlue, opacity: 0.07 * glowScale, width: 300, height: 620, x: 260, y: 260)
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
                .padding(.bottom, Layout.floatingTabBarClearance)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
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
                        .foregroundStyle(.white)

                    Text("Distraction-free watching and listening")
                        .font(TypeRole.footnote)
                        .foregroundStyle(.white.opacity(0.78))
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
                LinearGradient(
                    colors: [Neon.navy, Color(red: 0.02, green: 0.16, blue: 0.28), Neon.deepViolet],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                Ellipse()
                    .fill(Neon.teal.opacity(0.55))
                    .frame(width: proxy.size.width * 0.7, height: 80)
                    .blur(radius: 32)
                    .rotationEffect(.degrees(-10))
                    .offset(x: proxy.size.width * 0.2, y: -36)

                Ellipse()
                    .fill(Neon.violet.opacity(0.65))
                    .frame(width: proxy.size.width * 0.55, height: 72)
                    .blur(radius: 30)
                    .rotationEffect(.degrees(12))
                    .offset(x: -proxy.size.width * 0.25, y: -42)

                MountainSilhouette()
                    .fill(.black.opacity(0.48))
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
            return PlatformArt(highlights: "Music, mixes & radio", iconColor: Neon.glow,
                               artColors: [Neon.violet, Neon.blue])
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
        WebTopBar(title: "YouTube", accountLabel: "Main", showsBack: true, onClose: {}, onMinimize: {})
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

/// Lets a Home control switch the main tab (the hero's protection page, dashboard cards). Set by `MainTabs`.
extension EnvironmentValues {
    @Entry var selectAppTab: (AppTab) -> Void = { _ in }
}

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

    var detail: String {
        switch state {
        case .noPlatforms: String(localized: "Turn on a platform", comment: "Home protection detail")
        default: String(localized: "\(protectedCount) of \(filterableCount) filtered", comment: "Home protection detail")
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

/// The featured hero: four swipeable pages over locally drawn artwork (gradients and SF Symbols, no
/// downloaded images). Optional rotation pauses while touched, in the background and under Reduce Motion.
struct HomeHeroCarousel: View {
    let action: (HomeHeroPage) -> Void
    @AppStorage("homeHeroAutoRotate") private var autoRotate = true
    @AppStorage("homeHeroCollapsed") private var collapsed = false
    @State private var page: HomeHeroPage = .explore
    @State private var interactedAt: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var rotates: Bool { autoRotate && !reduceMotion && scenePhase == .active && !collapsed }

    var body: some View {
        Group {
            if collapsed {
                collapsedRow
            } else {
                VStack(spacing: Space.s8) {
                    TabView(selection: $page) {
                        ForEach(HomeHeroPage.allCases) { item in
                            HomeHeroCard(page: item, action: { action(item) }, collapse: collapse)
                                .tag(item)
                                .padding(.horizontal, 1)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                    // About 2.6:1 on iPhone; taller rows at accessibility sizes keep two lines readable.
                    .aspectRatio(dynamicTypeSize.isAccessibilitySize ? 1.4 : 2.6, contentMode: .fit)
                    .simultaneousGesture(DragGesture(minimumDistance: 8).onChanged { _ in interactedAt = .now })
                    pageDots
                }
            }
        }
        .task(id: rotates) {
            guard rotates else { return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(7))
                guard !Task.isCancelled else { return }
                // Wait a full interval after the last touch before moving on.
                if let interactedAt, Date.now.timeIntervalSince(interactedAt) < 7 { continue }
                let all = HomeHeroPage.allCases
                let next = all[((all.firstIndex(of: page) ?? 0) + 1) % all.count]
                withAnimation(.easeInOut(duration: 0.3)) { page = next }
            }
        }
    }

    private func collapse() {
        withAnimation(reduceMotion ? nil : Motion.gentle) { collapsed = true }
    }

    private var pageDots: some View {
        HStack(spacing: 6) {
            ForEach(HomeHeroPage.allCases) { item in
                Capsule(style: .continuous)
                    .fill(item == page ? ObsidianGlass.cyan : ObsidianGlass.mutedText.opacity(0.6))
                    .frame(width: item == page ? 18 : 6, height: 6)
            }
        }
        .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.85), value: page)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \((HomeHeroPage.allCases.firstIndex(of: page) ?? 0) + 1) of \(HomeHeroPage.allCases.count)")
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

private struct HomeHeroCard: View {
    let page: HomeHeroPage
    let action: () -> Void
    let collapse: () -> Void

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Local artwork: a two-colour field and a large symbol; a dark wash behind the text.
            LinearGradient(colors: page.colors, startPoint: .topTrailing, endPoint: .bottomLeading)
            Image(systemName: page.symbol)
                .font(.system(size: 120, weight: .semibold))
                .foregroundStyle(.white.opacity(0.16))
                .rotationEffect(.degrees(-8))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .offset(x: 24, y: 8)
                .accessibilityHidden(true)
            LinearGradient(colors: [.black.opacity(0.7), .black.opacity(0.15)], startPoint: .leading, endPoint: .trailing)
            HStack(alignment: .bottom, spacing: Space.s12) {
                VStack(alignment: .leading, spacing: Space.s4) {
                    Text(page.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(ObsidianGlass.primaryText)
                    Text(page.subtitle)
                        .font(TypeRole.footnote)
                        .foregroundStyle(ObsidianGlass.primaryText.opacity(0.82))
                }
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 0)
                Button(action: action) {
                    Image(systemName: "arrow.right")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(ObsidianGlass.background)
                        .frame(width: Layout.minTap, height: Layout.minTap)
                        .background(ObsidianGlass.cyan, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(page.actionLabel)
            }
            .padding(Space.s16)
        }
        .overlay(alignment: .topTrailing) {
            Button(action: collapse) {
                Image(systemName: "chevron.up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ObsidianGlass.primaryText.opacity(0.8))
                    .frame(width: Layout.minTap, height: Layout.minTap)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hide highlights")
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.32), .white.opacity(0.06)],
                                             startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onTapGesture(perform: action)
        .accessibilityElement(children: .contain)
    }
}

/// Four compact status cards under the hero. Every value is read from QuietFeed's own stores.
struct QuickStatusDashboard: View {
    let protection: HomeProtectionSummary
    let savedCount: Int
    let filteredThisWeek: Int
    let openProtection: () -> Void
    let openFocus: () -> Void
    let openSaved: () -> Void
    let openStats: () -> Void
    @Environment(FocusSessionStore.self) private var focus
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let columns = dynamicTypeSize >= .xxLarge ? 2 : 4
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.s8), count: columns), spacing: Space.s8) {
            StatusCard(title: "Protection", symbol: protection.symbol, accent: ObsidianGlass.success,
                       value: Text(protection.title), detail: Text(protection.detail), action: openProtection)
            focusCard
            StatusCard(title: "Watchlist", symbol: "bookmark.fill", accent: ObsidianGlass.cyan,
                       value: Text(savedCount, format: .number),
                       detail: Text(savedCount == 1 ? "saved item" : "saved items"), action: openSaved)
            StatusCard(title: "Stats", symbol: "chart.bar.fill", accent: ObsidianGlass.electricBlue,
                       value: Text(filteredThisWeek, format: .number),
                       detail: Text("hidden this week"), action: openStats)
        }
    }

    private var focusCard: some View {
        let value: Text = if focus.isActive, let end = focus.endDate {
            Text(end, style: .timer)
        } else if focus.isPaused {
            Text("Paused")
        } else {
            Text(focus.isEnabled ? "Ready" : "Off")
        }
        return StatusCard(title: "Focus", symbol: "moon.fill", accent: ObsidianGlass.purple, value: value,
                          detail: Text(focus.isActive ? "remaining" : (focus.isEnabled ? "tap to start" : "tap to set up")),
                          action: openFocus)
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

private struct StatusCard: View {
    let title: LocalizedStringKey
    let symbol: String
    let accent: Color
    let value: Text
    let detail: Text
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(width: 30, height: 30)
                    .background(accent.opacity(0.16), in: Circle())
                    .accessibilityHidden(true)
                Text(title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ObsidianGlass.secondaryText)
                value
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .foregroundStyle(ObsidianGlass.primaryText)
                detail
                    .font(.caption2)
                    .foregroundStyle(ObsidianGlass.mutedText)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .padding(Space.s8)
            .obsidianGlassSurface(cornerRadius: 18, ambientColor: accent)
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens \(Text(title))")
    }
}

/// Category capsules for All Platforms. Only categories that hold a switched-on platform are offered.
struct PlatformCategorySelector: View {
    let categories: [PlatformCategory]
    @Binding var selection: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.s8) {
                capsule(id: "all", title: String(localized: "All", comment: "Platform category filter"))
                ForEach(categories) { category in
                    capsule(id: category.rawValue, title: category.title)
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func capsule(id: String, title: String) -> some View {
        let selected = selection == id
        return Button {
            withAnimation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.85)) { selection = id }
        } label: {
            Text(title)
                .font(TypeRole.footnote.weight(.semibold))
                .foregroundStyle(selected ? ObsidianGlass.background : ObsidianGlass.primaryText.opacity(0.88))
                .padding(.horizontal, Space.s16)
                .frame(minHeight: Layout.minTap)
                .background(Capsule(style: .continuous).fill(selected ? ObsidianGlass.cyan : ObsidianGlass.panel.opacity(0.7)))
                .overlay { Capsule(style: .continuous).strokeBorder(selected ? .clear : ObsidianGlass.hairline) }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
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
                        Image("BrandMark").resizable().scaledToFit().frame(width: 44, height: 44)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading) {
                            Text("QuietFeed").font(.headline)
                            Text("On this device").font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
                        }
                    }
                }
                Section("Home") {
                    row("Edit Home", "rectangle.3.group", .editHome)
                    row("Saved Library", "books.vertical", .library)
                }
                Section("Manage") {
                    row("Accounts & Appearance", "person.crop.circle", .tab(.settings))
                    row("Filters", "slider.horizontal.3", .tab(.filters))
                    row("Blocking & Focus", "shield.lefthalf.filled", .tab(.blocking))
                    row("Statistics", "chart.bar.fill", .tab(.stats))
                }
                Section {
                    LabeledContent("Version", value: version)
                }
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
            Label(title, systemImage: symbol).foregroundStyle(ObsidianGlass.primaryText)
        }
    }
}
