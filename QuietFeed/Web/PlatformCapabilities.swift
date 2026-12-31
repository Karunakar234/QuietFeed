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
        let hasTrackButtons = PlatformPlaybackCapabilities.musicDockIDs.contains(platform.id)
        // Only claim PiP where QuietFeed starts it (PlatformScreen's Picture in Picture control,
        // WebModel.startPictureInPicture). Availability still depends on the current video and website.
        #if os(macOS)
        let supportsPiP = false
        #else
        let supportsPiP = PlatformPlaybackCapabilities.forPlatform(platform.id).pictureInPicture.isAvailable
        #endif

        features = [
            Feature(title: "Filters",
                    availability: filterCount > 0 ? .available : .unavailable,
                    note: filterCount == 1 ? "1 switch" : "\(filterCount) switches"),
            Feature(title: "Website search", availability: .dependsOnSite,
                    note: "Search can open a compatible field on the current page. Some sites require sign-in."),
            Feature(title: "Full-screen video",
                    availability: isVideo ? .available : .unavailable,
                    note: nil),
            Feature(title: "Picture in Picture",
                    availability: supportsPiP ? .dependsOnSite : .unavailable,
                    note: supportsPiP ? "Use the Picture in Picture control during playback. The video and iOS settings decide." : nil),
            Feature(title: "Background audio",
                    availability: PlatformPlaybackCapabilities.forPlatform(platform.id).backgroundAudio.isAvailable
                        ? .dependsOnSite : .unavailable,
                    note: "Only supported players can continue when you leave QuietFeed."),
            Feature(title: "Video mini-player",
                    availability: hasTrackButtons ? .unavailable :
                        (platform.id == "youtube" ? .available :
                            (PlatformPlaybackCapabilities.streamingVideoIDs.contains(platform.id) ? .dependsOnSite : .unavailable)),
                    note: isVideo && !hasTrackButtons ? "Start a video, then choose Shrink to Mini Player. Some websites require their full player." : nil),
            Feature(title: "Mini-player song controls",
                    availability: hasTrackButtons ? .dependsOnSite : .unavailable,
                    note: hasTrackButtons ? "Start a track, then choose Shrink to Mini Player. Controls depend on the website." : nil),
            Feature(title: "Offline downloads",
                    availability: .unavailable,
                    note: "Provider content is DRM protected. Import your own audio in Settings instead.")
        ]
    }
}

/// The search pages QuietFeed opens for a platform. Only routes checked against the live site are
/// listed as verified. In-page search is independent of these URL routes.
///
/// Confirmed in the simulator's in-app browser on 2026-12-05: YouTube's results route applies the
/// query; YouTube Music's `/search?q=` applies it too; Prime Video's `/search/?phrase=` renders results. Spotify's `/search/{query}` opened an
/// empty search screen without applying the query, so it is disabled.
/// Server-side checks: HBO Max, Disney+, and Peacock returned 404 for their `?q=` pages; Netflix and
/// Instagram require sign-in; Paramount+, Hulu, and YouTube Music were inconclusive.
enum PlatformSearchRoute {
    static let experimentalKey = "experimentalPlatformSearch"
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
        case "reddit":
            var parts = URLComponents(string: "https://www.reddit.com/search/")
            parts?.queryItems = [URLQueryItem(name: "q", value: query)]
            return parts?.url
        default:
            return nil
        }
    }

    /// The verified route, or, when `includeCandidates` is set, a candidate route for a platform without one.
    /// Home and the platform bar can opt in. Shortcuts and history use verified routes only.
    static func url(for platformID: String, query rawQuery: String, includeCandidates: Bool) -> URL? {
        if let verified = url(for: platformID, query: rawQuery) { return verified }
        return includeCandidates ? candidateURL(for: platformID, query: rawQuery) : nil
    }

    /// Whether a verified results URL exists.
    static func supports(_ platformID: String) -> Bool {
        url(for: platformID, query: "search") != nil
    }

    static func supports(_ platformID: String, includeCandidates: Bool) -> Bool {
        url(for: platformID, query: "search", includeCandidates: includeCandidates) != nil
    }

    /// DEBUG only: offers candidate search routes (`-QFCandidateSearch`) so each can be checked in a
    /// signed-in WebView. Release users have a separate, opt-in experiment.
    static var candidatesEnabledAtLaunch: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-QFCandidateSearch")
        #else
        false
        #endif
    }

    /// Platforms with a candidate route (QF-SEARCH-001; Reddit was promoted to verified in QF-SOCIAL-045). Each is the provider's public search URL pattern
    /// and is unverified in the in-app browser: it may require sign-in, ignore the query, or change.
    /// Deliberately absent: Spotify (its route ignored the query, 2026-12-05), HBO Max, Disney+, Peacock
    /// (404 on `?q=`), Hulu and Paramount+ (inconclusive), Instagram (no query route), and providers whose
    /// pattern is unknown (aha, ETV Win, Sun NXT, ZEE5, Pluto TV, Pandora).
    static let candidatePlatformIDs: [String] = [
        "facebook", "x", "threads", "tiktok", "linkedin",
        "twitch", "netflix", "apple_tv", "tubi", "crunchyroll", "amazon_music", "dailymotion"
    ]

    /// A candidate route, validated exactly like a verified one. `nil` for any other platform.
    static func candidateURL(for platformID: String, query rawQuery: String) -> URL? {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, query.count <= 200 else { return nil }
        func queryRoute(_ base: String, _ name: String, extra: [URLQueryItem] = []) -> URL? {
            var parts = URLComponents(string: base)
            parts?.queryItems = [URLQueryItem(name: name, value: query)] + extra
            return parts?.url
        }
        /// The query as a single path segment: `/`, `?`, `#` and `;` are escaped so it cannot leave the route.
        func pathRoute(_ base: String) -> URL? {
            guard query != ".", query != ".." else { return nil }
            var allowed = CharacterSet.urlPathAllowed
            allowed.remove(charactersIn: "/?#;")
            guard let segment = query.addingPercentEncoding(withAllowedCharacters: allowed) else { return nil }
            return URL(string: base + segment)
        }
        switch platformID {
        case "facebook": return queryRoute("https://m.facebook.com/search/top/", "q")
        case "x": return queryRoute("https://x.com/search", "q", extra: [URLQueryItem(name: "src", value: "typed_query")])
        case "threads": return queryRoute("https://www.threads.com/search", "q")
        case "tiktok": return queryRoute("https://www.tiktok.com/search", "q")
        case "linkedin": return queryRoute("https://www.linkedin.com/search/results/all/", "keywords")
        case "twitch": return queryRoute("https://www.twitch.tv/search", "term")
        case "netflix": return queryRoute("https://www.netflix.com/search", "q")
        case "apple_tv": return queryRoute("https://tv.apple.com/search", "term")
        case "crunchyroll": return queryRoute("https://www.crunchyroll.com/search", "q")
        case "tubi": return pathRoute("https://tubitv.com/search/")
        case "amazon_music": return pathRoute("https://music.amazon.com/search/")
        // Dailymotion's video results live at /search/<query>/videos (fetched 2026-12-30).
        case "dailymotion": return pathRoute("https://www.dailymotion.com/search/").flatMap { URL(string: $0.absoluteString + "/videos") }
        default: return nil
        }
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
    static let enabledKey = "rememberPlatformSearches"
    static func preferenceKey(_ id: String) -> String { "rememberSearches.\(id)" }

    func enabled(for id: String) -> Bool {
        ((defaults.object(forKey: Self.enabledKey) as? Bool) ?? true)
            && ((defaults.object(forKey: Self.preferenceKey(id)) as? Bool) ?? true)
    }

    private let defaults: UserDefaults

    private let accountID: UUID?

    init(defaults: UserDefaults = .standard, accountID: UUID? = nil) {
        self.defaults = defaults
        self.accountID = accountID
    }

    // Unscoped data from older versions has no trustworthy owner. Keep it out of
    // account suggestions, but retain the ability to erase it in Settings.
    private func key(_ id: String) -> String {
        let prefix = "platformSearchHistory.\(id)"
        guard let accountID else { return prefix }
        return prefix + "." + accountID.uuidString
    }

    /// Whether a query may be stored or reused for this platform.
    static func isStorable(_ query: String, platformID: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains("://") else { return false }
        // Dailymotion searches run in QuietFeed's native catalog, not through a website route.
        if platformID == "dailymotion" { return DailymotionRequest.url(for: .search(trimmed)) != nil }
        return PlatformSearchRoute.url(for: platformID, query: trimmed) != nil
    }

    /// Stored queries, most recent first. Entries that no longer pass `isStorable` are dropped on read.
    func entries(for platformID: String) -> [PlatformSearchHistoryEntry] {
        guard enabled(for: platformID), let data = defaults.data(forKey: key(platformID)),
              let stored = try? JSONDecoder().decode([PlatformSearchHistoryEntry].self, from: data) else { return [] }
        return stored.filter { Self.isStorable($0.query, platformID: platformID) }
    }

    /// Rank existing device history only. Keep recency order within each group.
    static func suggestions(for query: String, in recent: [PlatformSearchHistoryEntry]) -> [PlatformSearchHistoryEntry] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return recent }
        var starts: [PlatformSearchHistoryEntry] = []
        var contains: [PlatformSearchHistoryEntry] = []
        for entry in recent {
            guard let match = entry.query.range(of: term, options: [.caseInsensitive, .diacriticInsensitive]) else { continue }
            if match.lowerBound == entry.query.startIndex { starts.append(entry) }
            else { contains.append(entry) }
        }
        return starts + contains
    }

    func remove(_ entry: PlatformSearchHistoryEntry, platformID: String) {
        guard enabled(for: platformID) else { return }
        let kept = entries(for: platformID).filter { $0 != entry }
        if kept.isEmpty { clear(platformIDs: [platformID]); return }
        if let data = try? JSONEncoder().encode(kept) { defaults.set(data, forKey: key(platformID)) }
    }

    /// Records a successful search. A repeated query moves to the front rather than duplicating.
    func record(_ query: String, platformID: String, at date: Date = .now) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard enabled(for: platformID), Self.isStorable(trimmed, platformID: platformID) else { return }
        var list = entries(for: platformID).filter { $0.query.caseInsensitiveCompare(trimmed) != .orderedSame }
        list.insert(PlatformSearchHistoryEntry(query: trimmed, searchedAt: date), at: 0)
        list = Array(list.prefix(Self.retention))
        if let data = try? JSONEncoder().encode(list) { defaults.set(data, forKey: key(platformID)) }
    }

    /// Removes every stored query for the given platforms.
    func clear(platformIDs: [String]) {
        for id in platformIDs {
            let name = key(id)
            defaults.removeObject(forKey: name)
            if accountID == nil {
                for stored in defaults.dictionaryRepresentation().keys where stored.hasPrefix(name + ".") {
                    defaults.removeObject(forKey: stored)
                }
            }
        }
    }
}

