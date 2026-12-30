import Foundation
import SwiftData

enum MediaType: String, Codable, CaseIterable {
    case video
    case audio
    case playlist
    case liveStream
    case unknown
}

enum MediaMetadataStatus: String, Codable {
    case unavailable
    case partial
    case available
    case removed
}

enum MediaAvailability: String, Codable, CaseIterable {
    case unknown
    case available
    case unavailable
    case removed
}

enum MediaMetadataSource: String, Codable {
    case none
    case providerPage
    case shareExtension
    case user
}

/// A privacy-safe snapshot of metadata exposed by the currently loaded provider page.
/// The app never guesses absent fields and never reads cookies or account data.
struct MediaMetadata: Equatable, Sendable {
    let canonicalKey: String
    let title: String?
    let thumbnailURL: URL?
    let creatorName: String?
    let creatorArtworkURL: URL?
    let duration: TimeInterval?
    let mediaType: MediaType
    let status: MediaMetadataStatus
}

@Model
final class PlaybackHistoryItem {
    @Attribute(.unique) var canonicalKey: String
    var platformID: String
    var urlString: String
    var title: String
    var position: Double
    var wasPlaying: Bool
    var accountID: UUID?
    var updatedAt: Date
    // Optional/defaulted properties keep existing SwiftData rows migration-safe.
    var thumbnailURLString: String? = nil
    var creatorName: String? = nil
    var creatorArtworkURLString: String? = nil
    var totalDuration: Double? = nil
    var mediaTypeRawValue: String = MediaType.unknown.rawValue
    var metadataStatusRawValue: String = MediaMetadataStatus.unavailable.rawValue

    init(canonicalKey: String, platformID: String, url: URL, title: String,
         position: Double, wasPlaying: Bool, accountID: UUID?, updatedAt: Date = .now) {
        self.canonicalKey = Self.storageKey(content: canonicalKey, account: accountID)
        self.platformID = platformID
        self.urlString = url.absoluteString
        self.title = title
        self.position = position.isFinite ? max(0, position) : 0
        self.wasPlaying = wasPlaying
        self.accountID = accountID
        self.updatedAt = updatedAt
    }

    var url: URL? { URL(string: urlString) }
    var thumbnailURL: URL? { thumbnailURLString.flatMap(URL.init(string:)) }
    var creatorArtworkURL: URL? { creatorArtworkURLString.flatMap(URL.init(string:)) }
    var mediaType: MediaType { MediaType(rawValue: mediaTypeRawValue) ?? .unknown }
    var metadataStatus: MediaMetadataStatus {
        MediaMetadataStatus(rawValue: metadataStatusRawValue) ?? .unavailable
    }
    var progress: Double? {
        guard position.isFinite, let totalDuration, totalDuration.isFinite, totalDuration > 0 else { return nil }
        return min(max(position / totalDuration, 0), 1)
    }
    var remainingDuration: TimeInterval? {
        guard position.isFinite, let totalDuration, totalDuration.isFinite, totalDuration > 0 else { return nil }
        return max(0, totalDuration - max(0, position))
    }

    // Keep the existing SwiftData unique column. Only the storage layer sees
    // the account prefix. Links, widgets, metadata and archives use contentKey.
    static func storageKey(content: String, account: UUID?) -> String {
        guard let account else { return content }
        return "account/\(account.uuidString)/" + content
    }

    var contentKey: String {
        let prefix = Self.storageKey(content: "", account: accountID)
        return canonicalKey.hasPrefix(prefix) ? String(canonicalKey.dropFirst(prefix.count)) : canonicalKey
    }

    static func visible(_ rows: [PlaybackHistoryItem], accounts: [Account]) -> [PlaybackHistoryItem] {
        let groups = Dictionary(grouping: accounts, by: \.platformID)
        let active = groups.compactMapValues { group in
            group.first(where: \.isActive)?.id
        }
        return rows.filter { row in
            guard let owner = row.accountID else { return groups[row.platformID] == nil }
            // Unresolved legacy conflicts remain stored but cannot supply another profile's resume link.
            return active[row.platformID] == owner && row.canonicalKey.hasPrefix(storageKey(content: "", account: owner))
        }
    }

    /// Input is active-account history, newest first. Apply the shelf limit after filtering.
    static func continueWatching(_ rows: [PlaybackHistoryItem], platformIDs: Set<String>) -> [PlaybackHistoryItem] {
        var seen = Set<String>()
        var result: [PlaybackHistoryItem] = []
        for item in rows {
            guard platformIDs.contains(item.platformID), item.position.isFinite, item.position > 0,
                  item.mediaType != .liveStream, item.url != nil, (item.progress ?? 0) < 0.9,
                  seen.insert(item.contentKey).inserted else { continue }
            result.append(item)
            if result.count == 8 { break }
        }
        return result
    }

