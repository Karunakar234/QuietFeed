import Foundation
import Testing
@testable import QuietFeed

/// Replays canned responses in order and records each request. Never touches the network.
nonisolated private final class StubTransport: DailymotionTransport, @unchecked Sendable {
    enum Reply { case status(Int, String, [String: String] = [:]), failure(Error) }
    private let lock = NSLock()
    private var replies: [Reply]
    private let route: (@Sendable (URL) -> Reply)?
    private(set) var requests: [URLRequest] = []

    init(_ replies: [Reply]) { self.replies = replies; route = nil }
    /// Answers by URL, for concurrent requests whose order is not fixed.
    init(route: @escaping @Sendable (URL) -> Reply) { replies = []; self.route = route }

    var count: Int { lock.withLock { requests.count } }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let reply: Reply = lock.withLock {
            requests.append(request)
            if let route, let url = request.url { return route(url) }
            return replies.isEmpty ? .status(500, "{}") : replies.removeFirst()
        }
        switch reply {
        case .failure(let error): throw error
        case .status(let code, let body, let headers):
            let response = HTTPURLResponse(url: request.url!, statusCode: code, httpVersion: "HTTP/2", headerFields: headers)!
            return (Data(body.utf8), response)
        }
    }
}

/// Response shapes copied from the live Data API on 2026-12-30 (titles shortened).
private let trendingBody = """
{"page":1,"limit":2,"explicit":false,"total":1000,"has_more":true,"list":[
{"id":"xc97uz6","title":"Quarterback news","channel":"sport","duration":343,"owner":"x27s84g","owner.screenname":"SportsGrid","thumbnail_480_url":"https:\\/\\/s2.dmcdn.net\\/v\\/iA_6I1hCx8BWj_6bt\\/x480","created_time":1798488665,"language":"en","views_total":10604,"mode":"vod"},
{"id":"xc9gmhy","title":"Lava fountain","channel":"news","duration":40,"thumbnail_480_url":"https:\\/\\/evil.example.com\\/x.jpg","mode":"live"},
{"id":"bad/id","title":"Malformed"}]}
"""

private func client(_ transport: StubTransport, sleeps: SleepLog = SleepLog(), now: Date = Date(timeIntervalSince1970: 0),
                    breaker: DailymotionCircuitBreaker = DailymotionCircuitBreaker()) -> DailymotionCatalogClient {
    DailymotionCatalogClient(transport: transport, breaker: breaker,
                             sleep: { await sleeps.record($0) }, now: { now }, random: { 1 })
}

private actor SleepLog {
    private(set) var waits: [TimeInterval] = []
    func record(_ wait: TimeInterval) { waits.append(wait) }
}

@Suite struct DailymotionCatalogTests {
    private func query(_ url: URL?) -> [String: String] {
        Dictionary(uniqueKeysWithValues: (URLComponents(url: url!, resolvingAgainstBaseURL: false)?.queryItems ?? [])
            .map { ($0.name, $0.value ?? "") })
    }

    @Test func requestsStayOnTheAPIHostWithBoundedParameters() throws {
        let filters = DailymotionFilters(language: "FR", country: "fr", familyFilter: true)
        let search = try #require(DailymotionRequest.url(for: .search(" quiet/feed?#x "), page: 2, limit: 10, filters: filters))
        #expect(search.scheme == "https" && search.host == "api.dailymotion.com" && search.path == "/videos")
        #expect(search.fragment == nil)
        let items = query(search)
        #expect(items["search"] == "quiet/feed?#x" && items["page"] == "2" && items["limit"] == "10")
        #expect(items["sort"] == "relevance" && items["family_filter"] == "true")
        #expect(items["languages"] == "fr" && items["country"] == "fr")
        #expect(items["fields"] == DailymotionRequest.videoFields)

        #expect(query(DailymotionRequest.url(for: .trending(categoryID: "news")))["channel"] == "news")
        #expect(DailymotionRequest.url(for: .related(videoID: "xc97uz6"))?.path == "/video/xc97uz6/related")
        #expect(query(DailymotionRequest.url(for: .related(videoID: "xc97uz6"), filters: filters))["languages"] == nil)
        #expect(DailymotionRequest.url(for: .creatorPlaylists(creatorID: "x27s84g"))?.path == "/user/x27s84g/playlists")
        #expect(DailymotionRequest.creatorURL("x27s84g")?.path == "/user/x27s84g")

        // Out-of-range paging, empty or long queries, and IDs that could leave the path are refused.
        #expect(DailymotionRequest.url(for: .trending(), page: 101) == nil)
        #expect(DailymotionRequest.url(for: .trending(), limit: 101) == nil)
        #expect(DailymotionRequest.url(for: .search("   ")) == nil)
        #expect(DailymotionRequest.url(for: .search(String(repeating: "a", count: 201))) == nil)
        for bad in ["../x", "x/related", "x?y", "", "é1"] {
            #expect(DailymotionRequest.url(for: .related(videoID: bad)) == nil, "\(bad)")
            #expect(DailymotionRequest.creatorURL(bad) == nil, "\(bad)")
        }
    }

