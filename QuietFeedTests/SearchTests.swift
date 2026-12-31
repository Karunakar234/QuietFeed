import Foundation
import SwiftUI
import Testing
#if canImport(UIKit)
import UIKit
#endif
@testable import QuietFeed

@MainActor
@Suite struct LocalSearchTests {
    private let platforms = BundledRuleProvider.loadNow().platforms
    private let store = RuleStore(provider: BundledRuleProvider(), preloaded: BundledRuleProvider.loadNow())

    @Test func queuePicksRequireEvidenceAndRespectPageOrderOnTies() throws {
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=abcdef12345"))
        func card(_ id: String, _ title: String, _ channel: String = "") -> WebModel.QueueCard {
            WebModel.QueueCard(id: id, title: title, url: url, channel: channel)
        }
        let seed = card("queued", "Official video Mountain biking", "Café")
        let cards = [seed, card("weak", "Official video Mountain hikes"),
                     card("topic", "Mountain biking basics"), card("creator", "New trails", "CAFE"),
                     card("tie", "Biking the mountain"), card("known", "Weekend", "Cafe")]
        let known = LocalSearch.YouTubeMatch(id: "known", title: "Weekend", creator: "Cafe",
            url: url, saved: true, resume: nil, terms: [])
        let picks = LocalSearch.queuePicks(cards: cards, queue: [seed], library: [known])
        #expect(picks.map { $0.id } == ["creator", "topic", "tie"])
        #expect(picks.first?.reason == "Channel in your queue")
        #expect(LocalSearch.queuePicks(cards: cards, queue: [], library: []).isEmpty)
        let saved = LocalSearch.queuePicks(cards: cards, queue: [], library: [known])
        #expect(saved.first?.reason == "Channel in Watch Later")
    }

    @Test func findsFiltersByTitleAndPlatformName() throws {
        let youtube = try #require(platforms.first { $0.id == "youtube" })
        let firstToggle = try #require(store.toggles(for: "youtube").first)

        let byTitle = LocalSearch.filters(matching: firstToggle.title, platforms: platforms, toggles: store.toggles(for:))
        #expect(byTitle.contains { $0.platformID == "youtube" && $0.toggle.key == firstToggle.key })

        let byPlatform = LocalSearch.filters(matching: youtube.name, platforms: [youtube], toggles: store.toggles(for:))
        #expect(byPlatform.count == store.toggles(for: "youtube").count)
    }

    @Test func blankQueriesMatchNothing() {
        #expect(LocalSearch.filters(matching: "  ", platforms: platforms, toggles: store.toggles(for:)).isEmpty)
        #expect(LocalSearch.tracks(matching: "", in: [OfflineTrack(id: UUID(), title: "Song", fileName: "a.m4a", importedAt: .now)]).isEmpty)
    }

    @Test func tracksMatchCaseAndDiacriticInsensitively() {
        let track = OfflineTrack(id: UUID(), title: "Café Morning", fileName: "a.m4a", importedAt: .now)
        #expect(LocalSearch.tracks(matching: "cafe", in: [track]) == [track])
        #expect(LocalSearch.tracks(matching: "evening", in: [track]).isEmpty)
    }

    @Test func mediaFiltersPreferReportedTypesAndHandleOlderRecords() {
        let music = LocalSearch.Scope.music
        let videos = LocalSearch.Scope.videos
        #expect(music.includes(.audio, platformID: "youtube"))
        #expect(!music.includes(.video, platformID: "youtube_music"))
        #expect(music.includes(.unknown, platformID: "youtube_music"))
        #expect(videos.includes(.video, platformID: "youtube_music"))
        #expect(!videos.includes(.unknown, platformID: "youtube_music"))
        #expect(videos.includes(.unknown, platformID: "youtube"))
        #expect(!videos.includes(.unknown, platformID: "reddit"))
    }

