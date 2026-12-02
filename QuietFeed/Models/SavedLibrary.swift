import Foundation
import SwiftData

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

    init(canonicalKey: String, platformID: String, url: URL, title: String,
         position: Double, wasPlaying: Bool, accountID: UUID?, updatedAt: Date = .now) {
        self.canonicalKey = canonicalKey
        self.platformID = platformID
        self.urlString = url.absoluteString
        self.title = title
        self.position = max(0, position)
        self.wasPlaying = wasPlaying
        self.accountID = accountID
        self.updatedAt = updatedAt
    }

    var url: URL? { URL(string: urlString) }

    func update(url: URL, position: Double, wasPlaying: Bool, accountID: UUID?, at date: Date = .now) {
        urlString = url.absoluteString
        self.position = max(0, position)
        self.wasPlaying = wasPlaying
        self.accountID = accountID
        updatedAt = date
    }
}

@Model
final class SavedCollection {
    @Attribute(.unique) var id: UUID
    var name: String
    var sortOrder: Int
    var createdAt: Date

    init(id: UUID = UUID(), name: String, sortOrder: Int, createdAt: Date = .now) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.createdAt = createdAt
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

    init?(item: WatchLaterItem, memberships: [SavedCollectionMembership]) {
        guard let url = item.url else { return nil }
        canonicalKey = item.canonicalKey
        platformID = item.platformID
        self.url = url
        title = item.title
        savedAt = item.savedAt
        collectionIDs = memberships.filter { $0.itemKey == item.canonicalKey }.map(\.collectionID)
    }

    func restoredItem() -> WatchLaterItem {
        WatchLaterItem(canonicalKey: canonicalKey, platformID: platformID, url: url, title: title, savedAt: savedAt)
    }

    func restoredMemberships() -> [SavedCollectionMembership] {
        collectionIDs.map { SavedCollectionMembership(collectionID: $0, itemKey: canonicalKey) }
    }
}