    @Test func pagesDecodePublishedFieldsAndSkipUnsafeValues() async throws {
        let page = try await client(StubTransport([.status(200, trendingBody)])).videos(.trending(), filters: DailymotionFilters())
        #expect(page.items.map(\.id) == ["xc97uz6", "xc9gmhy"], "malformed IDs are dropped, not the page")
        #expect(page.page == 1 && page.hasMore && page.nextPage == 2)
        let first = page.items[0]
        #expect(first.title == "Quarterback news" && first.categoryID == "sport" && first.duration == 343)
        #expect(first.ownerName == "SportsGrid" && first.ownerID == "x27s84g" && first.views == 10604)
        #expect(first.thumbnailURL?.host == "s2.dmcdn.net" && !first.isLive)
        #expect(first.watchURL?.absoluteString == "https://www.dailymotion.com/video/xc97uz6")
        #expect(page.items[1].thumbnailURL == nil, "images outside dmcdn.net are not loaded")
        #expect(page.items[1].isLive && page.items[1].ownerName == nil)
    }

    @Test func paginationDropsRepeatsAndStopsAtTheAPILimit() {
        let a = DailymotionVideo(id: "a1", title: "A"), b = DailymotionVideo(id: "b1", title: "B")
        let next = DailymotionPage(page: 2, hasMore: true, items: [b, a, b])
        #expect(next.appending(to: [a]).map(\.id) == ["a1", "b1"])
        #expect(DailymotionPage<DailymotionVideo>(page: 100, hasMore: true, items: []).nextPage == nil)
        #expect(DailymotionPage<DailymotionVideo>(page: 3, hasMore: false, items: []).nextPage == nil)
    }

    @Test func transientFailuresRetryWithBackoffThenSucceed() async throws {
        let transport = StubTransport([.failure(URLError(.notConnectedToInternet)), .status(503, "{}"), .status(200, trendingBody)])
        let sleeps = SleepLog()
        let page = try await client(transport, sleeps: sleeps).videos(.trending())
        #expect(page.items.count == 2 && transport.count == 3)
        #expect(await sleeps.waits == [0.5, 1.0], "full-jitter ceilings double per attempt")
    }

    @Test func retriesAreBoundedAndPermanentErrorsAreNotRetried() async throws {
        let failing = StubTransport([.status(500, "{}"), .status(500, "{}"), .status(500, "{}"), .status(500, "{}")])
        await #expect(throws: DailymotionCatalogError.server(status: 500)) { try await client(failing).videos(.trending()) }
        #expect(failing.count == 3)

        for (status, error) in [(400, DailymotionCatalogError.invalidRequest), (403, .requiresSignIn), (404, .notFound)] {
            let transport = StubTransport([.status(status, "{\"error\":{}}")])
            await #expect(throws: error) { try await client(transport).videos(.related(videoID: "xc97uz6")) }
            #expect(transport.count == 1, "\(status) is an answer, not a transient failure")
        }
        let garbled = StubTransport([.status(200, "<html>")])
        await #expect(throws: DailymotionCatalogError.unreadableResponse) { try await client(garbled).videos(.trending()) }
    }

