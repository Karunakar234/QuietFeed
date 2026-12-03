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
    // Defaulted fields are additive so existing SwiftData stores migrate without losing saved links.
    var thumbnailURLString: String? = nil
    var creatorName: String? = nil
    var creatorArtworkURLString: String? = nil
    var mediaTypeRawValue: String = MediaType.unknown.rawValue
    var totalDuration: Double? = nil
    var playbackPosition: Double = 0
    var lastPlayedAt: Date? = nil
    var lastMetadataRefresh: Date? = nil
    var isFavorite: Bool = false
    var tagsString: String = ""
    var availabilityRawValue: String = MediaAvailability.unknown.rawValue
    var metadataSourceRawValue: String = MediaMetadataSource.none.rawValue

    init(canonicalKey: String, platformID: String, url: URL, title: String, savedAt: Date = .now) {
        self.canonicalKey = canonicalKey
        self.platformID = platformID
        self.urlString = url.absoluteString
        self.title = title
        self.savedAt = savedAt
    }

    var url: URL? { URL(string: urlString) }
    var thumbnailURL: URL? { thumbnailURLString.flatMap(URL.init(string:)) }
    var creatorArtworkURL: URL? { creatorArtworkURLString.flatMap(URL.init(string:)) }
    var mediaType: MediaType { MediaType(rawValue: mediaTypeRawValue) ?? .unknown }
    var availability: MediaAvailability {
        MediaAvailability(rawValue: availabilityRawValue) ?? .unknown
    }
    var metadataSource: MediaMetadataSource {
        MediaMetadataSource(rawValue: metadataSourceRawValue) ?? .none
    }
    var tags: [String] {
        get { tagsString.split(separator: "\n").map(String.init) }
        set {
            tagsString = newValue
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .uniquedCaseInsensitively()
                .joined(separator: "\n")
        }
    }
    var progress: Double? {
        guard let totalDuration, totalDuration.isFinite, totalDuration > 0 else { return nil }
        return min(max(playbackPosition / totalDuration, 0), 1)
    }

    func rename(to value: String) {
        let value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        title = value
        isTitleUserEdited = true
    }
}

private extension Array where Element == String {
    func uniquedCaseInsensitively() -> [String] {
        var seen = Set<String>()
        return filter { seen.insert($0.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)).inserted }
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
        let providers = platforms.map {
            SharedWatchLaterProvider(id: $0.id, name: $0.name,
                                     allowedHosts: $0.allowedHosts + ($0.id == "youtube" ? ["youtu.be"] : []))
        }
        guard let shared = SharedWatchLaterValidator.validate(input, providers: providers) else { return nil }
        return ValidatedWatchLaterLink(platformID: shared.platformID, url: shared.url,
                                       canonicalKey: shared.canonicalKey,
                                       hasStableContentID: shared.hasStableContentID)
    }
}
