import Foundation

// Native Dailymotion catalog (Phase 3). Reads public fields from Dailymotion's documented Data API
// (`api.dailymotion.com`), which needs no key or account for public videos. No credentials, cookies or
// tokens are sent or stored. Playlist search and anything account-specific need authentication and are not
// offered. Responses are decoded as published, and nothing here makes up a title, count or thumbnail.

/// A public Dailymotion video, decoded from the Data API fields requested in `DailymotionRequest.videoFields`.
nonisolated struct DailymotionVideo: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let categoryID: String?
    let duration: TimeInterval?
    let ownerID: String?
    let ownerName: String?
    let thumbnailURL: URL?
    let createdAt: Date?
    let language: String?
    let views: Int?
    let isLive: Bool

    /// The canonical watch page, the same URL the Share and Watch Later keys recognise.
    var watchURL: URL? { URL(string: "https://www.dailymotion.com/video/\(id)") }

    private enum CodingKeys: String, CodingKey {
        case id, title, channel, duration, owner, language, mode
        case ownerName = "owner.screenname"
        case thumbnail = "thumbnail_480_url"
        case created = "created_time"
        case views = "views_total"
    }

    init(id: String, title: String, categoryID: String? = nil, duration: TimeInterval? = nil, ownerID: String? = nil,
         ownerName: String? = nil, thumbnailURL: URL? = nil, createdAt: Date? = nil, language: String? = nil,
         views: Int? = nil, isLive: Bool = false) {
        self.id = id; self.title = title; self.categoryID = categoryID; self.duration = duration
        self.ownerID = ownerID; self.ownerName = ownerName; self.thumbnailURL = thumbnailURL
        self.createdAt = createdAt; self.language = language; self.views = views; self.isLive = isLive
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        guard DailymotionRequest.isValidID(id) else {
            throw DecodingError.dataCorruptedError(forKey: .id, in: c, debugDescription: "Unexpected video ID")
        }
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? ""
        categoryID = try c.decodeIfPresent(String.self, forKey: .channel)
        duration = try c.decodeIfPresent(Double.self, forKey: .duration)
        ownerID = try c.decodeIfPresent(String.self, forKey: .owner)
        ownerName = try c.decodeIfPresent(String.self, forKey: .ownerName)
        thumbnailURL = DailymotionRequest.thumbnail(try c.decodeIfPresent(String.self, forKey: .thumbnail))
        createdAt = try c.decodeIfPresent(Double.self, forKey: .created).map(Date.init(timeIntervalSince1970:))
        language = try c.decodeIfPresent(String.self, forKey: .language)
        views = try c.decodeIfPresent(Int.self, forKey: .views)
        isLive = try c.decodeIfPresent(String.self, forKey: .mode) == "live"
    }
}

/// One of Dailymotion's public categories (the API calls them "channels"), e.g. `news` or `sport`.
nonisolated struct DailymotionCategory: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
}

/// A public creator account ("user" in the API), shown as a channel in QuietFeed.
nonisolated struct DailymotionCreator: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let username: String?
    let avatarURL: URL?
    let videoCount: Int?
    let followerCount: Int?
    let about: String?

    private enum CodingKeys: String, CodingKey {
        case id, username, description
        case name = "screenname"
        case avatar = "avatar_120_url"
        case videos = "videos_total"
        case followers = "followers_total"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        username = try c.decodeIfPresent(String.self, forKey: .username)
        avatarURL = DailymotionRequest.thumbnail(try c.decodeIfPresent(String.self, forKey: .avatar))
        videoCount = try c.decodeIfPresent(Int.self, forKey: .videos)
        followerCount = try c.decodeIfPresent(Int.self, forKey: .followers)
        about = try c.decodeIfPresent(String.self, forKey: .description)
    }
}

/// A creator's public playlist.
nonisolated struct DailymotionPlaylist: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let videoCount: Int?
    let thumbnailURL: URL?

    private enum CodingKeys: String, CodingKey {
        case id, name
        case videos = "videos_total"
        case thumbnail = "thumbnail_480_url"
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        videoCount = try c.decodeIfPresent(Int.self, forKey: .videos)
        thumbnailURL = DailymotionRequest.thumbnail(try c.decodeIfPresent(String.self, forKey: .thumbnail))
    }
}

