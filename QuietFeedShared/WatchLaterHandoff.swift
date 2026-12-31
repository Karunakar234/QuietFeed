import Foundation

struct SharedWatchLaterProvider: Sendable {
    let id: String
    let name: String
    let allowedHosts: [String]
}

struct SharedValidatedWatchLaterLink: Equatable, Sendable {
    let platformID: String
    let url: URL
    let canonicalKey: String
    let hasStableContentID: Bool
}

enum SharedWatchLaterValidator {
    // Content hosts only. A provider's sign-in and navigation allowlist can include other services.
    static let defaultProviders = [
        SharedWatchLaterProvider(id: "instagram", name: "Instagram", allowedHosts: ["instagram.com"]),
        SharedWatchLaterProvider(id: "youtube", name: "YouTube", allowedHosts: ["youtube.com", "youtu.be"]),
        SharedWatchLaterProvider(id: "youtube_music", name: "YouTube Music", allowedHosts: ["music.youtube.com"]),
        SharedWatchLaterProvider(id: "netflix", name: "Netflix", allowedHosts: ["netflix.com"]),
        SharedWatchLaterProvider(id: "amazon_prime", name: "Prime Video", allowedHosts: ["primevideo.com", "amazon.com", "amazon.co.uk", "amazon.de", "amazon.fr", "amazon.it", "amazon.es", "amazon.in", "amazon.ca", "amazon.com.au", "amazon.co.jp", "amazon.com.br", "amazon.com.mx", "amazon.nl"]),
        SharedWatchLaterProvider(id: "spotify", name: "Spotify", allowedHosts: ["open.spotify.com"]),
        SharedWatchLaterProvider(id: "hbo_max", name: "HBO Max", allowedHosts: ["hbomax.com", "max.com"]),
        SharedWatchLaterProvider(id: "disney_plus", name: "Disney+", allowedHosts: ["disneyplus.com"]),
        SharedWatchLaterProvider(id: "hulu", name: "Hulu", allowedHosts: ["hulu.com"]),
        SharedWatchLaterProvider(id: "paramount_plus", name: "Paramount+", allowedHosts: ["paramountplus.com"]),
        SharedWatchLaterProvider(id: "peacock", name: "Peacock", allowedHosts: ["peacocktv.com"]),
        SharedWatchLaterProvider(id: "aha", name: "aha", allowedHosts: ["aha.video"]),
        SharedWatchLaterProvider(id: "etv_win", name: "ETV Win", allowedHosts: ["etvwin.com"]),
        SharedWatchLaterProvider(id: "sun_nxt", name: "Sun NXT", allowedHosts: ["sunnxt.com"]),
        SharedWatchLaterProvider(id: "apple_tv", name: "Apple TV", allowedHosts: ["tv.apple.com"]),
        SharedWatchLaterProvider(id: "tubi", name: "Tubi", allowedHosts: ["tubitv.com"]),
        SharedWatchLaterProvider(id: "pluto_tv", name: "Pluto TV", allowedHosts: ["pluto.tv"]),
        SharedWatchLaterProvider(id: "zee5", name: "ZEE5", allowedHosts: ["zee5.com"]),
        SharedWatchLaterProvider(id: "pandora", name: "Pandora", allowedHosts: ["pandora.com"]),
        SharedWatchLaterProvider(id: "amazon_music", name: "Amazon Music", allowedHosts: ["music.amazon.com"]),
        SharedWatchLaterProvider(id: "twitch", name: "Twitch", allowedHosts: ["twitch.tv"]),
        SharedWatchLaterProvider(id: "crunchyroll", name: "Crunchyroll", allowedHosts: ["crunchyroll.com"]),
        SharedWatchLaterProvider(id: "dailymotion", name: "Dailymotion", allowedHosts: ["dailymotion.com", "dai.ly"]),
        SharedWatchLaterProvider(id: "facebook", name: "Facebook", allowedHosts: ["facebook.com", "fb.watch", "fb.me"]),
        SharedWatchLaterProvider(id: "x", name: "X", allowedHosts: ["x.com", "twitter.com"]),
        SharedWatchLaterProvider(id: "reddit", name: "Reddit", allowedHosts: ["reddit.com", "redd.it"]),
        SharedWatchLaterProvider(id: "threads", name: "Threads", allowedHosts: ["threads.com", "threads.net"]),
        SharedWatchLaterProvider(id: "tiktok", name: "TikTok", allowedHosts: ["tiktok.com"]),
        SharedWatchLaterProvider(id: "linkedin", name: "LinkedIn", allowedHosts: ["linkedin.com"])
    ]

