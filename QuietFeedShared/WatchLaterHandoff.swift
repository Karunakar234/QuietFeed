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
    static let defaultProviders = [
        SharedWatchLaterProvider(id: "youtube", name: "YouTube", allowedHosts: ["youtube.com", "youtu.be"]),
        SharedWatchLaterProvider(id: "youtube_music", name: "YouTube Music", allowedHosts: ["music.youtube.com"]),
        SharedWatchLaterProvider(id: "netflix", name: "Netflix", allowedHosts: ["netflix.com"]),
        SharedWatchLaterProvider(id: "spotify", name: "Spotify", allowedHosts: ["open.spotify.com"]),
        SharedWatchLaterProvider(id: "instagram", name: "Instagram", allowedHosts: ["instagram.com"]),
        SharedWatchLaterProvider(id: "amazon_prime", name: "Prime Video", allowedHosts: ["primevideo.com", "amazon.com"]),
        SharedWatchLaterProvider(id: "disney_plus", name: "Disney+", allowedHosts: ["disneyplus.com"]),
        SharedWatchLaterProvider(id: "hulu", name: "Hulu", allowedHosts: ["hulu.com"]),
        SharedWatchLaterProvider(id: "max", name: "Max", allowedHosts: ["max.com"]),
        SharedWatchLaterProvider(id: "paramount_plus", name: "Paramount+", allowedHosts: ["paramountplus.com"]),
        SharedWatchLaterProvider(id: "peacock", name: "Peacock", allowedHosts: ["peacocktv.com"])
    ]

    static func validate(_ input: URL, providers: [SharedWatchLaterProvider]) -> SharedValidatedWatchLaterLink? {
        guard input.scheme?.lowercased() == "https", let host = input.host()?.lowercased() else { return nil }
        guard let provider = providers.first(where: { provider in
            provider.allowedHosts.contains { host == $0 || host.hasSuffix("." + $0) }
        }) else { return nil }

        var components = URLComponents(url: input, resolvingAgainstBaseURL: false)
        components?.fragment = nil
        let queryItems = components?.queryItems
        components?.queryItems = queryItems?.filter {
            !["utm_source", "utm_medium", "utm_campaign", "si", "feature"].contains($0.name.lowercased())
        }
        guard let normalized = components?.url else { return nil }
        let contentID = providerContentID(platformID: provider.id, url: normalized)
        let key = contentID.map { "\(provider.id):\($0)" } ?? "\(provider.id):\(normalized.absoluteString)"
        return SharedValidatedWatchLaterLink(platformID: provider.id, url: normalized, canonicalKey: key,
                                             hasStableContentID: contentID != nil)
    }

    private static func providerContentID(platformID: String, url: URL) -> String? {
        let parts = url.pathComponents.filter { $0 != "/" }
        switch platformID {
        case "youtube", "youtube_music":
            if let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "v" })?.value {
                return "video:\(value)"
            }
            if url.host()?.hasSuffix("youtu.be") == true, let first = parts.first { return "video:\(first)" }
        case "netflix":
            if let index = parts.firstIndex(of: "watch"), parts.indices.contains(index + 1) { return "watch:\(parts[index + 1])" }
        case "spotify":
            if parts.count >= 2, ["track", "episode", "show", "album"].contains(parts[0]) { return "\(parts[0]):\(parts[1])" }
        case "instagram":
            if parts.count >= 2, ["p", "reel", "tv"].contains(parts[0]) { return "\(parts[0]):\(parts[1])" }
        case "amazon_prime":
            if let index = parts.firstIndex(where: { $0 == "detail" || $0 == "dp" }), parts.indices.contains(index + 1) {
                return "title:\(parts[index + 1])"
            }
        default:
            if let last = parts.last, !last.isEmpty { return "item:\(last)" }
        }
        return nil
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
        guard !entries.contains(where: { $0.urlString == url.absoluteString }) else { return .duplicate }
        entries.append(WatchLaterInboxEntry(id: UUID(), urlString: url.absoluteString,
                                            suggestedTitle: suggestedTitle, enqueuedAt: .now))
        guard persist(entries, defaults: defaults) else { return .failed }
        return .queued
    }

    static func isKnownSaved(_ canonicalKey: String, defaults: UserDefaults? = nil) -> Bool {
        guard let defaults = defaults ?? UserDefaults(suiteName: appGroup) else { return false }
        return Set(defaults.stringArray(forKey: savedKeysKey) ?? []).contains(canonicalKey)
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
