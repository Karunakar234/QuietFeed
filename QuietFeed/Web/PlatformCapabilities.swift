import Foundation
import WebKit

/// What QuietFeed can do on one platform, derived from the same data the web view uses, so
/// the list can't drift from the code. "Depends on the site" means QuietFeed enables it but
/// the provider's website decides (DRM players, for example, often refuse Picture in Picture).
struct PlatformCapabilities {
    enum Availability: Equatable {
        case available
        case dependsOnSite
        case unavailable

        var label: String {
            switch self {
            case .available: "Available"
            case .dependsOnSite: "Depends on the site"
            case .unavailable: "Not available"
            }
        }

        var symbol: String {
            switch self {
            case .available: "checkmark.circle.fill"
            case .dependsOnSite: "questionmark.circle"
            case .unavailable: "xmark.circle"
            }
        }
    }

    struct Feature: Identifiable, Equatable {
        var id: String { title }
        let title: String
        let availability: Availability
        let note: String?
    }

    let features: [Feature]

    init(platform: Platform, filterCount: Int) {
        let isVideo = WebModel.videoPlatformIDs.contains(platform.id)
        let hasTrackButtons = TrackButtons.forPlatform(platform.id) != nil
        // Only claim PiP where QuietFeed starts it (PlatformScreen's Picture in Picture control,
        // WebModel.startPictureInPicture). Other video services have no QuietFeed start path.
        #if os(macOS)
        let supportsPiP = false
        #else
        let supportsPiP = PlatformPlaybackCapabilities.forPlatform(platform.id).pictureInPicture.isAvailable
        #endif

        features = [
            Feature(title: "Filters",
                    availability: filterCount > 0 ? .available : .unavailable,
                    note: filterCount == 1 ? "1 switch" : "\(filterCount) switches"),
            Feature(title: "Full-screen video",
                    availability: isVideo ? .available : .unavailable,
                    note: nil),
            Feature(title: "Picture in Picture",
                    availability: supportsPiP ? .dependsOnSite : .unavailable,
                    note: supportsPiP ? "Use the Picture in Picture control during playback. The video and iOS settings decide." : nil),
            Feature(title: "Background audio",
                    availability: .dependsOnSite,
                    note: "Playback continues when the site allows it."),
            Feature(title: "Mini-player song controls",
                    availability: hasTrackButtons ? .available : .unavailable,
                    note: nil),
            Feature(title: "Offline downloads",
                    availability: .unavailable,
                    note: "Provider content is DRM protected. Import your own audio in Settings instead.")
        ]
    }
}

/// The search pages QuietFeed opens for a platform. Only routes checked against the live site are
/// listed; every other platform reports search as unavailable.
///
/// Confirmed in the simulator's in-app browser on 2026-12-05: YouTube's results route applies the
/// query; YouTube Music's `/search?q=` applies it too; Prime Video's `/search/?phrase=` renders results. Spotify's `/search/{query}` opened an
/// empty search screen without applying the query, so it is disabled.
/// Server-side checks: HBO Max, Disney+, and Peacock returned 404 for their `?q=` pages; Netflix and
/// Instagram require sign-in; Paramount+, Hulu, and YouTube Music were inconclusive.
enum PlatformSearchRoute {
    static func url(for platformID: String, query rawQuery: String) -> URL? {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, query.count <= 200 else { return nil }
        switch platformID {
        case "youtube":
            var parts = URLComponents(string: "https://m.youtube.com/results")
            parts?.queryItems = [URLQueryItem(name: "search_query", value: query)]
            return parts?.url
        case "amazon_prime":
            var parts = URLComponents(string: "https://www.primevideo.com/search/")
            parts?.queryItems = [URLQueryItem(name: "phrase", value: query)]
            return parts?.url
        case "youtube_music":
            var parts = URLComponents(string: "https://music.youtube.com/search")
            parts?.queryItems = [URLQueryItem(name: "q", value: query)]
            return parts?.url
        default:
            return nil
        }
    }

    /// Whether search is offered for this platform at all.
    static func supports(_ platformID: String) -> Bool {
        url(for: platformID, query: "search") != nil
    }
}

/// A query the person ran through a platform search route: the text and the time, nothing else.
struct PlatformSearchHistoryEntry: Codable, Equatable {
    let query: String
    let searchedAt: Date
}

/// Per-platform, bounded search history in UserDefaults. A query is stored only after its search
/// page opened, and only if `PlatformSearchRoute` accepts it and it contains no URL.
struct PlatformSearchHistory {
    static let retention = 10

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    private static func key(_ platformID: String) -> String { "platformSearchHistory.\(platformID)" }

    /// Whether a query may be stored or reused for this platform.
    static func isStorable(_ query: String, platformID: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.contains("://") && PlatformSearchRoute.url(for: platformID, query: trimmed) != nil
    }

    /// Stored queries, most recent first. Entries that no longer pass `isStorable` are dropped on read.
    func entries(for platformID: String) -> [PlatformSearchHistoryEntry] {
        guard let data = defaults.data(forKey: Self.key(platformID)),
              let stored = try? JSONDecoder().decode([PlatformSearchHistoryEntry].self, from: data) else { return [] }
        return stored.filter { Self.isStorable($0.query, platformID: platformID) }
    }

    /// Records a successful search. A repeated query moves to the front rather than duplicating.
    func record(_ query: String, platformID: String, at date: Date = .now) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isStorable(trimmed, platformID: platformID) else { return }
        var list = entries(for: platformID).filter { $0.query.caseInsensitiveCompare(trimmed) != .orderedSame }
        list.insert(PlatformSearchHistoryEntry(query: trimmed, searchedAt: date), at: 0)
        list = Array(list.prefix(Self.retention))
        if let data = try? JSONEncoder().encode(list) { defaults.set(data, forKey: Self.key(platformID)) }
    }

    /// Removes every stored query for the given platforms.
    func clear(platformIDs: [String]) {
        for id in platformIDs { defaults.removeObject(forKey: Self.key(id)) }
    }
}

/// Deletes WebKit website data stores, retrying once for stores a closing page still holds.
enum WebsiteDataCleaner {
    /// Returns the identifiers that still couldn't be removed.
    @discardableResult
    static func remove(_ identifiers: Set<UUID>) async -> [UUID] {
        var stillInUse: [UUID] = []
        for id in identifiers {
            do { try await WKWebsiteDataStore.remove(forIdentifier: id) } catch { stillInUse.append(id) }
        }
        guard !stillInUse.isEmpty else { return [] }
        try? await Task.sleep(for: .seconds(1))
        var failed: [UUID] = []
        for id in stillInUse {
            do { try await WKWebsiteDataStore.remove(forIdentifier: id) } catch { failed.append(id) }
        }
        return failed
    }
}

/// Persists incomplete website-store deletions so a later reset retries them after relaunch.
struct CleanupRetryLedger {
    private static let key = "pendingWebsiteDataStoreCleanup"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var pending: Set<UUID> {
        Set((defaults.stringArray(forKey: Self.key) ?? []).compactMap(UUID.init(uuidString:)))
    }

    func record(_ identifiers: some Sequence<UUID>) {
        let values = Set(identifiers).map(\.uuidString).sorted()
        if values.isEmpty { defaults.removeObject(forKey: Self.key) } else { defaults.set(values, forKey: Self.key) }
    }

    func add(_ identifiers: some Sequence<UUID>) {
        record(pending.union(identifiers))
    }

    func resolve(_ identifiers: some Sequence<UUID>) {
        record(pending.subtracting(identifiers))
    }
}