    @Test func savedSearchPreservesAllMatchesAndIndexesTagsAndCollections() throws {
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=sample"))
        let items = (0..<12).map { index in
            WatchLaterItem(canonicalKey: "key-\(index)", platformID: "youtube", url: url, title: "Music \(index)")
        }
        items[10].tags = ["Café"]
        let collection = SavedCollection(name: "Café Mix", sortOrder: 0)
        let membership = SavedCollectionMembership(collectionID: collection.id, itemKey: items[0].canonicalKey)
        let stale = SavedCollectionMembership(collectionID: UUID(), itemKey: items[2].canonicalKey)
        func matches(_ query: String) -> [String] {
            LocalSearch.savedVideos(matching: query, items: items, platforms: platforms, collections: [collection],
                                    memberships: [membership, stale]).map(\.canonicalKey)
        }
        #expect(matches("music") == items.map(\.canonicalKey))
        #expect(matches("cafe") == ["key-10", "key-0"])
    }

    @Test func platformAliasesFindTheExpectedProvider() throws {
        let youtube = try #require(platforms.first { $0.id == "youtube" })
        let music = try #require(platforms.first { $0.id == "youtube_music" })

        #expect(LocalSearch.platforms(matching: "yt", in: platforms).first == youtube)
        #expect(LocalSearch.platforms(matching: "yt music", in: platforms).first == music)
    }

    @Test func exactSavedTitleRanksBeforePartialMatches() throws {
        let youtube = try #require(platforms.first { $0.id == "youtube" })
        let exact = WatchLaterItem(canonicalKey: "exact", platformID: youtube.id,
                                   url: try #require(URL(string: "https://m.youtube.com/watch?v=exact")),
                                   title: "Morning Focus")
        let partial = WatchLaterItem(canonicalKey: "partial", platformID: youtube.id,
                                     url: try #require(URL(string: "https://m.youtube.com/watch?v=partial")),
                                     title: "A Morning Focus Playlist")

        let results = LocalSearch.savedVideos(matching: "Morning Focus", items: [partial, exact],
                                              platforms: platforms, collections: [], memberships: [])
        #expect(results.first === exact)
    }

    @Test func localMediaSearchMatchesCreatorsAndHistoryButNeverURLs() throws {
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=private-key"))
        let saved = WatchLaterItem(canonicalKey: "saved", platformID: "youtube", url: url, title: "Sunrise")
        saved.creatorName = "Café Studio"
        let played = PlaybackHistoryItem(canonicalKey: "played", platformID: "youtube", url: url,
                                         title: "Morning mix", position: 60, wasPlaying: false, accountID: nil)
        played.creatorName = saved.creatorName
        let results = LocalSearch.savedVideos(matching: "cafe", items: [saved], platforms: platforms,
                                              collections: [], memberships: [])
        #expect(results.first === saved)
        for term in ["cafe", "MORNING", "YouTube"] {
            let matches = LocalSearch.playback(matching: term, in: [played], platforms: platforms)
            #expect(matches.first === played)
        }
        #expect(LocalSearch.playback(matching: "private-key", in: [played], platforms: platforms).isEmpty)
        #expect(LocalSearch.playback(matching: " ", in: [played], platforms: platforms).isEmpty)
    }