/// One suggestion rendered by the provider's own search box (QF-244). `isAccountHistory` means the
/// provider marked the row as the account's search history; QuietFeed never edits that history.
struct ProviderSearchSuggestion: Equatable, Hashable, Sendable {
    let text: String
    let isAccountHistory: Bool
}

/// The outcome of one live-suggestion request. Suggestions are kept in memory only and never
/// persisted, logged, or included in diagnostics.
enum ProviderSuggestionResult: Equatable, Sendable {
    /// The provider rendered suggestions for this exact query.
    case live([ProviderSearchSuggestion])
    /// The provider answered but showed nothing for this query.
    case empty
    /// The provider box couldn't be reached (signed-out gate, layout change, restricted page, other provider).
    case unavailable
    /// A newer request or a navigation replaced this one.
    case stale

    /// Which providers expose live suggestions through their own search box.
    static func supports(_ platformID: String) -> Bool {
        platformID == "youtube" || platformID == "youtube_music"
    }

    /// Validates the page script's reply. Unknown shapes become `.unavailable`; text is trimmed,
    /// length-limited and de-duplicated case-insensitively without changing the provider's order.
    static func parse(_ raw: Any?) -> ProviderSuggestionResult {
        guard let reply = raw as? [String: Any], let status = reply["status"] as? String else { return .unavailable }
        switch status {
        case "stale": return .stale
        case "empty": return .empty
        case "live": break
        default: return .unavailable
        }
        var seen = Set<String>()
        var items: [ProviderSearchSuggestion] = []
        for case let row as [String: Any] in (reply["items"] as? [Any]) ?? [] {
            guard let rawText = row["text"] as? String else { continue }
            let text = rawText.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard !text.isEmpty, text.count <= 200, !text.contains("://"),
                  seen.insert(text.lowercased()).inserted else { continue }
            items.append(ProviderSearchSuggestion(text: text, isAccountHistory: row["history"] as? Bool == true))
            if items.count == 12 { break }
        }
        return items.isEmpty ? .empty : .live(items)
    }

    /// Ranges of `term` inside `text` for highlighting, case- and diacritic-insensitive. Works for any
    /// script (Telugu, Devanagari, Latin) because matching is done on Swift's grapheme-aware strings.
    static func matches(of term: String, in text: String) -> [Range<String.Index>] {
        let needle = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return [] }
        var ranges: [Range<String.Index>] = []
        var start = text.startIndex
        while start < text.endIndex,
              let found = text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive], range: start..<text.endIndex) {
            ranges.append(found)
            start = found.upperBound
        }
        return ranges
    }
}

/// Debounced live-suggestion requests for one search panel: waits ~300 ms after typing stops,
/// cancels the previous request, and ignores any reply that is not for the latest query.
@MainActor @Observable
final class ProviderSuggestionLoader {
    enum Phase: Equatable {
        case idle
        case loading
        case done(String, ProviderSuggestionResult)
    }

    static let debounce: Duration = .milliseconds(300)
    private(set) var phase: Phase = .idle
    private var task: Task<Void, Never>?
    private var generation = 0
    private let fetch: @MainActor @Sendable (String) async -> ProviderSuggestionResult
    private let onCancel: @MainActor @Sendable (Bool) -> Void