    static func validate(_ input: URL, providers: [SharedWatchLaterProvider]) -> SharedValidatedWatchLaterLink? {
        guard input.scheme?.lowercased() == "https", let host = input.host()?.lowercased(),
              input.user == nil, input.password == nil, input.port == nil || input.port == 443,
              !["login", "accounts", "auth", "signin"].contains(String(host.prefix { $0 != "." })) else { return nil }
        // Resolve ownership globally first. Restricting to one open WebView must never
        // let a broader host claim music.youtube.com or music.amazon.com.
        var owner: String?
        var longest = 0
        for candidate in defaultProviders {
            for domain in candidate.allowedHosts where domain.count > longest {
                if host == domain || host.hasSuffix("." + domain) {
                    owner = candidate.id
                    longest = domain.count
                }
            }
        }
        guard let owner, let provider = providers.first(where: { $0.id == owner }),
              var components = URLComponents(url: input, resolvingAgainstBaseURL: false) else { return nil }
        let forbidden = ["login", "signin", "sign-in", "auth", "oauth", "authorize", "password", "checkout", "callback"]
        guard !input.pathComponents.contains(where: { forbidden.contains($0.lowercased()) }) else { return nil }
        let items = components.queryItems ?? []
        guard !items.contains(where: { ["access_token", "token", "id_token", "code", "session", "password"].contains($0.name.lowercased()) }) else { return nil }
        components.fragment = nil
        let filtered = items.filter { !$0.name.lowercased().hasPrefix("utm_") && !["si", "feature", "fbclid", "gclid"].contains($0.name.lowercased()) }
        components.queryItems = filtered.isEmpty ? nil : filtered
        guard let normalized = components.url else { return nil }
        let contentID = providerContentID(platformID: provider.id, url: normalized)
        // A regular bookmark can be saved, but never becomes a resume point.
        let key = provider.id + ":" + (contentID ?? normalized.absoluteString)
        return SharedValidatedWatchLaterLink(platformID: provider.id, url: normalized, canonicalKey: key,
                                             hasStableContentID: contentID != nil)
    }

    private static func providerContentID(platformID: String, url: URL) -> String? {
        let parts = url.pathComponents.filter { $0 != "/" }
        let host = url.host()?.lowercased() ?? ""
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func key(_ kind: String, _ id: String?) -> String? {
            guard let id, !id.isEmpty, id.count <= 256, id != ".", id != "..",
                  id.allSatisfy({ $0.isLetter || $0.isNumber || "-_.".contains($0) }) else { return nil }
            return kind + ":" + id
        }
        func query(_ name: String) -> String? {
            let values = items.filter { $0.name == name }
            return values.count == 1 ? values[0].value : nil
        }
        func after(_ markers: [String], kind: String? = nil) -> String? {
            guard let i = parts.lastIndex(where: { markers.contains($0) }), parts.indices.contains(i+1) else { return nil }
            return key(kind ?? parts[i], parts[i+1])
        }
        func tail(_ markers: [String]) -> String? {
            guard let i = parts.firstIndex(where: { markers.contains($0) }), i+1 < parts.count else { return nil }
            // Episode slugs and chapter numbers are often reused by different series.
            // Keep the recognized parent path so /shows/a/1 and /shows/b/1 stay distinct.
            let identity = parts[(i+1)...]
            guard identity.allSatisfy({ key("part", $0) != nil }) else { return nil }
            return parts[i] + ":" + identity.joined(separator: "/")
        }
        switch platformID {
        case "youtube", "youtube_music":
            if host == "youtu.be" || host == "www.youtu.be" { return key("video", parts.first) }
            if parts.first == "watch" { return key("video", query("v")) }
            return after(["shorts", "live", "embed"], kind: "video")
        case "netflix": return after(["watch", "title"], kind: "watch")
        case "spotify": return after(["track", "episode", "show", "album", "playlist"])
        case "instagram": return after(["p", "reel", "tv"])
        case "amazon_prime":
            if let episode = query("episodeId") { return key("episode", episode) }
            if let asin = query("asin") { return key("title", asin) }
            guard let i = parts.firstIndex(where: { ["detail", "dp"].contains($0) }), parts.indices.contains(i+1) else { return nil }
            let first = parts[i+1]
            if parts[i] == "detail", parts.indices.contains(i+2), parts[i+2].count >= 10 {
                return key("title", parts[i+2])
            }
            return key("title", first)
        case "facebook":
            if host == "fb.watch" { return key("share", parts.first) }
            if parts.first == "watch" || parts.first == "video.php" { return key("video", query("v")) }
            return after(["videos", "reel"], kind: "video") ?? after(["posts"])
        case "x": return after(["status", "statuses"], kind: "status")
        case "reddit": return host == "redd.it" ? key("post", parts.first) : after(["comments"], kind: "post")
        case "threads": return after(["post"])
        case "tiktok": return after(["video", "photo"])
        case "linkedin":
            if let last = parts.last, last.hasPrefix("urn:li:activity:") { return key("activity", String(last.dropFirst(16))) }
            return after(["posts"])
        case "hbo_max": return tail(["video", "movie", "episode", "feature"])
        case "disney_plus": return tail(["play", "video", "movies", "series"])
        case "hulu": return after(["watch", "movie", "series"])
        case "paramount_plus": return after(["video", "movies"])
        case "peacock": return tail(["watch", "playback"])
        case "aha": return tail(["movie", "episode", "webseries"])
        case "etv_win": return tail(["movies", "episodes", "shows"])
        case "sun_nxt": return tail(["movie", "episode", "detail"])
        case "zee5": return tail(["movies", "tv-shows", "web-series", "videos"])
        case "apple_tv": return tail(["movie", "episode", "show"])
        case "tubi": return after(["movies", "tv-shows"])
        case "pluto_tv": return after(["live-tv", "movies", "episodes"])
        case "twitch": return host == "clips.twitch.tv" ? key("clip", parts.first) : after(["videos", "clip"])
        case "crunchyroll": return after(["watch", "series"])
        case "dailymotion":
            // dai.ly/<id> redirects to /video/<id>; the embed player is /embed/video/<id> or player.html?video=<id>.
            if host == "dai.ly" { return key("video", parts.first) }
            return after(["video"]) ?? key("video", query("video"))
        case "pandora": return tail(["track", "station", "podcast", "artist"])
        case "amazon_music":
            if let track = query("trackAsin") { return key("tracks", track) }
            return after(["albums", "tracks", "playlists", "podcasts"])
        default: return nil
        }
    }
}

