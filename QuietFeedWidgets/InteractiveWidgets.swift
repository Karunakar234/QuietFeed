import AppIntents
import SwiftUI
import WidgetKit

enum WidgetPlatformOrdering: String, AppEnum {
    case favorites
    case recentlyUsed

    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Platform ordering")
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .favorites: "Favorites",
        .recentlyUsed: "Recently Used"
    ]
}

struct WidgetPlatformEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Platform")
    static let defaultQuery = WidgetPlatformEntityQuery()

    let id: String
    let name: String
    let symbol: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }
}

struct WidgetPlatformEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [WidgetPlatformEntity] {
        let wanted = Set(identifiers)
        return all().filter { wanted.contains($0.entity.id) }.map(\.entity)
    }

    func suggestedEntities() async throws -> [WidgetPlatformEntity] { all().map(\.entity) }

    func defaultResult() async -> WidgetPlatformEntity? {
        all().first { $0.isFavorite }?.entity ?? all().first?.entity
    }

    private func all() -> [(entity: WidgetPlatformEntity, isFavorite: Bool)] {
        LauncherShared.snapshot().platforms.map {
            (WidgetPlatformEntity(id: $0.id, name: $0.name, symbol: $0.symbol), $0.isFavorite)
        }
    }
}

struct WidgetCollectionEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Collection")
    static let defaultQuery = WidgetCollectionEntityQuery()
    let id: UUID
    let name: String
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct WidgetCollectionEntityQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [WidgetCollectionEntity] {
        let wanted = Set(identifiers)
        return all().filter { wanted.contains($0.id) }
    }
    func suggestedEntities() async throws -> [WidgetCollectionEntity] { all() }
    private func all() -> [WidgetCollectionEntity] {
        LauncherShared.snapshot().collections.map { WidgetCollectionEntity(id: $0.id, name: $0.name) }
    }
}

struct LauncherWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "QuietFeed Launcher"
    static let description = IntentDescription("Choose how QuietFeed platform shortcuts are arranged.")

    @Parameter(title: "Ordering", default: .favorites)
    var ordering: WidgetPlatformOrdering

    @Parameter(title: "Number of shortcuts", default: 6)
    var visibleCount: Int

    @Parameter(title: "Show platform names", default: true)
    var showNames: Bool

    @Parameter(title: "Show Continue Watching", default: true)
    var showContinueWatching: Bool

    @Parameter(title: "Show Saved Library", default: true)
    var showSavedLibrary: Bool

    @Parameter(title: "Collection shortcut")
    var collection: WidgetCollectionEntity?

    init() {
        ordering = .favorites
        visibleCount = 6
        showNames = true
        showContinueWatching = true
        showSavedLibrary = true
        collection = nil
    }
}

struct LockScreenWidgetConfigurationIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "QuietFeed Shortcut"
    static let description = IntentDescription("Choose a private shortcut for the Lock Screen.")

    @Parameter(title: "Platform")
    var platform: WidgetPlatformEntity?

    init() {}
}

struct InteractiveWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: QuietFeedWidgetSnapshot
    let configuration: LauncherWidgetConfigurationIntent

    var orderedPlatforms: [LauncherPlatform] {
        let visible = snapshot.platforms.filter { platform in
            if configuration.ordering == .favorites { return platform.isFavorite }
            return platform.lastOpenedAt != nil && !snapshot.privacy.hideRecentlyUsed
        }
        let sorted = configuration.ordering == .recentlyUsed
            ? visible.sorted { ($0.lastOpenedAt ?? .distantPast) > ($1.lastOpenedAt ?? .distantPast) }
            : visible
        return Array(sorted.prefix(min(max(configuration.visibleCount, 1), 8)))
    }
}

struct InteractiveWidgetProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> InteractiveWidgetEntry {
        InteractiveWidgetEntry(date: .now, snapshot: .sample, configuration: LauncherWidgetConfigurationIntent())
    }

    func snapshot(for configuration: LauncherWidgetConfigurationIntent, in context: Context) async -> InteractiveWidgetEntry {
        InteractiveWidgetEntry(date: .now, snapshot: context.isPreview ? .sample : LauncherShared.snapshot(),
                               configuration: configuration)
    }

    func timeline(for configuration: LauncherWidgetConfigurationIntent, in context: Context) async -> Timeline<InteractiveWidgetEntry> {
        let entry = InteractiveWidgetEntry(date: .now, snapshot: LauncherShared.snapshot(), configuration: configuration)
        return Timeline(entries: [entry], policy: .never)
    }
}

