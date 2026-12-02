import Foundation
import SwiftData

@Model
final class WatchLaterItem {
    @Attribute(.unique) var canonicalKey: String
    var platformID: String
    var urlString: String
    var title: String
    var savedAt: Date
    /// Prevents a later import of the same canonical link from replacing a person's title.
    var isTitleUserEdited: Bool = false

    init(canonicalKey: String, platformID: String, url: URL, title: String, savedAt: Date = .now) {
        self.canonicalKey = canonicalKey
        self.platformID = platformID
        self.urlString = url.absoluteString
        self.title = title
        self.savedAt = savedAt
    }

    var url: URL? { URL(string: urlString) }

    func rename(to value: String) {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        title = value
        isTitleUserEdited = true
    }
}

enum SavedVideoTitle {
    static func pageTitle(_ rawValue: String?, platformName: String) -> String? {
        guard var title = rawValue?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty else { return nil }
        for suffix in [" - YouTube", " | YouTube", " - YouTube Music"] where title.hasSuffix(suffix) {
            title.removeLast(suffix.count)
        }
        title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.caseInsensitiveCompare(platformName) != .orderedSame else { return nil }
        return String(title.prefix(180))
    }

    static func fallback(platformName: String) -> String { "\(platformName) video" }
}

struct ValidatedWatchLaterLink: Equatable {
    let platformID: String
    let url: URL
    let canonicalKey: String
    let hasStableContentID: Bool
}

enum WatchLaterLinkValidator {
    static func validate(_ input: URL, platforms: [Platform]) -> ValidatedWatchLaterLink? {
        guard input.scheme?.lowercased() == "https", let host = input.host()?.lowercased() else { return nil }
        let platform = host == "youtu.be"
            ? platforms.first(where: { $0.id == "youtube" })
            : platforms.first(where: { platform in
                  platform.allowedHosts.contains { host == $0 || host.hasSuffix("." + $0) }
              })
        guard let platform else { return nil }

        var components = URLComponents(url: input, resolvingAgainstBaseURL: false)
        components?.fragment = nil
        let queryItems = components?.queryItems
        components?.queryItems = queryItems?.filter {
            !["utm_source", "utm_medium", "utm_campaign", "si", "feature"].contains($0.name.lowercased())
        }
        guard let normalized = components?.url else { return nil }
        let contentID = providerContentID(platformID: platform.id, url: normalized)
        let key = contentID.map { "\(platform.id):\($0)" } ?? "\(platform.id):\(normalized.absoluteString)"
        return ValidatedWatchLaterLink(platformID: platform.id, url: normalized, canonicalKey: key,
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
            break
        }
        return nil
    }
}

enum WatchLaterInbox {
    private static let key = "watchLaterPendingURLs"
    private static var defaults: UserDefaults? { UserDefaults(suiteName: FocusSurfaces.appGroup) }

    static func enqueue(_ url: URL) {
        guard let defaults else { return }
        var values = defaults.stringArray(forKey: key) ?? []
        if !values.contains(url.absoluteString) { values.append(url.absoluteString) }
        defaults.set(values, forKey: key)
    }

    static func takeAll() -> [URL] {
        guard let defaults else { return [] }
        let values = defaults.stringArray(forKey: key) ?? []
        defaults.removeObject(forKey: key)
        return values.compactMap(URL.init(string:))
    }
}
