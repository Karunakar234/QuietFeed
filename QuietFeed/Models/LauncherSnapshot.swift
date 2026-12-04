import AppIntents
import Foundation
import WidgetKit

/// What the launcher widgets show: the platforms switched on in QuietFeed, favourites first,
/// in the person's order, with when each was last opened. Written to the App Group whenever
/// the platform settings change.
///
/// Mirrored in `QuietFeedWidgets/LauncherShared.swift`; keep the two in sync.
struct LauncherPlatform: Codable, Hashable {
    let id: String
    let name: String
    let symbol: String
    let isFavorite: Bool
    let lastOpenedAt: Date?
}

struct WidgetMediaSummary: Codable, Hashable, Identifiable {
    let id: String
    let canonicalKey: String
    let platformID: String
    let platformName: String
    let title: String?
    let thumbnailURLString: String?
    let position: Double
    let duration: Double?
    let lastPlayedAt: Date

    var progress: Double? {
        guard let duration, duration.isFinite, duration > 0 else { return nil }
        return min(max(position / duration, 0), 1)
    }
}

struct WidgetCollectionSummary: Codable, Hashable, Identifiable {
    let id: UUID
    let name: String
    let itemCount: Int
}

struct WidgetPrivacyPreferences: Codable, Hashable {
    var hideMediaTitles = false
    var hideThumbnails = false
    var hidePlaybackHistory = false
    var hideSavedItemCounts = false
    var hideRecentlyUsed = false
}

struct QuietFeedWidgetSnapshot: Codable, Hashable {
    static let currentVersion = 1

    let version: Int
    let generatedAt: Date
    let platforms: [LauncherPlatform]
    let continueWatching: [WidgetMediaSummary]
    let watchLaterCount: Int
    let favoriteMediaCount: Int
    let historyCount: Int
    let collections: [WidgetCollectionSummary]
    let privacy: WidgetPrivacyPreferences
}

enum QuietFeedDeepLink: Equatable {
    case home
    case platform(String)
    case resumeMedia(String)
    case library
    case watchLater
    case continueWatching
    case history
    case favorites
    case recents
    case allPlatforms
    case collection(UUID)
    case widgetSettings
    case automationSettings
    case statistics
    case platformSessions
    case platformSearch(String, String)
    case librarySearch(String)
    case filterPreset(String)
}

enum LauncherDestination: String, Hashable {
    case favorites, recents, all
}

enum LauncherSnapshot {
    static let platformsKey = "launcherPlatforms"
    static let snapshotKey = "quietFeedWidgetSnapshot.v1"
    static let privacyKey = "quietFeedWidgetPrivacy.v1"
    static let pendingIDKey = "launcherPendingPlatformID"
    static let pendingAtKey = "launcherPendingAt"
    static let pendingRouteKey = "nativeIntegrationPendingRoute"
    /// Every launcher widget kind, reloaded together when the snapshot changes.
    static let widgetKinds = ["QuietFeedFavorites", "QuietFeedQuickApps", "QuietFeedOpen",
                              "QuietFeedLibrary", "QuietFeedLauncher", "QuietFeedContinueWatching",
                              "QuietFeedSavedLibrary", "QuietFeedLockScreen"]

    private static var shared: UserDefaults? { UserDefaults(suiteName: FocusSurfaces.appGroup) }