private extension QuietFeedWidgetSnapshot {
    static var sample: QuietFeedWidgetSnapshot {
        QuietFeedWidgetSnapshot(
            version: currentVersion, generatedAt: .now,
            platforms: LauncherShared.defaultPlatforms.map {
                LauncherPlatform(id: $0.id, name: $0.name, symbol: $0.symbol,
                                 isFavorite: ["youtube", "youtube_music", "spotify", "instagram"].contains($0.id),
                                 lastOpenedAt: .now)
            },
            continueWatching: [
                WidgetMediaSummary(id: "sample", canonicalKey: "sample", platformID: "youtube",
                                   platformName: "YouTube", title: "Continue watching",
                                   thumbnailURLString: nil, position: 420, duration: 1_200, lastPlayedAt: .now)
            ],
            watchLaterCount: 4, favoriteMediaCount: 2, historyCount: 12,
            collections: [WidgetCollectionSummary(id: UUID(), name: "Learning", itemCount: 3)],
            privacy: WidgetPrivacyPreferences()
        )
    }
}

private struct InteractiveFavoriteAppsView: View {
    let entry: InteractiveWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        WidgetShell {
            VStack(alignment: .leading, spacing: 9) {
                LauncherHeader(title: entry.configuration.ordering == .favorites ? "Favorite Apps" : "Recently Used",
                               symbol: entry.configuration.ordering == .favorites ? "star.fill" : "clock.fill")
                if entry.orderedPlatforms.isEmpty {
                    LauncherEmptyView()
                } else if family == .systemSmall {
                    platformGrid(columns: 2, limit: 4)
                } else {
                    platformGrid(columns: 4, limit: 8)
                }
            }
        }
    }

    private func platformGrid(columns: Int, limit: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(entry.orderedPlatforms.prefix(limit)) { platform in
                PlatformButton(platform: platform) {
                    VStack(spacing: 4) {
                        PlatformIcon(platform: platform, size: family == .systemSmall ? 38 : 34)
                            .widgetAccentable()
                        if entry.configuration.showNames {
                            Text(platform.shortName)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(WidgetTheme.text)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct InteractiveFavoriteAppsWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "QuietFeedFavorites", intent: LauncherWidgetConfigurationIntent.self,
                               provider: InteractiveWidgetProvider()) { entry in
            InteractiveFavoriteAppsView(entry: entry)
        }
        .configurationDisplayName("Favorite Apps")
        .description("Configurable QuietFeed platform shortcuts.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

private struct InteractiveExtendedLauncherView: View {
    let entry: InteractiveWidgetEntry
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)

    var body: some View {
        WidgetShell {
            VStack(alignment: .leading, spacing: 9) {
                LauncherHeader(title: "Extended Launcher", symbol: "square.grid.2x2.fill")
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(entry.orderedPlatforms.prefix(8)) { platform in
                        PlatformButton(platform: platform) {
                            VStack(spacing: 4) {
                                PlatformIcon(platform: platform, size: 34).widgetAccentable()
                                if entry.configuration.showNames {
                                    Text(platform.shortName)
                                        .font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                                }
                            }
                            .foregroundStyle(WidgetTheme.text)
                            .frame(maxWidth: .infinity, minHeight: 66)
                            .background(WidgetTheme.tile, in: RoundedRectangle(cornerRadius: 11))
                        }
                    }
                }
                Spacer(minLength: 0)
                HStack(spacing: 8) {
                    if entry.configuration.showContinueWatching {
                        shortcut("Continue", symbol: "play.circle.fill", url: LauncherShared.continueWatchingURL)
                    }
                    if entry.configuration.showSavedLibrary {
                        shortcut("Library", symbol: "books.vertical.fill", url: LauncherShared.libraryURL)
                    }
                    shortcut("All Apps", symbol: "square.grid.2x2.fill", url: LauncherShared.allAppsURL)
                }
            }
        }
    }

    private func shortcut(_ title: String, symbol: String, url: URL) -> some View {
        Link(destination: url) {
            VStack(spacing: 5) {
                Image(systemName: symbol).foregroundStyle(WidgetTheme.accent)
                Text(title).font(.caption2.weight(.semibold)).lineLimit(1)
            }
            .foregroundStyle(WidgetTheme.text)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(WidgetTheme.tile, in: RoundedRectangle(cornerRadius: 10))
        }
        .accessibilityLabel(title)
    }
}

struct InteractiveExtendedLauncherWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "QuietFeedLauncher", intent: LauncherWidgetConfigurationIntent.self,
                               provider: InteractiveWidgetProvider()) { entry in
            InteractiveExtendedLauncherView(entry: entry)
        }
        .configurationDisplayName("Extended Launcher")
        .description("Favorite or recent platforms with configurable library shortcuts.")
        .supportedFamilies([.systemLarge])
        .contentMarginsDisabled()
    }
}