/// One page of a Data API list. `page` is 1-based, and `hasMore` comes straight from the response.
nonisolated struct DailymotionPage<Item: Decodable & Identifiable & Sendable>: Decodable, Sendable where Item.ID == String {
    let page: Int
    let hasMore: Bool
    let items: [Item]

    var nextPage: Int? { hasMore && page < DailymotionRequest.maxPage ? page + 1 : nil }

    private enum CodingKeys: String, CodingKey { case page, list; case hasMore = "has_more" }

    init(page: Int, hasMore: Bool, items: [Item]) {
        self.page = page; self.hasMore = hasMore; self.items = items
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        page = try c.decodeIfPresent(Int.self, forKey: .page) ?? 1
        hasMore = try c.decodeIfPresent(Bool.self, forKey: .hasMore) ?? false
        // One malformed entry is skipped instead of failing the whole page.
        items = try c.decode([Lossy<Item>].self, forKey: .list).compactMap(\.value)
    }

    /// Appends this page to items already shown, dropping repeats. Lists can shift between page requests.
    func appending(to existing: [Item]) -> [Item] {
        var seen = Set(existing.map(\.id))
        return existing + items.filter { seen.insert($0.id).inserted }
    }

    private struct Lossy<Value: Decodable & Sendable>: Decodable, Sendable {
        let value: Value?
        init(from decoder: Decoder) throws { value = try? Value(from: decoder) }
    }
}

/// What to list. Each case maps to one documented, unauthenticated Data API route.
nonisolated enum DailymotionQuery: Hashable, Sendable {
    enum Sort: String, Sendable { case trending, recent, relevance, visited }

    case trending(categoryID: String? = nil)
    case category(String, sort: Sort = .trending)
    case search(String, sort: Sort = .relevance)
    case related(videoID: String)
    case creatorVideos(creatorID: String)
    case creatorPlaylists(creatorID: String)
    case playlistVideos(playlistID: String)
    case categories
}

/// Language and region preferences passed to the API. The family filter stays on unless the person turns it off.
nonisolated struct DailymotionFilters: Hashable, Sendable {
    var language: String?
    var country: String?
    var familyFilter = true

    /// Builds filters from the device locale. Nothing is stored or sent elsewhere.
    static func current(_ locale: Locale = .current) -> Self {
        Self(language: locale.language.languageCode?.identifier, country: locale.region?.identifier)
    }
}

/// Pure request building and validation, so every request can be tested without the network.
nonisolated enum DailymotionRequest {
    static let host = "api.dailymotion.com"
    static let maxPage = 100
    static let maxLimit = 100
    static let maxQueryLength = 200
    static let videoFields = "id,title,channel,duration,owner,owner.screenname,thumbnail_480_url,created_time,language,views_total,mode"
    static let creatorFields = "id,screenname,username,avatar_120_url,videos_total,followers_total,description"
    static let playlistFields = "id,name,videos_total,thumbnail_480_url"

    /// Dailymotion object IDs are short alphanumeric strings; anything else cannot leave the path segment.
    static func isValidID(_ id: String) -> Bool {
        !id.isEmpty && id.count <= 64 && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) }
    }

    /// Images are accepted only over HTTPS from Dailymotion's image CDN, matching the search thumbnail allowlist.
    static func thumbnail(_ raw: String?) -> URL? {
        guard let raw, let url = URL(string: raw), url.scheme == "https", let host = url.host?.lowercased(),
              url.user == nil, url.password == nil, url.port == nil,
              host == "dmcdn.net" || host.hasSuffix(".dmcdn.net") else { return nil }
        return url
    }

    static func url(for query: DailymotionQuery, page: Int = 1, limit: Int = 24,
                    filters: DailymotionFilters = DailymotionFilters()) -> URL? {
        guard (1...maxPage).contains(page), (1...maxLimit).contains(limit) else { return nil }
        var items = [URLQueryItem(name: "page", value: String(page)), URLQueryItem(name: "limit", value: String(limit))]
        var path: String
        var listsVideos = true
        func id(_ value: String) -> String? { isValidID(value) ? value : nil }
        switch query {
        case .trending(let category):
            path = "/videos"
            items.append(URLQueryItem(name: "sort", value: Sort.trending.rawValue))
            if let category {
                guard let category = id(category) else { return nil }
                items.append(URLQueryItem(name: "channel", value: category))
            }
        case .category(let category, let sort):
            guard let category = id(category) else { return nil }
            path = "/videos"
            items += [URLQueryItem(name: "channel", value: category), URLQueryItem(name: "sort", value: sort.rawValue)]
        case .search(let raw, let sort):
            let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, text.count <= maxQueryLength else { return nil }
            path = "/videos"
            items += [URLQueryItem(name: "search", value: text), URLQueryItem(name: "sort", value: sort.rawValue)]
        case .related(let video):
            guard let video = id(video) else { return nil }
            path = "/video/\(video)/related"
        case .creatorVideos(let creator):
            guard let creator = id(creator) else { return nil }
            path = "/user/\(creator)/videos"
        case .playlistVideos(let playlist):
            guard let playlist = id(playlist) else { return nil }
            path = "/playlist/\(playlist)/videos"
        case .creatorPlaylists(let creator):
            guard let creator = id(creator) else { return nil }
            path = "/user/\(creator)/playlists"
            listsVideos = false
            items.append(URLQueryItem(name: "fields", value: playlistFields))
        case .categories:
            path = "/channels"
            listsVideos = false
            items.append(URLQueryItem(name: "fields", value: "id,name"))
        }
        if listsVideos {
            items.append(URLQueryItem(name: "fields", value: videoFields))
            items.append(URLQueryItem(name: "family_filter", value: filters.familyFilter ? "true" : "false"))
            // Language and region filters apply to catalog lists, not to one video's related list.
            if case .related = query {} else {
                if let language = filters.language.flatMap(id) { items.append(URLQueryItem(name: "languages", value: language.lowercased())) }
                if let country = filters.country.flatMap(id) { items.append(URLQueryItem(name: "country", value: country.lowercased())) }
            }
        }
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = host
        parts.path = path
        parts.queryItems = items
        return parts.url
    }

    static func creatorURL(_ creatorID: String) -> URL? {
        guard isValidID(creatorID) else { return nil }
        var parts = URLComponents()
        parts.scheme = "https"; parts.host = host; parts.path = "/user/\(creatorID)"
        parts.queryItems = [URLQueryItem(name: "fields", value: creatorFields)]
        return parts.url
    }

    private typealias Sort = DailymotionQuery.Sort
}