    func update(url: URL, position: Double, wasPlaying: Bool, accountID: UUID?, at date: Date = .now) {
        guard self.accountID == accountID else { return }
        guard position.isFinite else { return }
        urlString = url.absoluteString
        self.position = max(0, position)
        self.wasPlaying = wasPlaying
        self.accountID = accountID
        updatedAt = date
    }

    func apply(_ metadata: MediaMetadata) {
        guard metadata.canonicalKey == contentKey else { return }
        if let title = metadata.title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.title = title
        }
        thumbnailURLString = metadata.thumbnailURL?.absoluteString ?? thumbnailURLString
        creatorName = metadata.creatorName ?? creatorName
        creatorArtworkURLString = metadata.creatorArtworkURL?.absoluteString ?? creatorArtworkURLString
        if let duration = metadata.duration, duration.isFinite, duration > 0 {
            totalDuration = duration
        }
        if metadata.mediaType != .unknown {
            mediaTypeRawValue = metadata.mediaType.rawValue
        }
        metadataStatusRawValue = metadata.status.rawValue
    }
}

@Model
final class SavedCollection {
    @Attribute(.unique) var id: UUID
    var name: String
    var sortOrder: Int
    var createdAt: Date
    var collectionDescription: String = ""
    var symbolName: String = "rectangle.stack.fill"
    var coverArtworkURLString: String? = nil

    init(id: UUID = UUID(), name: String, sortOrder: Int, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.createdAt = createdAt
    }
}

enum SmartCollectionKind: String, CaseIterable, Identifiable, Codable {
    case recentlyAdded
    case recentlyPlayed
    case unfinished
    case completed
    case longMedia
    case shortMedia
    case music
    case playlists
    case favorites

    var id: Self { self }
}

struct UniversalLibraryItem: Identifiable, Equatable {
    let canonicalKey: String
    let platformID: String
    let url: URL?
    let title: String
    let thumbnailURL: URL?
    let creatorName: String?
    let mediaType: MediaType
    let duration: TimeInterval?
    let position: TimeInterval
    let dateAdded: Date?
    let lastPlayed: Date?
    let isFavorite: Bool
    let tags: [String]
    let availability: MediaAvailability
    let isSaved: Bool

    var id: String { canonicalKey }
    var progress: Double? {
        guard position.isFinite, let duration, duration.isFinite, duration > 0 else { return nil }
        return min(max(position / duration, 0), 1)
    }
    var isCompleted: Bool { progress.map { $0 >= 0.9 } ?? false }
}

/// Music counts for the library's Music section. Every number comes from QuietFeed's own stores;
/// provider lists (liked music, playlists, albums, artists, podcasts) have no verified route and are not counted.
enum MusicLibraryCounts {
    struct Row: Equatable {
        let title: String
        let symbol: String
        let count: Int
    }

    static func count(platformIDs: [String], in platformID: String) -> Int {
        platformIDs.count { $0 == platformID }
    }

    /// Rows with a real count above zero, in a fixed order.
    static func rows(recentlyPlayed: Int, watchLater: Int, imported: Int) -> [Row] {
        [
            Row(title: "Recently Played", symbol: "clock.arrow.circlepath", count: recentlyPlayed),
            Row(title: "Watch Later", symbol: "bookmark.fill", count: watchLater),
            Row(title: "Imported Audio", symbol: "square.and.arrow.down", count: imported)
        ].filter { $0.count > 0 }
    }
}