    @Test func youtubeLibraryMergesSavedTagsWithOnlyTheActiveAccountsProgress() throws {
        let platform = try #require(platforms.first { $0.id == "youtube" })
        let account = UUID()
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=abc12345678"))
        let link = try #require(WatchLaterLinkValidator.validate(url, platforms: [platform]))
        let saved = WatchLaterItem(canonicalKey: link.canonicalKey, platformID: "youtube", url: url, title: "Road trip")
        saved.tags = ["Weekend"]
        saved.playbackPosition = 95
        let played = PlaybackHistoryItem(canonicalKey: link.canonicalKey, platformID: "youtube", url: url,
                                         title: "Original title", position: 47, wasPlaying: false, accountID: account)
        played.creatorName = "Café Studio"
        let other = PlaybackHistoryItem(canonicalKey: link.canonicalKey, platformID: "youtube", url: url,
                                        title: "Private title", position: 90, wasPlaying: true, accountID: UUID())
        func results(_ query: String, includeHistory: Bool = true) -> [LocalSearch.YouTubeMatch] {
            LocalSearch.youtubeVideos(matching: query, saved: [saved], history: includeHistory ? [other, played] : [],
                                      accountID: account, platform: platform)
        }
        for query in ["", "weekend cafe", "original", "road"] {
            let matches = results(query)
            #expect(matches.count == 1)
            #expect(matches.first?.title == "Road trip")
            #expect(matches.first?.resume == 47)
        }
        #expect(results("private").isEmpty)
        #expect(results("abc12345678").isEmpty)
        #expect(results("original", includeHistory: false).isEmpty)
        #expect(results("weekend", includeHistory: false).first?.resume == nil)
        played.totalDuration = 50
        #expect(results("road").first?.resume == nil)
    }

    @Test func youtubeLibraryRanksMatchesAndRejectsMismatchedLinks() throws {
        let platform = try #require(platforms.first { $0.id == "youtube" })
        let account = UUID()
        func row(_ id: String, _ title: String) throws -> PlaybackHistoryItem {
            let url = try #require(URL(string: "https://m.youtube.com/watch?v=\(id)"))
            let link = try #require(WatchLaterLinkValidator.validate(url, platforms: [platform]))
            return PlaybackHistoryItem(canonicalKey: link.canonicalKey, platformID: "youtube", url: url,
                                       title: title, position: 10, wasPlaying: true, accountID: account)
        }
        let partial = try row("a1234567890", "My mix")
        let exact = try row("b1234567890", "Mix")
        let prefix = try row("c1234567890", "Mix tape")
        let wrong = try row("d1234567890", "Mix")
        wrong.urlString = exact.urlString
        let rows = LocalSearch.youtubeVideos(matching: "mix", saved: [], history: [wrong, partial, exact, prefix],
                                             accountID: account, platform: platform)
        #expect(rows.map(\.title) == ["Mix", "Mix tape", "My mix"])
    }

    @Test func experimentalSearchIsExplicitAndRespectsEnabledPlatforms() {
        let baseline = LocalSearch.searchDestinations(for: "music", in: platforms)
        let expanded = LocalSearch.searchDestinations(for: "music", in: platforms, experimental: true)
        let additional = Set(expanded.map(\.id)).subtracting(baseline.map(\.id))
        #expect(additional == Set(PlatformSearchRoute.candidatePlatformIDs))
        #expect(additional.count == 11)
        let restricted = platforms.filter { $0.id == "tubi" }
        #expect(LocalSearch.searchDestinations(for: "..", in: restricted, experimental: true).isEmpty)
        #expect(LocalSearch.searchDestinations(for: "news", in: restricted, experimental: true).count == 1)
    }

    @Test func homeSearchOnlyOffersEnabledReleaseDestinations() throws {
        let enabled = platforms.filter { $0.id != "youtube_music" }
        let destinations = LocalSearch.searchDestinations(for: "quiet & travel", in: enabled)
        #expect(Set(destinations.map(\.id)) == Set(["youtube", "reddit", "amazon_prime"]))
        #expect(LocalSearch.searchDestinations(for: "   ", in: platforms).isEmpty)
        #expect(LocalSearch.searchDestinations(for: String(repeating: "a", count: 201), in: platforms).isEmpty)
        #expect(LocalSearch.searchDestinations(for: "music", in: platforms).contains { $0.id == "youtube_music" })
        for platform in destinations {
            let url = try #require(PlatformSearchRoute.url(for: platform.id, query: "quiet & travel"))
            #expect(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "quiet & travel")
        }
    }
}