    /// Publishes the switched-on platforms. Only ids, names, symbols, the favourite flag and the
    /// last-opened time are shared; accounts and browsing stay in the app's own container.
    @MainActor
    static func publish(settings: [PlatformSetting], platforms: [Platform]) {
        let entries = entries(settings: settings, platforms: platforms)
        guard let data = try? JSONEncoder().encode(entries), let shared else { return }
        // Skip the write and reload when nothing changed (settings change often while browsing).
        if shared.data(forKey: platformsKey) == data { return }
        shared.set(data, forKey: platformsKey)
        for kind in widgetKinds { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
    }

    @MainActor
    static func publish(settings: [PlatformSetting], platforms: [Platform],
                        history: [PlaybackHistoryItem], saved: [WatchLaterItem],
                        collections: [SavedCollection], memberships: [SavedCollectionMembership]) {
        guard let shared else { return }
        let privacy = privacyPreferences(from: shared)
        let platformEntries = entries(settings: settings, platforms: platforms).map {
            LauncherPlatform(id: $0.id, name: $0.name, symbol: $0.symbol,
                             isFavorite: $0.isFavorite,
                             lastOpenedAt: privacy.hideRecentlyUsed ? nil : $0.lastOpenedAt)
        }
        let platformNames = Dictionary(uniqueKeysWithValues: platforms.map { ($0.id, $0.name) })
        let media = privacy.hidePlaybackHistory ? [] : history
            .filter { $0.position > 0 && ($0.progress ?? 0) < 0.95 }
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(8)
            .map {
                WidgetMediaSummary(
                    id: routeID(for: $0.canonicalKey), canonicalKey: $0.canonicalKey,
                    platformID: $0.platformID,
                    platformName: platformNames[$0.platformID] ?? $0.platformID,
                    title: privacy.hideMediaTitles ? nil : $0.title,
                    thumbnailURLString: privacy.hideThumbnails ? nil : $0.thumbnailURLString,
                    position: $0.position,
                    duration: $0.totalDuration,
                    lastPlayedAt: $0.updatedAt
                )
            }
        let collectionEntries = collections.sorted { $0.sortOrder < $1.sortOrder }.prefix(8).map { collection in
            WidgetCollectionSummary(
                id: collection.id,
                name: collection.name,
                itemCount: privacy.hideSavedItemCounts ? 0 : memberships.lazy.filter { $0.collectionID == collection.id }.count
            )
        }
        let snapshot = QuietFeedWidgetSnapshot(
            version: QuietFeedWidgetSnapshot.currentVersion,
            generatedAt: .now,
            platforms: platformEntries,
            continueWatching: Array(media),
            watchLaterCount: privacy.hideSavedItemCounts ? 0 : saved.count,
            favoriteMediaCount: privacy.hideSavedItemCounts ? 0 : saved.lazy.filter(\.isFavorite).count,
            historyCount: privacy.hideSavedItemCounts ? 0 : history.count,
            collections: Array(collectionEntries),
            privacy: privacy
        )
        if let previousData = shared.data(forKey: snapshotKey),
           let previous = try? JSONDecoder().decode(QuietFeedWidgetSnapshot.self, from: previousData),
           previous.platforms == snapshot.platforms,
           previous.continueWatching == snapshot.continueWatching,
           previous.watchLaterCount == snapshot.watchLaterCount,
           previous.favoriteMediaCount == snapshot.favoriteMediaCount,
           previous.historyCount == snapshot.historyCount,
           previous.collections == snapshot.collections,
           previous.privacy == snapshot.privacy {
            return
        }
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        shared.set(data, forKey: snapshotKey)
        // Keep the legacy platform payload current for installed widgets from older builds.
        if let platformsData = try? JSONEncoder().encode(platformEntries) {
            shared.set(platformsData, forKey: platformsKey)
        }
        for kind in widgetKinds { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
    }

    static func privacyPreferences(from defaults: UserDefaults? = shared) -> WidgetPrivacyPreferences {
        guard let data = defaults?.data(forKey: privacyKey),
              let value = try? JSONDecoder().decode(WidgetPrivacyPreferences.self, from: data) else {
            return WidgetPrivacyPreferences()
        }
        return value
    }

    /// A bounded, privacy-filtered snapshot for App Intents and Spotlight. Reading it never opens
    /// SwiftData, WebKit, or a network connection, so extension-hosted queries stay lightweight.
    static func sharedSnapshot(from defaults: UserDefaults? = shared) -> QuietFeedWidgetSnapshot? {
        guard let data = defaults?.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(QuietFeedWidgetSnapshot.self, from: data),
              snapshot.version <= QuietFeedWidgetSnapshot.currentVersion else { return nil }
        return snapshot
    }

    static func savePrivacyPreferences(_ value: WidgetPrivacyPreferences) {
        guard let data = try? JSONEncoder().encode(value), let shared else { return }
        shared.set(data, forKey: privacyKey)
        // Redact an already-published snapshot immediately. Turning fields back on is restored
        // by the app's next publish, so privacy never depends on a future timeline refresh.
        if let existingData = shared.data(forKey: snapshotKey),
           let existing = try? JSONDecoder().decode(QuietFeedWidgetSnapshot.self, from: existingData) {
            let media = value.hidePlaybackHistory ? [] : existing.continueWatching.map {
                WidgetMediaSummary(
                    id: $0.id, canonicalKey: $0.canonicalKey, platformID: $0.platformID,
                    platformName: $0.platformName, title: value.hideMediaTitles ? nil : $0.title,
                    thumbnailURLString: value.hideThumbnails ? nil : $0.thumbnailURLString,
                    position: $0.position, duration: $0.duration, lastPlayedAt: $0.lastPlayedAt
                )
            }
            let platforms = existing.platforms.map {
                LauncherPlatform(id: $0.id, name: $0.name, symbol: $0.symbol,
                                 isFavorite: $0.isFavorite,
                                 lastOpenedAt: value.hideRecentlyUsed ? nil : $0.lastOpenedAt)
            }
            let collections = existing.collections.map {
                WidgetCollectionSummary(id: $0.id, name: $0.name,
                                        itemCount: value.hideSavedItemCounts ? 0 : $0.itemCount)
            }
            let redacted = QuietFeedWidgetSnapshot(
                version: existing.version, generatedAt: .now, platforms: platforms,
                continueWatching: media,
                watchLaterCount: value.hideSavedItemCounts ? 0 : existing.watchLaterCount,
                favoriteMediaCount: value.hideSavedItemCounts ? 0 : existing.favoriteMediaCount,
                historyCount: value.hideSavedItemCounts ? 0 : existing.historyCount,
                collections: collections,
                privacy: value
            )
            if let redactedData = try? JSONEncoder().encode(redacted) {
                shared.set(redactedData, forKey: snapshotKey)
            }
        }
        for kind in widgetKinds { WidgetCenter.shared.reloadTimelines(ofKind: kind) }
    }

    @MainActor
    static func entries(settings: [PlatformSetting], platforms: [Platform]) -> [LauncherPlatform] {
        settings
            .filter(\.isEnabled)
            .sorted { ($0.isFavorite ? 0 : 1, $0.sortOrder) < ($1.isFavorite ? 0 : 1, $1.sortOrder) }
            .compactMap { setting -> LauncherPlatform? in
                guard let platform = platforms.first(where: { $0.id == setting.platformID }) else { return nil }
                return LauncherPlatform(id: platform.id, name: platform.name, symbol: platform.symbol,
                                        isFavorite: setting.isFavorite, lastOpenedAt: setting.lastOpenedAt)
            }
    }

    /// A platform a widget asked for, if the request is recent. Taken once.
    static func takePendingPlatformID(now: Date = .now) -> String? {
        guard let shared, let id = shared.string(forKey: pendingIDKey) else { return nil }
        let at = shared.object(forKey: pendingAtKey) as? Date ?? .distantPast
        shared.removeObject(forKey: pendingIDKey)
        shared.removeObject(forKey: pendingAtKey)
        return now.timeIntervalSince(at) < 30 ? id : nil
    }

    static func takePendingRoute() -> QuietFeedDeepLink? {
        guard let shared, let value = shared.string(forKey: pendingRouteKey), let url = URL(string: value) else { return nil }
        shared.removeObject(forKey: pendingRouteKey)
        return deepLink(from: url)
    }

    /// `quietfeed://open/<platform id>` opens a platform; any other QuietFeed URL just opens the app.
    static func platformID(from url: URL) -> String? {
        guard url.scheme == "quietfeed", url.host() == "open" else { return nil }
        let id = url.lastPathComponent
        return id.isEmpty || id == "/" ? nil : id
    }

    static func destination(from url: URL) -> LauncherDestination? {
        guard url.scheme == "quietfeed", url.host() == "library" else { return nil }
        return LauncherDestination(rawValue: url.lastPathComponent)
    }

    static func routeID(for canonicalKey: String) -> String {
        Data(canonicalKey.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    static func canonicalKey(fromRouteID routeID: String) -> String? {
        guard routeID.range(of: "^[A-Za-z0-9_-]{1,2048}$", options: .regularExpression) != nil else { return nil }
        var base64 = routeID.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        guard let data = Data(base64Encoded: base64), data.count <= 1_024 else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func deepLink(from url: URL) -> QuietFeedDeepLink? {
        guard url.scheme?.lowercased() == "quietfeed" else { return nil }
        let host = url.host()?.lowercased() ?? ""
        let components = url.pathComponents.filter { $0 != "/" }
        switch (host, components) {
        case ("home", []): return .home
        case ("open", let values) where values.count == 1 && isSafeIdentifier(values[0]): return .platform(values[0])
        case ("platform", let values) where values.count == 1 && isSafeIdentifier(values[0]): return .platform(values[0])
        case ("media", let values) where values.count == 2 && values[0] == "resume":
            guard let key = canonicalKey(fromRouteID: values[1]) else { return nil }
            return .resumeMedia(key)
        case ("library", []): return .library
        case ("library", ["watch-later"]): return .watchLater
        case ("library", ["continue-watching"]): return .continueWatching
        case ("library", ["history"]): return .history
        case ("library", ["favorites"]): return .favorites
        case ("library", ["recents"]): return .recents
        case ("library", ["all"]): return .allPlatforms
        case ("collection", let values) where values.count == 1:
            return UUID(uuidString: values[0]).map(QuietFeedDeepLink.collection)
        case ("settings", ["widgets"]): return .widgetSettings
        case ("settings", ["automation"]): return .automationSettings
        case ("stats", []): return .statistics
        case ("sessions", []): return .platformSessions
        case ("search", let values) where values.count == 1 && isSafeIdentifier(values[0]):
            guard let query = safeQuery(from: url) else { return nil }
            return .platformSearch(values[0], query)
        case ("library", ["search"]):
            guard let query = safeQuery(from: url) else { return nil }
            return .librarySearch(query)
        case ("filters", let values) where values.count == 1 && isSafeIdentifier(values[0]):
            return .filterPreset(values[0])
        default: return nil
        }
    }

    static func deepLinkURL(for route: QuietFeedDeepLink) -> URL? {
        switch route {
        case .home: return URL(string: "quietfeed://home")
        case .platform(let id): return safeURL(host: "platform", path: id)
        case .resumeMedia(let key): return URL(string: "quietfeed://media/resume/\(routeID(for: key))")
        case .library: return URL(string: "quietfeed://library")
        case .watchLater: return URL(string: "quietfeed://library/watch-later")
        case .continueWatching: return URL(string: "quietfeed://library/continue-watching")
        case .history: return URL(string: "quietfeed://library/history")
        case .favorites: return URL(string: "quietfeed://library/favorites")
        case .recents: return URL(string: "quietfeed://library/recents")
        case .allPlatforms: return URL(string: "quietfeed://library/all")
        case .collection(let id): return URL(string: "quietfeed://collection/\(id.uuidString)")
        case .widgetSettings: return URL(string: "quietfeed://settings/widgets")
        case .automationSettings: return URL(string: "quietfeed://settings/automation")
        case .statistics: return URL(string: "quietfeed://stats")
        case .platformSessions: return URL(string: "quietfeed://sessions")
        case .filterPreset(let id): return safeURL(host: "filters", path: id)
        case .platformSearch(let id, let query): return queryURL(host: "search", path: id, query: query)
        case .librarySearch(let query): return queryURL(host: "library", path: "search", query: query)
        }
    }

    private static func safeQuery(from url: URL) -> String? {
        guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "q" })?.value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || trimmed.count > 200 ? nil : trimmed
    }

    private static func safeURL(host: String, path: String) -> URL? {
        guard isSafeIdentifier(path) else { return nil }
        return URL(string: "quietfeed://\(host)/\(path)")
    }

    private static func queryURL(host: String, path: String, query: String) -> URL? {
        guard isSafeIdentifier(path) else { return nil }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 200 else { return nil }
        var components = URLComponents()
        components.scheme = "quietfeed"
        components.host = host
        components.path = "/\(path)"
        components.queryItems = [URLQueryItem(name: "q", value: trimmed)]
        return components.url
    }

    private static func isSafeIdentifier(_ value: String) -> Bool {
        value.range(of: "^[A-Za-z0-9_-]{1,80}$", options: .regularExpression) != nil
    }
}

/// A launcher widget's app icon. Opens QuietFeed straight into that platform, with its
/// filters on. Declared in the widget extension too (same name and parameter), so the button
/// can live in the widget while this copy runs in the app.
struct OpenPlatformFromWidgetIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Platform from Widget"
    static let isDiscoverable = false
    static var supportedModes: IntentModes { .foreground }

    @Parameter(title: "Platform ID")
    var platformID: String

    @Dependency private var router: IntentRouter

    init() {}
    init(platformID: String) { self.platformID = platformID }

    func perform() async throws -> some IntentResult {
        let id = platformID
        await MainActor.run { router.pendingPlatformID = id }
        return .result()
    }
}