private struct ContinueWatchingWidgetView: View {
    let entry: InteractiveWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        WidgetShell {
            VStack(alignment: .leading, spacing: 8) {
                LauncherHeader(title: "Continue Watching", symbol: "play.circle.fill")
                if family == .systemLarge, !entry.snapshot.continueWatching.isEmpty {
                    ForEach(entry.snapshot.continueWatching.prefix(3)) { item in
                        if let destination = LauncherShared.resumeURL(item) {
                            Link(destination: destination) { row(item: item) }
                                .accessibilityLabel("Resume \(item.title ?? item.platformName)")
                        }
                    }
                } else if let first = entry.snapshot.continueWatching.first,
                   let destination = LauncherShared.resumeURL(first) {
                    Link(destination: destination) {
                        if family == .systemSmall { compact(item: first) } else { row(item: first) }
                    }
                    .accessibilityLabel("Resume \(first.title ?? first.platformName)")
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "play.rectangle")
                            .font(.title2)
                            .foregroundStyle(WidgetTheme.accent)
                        Text("Nothing to resume")
                            .font(.caption)
                            .foregroundStyle(WidgetTheme.muted)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    private func compact(item: WidgetMediaSummary) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            mediaPlaceholder(item)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Text(item.title ?? "Private media")
                .font(.caption.weight(.semibold))
                .foregroundStyle(WidgetTheme.text)
                .lineLimit(2)
            progress(item)
        }
    }

    private func row(item: WidgetMediaSummary) -> some View {
        HStack(spacing: 12) {
            mediaPlaceholder(item).frame(width: 126)
            VStack(alignment: .leading, spacing: 6) {
                Text(item.title ?? "Private media")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(WidgetTheme.text).lineLimit(2)
                Text(item.platformName).font(.caption).foregroundStyle(WidgetTheme.muted)
                if let duration = item.duration, duration > item.position {
                    Text(Duration.seconds(duration - item.position).formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
                        .font(.caption2).foregroundStyle(WidgetTheme.muted)
                }
                progress(item)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func mediaPlaceholder(_ item: WidgetMediaSummary) -> some View {
        ObsidianWidgetTile {
            ZStack {
                Color.black.opacity(0.4)
                if let platform = entry.snapshot.platforms.first(where: { $0.id == item.platformID }) {
                    PlatformIcon(platform: platform, size: 42).widgetAccentable()
                } else {
                    Image(systemName: "play.rectangle.fill").foregroundStyle(WidgetTheme.accent)
                }
            }
        }
        .aspectRatio(16 / 9, contentMode: .fit)
    }

    private func progress(_ item: WidgetMediaSummary) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.16))
                Capsule().fill(WidgetTheme.accent)
                    .frame(width: proxy.size.width * (item.progress ?? 0))
            }
        }
        .frame(height: 4)
        .accessibilityLabel(item.progress.map { "\(Int($0 * 100)) percent watched" } ?? "Progress unavailable")
    }
}