@Suite struct PlatformSearchRouteTests {
    @Test func youtubeSearchPreservesMultilingualAndReservedCharacters() throws {
        let queries = ["తెలుగు పాటలు", "हिंदी गाने", "Café & music + live #1", "a/b?c=d"]
        for (id, host, path, key) in [
            ("youtube", "m.youtube.com", "/results", "search_query"),
            ("youtube_music", "music.youtube.com", "/search", "q")
        ] {
            for query in queries {
                let url = try #require(PlatformSearchRoute.url(for: id, query: query))
                let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
                #expect(components.scheme == "https")
                #expect(components.host == host)
                #expect(components.path == path)
                #expect(components.fragment == nil)
                #expect(components.queryItems == [URLQueryItem(name: key, value: query)])
            }
            #expect(PlatformSearchRoute.url(for: id, query: "   ") == nil)
            #expect(PlatformSearchRoute.url(for: id, query: String(repeating: "a", count: 201)) == nil)
        }
    }

    @Test func verifiedPlatformsBuildTheirSearchPages() {
        #expect(PlatformSearchRoute.url(for: "amazon_prime", query: "quiet feed")?.absoluteString
            == "https://www.primevideo.com/search/?phrase=quiet%20feed")
        #expect(PlatformSearchRoute.url(for: "youtube", query: "quiet feed")?.absoluteString
            == "https://m.youtube.com/results?search_query=quiet%20feed")
        #expect(PlatformSearchRoute.url(for: "youtube_music", query: "quiet feed")?.absoluteString
            == "https://music.youtube.com/search?q=quiet%20feed")
    }

    @Test func queryCannotEscapeTheSearchPage() throws {
        let url = try #require(PlatformSearchRoute.url(for: "amazon_prime", query: "a/b?c#d"))
        #expect(url.fragment == nil)
        #expect(url.host == "www.primevideo.com")
        #expect(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "a/b?c#d")
    }

    @Test func uncheckedPlatformsOfferNoSearch() {
        for id in ["spotify", "netflix", "hbo_max", "disney_plus", "hulu", "paramount_plus", "peacock", "instagram"] {
            #expect(PlatformSearchRoute.url(for: id, query: "quietfeed") == nil, "\(id) should not offer search")
            #expect(!PlatformSearchRoute.supports(id))
        }
        #expect(PlatformSearchRoute.supports("amazon_prime"))
        #expect(PlatformSearchRoute.supports("youtube"))
    }

    @Test func emptyAndOverlongQueriesAreRejected() {
        #expect(PlatformSearchRoute.url(for: "amazon_prime", query: "   ") == nil)
        #expect(PlatformSearchRoute.url(for: "amazon_prime", query: String(repeating: "a", count: 201)) == nil)
        #expect(PlatformSearchRoute.url(for: "amazon_prime", query: "  padded  ")?.absoluteString
            == "https://www.primevideo.com/search/?phrase=padded")
    }
}

/// QF-SEARCH-001: candidate routes exist for unverified providers but never change the default answer.
@Suite struct CandidateSearchRouteTests {
    @Test func candidatesNeverLeakIntoTheVerifiedRoutes() {
        for id in PlatformSearchRoute.candidatePlatformIDs {
            #expect(PlatformSearchRoute.url(for: id, query: "quietfeed") == nil, "\(id) stays unverified by default")
            #expect(!PlatformSearchRoute.supports(id))
            #expect(!PlatformSearchRoute.supports(id, includeCandidates: false))
            #expect(PlatformSearchRoute.supports(id, includeCandidates: true), "\(id) has a candidate route")
            #expect(PlatformHeaderStyle.forPlatform(id).showsSearch == false, "\(id) keeps website search in Page Actions")
        }
        #expect(!PlatformSearchRoute.candidatesEnabledAtLaunch, "tests never launch with -QFCandidateSearch")
    }