/// Failures the UI can explain. Descriptions never include the query, URL or response body.
nonisolated enum DailymotionCatalogError: Error, Equatable, Sendable {
    case invalidRequest
    case offline
    case rateLimited(retryAfter: TimeInterval?)
    case notFound
    case requiresSignIn
    case server(status: Int)
    case unreadableResponse
    /// The circuit breaker is open after repeated failures; requests resume after `until`.
    case temporarilyUnavailable(until: Date)
}

/// Exponential backoff with full jitter. Retries only transient failures, and honours a short `Retry-After`.
nonisolated struct DailymotionRetryPolicy: Sendable {
    var maxAttempts = 3
    var baseDelay: TimeInterval = 0.5
    var maxDelay: TimeInterval = 8
    /// A longer `Retry-After` is reported to the caller instead of holding the request open.
    var maxRetryAfter: TimeInterval = 10

    static func isTransient(_ error: DailymotionCatalogError) -> Bool {
        switch error {
        case .offline, .rateLimited: true
        case .server(let status): status >= 500
        default: false
        }
    }

    /// The wait before retry number `attempt` (1-based), or `nil` when the error should be returned now.
    /// `random` is in 0...1 and is injected so tests are deterministic.
    func delay(afterAttempt attempt: Int, for error: DailymotionCatalogError, random: Double) -> TimeInterval? {
        guard attempt < maxAttempts, Self.isTransient(error) else { return nil }
        if case .rateLimited(let retryAfter?) = error {
            return retryAfter <= maxRetryAfter ? max(0, retryAfter) : nil
        }
        let ceiling = min(maxDelay, baseDelay * pow(2, Double(attempt - 1)))
        return ceiling * min(max(random, 0), 1)
    }
}

/// Opens after `threshold` consecutive failed requests and stays open for `cooldown`, so a failing service is
/// not hammered and the UI can show one clear state instead of endless spinners.
nonisolated struct DailymotionCircuitBreaker: Sendable {
    var threshold = 4
    var cooldown: TimeInterval = 60
    private(set) var consecutiveFailures = 0
    private(set) var openUntil: Date?

    func isOpen(at now: Date) -> Bool { openUntil.map { now < $0 } ?? false }

    mutating func recordSuccess() { consecutiveFailures = 0; openUntil = nil }

    mutating func recordFailure(at now: Date) {
        consecutiveFailures += 1
        if consecutiveFailures >= threshold { openUntil = now.addingTimeInterval(cooldown) }
    }
}

/// Performs one HTTP request. Injected so tests never touch the network.
nonisolated protocol DailymotionTransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

/// Cookie-free, cache-free, credential-free session that refuses redirects.
nonisolated final class DailymotionURLSessionTransport: DailymotionTransport {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.timeoutIntervalForRequest = 15
        config.waitsForConnectivity = false
        session = URLSession(configuration: config, delegate: RedirectRefusal(), delegateQueue: nil)
    }

    deinit { session.invalidateAndCancel() }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw DailymotionCatalogError.unreadableResponse }
        return (data, http)
    }

    /// Completion-handler form on purpose: the async delegate form crashed SILGen (Swift 6.4.2) in a
    /// nonisolated class. Same approach as `SearchArtworkRedirectGuard`.
    private final class RedirectRefusal: NSObject, URLSessionTaskDelegate, Sendable {
        func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
            completionHandler(nil)
        }
    }
}

