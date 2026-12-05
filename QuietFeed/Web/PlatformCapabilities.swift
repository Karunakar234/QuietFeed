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
/// Checked 2026-12-05 with server-side HTTP fetches (not an in-browser check): Spotify's
/// `/search/{query}` returned a search page for the query; Prime Video's `/search/?phrase=` returned
/// results. YouTube keeps the mobile results route it already used. HBO Max, Disney+, and Peacock
/// returned 404 for their `?q=` pages. Netflix and Instagram require sign-in. Paramount+, Hulu, and
/// YouTube Music were inconclusive.
enum PlatformSearchRoute {
    /// Characters left unescaped in a path segment. `/`, `?`, and `#` are always encoded.
    private static let pathSegmentCharacters = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))

    static func url(for platformID: String, query rawQuery: String) -> URL? {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, query.count <= 200 else { return nil }
        switch platformID {
        case "youtube":
            var parts = URLComponents(string: "https://m.youtube.com/results")
            parts?.queryItems = [URLQueryItem(name: "search_query", value: query)]
            return parts?.url
        case "spotify":
            guard let encoded = query.addingPercentEncoding(withAllowedCharacters: pathSegmentCharacters) else { return nil }
            return URL(string: "https://open.spotify.com/search/\(encoded)")
        case "amazon_prime":
            var parts = URLComponents(string: "https://www.primevideo.com/search/")
            parts?.queryItems = [URLQueryItem(name: "phrase", value: query)]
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