struct WatchLaterInboxEntry: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    let urlString: String
    let suggestedTitle: String?
    let enqueuedAt: Date

    var url: URL? { URL(string: urlString) }
}

enum WatchLaterEnqueueResult: Equatable, Sendable {
    case queued
    case duplicate
    case failed
}

enum WatchLaterInbox {
    private static let entriesKey = "watchLaterPendingEntriesV2"
    private static let legacyKey = "watchLaterPendingURLs"
    private static let appGroup = "group.com.kanna.quietfeed"
    private static let savedKeysKey = "watchLaterKnownSavedKeys"

    static func enqueue(_ url: URL, suggestedTitle: String? = nil, defaults: UserDefaults? = nil) -> WatchLaterEnqueueResult {
        guard let defaults = defaults ?? UserDefaults(suiteName: appGroup) else { return .failed }
        var entries = pending(defaults: defaults)
        let key = SharedWatchLaterValidator.validate(url, providers: SharedWatchLaterValidator.defaultProviders)?.canonicalKey
        guard !entries.contains(where: { entry in
            if entry.urlString == url.absoluteString { return true }
            guard let key, let pendingURL = entry.url else { return false }
            return SharedWatchLaterValidator.validate(pendingURL, providers: SharedWatchLaterValidator.defaultProviders)?.canonicalKey == key
        }) else { return .duplicate }
        entries.append(WatchLaterInboxEntry(id: UUID(), urlString: url.absoluteString,
                                            suggestedTitle: suggestedTitle, enqueuedAt: .now))
        guard persist(entries, defaults: defaults) else { return .failed }
        return .queued
    }

    static func isKnownSaved(_ canonicalKey: String, defaults: UserDefaults? = nil) -> Bool {
        guard let defaults = defaults ?? UserDefaults(suiteName: appGroup) else { return false }
        return Set(defaults.stringArray(forKey: savedKeysKey) ?? []).contains(canonicalKey)
    }

    static func replaceSavedKeys(_ keys: [String], defaults: UserDefaults? = nil) {
        let store = defaults ?? UserDefaults(suiteName: appGroup)
        store?.set(Array(Set(keys)).sorted(), forKey: savedKeysKey)
    }

    static func markSaved(_ canonicalKey: String, defaults: UserDefaults? = nil) {
        guard let defaults = defaults ?? UserDefaults(suiteName: appGroup) else { return }
        var keys = Set(defaults.stringArray(forKey: savedKeysKey) ?? [])
        keys.insert(canonicalKey)
        defaults.set(Array(keys).sorted(), forKey: savedKeysKey)
    }

    static func pending(defaults: UserDefaults? = nil) -> [WatchLaterInboxEntry] {
        guard let defaults = defaults ?? UserDefaults(suiteName: appGroup) else { return [] }
        var entries = (defaults.data(forKey: entriesKey)).flatMap { try? JSONDecoder().decode([WatchLaterInboxEntry].self, from: $0) } ?? []
        let known = Set(entries.map(\.urlString))
        for value in defaults.stringArray(forKey: legacyKey) ?? [] where !known.contains(value) {
            entries.append(WatchLaterInboxEntry(id: UUID(), urlString: value, suggestedTitle: nil, enqueuedAt: .now))
        }
        if defaults.object(forKey: legacyKey) != nil {
            if persist(entries, defaults: defaults) { defaults.removeObject(forKey: legacyKey) }
        }
        return entries
    }

    @discardableResult
    static func acknowledge(_ id: UUID, defaults: UserDefaults? = nil) -> Bool {
        guard let defaults = defaults ?? UserDefaults(suiteName: appGroup) else { return false }
        let entries = pending(defaults: defaults).filter { $0.id != id }
        return persist(entries, defaults: defaults)
    }

    private static func persist(_ entries: [WatchLaterInboxEntry], defaults: UserDefaults) -> Bool {
        guard let data = try? JSONEncoder().encode(entries) else { return false }
        defaults.set(data, forKey: entriesKey)
        return defaults.data(forKey: entriesKey) == data
    }
}