/// Fetches catalog pages with cancellation, bounded retries, backoff and a circuit breaker.
/// One shared instance is enough; concurrent calls are independent and each is cancelled with its own Task.
actor DailymotionCatalogClient {
    /// App-wide client, so the circuit breaker remembers failures across screens.
    static let shared = DailymotionCatalogClient()

    private let transport: any DailymotionTransport
    private let policy: DailymotionRetryPolicy
    private let sleep: @Sendable (TimeInterval) async throws -> Void
    private let now: @Sendable () -> Date
    private let random: @Sendable () -> Double
    private var breaker: DailymotionCircuitBreaker

    init(transport: any DailymotionTransport = DailymotionURLSessionTransport(),
         policy: DailymotionRetryPolicy = DailymotionRetryPolicy(),
         breaker: DailymotionCircuitBreaker = DailymotionCircuitBreaker(),
         sleep: @escaping @Sendable (TimeInterval) async throws -> Void = { try await Task.sleep(for: .seconds($0)) },
         now: @escaping @Sendable () -> Date = { Date() },
         random: @escaping @Sendable () -> Double = { Double.random(in: 0...1) }) {
        self.transport = transport
        self.policy = policy
        self.breaker = breaker
        self.sleep = sleep
        self.now = now
        self.random = random
    }

    func videos(_ query: DailymotionQuery, page: Int = 1, limit: Int = 24,
                filters: DailymotionFilters = .current()) async throws -> DailymotionPage<DailymotionVideo> {
        // These two list categories and playlists, not videos; use `categories()` and `playlists(creatorID:)`.
        switch query {
        case .categories, .creatorPlaylists: throw DailymotionCatalogError.invalidRequest
        default: break
        }
        return try await fetch(DailymotionRequest.url(for: query, page: page, limit: limit, filters: filters))
    }

    func categories() async throws -> [DailymotionCategory] {
        let page: DailymotionPage<DailymotionCategory> = try await fetch(DailymotionRequest.url(for: .categories, limit: 100))
        return page.items
    }

    func playlists(creatorID: String, page: Int = 1) async throws -> DailymotionPage<DailymotionPlaylist> {
        try await fetch(DailymotionRequest.url(for: .creatorPlaylists(creatorID: creatorID), page: page))
    }

    func creator(_ creatorID: String) async throws -> DailymotionCreator {
        try await fetch(DailymotionRequest.creatorURL(creatorID))
    }

    /// Whether the circuit breaker currently rejects requests.
    func isPaused() -> Bool { breaker.isOpen(at: now()) }

    private func fetch<T: Decodable>(_ url: URL?) async throws -> T {
        guard let url else { throw DailymotionCatalogError.invalidRequest }
        if let until = breaker.openUntil, breaker.isOpen(at: now()) {
            throw DailymotionCatalogError.temporarilyUnavailable(until: until)
        }
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        var attempt = 1
        while true {
            try Task.checkCancellation()
            do {
                let value: T = try await perform(request)
                breaker.recordSuccess()
                return value
            } catch let error as DailymotionCatalogError {
                if let wait = policy.delay(afterAttempt: attempt, for: error, random: random()) {
                    attempt += 1
                    try await sleep(wait)
                    continue
                }
                // Missing objects and invalid input are answers, not service failures.
                if DailymotionRetryPolicy.isTransient(error) { breaker.recordFailure(at: now()) }
                throw error
            }
        }
    }

    private func perform<T: Decodable>(_ request: URLRequest) async throws -> T {
        let data: Data
        let response: HTTPURLResponse
        do {
            (data, response) = try await transport.data(for: request)
        } catch let error as DailymotionCatalogError {
            throw error
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw DailymotionCatalogError.offline
        }
        switch response.statusCode {
        case 200:
            do { return try JSONDecoder().decode(T.self, from: data) }
            catch { throw DailymotionCatalogError.unreadableResponse }
        case 400: throw DailymotionCatalogError.invalidRequest
        case 401, 403: throw DailymotionCatalogError.requiresSignIn
        case 404: throw DailymotionCatalogError.notFound
        case 429:
            let retryAfter = response.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init)
            throw DailymotionCatalogError.rateLimited(retryAfter: retryAfter)
        default: throw DailymotionCatalogError.server(status: response.statusCode)
        }
    }
}