    @Test func candidateRoutesStayOnTheProviderHost() throws {
        let hosts: [String: String] = [
            "facebook": "m.facebook.com", "x": "x.com", "threads": "www.threads.com",
            "tiktok": "www.tiktok.com", "linkedin": "www.linkedin.com", "twitch": "www.twitch.tv",
            "netflix": "www.netflix.com", "apple_tv": "tv.apple.com", "tubi": "tubitv.com",
            "crunchyroll": "www.crunchyroll.com", "amazon_music": "music.amazon.com",
            "dailymotion": "www.dailymotion.com"
        ]
        #expect(Set(hosts.keys) == Set(PlatformSearchRoute.candidatePlatformIDs))
        for (id, host) in hosts {
            let url = try #require(PlatformSearchRoute.candidateURL(for: id, query: "a/b?c#d"))
            #expect(url.scheme == "https" && url.host == host, "\(id)")
            #expect(url.fragment == nil, "\(id) query cannot add a fragment")
        }
        #expect(PlatformSearchRoute.candidateURL(for: "tubi", query: "a/b?c#d")?.absoluteString
            == "https://tubitv.com/search/a%2Fb%3Fc%23d")
        #expect(PlatformSearchRoute.candidateURL(for: "dailymotion", query: "quiet feed")?.absoluteString
            == "https://www.dailymotion.com/search/quiet%20feed/videos")
        #expect(PlatformSearchRoute.candidateURL(for: "threads", query: " quiet feed ")?.absoluteString
            == "https://www.threads.com/search?q=quiet%20feed")
        #expect(PlatformSearchRoute.candidateURL(for: "x", query: "quiet")?.absoluteString
            == "https://x.com/search?q=quiet&src=typed_query")
    }

    @Test func verifiedRoutesWinAndExcludedProvidersStayOff() {
        #expect(PlatformSearchRoute.url(for: "youtube", query: "q", includeCandidates: true)
            == PlatformSearchRoute.url(for: "youtube", query: "q"))
        for id in ["spotify", "hbo_max", "disney_plus", "peacock", "hulu", "paramount_plus", "instagram"] {
            #expect(!PlatformSearchRoute.supports(id, includeCandidates: true), "\(id) has no candidate")
        }
        #expect(PlatformSearchRoute.candidateURL(for: "threads", query: "   ") == nil)
        #expect(PlatformSearchRoute.candidateURL(for: "threads", query: String(repeating: "a", count: 201)) == nil)
        #expect(PlatformSearchRoute.candidateURL(for: "reddit", query: "q") == nil, "Reddit is verified, not a candidate")
    }

    @Test func candidateSearchesAreNotStoredInHistory() {
        #expect(!PlatformSearchHistory.isStorable("quietfeed", platformID: "threads"))
    }
}

