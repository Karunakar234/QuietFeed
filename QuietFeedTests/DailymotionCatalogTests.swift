import Foundation
import Testing
@testable import QuietFeed

/// Replays canned responses in order and records each request. Never touches the network.
nonisolated private final class StubTransport: DailymotionTransport, @unchecked Sendable {
    enum Reply { case status(Int, String, [String: String] = [:]), failure(Error) }
    private let lock = NSLock()
    private var replies: [Reply]
    private(set) var requests: [URLRequest] = []

    init(_ replies: [Reply]) { self.replies = replies }

    var count: Int { lock.withLock { requests.count } }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let reply: Reply = lock.withLock {
            requests.append(request)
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