    init(fetch: @escaping @MainActor @Sendable (String) async -> ProviderSuggestionResult,
         onCancel: @escaping @MainActor @Sendable (Bool) -> Void = { _ in }) {
        self.fetch = fetch
        self.onCancel = onCancel
    }

    /// Suggestions for the query as typed now, or the most recent ones while a newer request loads.
    func update(_ rawQuery: String, online: Bool) {
        task?.cancel()
        generation += 1
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard online, !query.isEmpty, query.count <= 200 else {
            phase = .idle
            return
        }
        phase = .loading
        let current = generation
        task = Task { [weak self] in
            do { try await Task.sleep(for: Self.debounce) } catch { return }
            guard let self, current == self.generation else { return }
            let result = await self.fetch(query)
            // A newer keystroke or cancellation owns the panel now.
            guard !Task.isCancelled, current == self.generation, result != .stale else { return }
            self.phase = .done(query, result)
        }
    }

    /// Stops loading. `restorePage` clears the provider box QuietFeed typed into; pass `false` when the
    /// page is about to navigate to results or the person handed the query to the provider's own field.
    func cancel(restorePage: Bool = true) {
        task?.cancel()
        task = nil
        generation += 1
        phase = .idle
        onCancel(restorePage)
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

/// Provider-side sign-in state, read from the page's public structure. Only `signedIn` and `signedOut`
/// come from a page; `authenticationRequired` is reported when a page shows a sign-in challenge. A
/// saved QuietFeed account never produces any of these by itself.
enum ProviderAuthStatus: String, Equatable, Sendable {
    case signedIn
    case signedOut
    case authenticationRequired
    /// A QuietFeed sign-in tab is open for this page (QF-AUTH-BROWSER-001). Cleared when it closes,
    /// and replaced by whatever the page's own check then reports; never assumed to be success.
    case authenticating
    case unknown

    /// Short wording for the compact header, under the platform title.
    var headerLabel: String {
        switch self {
        case .signedIn: return "Signed in"
        case .signedOut: return "Signed out"
        case .authenticationRequired: return "Sign-in needed"
        case .authenticating: return "Signing in"
        case .unknown: return "Status unknown"
        }
    }
}

/// Read-only, provider-specific sign-in checks. Each script only asks whether narrow structural
/// elements exist. It never reads their text, attributes, values, cookies, or storage, and it never
/// runs in an embedded frame or on another host. Platforms without a verified indicator return nil.
enum ProviderAuthProbe {
    struct Indicators: Equatable {
        let hosts: [String]
        let signedIn: [String]
        let signedOut: [String]
        let authenticationRequired: [String]
    }

    /// Only indicators checked on a live page belong here. YouTube (m.youtube.com) showed no reliable
    /// logged-out marker, so it has none. A signed-in marker is not yet verified for any platform, so
    /// `signedIn` is empty everywhere.
    static func indicators(for platformID: String) -> Indicators? {
        switch platformID {
        case "youtube_music":
            // Seen on the logged-out page: the nav bar's sign-in link.
            return Indicators(
                hosts: ["music.youtube.com"],
                signedIn: [],
                signedOut: ["ytmusic-nav-bar a[href*=\"ServiceLogin\"]"],
                authenticationRequired: []
            )
        default:
            return nil
        }
    }

    /// One reading resolves to a status. Zero matches or conflicting matches stay unknown.
    static func resolve(signedIn: Int, signedOut: Int, authenticationRequired: Int) -> ProviderAuthStatus {
        let matchingKinds = [signedIn, signedOut, authenticationRequired].filter { $0 > 0 }.count
        guard matchingKinds == 1 else { return .unknown }
        if signedIn > 0 { return .signedIn }
        if signedOut > 0 { return .signedOut }
        return .authenticationRequired
    }

    /// Parses the script's "signedIn,signedOut,authRequired" counts. Anything else is unknown.
    static func status(fromScriptResult result: String?) -> ProviderAuthStatus {
        guard let result else { return .unknown }
        let counts = result.split(separator: ",", omittingEmptySubsequences: false).compactMap { Int($0) }
        guard counts.count == 3 else { return .unknown }
        return resolve(signedIn: counts[0], signedOut: counts[1], authenticationRequired: counts[2])
    }

    /// The page-side script. It returns counts only. The host check and the top-frame check run inside
    /// the page, and the Swift side repeats the host check before it applies a result.
    static func script(for platformID: String) -> String? {
        guard let indicators = indicators(for: platformID),
              let hosts = jsonArray(indicators.hosts),
              let signedIn = jsonArray(indicators.signedIn),
              let signedOut = jsonArray(indicators.signedOut),
              let authRequired = jsonArray(indicators.authenticationRequired) else { return nil }
        return """
        (function () {
          try {
            if (window.top !== window) return 'unknown';
            var host = location.hostname;
            var allowed = \(hosts).some(function (h) {
              return host === h || host.slice(-(h.length + 1)) === '.' + h;
            });
            if (!allowed) return 'unknown';
            function count(selectors) {
              var n = 0;
              selectors.forEach(function (s) {
                try { if (document.querySelector(s)) n++; } catch (e) {}
              });
              return n;
            }
            return [count(\(signedIn)), count(\(signedOut)), count(\(authRequired))].join(',');
          } catch (e) {
            return 'unknown';
          }
        })();
        """
    }

    /// The hosts a platform's indicators apply to. Used to reject a result when the page has moved on.
    static func allowsHost(_ host: String?, platformID: String) -> Bool {
        guard let host, let hosts = indicators(for: platformID)?.hosts else { return false }
        return hosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    private static func jsonArray(_ values: [String]) -> String? {
        guard let data = try? JSONEncoder().encode(values) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

/// Which account actions the account screen offers for an observed status. Only facts the provider
/// check can state are used; a saved account never implies a signed-in state.
enum AccountScreenRules {
    /// Sign In or Re-authenticate opens the provider's own page, where its sign-in runs.
    static func offersSignIn(_ status: ProviderAuthStatus) -> Bool {
        status == .signedOut || status == .authenticationRequired
    }
}

/// Which page-actions items a platform's header offers. Kept pure so tests can cover it.
enum PlatformHeaderMenuRules {
    /// Music pages validate their own track controls. Video pages require a stable player.
    static func offersShrinkToMiniPlayer(_ platformID: String) -> Bool {
        !platformID.isEmpty
    }
}

/// The overflow menu's sections and which of the approved actions have a verified route (QF-HEADER-009).
/// An action without a verified route is hidden, not disabled, and the provider's own ⋮ menu keeps
/// provider settings reachable until a native route is verified.
enum PlatformOverflowRules {
    enum Section: Equatable {
        /// QuietFeed's own controls: accounts in QuietFeed, filters, mini player, diagnostics, closing.
        case quietFeed
        /// Actions on the provider's page or the provider's own settings.
        case provider
    }

    enum Item: String, CaseIterable {
        case switchAccount, manageAccount, providerSettings, playbackSettings, qualitySettings
        case languageRegion, filters, refresh, minimize, openInSafari, openOfficialApp, reportIssue, closePlatform
    }

    static func section(_ item: Item) -> Section {
        switch item {
        case .switchAccount, .filters, .minimize, .reportIssue, .closePlatform:
            return .quietFeed
        case .manageAccount, .providerSettings, .playbackSettings, .qualitySettings, .languageRegion,
             .refresh, .openInSafari, .openOfficialApp:
            return .provider
        }
    }

    /// True only where a route is verified. Provider settings, Manage Account, quality, language, and
    /// Open in Official App have no verified route yet, so they are never offered.
    static func isOffered(_ item: Item, platformID: String) -> Bool {
        switch item {
        case .switchAccount, .filters, .refresh, .openInSafari, .reportIssue, .closePlatform:
            return true
        case .minimize:
            return PlatformHeaderMenuRules.offersShrinkToMiniPlayer(platformID)
        case .providerSettings:
            // Verified on the simulator: the provider's ⋮ menu "Settings" item (QF-HEADER-010).
            return platformID == "youtube_music"
        case .languageRegion:
            // Verified on the simulator: Settings > Language & location through the bridge (QF-HEADER-011).
            return platformID == "youtube_music"
        case .manageAccount, .playbackSettings, .qualitySettings, .openOfficialApp:
            return false
        }
    }
}

/// QuietFeed's glass bottom navigation (QF-OBSIDIAN-SKIN-003, QF-SOCIAL-010): the provider's own main
/// destinations, and which one the current page belongs to. YouTube and YouTube Music are verified and their
/// own bottom bar is hidden by the skin. Other providers' tabs are candidates: they are shown only in DEBUG
/// with `-QFCandidateFooters` until each route is checked in a signed-in WebView, so no provider gets an
/// unverified bar or a second bar beside its own navigation.
/// Facebook Reels (QF-FB-REELS-001). The page coordinator (`Scripts/FacebookReels.js`) runs Facebook's own player;
/// QuietFeed only receives state words from it. Pure, so the validation is covered by tests.
enum FacebookReels {
    /// The visible reel's playback position for QuietFeed's glass controls. Invalid values are rejected.
    struct Snapshot: Equatable {
        let time: Double
        let duration: Double
        let paused: Bool
        let muted: Bool

        init(time: Double, duration: Double, paused: Bool, muted: Bool) {
            self.time = time; self.duration = duration; self.paused = paused; self.muted = muted
        }

        init?(_ body: [String: Any]?) {
            guard let body, let time = (body["time"] as? NSNumber)?.doubleValue,
                  let duration = (body["duration"] as? NSNumber)?.doubleValue,
                  let paused = body["paused"] as? Bool, let muted = body["muted"] as? Bool,
                  time.isFinite, duration.isFinite, time >= 0, duration >= 0, duration < 86_400 else { return nil }
            self.init(time: min(time, duration > 0 ? duration : time), duration: duration, paused: paused, muted: muted)
        }

        /// 0…1, or 0 while the length is unknown.
        var progress: Double { duration > 0 ? min(max(time / duration, 0), 1) : 0 }
        /// Skipping ±10 s only helps on reels long enough to need it.
        var offersSkip: Bool { duration >= 30 }

        static func clock(_ seconds: Double) -> String {
            let total = Int(max(seconds, 0).rounded(.down))
            return total >= 3600
                ? String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
                : String(format: "%d:%02d", total / 60, total % 60)
        }
    }

    enum PlaybackState: String, Equatable, Sendable {
        case idle, playing, paused, buffering, stalled, error, offline
    }

    struct Status: Equatable, Sendable {
        var state: PlaybackState
        var muted: Bool

        /// States QuietFeed explains with a Retry (or offline) banner over the reel.
        var needsAttention: Bool { [.stalled, .error, .offline].contains(state) }
    }

    enum Report: Equatable, Sendable {
        case status(Status)
        /// The person left Reels; the coordinator removed everything it installed.
        case left
        /// Facebook marked its own Like button after a double tap.
        case liked
        /// A single tap on the reel (not on Facebook's controls): QuietFeed shows its playback controls briefly.
        case tapped
    }

    /// Where Back goes from Reels: the most recent history entry that is not a reel, so the per-reel entries
    /// Facebook may add while swiping are skipped. Nil means no earlier Facebook screen (open Facebook Home).
    /// `backList` is oldest first, as `WKBackForwardList.backList` is.
    static func exitIndex(in backList: [URL]) -> Int? {
        backList.lastIndex { url in
            guard url.scheme == "https", let host = url.host?.lowercased(),
                  host == "facebook.com" || host.hasSuffix(".facebook.com") else { return false }
            return !isReelPage(url)
        }
    }

    /// Keys a report may carry. Anything else (content, links, account data) means the message is rejected.
    static let allowedKeys: Set<String> = ["type", "active", "state", "muted", "event"]

    static func report(from body: [String: Any]) -> Report? {
        guard body["type"] as? String == "facebookReels", Set(body.keys).isSubset(of: allowedKeys),
              let active = body["active"] as? Bool else { return nil }
        guard active else { return .left }
        if let event = body["event"] as? String {
            switch event {
            case "liked": return .liked
            case "tapped": return .tapped
            default: return nil
            }
        }
        guard let raw = body["state"] as? String, let state = PlaybackState(rawValue: raw) else { return nil }
        return .status(Status(state: state, muted: body["muted"] as? Bool ?? false))
    }

    /// A Facebook reel address (`/reel/<id>`, `/reels/…`) on a Facebook host over HTTPS.
    static func isReelPage(_ url: URL?) -> Bool {
        guard url?.scheme == "https", let host = url?.host?.lowercased(),
              host == "facebook.com" || host.hasSuffix(".facebook.com") else { return false }
        let path = url?.path.lowercased() ?? ""
        return path == "/reel" || path == "/reels" || path.hasPrefix("/reel/") || path.hasPrefix("/reels/")
    }
}

enum PlatformTabs {
    struct Tab: Equatable {
        let id: String
        let title: String
        let symbol: String
        let url: URL
        /// Paths that belong to this tab's section; the home tab also owns "/".
        var pathPrefixes: [String] = []
        /// Checked in a signed-in WebView on a device. Unverified tabs are candidates only.
        var isVerified = true
    }

    /// Facebook destinations recognized in the provider's own navigation row.
    /// These stay separate from `Tab` because the document script needs only JSON-safe route metadata.
    nonisolated struct FacebookDestination: Encodable, Sendable {
        let id: String
        let title: String
        let symbol: String
        let paths: [String]
        /// The short label under the tab icon when it differs from the title (Notifications shows "Alerts").
        var tabTitle: String? = nil

        var footerTitle: String { tabTitle ?? title }
    }

    /// Every Facebook destination QuietFeed can open. Each is pressed through Facebook's own link when the page
    /// shows one (keeping its in-page routing and Back history), otherwise opened in place at its first path.
    /// Reels is the "Video" tab: Facebook's mobile website sends `/watch` to Reels. Profile is the signed-in
    /// person's own (`/profile.php`; Facebook rejects `/me/`).
    nonisolated static let facebookDestinations = [
        FacebookDestination(id: "home", title: "Home", symbol: "house", paths: ["/", "/home.php"]),
        FacebookDestination(id: "reels", title: "Reels", symbol: "play.rectangle", paths: ["/reel", "/reels"]),
        FacebookDestination(id: "watch", title: "Video", symbol: "play.tv", paths: ["/watch"]),
        FacebookDestination(id: "friends", title: "Friends", symbol: "person.2", paths: ["/friends", "/friends/requests"]),
        FacebookDestination(id: "groups", title: "Groups", symbol: "person.3", paths: ["/groups", "/groups/feed"]),
        FacebookDestination(id: "marketplace", title: "Marketplace", symbol: "storefront", paths: ["/marketplace"]),
        FacebookDestination(id: "notifications", title: "Notifications", symbol: "bell", paths: ["/notifications", "/notifications.php"], tabTitle: "Alerts"),
        FacebookDestination(id: "messages", title: "Messenger", symbol: "message", paths: ["/messages", "/messages/t"]),
        FacebookDestination(id: "profile", title: "Profile", symbol: "person.crop.circle", paths: ["/profile.php", "/me"]),
        FacebookDestination(id: "saved", title: "Saved", symbol: "bookmark", paths: ["/saved"]),
        FacebookDestination(id: "pages", title: "Pages", symbol: "flag", paths: ["/pages"]),
        FacebookDestination(id: "events", title: "Events", symbol: "calendar", paths: ["/events"]),
        FacebookDestination(id: "settings", title: "Settings & Privacy", symbol: "gearshape", paths: ["/settings"]),
        FacebookDestination(id: "menu", title: "Menu", symbol: "line.3.horizontal", paths: ["/bookmarks", "/menu"])
    ]

    /// Destinations the person can pin to the footer. Not pinnable:
    /// - Messenger: Facebook's mobile website shows only "Switch Over to Messenger" (simulator, 2026-12-17), so it
    ///   opens an explained Messenger app handoff from More.
    /// - Video (`/watch`): Facebook's mobile website sends it to Reels, which is the Video tab.
    /// - Settings & Privacy and Facebook's Menu: account areas, always in More.
    static let facebookPinnableIDs = ["home", "reels", "friends", "groups", "marketplace", "notifications",
                                      "profile", "saved", "pages", "events"]
    /// The reference design's bar: Home, Reels, Friends, Groups, then More. Notifications live in the header's
    /// bell. Applies only while the person has no saved choice; a stored order is never rewritten.
    static let facebookDefaultFooterIDs = ["home", "reels", "friends", "groups"]
    /// Four pinned tabs plus More keeps labelled tabs readable on the narrowest iPhone.
    static let facebookMaxPinnedTabs = 4
    static let facebookFooterDefaultsKey = "facebookFooterTabs"
    /// The order of the More sheet (destinations not pinned appear in this order).
    static let facebookMoreOrder = ["groups", "marketplace", "messages", "saved", "pages", "events",
                                    "profile", "home", "reels", "friends", "notifications", "settings"]

    /// The pinned tabs from the stored comma-separated choice: known, unique, at most four, in the chosen order.
    /// An empty or unreadable choice falls back to the default.
    static func facebookFooterIDs(stored: String?) -> [String] {
        var seen = Set<String>()
        let ids = (stored ?? "").split(separator: ",").map(String.init)
            .filter { facebookPinnableIDs.contains($0) && seen.insert($0).inserted }
        let chosen = Array(ids.prefix(facebookMaxPinnedTabs))
        return chosen.isEmpty ? facebookDefaultFooterIDs : chosen
    }

    /// Apply one edit to the latest preference. A stale replacement never evicts a different tab.
    static func facebookPin(_ id: String, replacing oldID: String? = nil, stored: String) -> String {
        var ids = facebookFooterIDs(stored: stored)
        guard facebookPinnableIDs.contains(id), !ids.contains(id) else { return stored }
        if let oldID {
            guard let index = ids.firstIndex(of: oldID) else { return stored }
            ids[index] = id
        } else {
            guard ids.count < facebookMaxPinnedTabs else { return stored }
            ids.append(id)
        }
        return ids.joined(separator: ",")
    }

    static func facebookUnpin(_ id: String, stored: String) -> String {
        var ids = facebookFooterIDs(stored: stored)
        guard ids.count > 1, let index = ids.firstIndex(of: id) else { return stored }
        ids.remove(at: index)
        return ids.joined(separator: ",")
    }

    /// Unread counts are shown only where Facebook's own tab reports them; Home's "new posts" count is not
    /// an unread state, so it is never badged.
    nonisolated static let facebookBadgeIDs: Set<String> = ["friends", "groups", "marketplace", "notifications", "messages", "events", "menu"]

    /// Watch and Reels share the Video tab. Keep their actual route IDs for player and Back handling.
    static func facebookFooterSelection(for destination: String?) -> String? {
        destination == "watch" ? "reels" : destination
    }

    /// The glass filter chips under the Groups header (the reference design's Feed, Your groups, Discover).
    /// Each presses Facebook's own control for that view when the page shows one (`FacebookChrome.js`
    /// `groupsFilter`), otherwise opens its path in place.
    struct FacebookGroupsFilter: Equatable {
        let id: String
        let title: String
        let path: String
    }

    static let facebookGroupsFilters = [
        FacebookGroupsFilter(id: "feed", title: "Feed", path: "/groups/feed"),
        FacebookGroupsFilter(id: "joins", title: "Your groups", path: "/groups/joins"),
        FacebookGroupsFilter(id: "discover", title: "Discover", path: "/groups/discover")
    ]

    /// The chips shown on a Groups page; nil elsewhere (Friends now has its own tab and no segment).
    static func facebookGroupsFilters(for activeID: String?) -> [FacebookGroupsFilter]? {
        activeID == "groups" ? facebookGroupsFilters : nil
    }

    /// The selected chip for a Groups address: Your groups and Discover by their paths, otherwise Feed on the
    /// Groups root and feed, and nothing inside an individual group or post.
    static func facebookGroupsFilterID(for url: URL?) -> String? {
        guard let url, url.scheme == "https", let host = url.host,
              ["facebook.com", "m.facebook.com", "www.facebook.com"].contains(host) else { return nil }
        let path = "/" + url.path.split(separator: "/").joined(separator: "/")
        if let match = facebookGroupsFilters.first(where: { path == $0.path || path.hasPrefix($0.path + "/") }) {
            return match.id
        }
        return path == "/groups" ? "feed" : nil
    }

    static func facebookGroupsFilterURL(_ id: String, currentURL: URL?) -> URL? {
        guard let filter = facebookGroupsFilters.first(where: { $0.id == id }) else { return nil }
        let hosts = ["facebook.com", "m.facebook.com", "www.facebook.com"]
        let host = currentURL?.host.flatMap { hosts.contains($0) ? $0 : nil } ?? "m.facebook.com"
        return URL(string: "https://\(host)\(filter.path)/")
    }

    /// The short badge text: the count, or "99+".
    static func facebookBadgeText(_ count: Int) -> String? {
        guard count > 0 else { return nil }
        return count > 99 ? "99+" : String(count)
    }

    /// The header title for the current page: the destination's name, "Search" on Facebook's search pages,
    /// nothing on Home (the header shows Facebook's name there) or on pages QuietFeed doesn't recognize.
    static func facebookHeaderTitle(for url: URL?, profilePath: String? = nil) -> String? {
        guard url?.scheme == "https", let host = url?.host,
              ["facebook.com", "m.facebook.com", "www.facebook.com"].contains(host) else { return nil }
        if let path = url?.path, path == "/search" || path.hasPrefix("/search/") { return "Search" }
        guard let id = activeFacebookDestinationID(for: url, profilePath: profilePath), id != "home" else { return nil }
        return facebookDestinations.first { $0.id == id }?.title
    }

    /// The destination's first path on the current Facebook host (m.facebook.com when unknown).
    static func facebookURL(for destination: FacebookDestination, currentURL: URL?) -> URL? {
        let hosts = ["facebook.com", "m.facebook.com", "www.facebook.com"]
        let host = currentURL?.host.flatMap { hosts.contains($0) ? $0 : nil } ?? "m.facebook.com"
        guard let path = destination.paths.first else { return nil }
        // A page file (`/profile.php`) takes no trailing slash; Facebook reports a broken link for one.
        let suffix = path == "/" || path.hasSuffix(".php") ? "" : "/"
        return URL(string: "https://\(host)\(path)\(suffix)")
    }

    /// `profilePath`: where the person's own profile landed after QuietFeed opened it (Facebook moves
    /// `/profile.php` to the person's profile address). Held in memory only by `WebModel`.
    static func activeFacebookDestinationID(for url: URL?, profilePath: String? = nil) -> String? {
        guard url?.scheme == "https", let host = url?.host,
              ["facebook.com", "m.facebook.com", "www.facebook.com"].contains(host) else { return nil }
        let path = "/" + (url?.path.split(separator: "/").joined(separator: "/") ?? "")
        if let profilePath, path != "/", path == profilePath { return "profile" }
        return facebookDestinations.first { destination in
            destination.paths.contains { prefix in
                prefix == path || (prefix != "/" && path.hasPrefix(prefix + "/"))
            }
        }?.id
    }

    /// Instagram's iOS app tab bar, pressed through Instagram's own bottom links (QF-SOCIAL-055).
    /// Profile has no fixed route (it is the person's username), so it appears only when the page's link is found.
    static let instagramDestinations = [
        FacebookDestination(id: "home", title: "Home", symbol: "house.fill", paths: ["/"]),
        FacebookDestination(id: "explore", title: "Search", symbol: "magnifyingglass", paths: ["/explore"]),
        FacebookDestination(id: "reels", title: "Reels", symbol: "play.rectangle.on.rectangle", paths: ["/reels", "/reel"]),
        FacebookDestination(id: "direct", title: "Messages", symbol: "paperplane", paths: ["/direct/inbox", "/direct"]),
        FacebookDestination(id: "profile", title: "Profile", symbol: "person.crop.circle", paths: [])
    ]

    static func instagramURL(for destination: FacebookDestination) -> URL? {
        guard let path = destination.paths.first else { return nil }
        return URL(string: "https://www.instagram.com\(path == "/" ? "/" : path + "/")")
    }

    static func activeInstagramDestinationID(for url: URL?) -> String? {
        guard url?.scheme == "https", let host = url?.host, ["instagram.com", "www.instagram.com"].contains(host) else { return nil }
        let path = "/" + (url?.path.split(separator: "/").joined(separator: "/") ?? "")
        return instagramDestinations.first { destination in
            destination.paths.contains { prefix in prefix == path || (prefix != "/" && path.hasPrefix(prefix + "/")) }
        }?.id
    }

    /// Keep the header fixed and suppress outer bounce on full-height feeds.
    /// YouTube still owns vertical swipes, timeline touches and comment scrolling.
    static func holdsVideoStill(platformID: String, url: URL?) -> Bool {
        if isVideoPage(platformID: platformID, url: url) { return true }
        guard platformID == "youtube", let url, url.scheme == "https",
              let host = url.host?.lowercased(), ["m.youtube.com", "www.youtube.com", "youtube.com"].contains(host),
              url.user == nil, url.password == nil, url.port == nil || url.port == 443 else { return false }
        return url.path.wholeMatch(of: #/\/shorts(?:\/[A-Za-z0-9_-]+)?\/?/#) != nil
    }

    /// Standard YouTube watch pages retain vertical bounce while locking sideways movement.
    static func locksSidewaysPanning(platformID: String, url: URL?) -> Bool {
        if holdsVideoStill(platformID: platformID, url: url) { return true }
        guard platformID == "youtube", url?.scheme == "https",
              let host = url?.host?.lowercased(), host == "m.youtube.com" || host == "www.youtube.com" else { return false }
        let path = url?.path ?? ""
        return path == "/watch" || path.hasPrefix("/shorts/")
    }

    /// The YouTube watch page (single videos and playlists). In landscape its 16:9 player is taller than the
    /// space below the header, so QuietFeed fits the page to the player there instead of resizing YouTube's.
    static func isYouTubeWatchPage(platformID: String, url: URL?) -> Bool {
        guard platformID == "youtube", url?.scheme == "https",
              let host = url?.host?.lowercased(), host == "m.youtube.com" || host == "www.youtube.com" else { return false }
        return url?.path == "/watch"
    }

    /// Player height a playlist gives up so it ends where YouTube's fixed "Next" bar starts. Fitted to the header
    /// alone, the player overlapped the bar by 24 pt (iPhone 18 Pro simulator, landscape). With an 8 pt margin a
    /// clipped line of the page showed in the gap, so the player meets the bar exactly.
    static let youTubePlaylistBarReserve: CGFloat = 24

    /// A watch URL that plays a playlist or Mix (`list=`), which shows YouTube's playlist bar and panel.
    static func isYouTubePlaylist(url: URL?) -> Bool {
        url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
            .queryItems?.contains { $0.name == "list" && !($0.value ?? "").isEmpty } ?? false
    }

    /// The page width at which a full-width 16:9 player fits the height left below the header, and above
    /// the playlist bar on a playlist.
    static func youTubeLandscapeWatchWidth(available: CGSize, headerHeight: CGFloat, url: URL?) -> CGFloat {
        let reserve = isYouTubePlaylist(url: url) ? youTubePlaylistBarReserve : 0
        return min(available.width, max(0, available.height - headerHeight - reserve) * 16 / 9)
    }

    /// YouTube and YouTube Music keep the Dec 11 (`ad6a156`) chrome: auto-hiding bars, no full-screen video
    /// mode, 48 pt header and the larger footer. The later QF-SOCIAL-073…077 changes were reverted for them.
    static func usesClassicYouTubeChrome(_ platformID: String) -> Bool {
        platformID == "youtube" || platformID == "youtube_music"
    }

    /// Every provider that can present video in QuietFeed. The playback registry owns streaming services;
    /// social video is added here because those providers intentionally remain outside the streaming set.
    static func isVideoProvider(_ platformID: String) -> Bool {
        WebModel.videoPlatformIDs.contains(platformID)
            || ["instagram", "facebook", "tiktok"].contains(platformID)
    }

    /// A provider page becomes a full-screen video surface after its media bridge has found playback.
    /// Loading a video provider's home/catalog page alone is not enough to hide its navigation.
    /// Providers whose player pages have their own addresses are recognised by address only
    /// (`holdsVideoStill`): social feeds autoplay videos inline, and YouTube keeps playing in its mini player
    /// on Home. Playback there never means a full-screen player; otherwise the feed or Home lost its header and
    /// footer after leaving a video (simulator, QF-SOCIAL-075/076).
    /// YouTube Music plays audio and video in the same page and never becomes a full-screen player.
    static let addressDetectedVideoProviders: Set<String> = ["instagram", "facebook", "tiktok", "youtube", "youtube_music"]

    static func hasActiveVideo(platformID: String, snapshot: PlaybackSnapshot) -> Bool {
        guard isVideoProvider(platformID), !addressDetectedVideoProviders.contains(platformID),
              snapshot.platformID == platformID else { return false }
        switch snapshot.phase {
        case .ready, .playing, .paused, .buffering, .seeking, .interrupted, .completed:
            return true
        case .idle, .loading, .failed:
            return false
        }
    }

    static func isVideoPage(platformID: String, url: URL?) -> Bool {
        guard url?.scheme == "https", let host = url?.host?.lowercased() else { return false }
        let path = url?.path.lowercased() ?? ""
        switch platformID {
        case "tiktok":
            return host == "tiktok.com" || host.hasSuffix(".tiktok.com")
        case "facebook":
            guard host == "facebook.com" || host.hasSuffix(".facebook.com") else { return false }
            if path.hasPrefix("/reel/") || path.hasPrefix("/reels/") || path == "/reel" || path == "/reels" { return true }
            // A single video opened from the Video tab (the Video feed itself keeps the footer).
            if path.contains("/videos/") || path == "/video.php" { return true }
            let hasVideoID = url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?
                .queryItems?.contains { $0.name == "v" && !($0.value ?? "").isEmpty } ?? false
            return (path == "/watch" || path == "/watch/") && hasVideoID
        case "instagram":
            return (host == "instagram.com" || host.hasSuffix(".instagram.com"))
                && (path.hasPrefix("/reels/") || path.hasPrefix("/reel/") || path == "/reels")
        default:
            return false
        }
    }

    static func tabs(for platformID: String, includeCandidates: Bool = false) -> [Tab] {
        allTabs(for: platformID).filter { includeCandidates || $0.isVerified }
    }

    /// QuietFeed's own footer actions, for providers without verified tabs (owner choice, 2026-12-27).
    /// Each works on any site without a provider route: the start page, QuietFeed's search panel,
    /// Save to the Saved Library, and Filters.
    enum FooterAction: String, CaseIterable, Identifiable {
        case home, search, save, filters
        var id: String { rawValue }
        var title: String {
            switch self {
            case .home: "Home"
            case .search: "Search"
            case .save: "Save"
            case .filters: "Filters"
            }
        }
        var symbol: String {
            switch self {
            case .home: "house"
            case .search: "magnifyingglass"
            case .save: "bookmark"
            case .filters: "slider.horizontal.3"
            }
        }
    }

    /// Whether `url` is the provider's start page (`base`), ignoring a trailing slash and the query.
    static func isStartPage(_ url: URL?, base: URL) -> Bool {
        guard let url, url.host()?.lowercased() == base.host()?.lowercased() else { return false }
        func trimmed(_ path: String) -> String { path.hasSuffix("/") ? String(path.dropLast()) : path }
        return trimmed(url.path()) == trimmed(base.path())
    }

    /// Social providers navigate inside the current page, keeping its account, session and Back history.
    /// YouTube and YouTube Music keep their existing behavior (a fresh page through the session).
    static func navigatesInPlace(_ platformID: String) -> Bool {
        !["youtube", "youtube_music"].contains(platformID)
    }

    private static func allTabs(for platformID: String) -> [Tab] {
        switch platformID {
        case "youtube":
            return [
                tab("home", "Home", "house.fill", "https://m.youtube.com/"),
                tab("subscriptions", "Subscriptions", "play.square.stack", "https://m.youtube.com/feed/subscriptions",
                    ["/feed/subscriptions"]),
                tab("library", "Library", "books.vertical", "https://m.youtube.com/feed/you", ["/feed/you", "/feed/library"])
            ]
        case "youtube_music":
            return [
                tab("home", "Home", "house.fill", "https://music.youtube.com/"),
                tab("explore", "Explore", "safari", "https://music.youtube.com/explore", ["/explore"]),
                tab("library", "Library", "music.note.list", "https://music.youtube.com/library", ["/library"])
            ]
        // Candidates (QF-SOCIAL-010): long-standing mobile-site routes, unverified while signed in.
        case "facebook":
            return [
                candidate("home", "Feed", "house.fill", "https://m.facebook.com/", ["/home.php"]),
                candidate("watch", "Watch", "play.rectangle", "https://m.facebook.com/watch/", ["/watch", "/reel"]),
                candidate("notifications", "Notifications", "bell", "https://m.facebook.com/notifications/", ["/notifications"]),
                candidate("menu", "Menu", "line.3.horizontal", "https://m.facebook.com/bookmarks/", ["/bookmarks"])
            ]
        case "x":
            return [
                candidate("home", "Home", "house.fill", "https://x.com/home", ["/home"]),
                candidate("explore", "Search", "magnifyingglass", "https://x.com/explore", ["/explore", "/search"]),
                candidate("notifications", "Notifications", "bell", "https://x.com/notifications", ["/notifications"]),
                candidate("messages", "Messages", "envelope", "https://x.com/messages", ["/messages"])
            ]
        case "reddit":
            return [
                candidate("home", "Home", "house.fill", "https://www.reddit.com/"),
                candidate("popular", "Popular", "flame", "https://www.reddit.com/r/popular/", ["/r/popular"]),
                candidate("notifications", "Inbox", "bell", "https://www.reddit.com/notifications", ["/notifications", "/message"])
            ]
        case "threads":
            return [
                candidate("home", "Home", "house.fill", "https://www.threads.com/"),
                candidate("search", "Search", "magnifyingglass", "https://www.threads.com/search", ["/search"]),
                candidate("activity", "Activity", "heart", "https://www.threads.com/activity", ["/activity"])
            ]
        case "linkedin":
            return [
                candidate("home", "Home", "house.fill", "https://www.linkedin.com/feed/", ["/feed"]),
                candidate("network", "Network", "person.2", "https://www.linkedin.com/mynetwork/", ["/mynetwork"]),
                candidate("jobs", "Jobs", "briefcase", "https://www.linkedin.com/jobs/", ["/jobs", "/my-items/saved-jobs"]),
                candidate("notifications", "Notifications", "bell", "https://www.linkedin.com/notifications/", ["/notifications"])
            ]
        // TikTok, Instagram, streaming and music providers keep their own navigation; no QuietFeed footer.
        default:
            return []
        }
    }

    /// The tab whose section the page is in, or nil for pages outside all of them (a video, a search).
    static func activeTabID(for platformID: String, url: URL?, includeCandidates: Bool = false) -> String? {
        let tabs = tabs(for: platformID, includeCandidates: includeCandidates)
        guard let path = url?.path, !tabs.isEmpty else { return nil }
        if path.isEmpty || path == "/" { return tabs.first { $0.id == "home" }?.id }
        return tabs.first { tab in tab.pathPrefixes.contains { path.hasPrefix($0) } }?.id
    }

    private static func tab(_ id: String, _ title: String, _ symbol: String, _ url: String,
                            _ prefixes: [String] = []) -> Tab {
        Tab(id: id, title: title, symbol: symbol, url: URL(string: url)!, pathPrefixes: prefixes)
    }

    private static func candidate(_ id: String, _ title: String, _ symbol: String, _ url: String,
                                  _ prefixes: [String] = []) -> Tab {
        Tab(id: id, title: title, symbol: symbol, url: URL(string: url)!, pathPrefixes: prefixes, isVerified: false)
    }
}

/// Where the account panel's Sign In goes (QF-OBSIDIAN-SKIN-005). YouTube's signed-out header pill is
/// hidden by the skin, so Sign In opens YouTube's own sign-in route, which hands off to Google's page.
/// YouTube Music's own Sign in control is pressed from the capsule's profile button, so it has no override.
enum ProviderSignInRoute {
    static func url(for platformID: String) -> URL? {
        switch platformID {
        case "youtube": return URL(string: "https://m.youtube.com/signin")
        // The providers' own sign-in pages (QF-AUTH-BROWSER-001); elsewhere sign-in starts from home.
        case "netflix": return URL(string: "https://www.netflix.com/login")
        case "instagram": return URL(string: "https://www.instagram.com/accounts/login/")
        case "facebook": return URL(string: "https://m.facebook.com/login/")
        case "x": return URL(string: "https://x.com/i/flow/login")
        case "reddit": return URL(string: "https://www.reddit.com/login/")
        case "threads": return URL(string: "https://www.threads.com/login")
        case "tiktok": return URL(string: "https://www.tiktok.com/login")
        case "linkedin": return URL(string: "https://www.linkedin.com/login")
        case "spotify": return URL(string: "https://accounts.spotify.com/login")
        default: return nil
        }
    }
}

/// One of the provider's own header controls, pressed from QuietFeed's capsule while the provider's
/// top bar is hidden (QF-UNIFIED-HEADER-010). Each maps to fixed selectors in `WebModel`; nothing is read back.
enum ProviderHeaderControl: String, CaseIterable {
    /// YouTube: the top bar's ⋮ (or the signed-in avatar) sheet. YouTube Music: the ☰ guide.
    case menu
    /// YouTube Music's ⋮ menu (settings, help, terms).
    case moreMenu
    /// The provider's own profile control: Sign in while signed out, the account menu once signed in
    /// (YouTube Music's settings button; YouTube's top-bar avatar or ⋮).
    case profile
    /// The provider's own search control, when it must be pressed rather than opened through a route.
    case search
    /// Instagram's account selector chevron.
    case accountMenu
    /// The provider's own create/new-post control.
    case create
    /// The provider's own activity or notifications control.
    case activity

    /// How the control is offered in page actions. Plain labels; no provider data.
    func menuItem(platformName: String) -> (title: String, subtitle: String, symbol: String) {
        switch self {
        case .menu where platformName == "YouTube":
            return ("YouTube Menu", "Sign in, settings, your data, and help", "line.3.horizontal.circle")
        case .menu:
            return ("\(platformName) Menu", "The page's own navigation drawer", "sidebar.left")
        case .moreMenu:
            return ("\(platformName) Options", "The page's own settings, help, and terms", "ellipsis")
        case .profile:
            return ("\(platformName) Account", "Sign in or manage the account on the page", "person.crop.circle")
        case .search:
            return ("Search \(platformName)", "The page's own search control", "magnifyingglass")
        case .accountMenu:
            return ("\(platformName) Accounts", "Switch or manage the account on the page", "chevron.down")
        case .create:
            return ("Create on \(platformName)", "Opens the page's own create control", "plus")
        case .activity:
            return ("\(platformName) Activity", "Opens activity and notifications on the page", "heart")
        }
    }
}

/// How the shared floating capsule (`WebTopBar`) is configured for a platform (QF-UNIFIED-HEADER-010,
/// QF-GLOBAL-SKIN-004). Every platform, including ones added later, gets the default: the platform's
/// symbol, Search where a verified route exists, page actions (with the account panel), and Close.
struct PlatformHeaderStyle: Equatable {
    /// No local account label or status line beside the symbol (the provider's name may still show as
    /// its wordmark; see `showsWordmark`).
    var logoOnly = true
    /// The provider's name beside its symbol, Sapphire style. Never an account name or status.
    var showsWordmark = true
    /// Sapphire header treatment. Provider pages use the integrated bar consistently.
    var treatment: Treatment = .integrated

    enum Treatment: Equatable { case floating, integrated }

    /// QuietFeed's local account avatar and status dot. Off everywhere: the account panel opens from page actions.
    var showsLocalAvatar = false
    /// A Search button in the capsule, before page actions.
    var showsSearch = false
    /// The provider's own profile control, placed just before Close.
    var showsProviderProfile = false
    /// Verified live website controls moved directly into the shared capsule.
    var inlineControls: [ProviderHeaderControl] = []
    /// The provider's top bar is hidden by the skin, so its menus are offered in page actions instead.
    var providerMenus: [ProviderHeaderControl] = []

    static func forPlatform(_ id: String) -> PlatformHeaderStyle {
        baseStyle(id)
    }

    private static func baseStyle(_ id: String) -> PlatformHeaderStyle {
        switch id {
        case "youtube":
            // Same capsule as YouTube Music: symbol, Search, the provider's own profile control, Close.
            // YouTube's account control is its top bar's avatar (⋮ signed out), so it is the profile
            // button rather than a separate page-actions entry.
            return PlatformHeaderStyle(logoOnly: true, showsLocalAvatar: false, showsSearch: true,
                                       showsProviderProfile: true, providerMenus: [])
        case "youtube_music":
            return PlatformHeaderStyle(logoOnly: true, showsLocalAvatar: false, showsSearch: true,
                                       showsProviderProfile: true, providerMenus: [.menu, .moreMenu])
        case "reddit":
            return PlatformHeaderStyle(logoOnly: true, showsLocalAvatar: false, showsSearch: true,
                                       showsProviderProfile: false, inlineControls: [.menu])
        case "instagram":
            return PlatformHeaderStyle(logoOnly: true, showsLocalAvatar: false, showsSearch: false,
                                       showsProviderProfile: false, inlineControls: [.accountMenu, .create, .activity])
        default:
            return PlatformHeaderStyle(showsSearch: id == "spotify" || PlatformSearchRoute.supports(id))
        }
    }
}