@Suite struct PlatformSearchHistoryTests {
    @Test func accountsAndPlatformPrivacyAreIndependent() {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacy = PlatformSearchHistory(defaults: defaults)
        let first = PlatformSearchHistory(defaults: defaults, accountID: UUID())
        let second = PlatformSearchHistory(defaults: defaults, accountID: UUID())
        legacy.record("old", platformID: "youtube")
        first.record("one", platformID: "youtube")
        #expect(second.entries(for: "youtube").isEmpty)
        second.record("two", platformID: "youtube")
        first.clear(platformIDs: ["youtube"])
        #expect(second.entries(for: "youtube").map(\.query) == ["two"])
        defaults.set(false, forKey: PlatformSearchHistory.preferenceKey("youtube"))
        #expect(second.entries(for: "youtube").isEmpty)
        second.record("hidden", platformID: "youtube")
        second.record("other", platformID: "reddit")
        defaults.set(true, forKey: PlatformSearchHistory.preferenceKey("youtube"))
        #expect(second.entries(for: "youtube").map(\.query) == ["two"])
        legacy.clear(platformIDs: ["youtube"])
        #expect(second.entries(for: "youtube").isEmpty)
        #expect(legacy.entries(for: "youtube").isEmpty)
        #expect(second.entries(for: "reddit").count == 1)
    }

    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func suggestionsRankPrefixesAndRemoveOnlyOneProviderEntry() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        for query in ["Café walk", "Cafe music", "Quiet cafe", "Unrelated"] {
            history.record(query, platformID: "youtube", at: start)
        }
        history.record("Cafe music", platformID: "reddit", at: start)
        let recent = history.entries(for: "youtube")
        let matches = PlatformSearchHistory.suggestions(for: " CAFE ", in: recent)
        #expect(matches.map(\.query) == ["Cafe music", "Café walk", "Quiet cafe"])
        #expect(PlatformSearchHistory.suggestions(for: " ", in: recent) == recent)
        #expect(PlatformSearchHistory.suggestions(for: "unknown", in: recent).isEmpty)
        let first = try #require(matches.first)
        history.remove(first, platformID: "youtube")
        #expect(history.entries(for: "youtube").map(\.query) == ["Unrelated", "Quiet cafe", "Café walk"])
        #expect(history.entries(for: "reddit") == [first])
        history.remove(first, platformID: "reddit")
        #expect(history.entries(for: "reddit").isEmpty)
    }

    @Test func turningOffHistoryHidesOldEntriesAndRejectsNewWrites() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        history.record("old", platformID: "youtube")
        defaults.set(false, forKey: PlatformSearchHistory.enabledKey)
        #expect(history.entries(for: "youtube").isEmpty)
        history.record("private", platformID: "youtube")
        defaults.set(true, forKey: PlatformSearchHistory.enabledKey)
        #expect(history.entries(for: "youtube").map(\.query) == ["old"])
        defaults.set(false, forKey: PlatformSearchHistory.enabledKey)
        history.clear(platformIDs: ["youtube"])
        defaults.set(true, forKey: PlatformSearchHistory.enabledKey)
        #expect(history.entries(for: "youtube").isEmpty)
    }

    @Test func recordsNewestFirstAndMovesRepeatsToTheFront() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        history.record("first", platformID: "youtube", at: start)
        history.record("second", platformID: "youtube", at: start.addingTimeInterval(1))
        history.record("FIRST", platformID: "youtube", at: start.addingTimeInterval(2))
        let queries = history.entries(for: "youtube").map(\.query)
        #expect(queries == ["FIRST", "second"])
        #expect(history.entries(for: "youtube").first?.searchedAt == start.addingTimeInterval(2))
    }

    @Test func keepsOnlyTheMostRecentRetentionCount() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        for index in 0..<(PlatformSearchHistory.retention + 5) {
            history.record("query \(index)", platformID: "amazon_prime", at: start.addingTimeInterval(Double(index)))
        }
        let entries = history.entries(for: "amazon_prime")
        #expect(entries.count == PlatformSearchHistory.retention)
        #expect(entries.first?.query == "query \(PlatformSearchHistory.retention + 4)")
    }

    @Test func rejectsDisabledPlatformsEmptyQueriesAndURLs() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        history.record("quietfeed", platformID: "spotify")
        history.record("   ", platformID: "youtube")
        history.record("https://example.com/private", platformID: "youtube")
        #expect(history.entries(for: "spotify").isEmpty)
        #expect(history.entries(for: "youtube").isEmpty)
        #expect(defaults.data(forKey: "platformSearchHistory.spotify") == nil)
    }

    @Test func platformsAreKeptSeparatelyAndClearingIsScoped() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        history.record("alpha", platformID: "youtube")
        history.record("beta", platformID: "amazon_prime")
        history.clear(platformIDs: ["youtube"])
        #expect(history.entries(for: "youtube").isEmpty)
        #expect(history.entries(for: "amazon_prime").map(\.query) == ["beta"])
        history.clear(platformIDs: ["amazon_prime"])
        #expect(history.entries(for: "amazon_prime").isEmpty)
    }

    @Test func invalidStoredValuesAreDroppedOnRead() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let stored = [
            PlatformSearchHistoryEntry(query: "   ", searchedAt: start),
            PlatformSearchHistoryEntry(query: "https://example.com", searchedAt: start),
            PlatformSearchHistoryEntry(query: "kept", searchedAt: start)
        ]
        defaults.set(try JSONEncoder().encode(stored), forKey: "platformSearchHistory.youtube")
        #expect(PlatformSearchHistory(defaults: defaults).entries(for: "youtube").map(\.query) == ["kept"])
    }
}