    @Test func rateLimitHonoursShortRetryAfterAndReportsLongOnes() async throws {
        let short = StubTransport([.status(429, "{}", ["Retry-After": "2"]), .status(200, trendingBody)])
        let sleeps = SleepLog()
        _ = try await client(short, sleeps: sleeps).videos(.trending())
        #expect(await sleeps.waits == [2])

        let long = StubTransport([.status(429, "{}", ["Retry-After": "120"])])
        await #expect(throws: DailymotionCatalogError.rateLimited(retryAfter: 120)) { try await client(long).videos(.trending()) }
        #expect(long.count == 1)
    }

    @Test func circuitBreakerOpensAfterRepeatedFailuresAndClosesAfterCooldown() async throws {
        var breaker = DailymotionCircuitBreaker(threshold: 2, cooldown: 60)
        let start = Date(timeIntervalSince1970: 1000)
        breaker.recordFailure(at: start)
        #expect(!breaker.isOpen(at: start))
        breaker.recordFailure(at: start)
        #expect(breaker.isOpen(at: start.addingTimeInterval(59)) && !breaker.isOpen(at: start.addingTimeInterval(60)))
        breaker.recordSuccess()
        #expect(breaker.consecutiveFailures == 0 && !breaker.isOpen(at: start))

        // An open breaker answers without a request.
        let transport = StubTransport([])
        let paused = client(transport, now: start, breaker: breaker.opened(at: start))
        await #expect(throws: DailymotionCatalogError.temporarilyUnavailable(until: start.addingTimeInterval(60))) {
            try await paused.videos(.trending())
        }
        let isPaused = await paused.isPaused()
        #expect(transport.count == 0 && isPaused)
    }

    @Test func cancellationStopsWithoutRetrying() async throws {
        let transport = StubTransport([.failure(URLError(.cancelled)), .status(200, trendingBody)])
        await #expect(throws: CancellationError.self) { try await client(transport).videos(.trending()) }
        #expect(transport.count == 1)

        let idle = StubTransport([.status(200, trendingBody)])
        let catalog = client(idle)
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await catalog.videos(.trending())
        }
        await #expect(throws: CancellationError.self) { try await task.value }
        #expect(idle.count == 0, "a cancelled caller sends nothing")
    }

    @Test func listsOtherThanVideosUseTheirOwnCalls() async throws {
        let catalog = client(StubTransport([]))
        await #expect(throws: DailymotionCatalogError.invalidRequest) { try await catalog.videos(.categories) }
        await #expect(throws: DailymotionCatalogError.invalidRequest) { try await catalog.videos(.creatorPlaylists(creatorID: "x1")) }

        let categories = StubTransport([.status(200, #"{"page":1,"has_more":false,"list":[{"id":"news","name":"News"},{"id":"sport","name":"Sports"}]}"#)])
        #expect(try await client(categories).categories().map(\.id) == ["news", "sport"])
        let creator = StubTransport([.status(200, #"{"id":"x27s84g","screenname":"SportsGrid","avatar_120_url":"https:\/\/s2.dmcdn.net\/u\/a\/120x120","videos_total":82291,"followers_total":7999}"#)])
        let profile = try await client(creator).creator("x27s84g")
        #expect(profile.name == "SportsGrid" && profile.videoCount == 82291 && profile.avatarURL != nil)
    }

    @Test func requestsCarryNoCookiesOrCredentials() async throws {
        let transport = StubTransport([.status(200, trendingBody)])
        _ = try await client(transport).videos(.search("news"))
        let request = try #require(transport.requests.first)
        #expect(request.value(forHTTPHeaderField: "Cookie") == nil)
        #expect(request.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(request.url?.query?.contains("token") == false)
    }
}

private extension DailymotionCircuitBreaker {
    func opened(at date: Date) -> Self {
        var copy = self
        while !copy.isOpen(at: date) { copy.recordFailure(at: date) }
        return copy
    }
}

private func page(_ ids: [String], page: Int = 1, hasMore: Bool) -> String {
    let list = ids.map { #"{"id":"\#($0)","title":"Title \#($0)","duration":61}"# }.joined(separator: ",")
    return #"{"page":\#(page),"has_more":\#(hasMore),"list":[\#(list)]}"#
}

private func parameter(_ name: String, _ url: URL) -> String? {
    URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == name }?.value
}

@MainActor @Suite struct DailymotionHomeTests {
    private func feed(_ transport: StubTransport) -> DailymotionHomeFeed {
        DailymotionHomeFeed(client: client(transport), filters: DailymotionFilters(), pageSize: 3)
    }

    @Test func sectionsUseDailymotionsPublicCategories() {
        let ids = DailymotionHomeSection.all.map(\.id)
        #expect(Set(ids).count == ids.count)
        // The 17 public category IDs returned by /channels on 2026-12-30 include every row.
        let live: Set = ["animals", "auto", "people", "fun", "creation", "school", "videogames", "kids", "lifestyle",
                         "shortfilms", "music", "news", "sport", "tech", "travel", "tv", "webcam"]
        for section in DailymotionHomeSection.rows {
            guard case .category(let category, .trending) = section.query else { Issue.record("\(section.id)"); continue }
            #expect(live.contains(category) && category == section.id)
        }
        #expect(DailymotionHomeSection.featured.query == .trending())
    }

    @Test func loadFillsEveryRowAndKeepsFailuresLocal() async {
        let transport = StubTransport(route: { url in
            switch parameter("channel", url) {
            case nil: .status(200, page(["f1", "f2", "f1"], hasMore: true))
            case "music": .status(200, page([], hasMore: false))
            case "tech": .status(404, "{}")
            case let id?: .status(200, page([id + "1", id + "2"], hasMore: false))
            }
        })
        let home = feed(transport)
        #expect(home.state(.featured) == .loading)
        await home.load()
        #expect(home.state(.featured).items.map(\.id) == ["f1", "f2"], "repeats inside a page are dropped")
        #expect(home.state(.featured) == .loaded(items: home.state(.featured).items, nextPage: 2, loadingMore: false))
        let rows = Dictionary(uniqueKeysWithValues: DailymotionHomeSection.rows.map { ($0.id, home.state($0)) })
        #expect(rows["news"]?.items.map(\.id) == ["news1", "news2"])
        #expect(rows["music"] == .empty)
        #expect(rows["tech"] == .failed(.notFound))
        #expect(transport.count == DailymotionHomeSection.all.count)
        #expect(!home.isPaused)
    }

    @Test func loadMoreAppendsUniqueVideosAndStopsAtTheEnd() async {
        let transport = StubTransport(route: { url in
            parameter("page", url) == "2"
                ? .status(200, page(["f2", "f3"], page: 2, hasMore: false))
                : .status(200, page(["f1", "f2"], hasMore: true))
        })
        let home = feed(transport)
        await home.load()
        let before = transport.count
        await home.loadMore(.featured)
        #expect(home.state(.featured).items.map(\.id) == ["f1", "f2", "f3"])
        #expect(home.state(.featured) == .loaded(items: home.state(.featured).items, nextPage: nil, loadingMore: false))
        await home.loadMore(.featured)
        #expect(transport.count == before + 1, "no request after the last page")
    }

    @Test func aFailedNextPageKeepsShownVideosAndStopsPaging() async {
        let transport = StubTransport(route: { url in
            parameter("page", url) == "2" ? .status(400, "{}") : .status(200, page(["f1"], hasMore: true))
        })
        let home = feed(transport)
        await home.load()
        await home.loadMore(.featured)
        #expect(home.state(.featured) == .loaded(items: home.state(.featured).items, nextPage: nil, loadingMore: false))
        #expect(home.state(.featured).items.map(\.id) == ["f1"])
    }

    @Test func reopeningKeepsFreshRowsAndReloadsStaleOrFailedOnes() async {
        let healthy = feed(StubTransport(route: { _ in .status(200, page(["a1"], hasMore: false)) }))
        let start = Date(timeIntervalSince1970: 5000)
        #expect(healthy.needsReload(at: start), "never loaded")
        await healthy.load(now: { start })
        #expect(healthy.loadedAt == start)
        #expect(!healthy.needsReload(at: start.addingTimeInterval(DailymotionHomeFeed.freshness - 1)))
        #expect(healthy.needsReload(at: start.addingTimeInterval(DailymotionHomeFeed.freshness)))

        let oneFailing = feed(StubTransport(route: { url in
            parameter("channel", url) == "news" ? .status(404, "{}") : .status(200, page(["a1"], hasMore: false))
        }))
        await oneFailing.load(now: { start })
        #expect(oneFailing.needsReload(at: start), "a failed row is retried on reopen")
    }

    @Test func aCancelledLoadIsNotTreatedAsFresh() async {
        let home = feed(StubTransport(route: { _ in .status(200, page(["a1"], hasMore: false)) }))
        let task = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            await home.load()
        }
        await task.value
        #expect(home.loadedAt == nil && home.needsReload(at: .now))
    }

    @Test func onlyTheWebsiteStartPageOpensTheHome() throws {
        for link in ["https://www.dailymotion.com/", "https://www.dailymotion.com", "https://dailymotion.com/"] {
            #expect(DailymotionHomeScreen.isStartPage(URL(string: link)), "\(link)")
        }
        for link in ["https://www.dailymotion.com/video/xc97uz6", "https://www.dailymotion.com/search/news/videos",
                     "https://dai.ly/xc97uz6", "https://evil-dailymotion.com/", "https://www.youtube.com/"] {
            #expect(!DailymotionHomeScreen.isStartPage(URL(string: link)), "\(link)")
        }
        #expect(!DailymotionHomeScreen.isStartPage(nil))
    }

    @Test func cardTextUsesOnlyPublishedFields() {
        let video = DailymotionVideo(id: "x1", title: "Title", duration: 125, ownerName: "Owner")
        #expect(DailymotionHomeScreen.detail(for: video) == "Owner · 2:05")
        #expect(DailymotionHomeScreen.label(for: video) == "Title, Owner · 2:05")
        let live = DailymotionVideo(id: "x2", title: "Now", duration: 0, isLive: true)
        #expect(DailymotionHomeScreen.detail(for: live) == "Live")
        #expect(DailymotionHomeScreen.detail(for: DailymotionVideo(id: "x3", title: "Bare")) == "")
        // Films run past an hour; seen as "107:41" in the Simulator before this format.
        #expect(DailymotionHomeScreen.formattedDuration(6461) == "1:47:41")
        #expect(DailymotionHomeScreen.formattedDuration(3600) == "1:00:00")
        #expect(DailymotionHomeScreen.formattedDuration(3599) == "59:59")
        #expect(DailymotionHomeScreen.formattedDuration(40.9) == "0:40")
    }
}

/// Delays any search for "slow", so a stale response can arrive after a newer one.
nonisolated private final class SlowSearchTransport: DailymotionTransport {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!
        let text = parameter("search", url) ?? ""
        if text == "slow" { try await Task.sleep(for: .milliseconds(200)) }
        let ids = parameter("page", url) == "2" ? [text + "2", text + "3"] : [text + "1", text + "2", text + "1"]
        let body = page(ids, page: Int(parameter("page", url) ?? "1") ?? 1, hasMore: parameter("page", url) != "2")
        return (Data(body.utf8), HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/2", headerFields: [:])!)
    }
}

@MainActor @Suite struct DailymotionSearchTests {
    private func searchFeed(_ transport: some DailymotionTransport) -> DailymotionSearchFeed {
        DailymotionSearchFeed(client: DailymotionCatalogClient(transport: transport, sleep: { _ in }, random: { 0 }),
                              filters: DailymotionFilters(), pageSize: 3)
    }

    @Test func onlyPlainBoundedTextIsSearched() {
        #expect(DailymotionSearchFeed.isSearchable("  news  "))
        #expect(DailymotionSearchFeed.isSearchable("café « ok » / ?#"))
        for text in ["", "   ", "https://www.dailymotion.com/video/x1", String(repeating: "a", count: 201)] {
            #expect(!DailymotionSearchFeed.isSearchable(text), "\(text.prefix(20))")
        }
    }

    @Test func searchSendsTheSortAndDropsRepeats() async throws {
        let transport = StubTransport(route: { url in .status(200, page(["a", "b", "a"], hasMore: true)) })
        let feed = searchFeed(transport)
        await feed.search("  news ", sort: .visited)
        #expect(feed.query == "news" && feed.sort == .visited)
        #expect(feed.state?.items.map(\.id) == ["a", "b"])
        let url = try #require(transport.requests.first?.url)
        #expect(parameter("search", url) == "news" && parameter("sort", url) == "visited")

        await feed.search("https://example.com", sort: .relevance)
        #expect(feed.state == nil && feed.query.isEmpty && transport.count == 1, "links are never sent")
    }

    @Test func emptyAndFailedSearchesAreReported() async {
        let empty = searchFeed(StubTransport(route: { _ in .status(200, page([], hasMore: false)) }))
        await empty.search("zzzz", sort: .relevance)
        #expect(empty.state == .empty)
        let failing = searchFeed(StubTransport(route: { _ in .status(403, "{}") }))
        await failing.search("news", sort: .relevance)
        #expect(failing.state == .failed(.requiresSignIn))
    }

    @Test func aSlowerOlderSearchNeverReplacesNewerResults() async {
        let feed = searchFeed(SlowSearchTransport())
        let stale = Task { await feed.search("slow", sort: .relevance) }
        while feed.query != "slow" { await Task.yield() }
        await feed.search("fast", sort: .relevance)
        #expect(feed.state?.items.map(\.id) == ["fast1", "fast2"])
        await stale.value
        #expect(feed.query == "fast" && feed.state?.items.map(\.id) == ["fast1", "fast2"])
    }

    @Test func cancellingAnOutdatedSearchLeavesTheNewOne() async {
        let feed = searchFeed(SlowSearchTransport())
        let outdated = Task { await feed.search("slow", sort: .relevance) }
        while feed.query != "slow" { await Task.yield() }
        outdated.cancel()
        await outdated.value
        await feed.search("fast", sort: .recent)
        #expect(feed.state?.items.map(\.id) == ["fast1", "fast2"] && feed.sort == .recent)
    }

    @Test func morePagesAppendWithoutDuplicates() async {
        let feed = searchFeed(SlowSearchTransport())
        await feed.search("news", sort: .relevance)
        await feed.loadMore()
        #expect(feed.state?.items.map(\.id) == ["news1", "news2", "news3"])
        #expect(feed.state == .loaded(items: feed.state?.items ?? [], nextPage: nil, loadingMore: false))
        feed.reset()
        #expect(feed.state == nil)
    }

    @Test func nativeSearchesUseTheAccountScopedHistory() {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let mine = PlatformSearchHistory(defaults: defaults, accountID: UUID())
        let other = PlatformSearchHistory(defaults: defaults, accountID: UUID())
        #expect(PlatformSearchHistory.isStorable("news", platformID: "dailymotion"))
        #expect(!PlatformSearchHistory.isStorable("https://dai.ly/x1", platformID: "dailymotion"))
        #expect(!PlatformSearchHistory.isStorable("quietfeed", platformID: "threads"), "other candidates stay unstored")
        mine.record("news", platformID: "dailymotion")
        mine.record("sport", platformID: "dailymotion")
        mine.record("NEWS", platformID: "dailymotion")
        #expect(mine.entries(for: "dailymotion").map(\.query) == ["NEWS", "sport"])
        #expect(other.entries(for: "dailymotion").isEmpty)
        mine.remove(mine.entries(for: "dailymotion")[1], platformID: "dailymotion")
        #expect(mine.entries(for: "dailymotion").map(\.query) == ["NEWS"])
        mine.clear(platformIDs: ["dailymotion"])
        #expect(mine.entries(for: "dailymotion").isEmpty)
        defaults.set(false, forKey: PlatformSearchHistory.preferenceKey("dailymotion"))
        mine.record("hidden", platformID: "dailymotion")
        #expect(mine.entries(for: "dailymotion").isEmpty)
    }
}