enum UniversalLibraryLogic {
    static func merge(saved: [WatchLaterItem], history: [PlaybackHistoryItem]) -> [UniversalLibraryItem] {
        let savedByKey = Dictionary(saved.map { ($0.canonicalKey, $0) }, uniquingKeysWith: { first, _ in first })
        let historyByKey = Dictionary(history.map { ($0.contentKey, $0) }, uniquingKeysWith: { first, second in
            first.updatedAt >= second.updatedAt ? first : second
        })
        let keys = Set(savedByKey.keys).union(historyByKey.keys)
        return keys.compactMap { key in
            let savedItem = savedByKey[key]
            let historyItem = historyByKey[key]
            let url = historyItem?.url ?? savedItem?.url
            guard url != nil else { return nil }
            return UniversalLibraryItem(
                canonicalKey: key,
                platformID: historyItem?.platformID ?? savedItem?.platformID ?? "",
                url: url,
                title: preferredTitle(saved: savedItem, history: historyItem),
                thumbnailURL: historyItem?.thumbnailURL ?? savedItem?.thumbnailURL,
                creatorName: historyItem?.creatorName ?? savedItem?.creatorName,
                mediaType: historyItem.flatMap { $0.mediaType == .unknown ? nil : $0.mediaType } ?? savedItem?.mediaType ?? .unknown,
                duration: historyItem?.totalDuration ?? savedItem?.totalDuration,
                position: historyItem?.position ?? 0,
                dateAdded: savedItem?.savedAt,
                lastPlayed: historyItem?.updatedAt,
                isFavorite: savedItem?.isFavorite ?? false,
                tags: savedItem?.tags ?? [],
                availability: savedItem?.availability ?? .unknown,
                isSaved: savedItem != nil
            )
        }
    }

    static func items(_ items: [UniversalLibraryItem], in kind: SmartCollectionKind, now: Date = .now) -> [UniversalLibraryItem] {
        switch kind {
        case .recentlyAdded:
            return items.filter { ($0.dateAdded ?? .distantPast) >= now.addingTimeInterval(-30 * 86_400) }
        case .recentlyPlayed:
            return items.filter { $0.lastPlayed != nil }.sorted { ($0.lastPlayed ?? .distantPast) > ($1.lastPlayed ?? .distantPast) }
        case .unfinished:
            return items.filter { ($0.progress ?? 0) > 0 && !$0.isCompleted }
        case .completed:
            return items.filter(\.isCompleted)
        case .longMedia:
            return items.filter { item in
                guard let duration = item.duration, duration.isFinite else { return false }
                return duration >= 20 * 60
            }
        case .shortMedia:
            return items.filter { item in
                guard let duration = item.duration, duration.isFinite, duration > 0 else { return false }
                return duration <= 10 * 60
            }
        case .music:
            return items.filter { $0.mediaType == .audio }
        case .playlists:
            return items.filter { $0.mediaType == .playlist }
        case .favorites:
            return items.filter(\.isFavorite)
        }
    }

    static func search(_ items: [UniversalLibraryItem], query: String) -> [UniversalLibraryItem] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return items }
        return items.filter {
            $0.title.localizedStandardContains(query)
                || ($0.creatorName?.localizedStandardContains(query) ?? false)
                || $0.platformID.localizedStandardContains(query)
                || $0.tags.contains { $0.localizedStandardContains(query) }
        }
    }

    private static func preferredTitle(saved: WatchLaterItem?, history: PlaybackHistoryItem?) -> String {
        if saved?.isTitleUserEdited == true { return saved?.title ?? history?.title ?? "Saved media" }
        return history?.title ?? saved?.title ?? "Saved media"
    }
}

/// A join record keeps one saved video reusable across any number of collections.
/// Existing WatchLaterItem records need no migration and remain the source of truth.
@Model
final class SavedCollectionMembership {
    @Attribute(.unique) var id: String
    var collectionID: UUID
    var itemKey: String

    init(collectionID: UUID, itemKey: String) {
        self.id = Self.identifier(collectionID: collectionID, itemKey: itemKey)
        self.collectionID = collectionID
        self.itemKey = itemKey
    }

    static func identifier(collectionID: UUID, itemKey: String) -> String {
        "\(collectionID.uuidString)|\(itemKey)"
    }
}

enum SavedLibraryLogic {
    static func contains(itemKey: String, in collectionID: UUID, memberships: [SavedCollectionMembership]) -> Bool {
        memberships.contains { $0.collectionID == collectionID && $0.itemKey == itemKey }
    }

    static func membershipsToDelete(withCollectionID collectionID: UUID,
                                    memberships: [SavedCollectionMembership]) -> [SavedCollectionMembership] {
        memberships.filter { $0.collectionID == collectionID }
    }

    static func membershipsToDelete(withItemKey itemKey: String,
                                    memberships: [SavedCollectionMembership]) -> [SavedCollectionMembership] {
        memberships.filter { $0.itemKey == itemKey }
    }
}