struct ContinueWatchingWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "QuietFeedContinueWatching", intent: LauncherWidgetConfigurationIntent.self,
                               provider: InteractiveWidgetProvider()) { entry in
            ContinueWatchingWidgetView(entry: entry)
        }
        .configurationDisplayName("Continue Watching")
        .description("Resume the latest supported media in QuietFeed.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

private struct SavedLibraryWidgetView: View {
    let entry: InteractiveWidgetEntry

    var body: some View {
        WidgetShell {
            VStack(alignment: .leading, spacing: 6) {
                LauncherHeader(title: "Saved Library", symbol: "books.vertical.fill")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    libraryRow("Watch Later", symbol: "bookmark.fill", count: entry.snapshot.watchLaterCount,
                               url: LauncherShared.watchLaterURL)
                    libraryRow("Continue", symbol: "play.circle.fill", count: entry.snapshot.continueWatching.count,
                               url: LauncherShared.continueWatchingURL)
                    libraryRow("Favorites", symbol: "heart.fill", count: entry.snapshot.favoriteMediaCount,
                               url: LauncherShared.favoritesURL)
                    libraryRow("History", symbol: "clock.arrow.circlepath", count: entry.snapshot.historyCount,
                               url: LauncherShared.historyURL)
                    if let collection = selectedCollection,
                       let url = LauncherShared.collectionURL(collection.id) {
                        libraryRow(collection.name, symbol: "rectangle.stack.fill", count: collection.itemCount, url: url)
                    }
                }
            }
        }
    }

    private var selectedCollection: WidgetCollectionSummary? {
        if let id = entry.configuration.collection?.id,
           let value = entry.snapshot.collections.first(where: { $0.id == id }) { return value }
        return entry.snapshot.collections.first
    }

    private func libraryRow(_ title: String, symbol: String, count: Int, url: URL) -> some View {
        Link(destination: url) {
            HStack(spacing: 7) {
                Image(systemName: symbol).frame(width: 17).foregroundStyle(WidgetTheme.accent)
                Text(title).font(.caption.weight(.medium)).lineLimit(1)
                Spacer(minLength: 2)
                if !entry.snapshot.privacy.hideSavedItemCounts {
                    Text(count, format: .number).font(.caption.monospacedDigit()).foregroundStyle(WidgetTheme.muted)
                }
            }
            .foregroundStyle(WidgetTheme.text)
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(WidgetTheme.tile, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .accessibilityLabel(entry.snapshot.privacy.hideSavedItemCounts ? title : "\(title), \(count) items")
    }
}

struct SavedLibraryWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "QuietFeedSavedLibrary", intent: LauncherWidgetConfigurationIntent.self,
                               provider: InteractiveWidgetProvider()) { entry in
            SavedLibraryWidgetView(entry: entry)
        }
        .configurationDisplayName("Saved Library")
        .description("Open Watch Later, playback history, favorites, and collections.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

private struct LockScreenEntry: TimelineEntry {
    let date: Date
    let configuration: LockScreenWidgetConfigurationIntent
    let platform: LauncherPlatform?
}

private struct LockScreenProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> LockScreenEntry {
        LockScreenEntry(date: .now, configuration: LockScreenWidgetConfigurationIntent(),
                        platform: LauncherShared.defaultPlatforms.first)
    }

    func snapshot(for configuration: LockScreenWidgetConfigurationIntent, in context: Context) async -> LockScreenEntry {
        LockScreenEntry(date: .now, configuration: configuration,
                        platform: resolvedPlatform(configuration))
    }

    func timeline(for configuration: LockScreenWidgetConfigurationIntent, in context: Context) async -> Timeline<LockScreenEntry> {
        Timeline(entries: [await snapshot(for: configuration, in: context)], policy: .never)
    }

    private func resolvedPlatform(_ configuration: LockScreenWidgetConfigurationIntent) -> LauncherPlatform? {
        let platforms = LauncherShared.snapshot().platforms
        if let id = configuration.platform?.id, let platform = platforms.first(where: { $0.id == id }) {
            return platform
        }
        return platforms.first(where: \.isFavorite) ?? platforms.first
    }
}

private struct LockScreenWidgetView: View {
    let entry: LockScreenEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Link(destination: entry.platform.map { LauncherShared.openURL($0.id) } ?? LauncherShared.homeURL) {
            switch family {
            case .accessoryInline:
                Label(entry.platform?.name ?? "Open QuietFeed", systemImage: "play.fill")
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 2) {
                    Label("QuietFeed", systemImage: "play.fill").font(.headline)
                    Text(entry.platform.map { "Open \($0.name)" } ?? "Open your library").font(.caption).lineLimit(1)
                }
            default:
                Image(systemName: entry.platform?.symbol ?? "play.fill")
                    .font(.title2.weight(.semibold))
                    .widgetAccentable()
            }
        }
        .accessibilityLabel(entry.platform.map { "Open \($0.name) in QuietFeed" } ?? "Open QuietFeed")
    }
}

struct QuietFeedLockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "QuietFeedLockScreen", intent: LockScreenWidgetConfigurationIntent.self,
                               provider: LockScreenProvider()) { entry in
            LockScreenWidgetView(entry: entry)
                .containerBackground(.clear, for: .widget)
        }
        .configurationDisplayName("QuietFeed Shortcut")
        .description("A private shortcut to QuietFeed or a platform.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct WidgetShell<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(14)
            .containerBackground(for: .widget) { ObsidianWidgetBackground() }
            .widgetURL(LauncherShared.homeURL)
    }
}

#Preview("Continue Watching", as: .systemMedium) { ContinueWatchingWidget() } timeline: {
    InteractiveWidgetEntry(date: .now, snapshot: .sample, configuration: LauncherWidgetConfigurationIntent())
}

#Preview("Favorite Apps Small", as: .systemSmall) { InteractiveFavoriteAppsWidget() } timeline: {
    InteractiveWidgetEntry(date: .now, snapshot: .sample, configuration: LauncherWidgetConfigurationIntent())
}

#Preview("Favorite Apps Medium", as: .systemMedium) { InteractiveFavoriteAppsWidget() } timeline: {
    InteractiveWidgetEntry(date: .now, snapshot: .sample, configuration: LauncherWidgetConfigurationIntent())
}

#Preview("Extended Launcher", as: .systemLarge) { InteractiveExtendedLauncherWidget() } timeline: {
    InteractiveWidgetEntry(date: .now, snapshot: .sample, configuration: LauncherWidgetConfigurationIntent())
}

#Preview("Saved Library", as: .systemMedium) { SavedLibraryWidget() } timeline: {
    InteractiveWidgetEntry(date: .now, snapshot: .sample, configuration: LauncherWidgetConfigurationIntent())
}