/// QF-244: live provider suggestions for YouTube and YouTube Music.
@MainActor
@Suite struct ProviderSuggestionTests {
    @Test func onlyYouTubeProvidersOfferLiveSuggestions() {
        #expect(ProviderSuggestionResult.supports("youtube"))
        #expect(ProviderSuggestionResult.supports("youtube_music"))
        #expect(!ProviderSuggestionResult.supports("spotify"))
        #expect(!ProviderSuggestionResult.supports("netflix"))
    }

    @Test func parseKeepsProviderOrderAndDropsInvalidRows() {
        let reply: [String: Any] = ["status": "live", "items": [
            ["text": "  telugu   songs ", "history": true],
            ["text": "Telugu Songs"],
            ["text": "https://evil.example/x"],
            ["text": String(repeating: "a", count: 201)],
            ["text": ""],
            ["history": true],
            ["text": "తెలుగు పాటలు"]
        ]]
        #expect(ProviderSuggestionResult.parse(reply) == .live([
            ProviderSearchSuggestion(text: "telugu songs", isAccountHistory: true),
            ProviderSearchSuggestion(text: "తెలుగు పాటలు", isAccountHistory: false)
        ]))
    }

    @Test func parseMapsStatusesWithoutInventingRows() {
        #expect(ProviderSuggestionResult.parse(nil) == .unavailable)
        #expect(ProviderSuggestionResult.parse(["status": "restricted", "items": []]) == .unavailable)
        #expect(ProviderSuggestionResult.parse(["status": "stale"]) == .stale)
        #expect(ProviderSuggestionResult.parse(["status": "empty", "items": []]) == .empty)
        #expect(ProviderSuggestionResult.parse(["status": "live", "items": [["text": " "]]]) == .empty)
        let many = (0..<20).map { ["text": "q\($0)"] }
        guard case .live(let items) = ProviderSuggestionResult.parse(["status": "live", "items": many]) else {
            Issue.record("expected live"); return
        }
        #expect(items.count == 12)
    }

    @Test func highlightMatchesAnyScriptAndCase() {
        let text = "Telugu songs telugu"
        #expect(ProviderSuggestionResult.matches(of: "TELUGU", in: text).map { String(text[$0]) } == ["Telugu", "telugu"])
        let hindi = "हिंदी गाने"
        #expect(ProviderSuggestionResult.matches(of: "गाने", in: hindi).map { String(hindi[$0]) } == ["गाने"])
        #expect(ProviderSuggestionResult.matches(of: "  ", in: text).isEmpty)
        #expect(ProviderSuggestionResult.matches(of: "café", in: "Cafe live").count == 1)
    }

    /// Waits for the debounce and fetch to finish. A fixed 700 ms sleep failed under full-suite load
    /// (phase still `.loading`, 2026-12-27) while passing alone.
    private func settle(_ loader: ProviderSuggestionLoader, timeout: Duration = .seconds(5)) async throws {
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while loader.phase == .loading, clock.now < deadline {
            try await Task.sleep(for: .milliseconds(20))
        }
    }

    @Test func loaderDebouncesAndKeepsOnlyTheLatestQuery() async throws {
        let asked = Recorder<String>()
        let loader = ProviderSuggestionLoader { query in
            asked.values.append(query)
            return .live([ProviderSearchSuggestion(text: query + " x", isAccountHistory: false)])
        }
        loader.update("t", online: true)
        loader.update("te", online: true)
        loader.update(" tel ", online: true)
        #expect(loader.phase == .loading)
        try await settle(loader)
        #expect(asked.values == ["tel"])
        #expect(loader.phase == .done("tel", .live([ProviderSearchSuggestion(text: "tel x", isAccountHistory: false)])))
    }

    @Test func emptyOrUnavailableSuggestionsDoNotInvalidateDirectSearch() async throws {
        for result in [ProviderSuggestionResult.empty, .unavailable] {
            let loader = ProviderSuggestionLoader { _ in result }
            let query = "తెలుగు పాటలు"
            loader.update(query, online: true)
            try await settle(loader)
            #expect(loader.phase == .done(query, result))
            for id in ["youtube", "youtube_music"] {
                #expect(PlatformSearchRoute.url(for: id, query: query) != nil)
            }
            loader.cancel(restorePage: false)
            #expect(loader.phase == .idle)
        }
    }

    @Test func cancellationRejectsLateAutocompleteResponse() async throws {
        let loader = ProviderSuggestionLoader { query in
            try? await Task.sleep(for: .milliseconds(500))
            return .live([ProviderSearchSuggestion(text: query, isAccountHistory: false)])
        }
        loader.update("old", online: true)
        try await Task.sleep(for: .milliseconds(400))
        loader.cancel(restorePage: false)
        try await Task.sleep(for: .milliseconds(700))
        #expect(loader.phase == .idle)
    }

    @Test func loaderIgnoresStaleRepliesAndOfflineOrEmptyQueries() async throws {
        let restored = Recorder<Bool>()
        let loader = ProviderSuggestionLoader(fetch: { _ in .stale }, onCancel: { restored.values.append($0) })
        loader.update("a", online: true)
        try await Task.sleep(for: .milliseconds(600))
        #expect(loader.phase == .loading)
        loader.update("a", online: false)
        #expect(loader.phase == .idle)
        loader.update("   ", online: true)
        #expect(loader.phase == .idle)
        loader.cancel(restorePage: false)
        loader.cancel()
        #expect(restored.values == [false, true])
    }
}