struct SavedItemRemovalSnapshot {
    let canonicalKey: String
    let platformID: String
    let url: URL
    let title: String
    let savedAt: Date
    let collectionIDs: [UUID]
    let isTitleUserEdited: Bool
    let thumbnailURLString: String?
    let creatorName: String?
    let creatorArtworkURLString: String?
    let mediaTypeRawValue: String
    let totalDuration: Double?
    let playbackPosition: Double
    let lastPlayedAt: Date?
    let lastMetadataRefresh: Date?
    let isFavorite: Bool
    let tagsString: String
    let availabilityRawValue: String
    let metadataSourceRawValue: String

    init?(item: WatchLaterItem, memberships: [SavedCollectionMembership]) {
        guard let url = item.url else { return nil }
        canonicalKey = item.canonicalKey
        platformID = item.platformID
        self.url = url
        title = item.title
        savedAt = item.savedAt
        isTitleUserEdited = item.isTitleUserEdited
        thumbnailURLString = item.thumbnailURLString
        creatorName = item.creatorName
        creatorArtworkURLString = item.creatorArtworkURLString
        mediaTypeRawValue = item.mediaTypeRawValue
        totalDuration = item.totalDuration
        playbackPosition = item.playbackPosition
        lastPlayedAt = item.lastPlayedAt
        lastMetadataRefresh = item.lastMetadataRefresh
        isFavorite = item.isFavorite
        tagsString = item.tagsString
        availabilityRawValue = item.availabilityRawValue
        metadataSourceRawValue = item.metadataSourceRawValue
        collectionIDs = memberships.filter { $0.itemKey == item.canonicalKey }.map(\.collectionID)
    }

    func restoredItem() -> WatchLaterItem {
        let item = WatchLaterItem(canonicalKey: canonicalKey, platformID: platformID, url: url, title: title, savedAt: savedAt)
        item.isTitleUserEdited = isTitleUserEdited
        item.thumbnailURLString = thumbnailURLString
        item.creatorName = creatorName
        item.creatorArtworkURLString = creatorArtworkURLString
        item.mediaTypeRawValue = mediaTypeRawValue
        item.totalDuration = totalDuration
        item.playbackPosition = playbackPosition
        item.lastPlayedAt = lastPlayedAt
        item.lastMetadataRefresh = lastMetadataRefresh
        item.isFavorite = isFavorite
        item.tagsString = tagsString
        item.availabilityRawValue = availabilityRawValue
        item.metadataSourceRawValue = metadataSourceRawValue
        return item
    }

    func restoredMemberships() -> [SavedCollectionMembership] {
        collectionIDs.map { SavedCollectionMembership(collectionID: $0, itemKey: canonicalKey) }
    }
}

/// Repair old identities in place. Never resolve a uniqueness conflict by
/// overwriting a saved title, its memberships or another account's history.
enum MediaIdentityRepair {
    static func apply(saved: [WatchLaterItem], history: [PlaybackHistoryItem],
                      memberships: [SavedCollectionMembership]) {
        let providers = SharedWatchLaterValidator.defaultProviders
        var keys = Set(saved.map(\.canonicalKey))
        let grouped = Dictionary(grouping: memberships, by: \.itemKey)
        var membershipIDs = Set(memberships.map(\.id))
        for item in saved {
            guard let url = item.url,
                  let link = SharedWatchLaterValidator.validate(url, providers: providers) else { continue }
            if item.platformID != link.platformID { item.platformID = link.platformID }
            let old = item.canonicalKey
            guard old != link.canonicalKey, !keys.contains(link.canonicalKey) else { continue }
            let members = grouped[old] ?? []
            let targets = members.map {
                SavedCollectionMembership.identifier(collectionID: $0.collectionID, itemKey: link.canonicalKey)
            }
            guard membershipIDs.isDisjoint(with: targets) else { continue }
            item.canonicalKey = link.canonicalKey
            keys.insert(link.canonicalKey)
            for (member, target) in zip(members, targets) {
                member.itemKey = link.canonicalKey
                member.id = target
                membershipIDs.insert(target)
            }
        }
        var historyKeys = Set(history.map(\.canonicalKey))
        for row in history where !row.canonicalKey.hasPrefix("account/") {
            guard let url = row.url,
                  let link = SharedWatchLaterValidator.validate(url, providers: providers),
                  link.hasStableContentID else { continue }
            // Do not transfer an account ID to a different service.
            guard row.platformID == link.platformID || (row.platformID == "max" && link.platformID == "hbo_max") else { continue }
            let target = PlaybackHistoryItem.storageKey(content: link.canonicalKey, account: row.accountID)
            guard target != row.canonicalKey, historyKeys.insert(target).inserted else { continue }
            row.platformID = link.platformID
            row.canonicalKey = target
        }
    }
}
