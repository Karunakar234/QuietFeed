import Foundation
import SwiftData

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