@MainActor private final class Recorder<Value> {
    var values: [Value] = []
}

@Suite struct YouTubeResultFilterTests {
    @Test func durationAndDateBoundariesExcludeMissingMetadata() {
        func video(_ seconds: Int?, _ days: Int?) -> YouTubeResult {
            YouTubeResult(kind: .video, key: "a1234567890", title: "Clip", creator: "", seconds: seconds, days: days)
        }
        var filters = YouTubeResultFilters()
        #expect(filters.matches(video(nil, nil)))
        filters.length = .short
        #expect(filters.matches(video(239, nil)))
        #expect(!filters.matches(video(240, nil)))
        filters.length = .medium
        #expect(filters.matches(video(240, nil)))
        #expect(filters.matches(video(1200, nil)))
        #expect(!filters.matches(video(1201, nil)))
        filters.length = .long
        filters.age = .week
        #expect(filters.matches(video(1201, 6)))
        #expect(!filters.matches(video(1201, 7)))
        #expect(!filters.matches(video(1201, nil)))
        #expect(!filters.matches(video(nil, 5)))
        filters.kind = .channel
        #expect(!filters.matches(video(1201, 1)))
        #expect(filters.matches(YouTubeResult(kind: .channel, key: "@example", title: "Creator",
                                              creator: "", seconds: nil, days: nil)))
    }
}

@Suite struct YouTubeDiscussionTests {
    @Test func sharingKeepsOnlyVideoAndChosenTime() throws {
        let page = URL(string: "https://m.youtube.com/watch?v=a1234567890&list=abc&si=private&t=99")
        let target = try #require(YouTubeShareTarget(page))
        #expect(target.url()?.absoluteString == "https://www.youtube.com/watch?v=a1234567890")
        #expect(target.url(at: 83)?.absoluteString == "https://www.youtube.com/watch?v=a1234567890&t=83s")
        #expect(target.url(at: -1) == nil)
        #expect(YouTubeShareTarget(URL(string: "https://example.com/watch?v=a1234567890")) == nil)
        #expect(YouTubeShareTarget(URL(string: "https://m.youtube.com/watch?v=a1234567890&v=b1234567890")) == nil)
    }
}
