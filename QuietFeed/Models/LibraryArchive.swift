import Foundation

struct LibraryArchive: Codable, Equatable, Sendable {
    static let currentVersion = 1

    let version: Int
    let exportedAt: Date
    let savedItems: [SavedItemRecord]
    let collections: [CollectionRecord]
    let memberships: [MembershipRecord]
    let history: [HistoryRecord]

    struct SavedItemRecord: Codable, Equatable, Sendable {
        let canonicalKey: String
        let platformID: String
        let urlString: String
        let title: String
        let savedAt: Date
        let thumbnailURLString: String?
        let creatorName: String?
        let mediaType: String
        let totalDuration: Double?
        let playbackPosition: Double
        let lastPlayedAt: Date?
        let isFavorite: Bool
        let tags: [String]
        let availability: String
    }

    struct CollectionRecord: Codable, Equatable, Sendable {
        let id: UUID
        let name: String
        let sortOrder: Int
        let createdAt: Date
        let description: String
        let symbolName: String
        let coverArtworkURLString: String?
    }

    struct MembershipRecord: Codable, Equatable, Sendable {
        let collectionID: UUID
        let canonicalKey: String
    }

    struct HistoryRecord: Codable, Equatable, Sendable {
        let canonicalKey: String
        let platformID: String
        let urlString: String
        let title: String
        let position: Double
        let totalDuration: Double?
        let updatedAt: Date
    }
}

enum LibraryArchiveError: LocalizedError, Equatable {
    case fileTooLarge
    case unsupportedVersion(Int)
    case tooManyRecords
    case invalidURL
    case invalidMembership
    case malformedData

    var errorDescription: String? {
        switch self {
        case .fileTooLarge: "The library archive is larger than the 5 MB safety limit."
        case .unsupportedVersion(let version): "Library archive version \(version) is not supported."
        case .tooManyRecords: "The archive contains more records than QuietFeed can safely import at once."
        case .invalidURL: "The archive contains an invalid or insecure media URL."
        case .invalidMembership: "The archive contains an invalid collection membership."
        case .malformedData: "The selected file is not a valid QuietFeed library archive."
        }
    }
}

enum LibraryArchiveCodec {
    static let maximumBytes = 5 * 1_024 * 1_024
    static let maximumRecords = 50_000

    static func makeArchive(saved: [WatchLaterItem], collections: [SavedCollection],
                            memberships: [SavedCollectionMembership], history: [PlaybackHistoryItem],
                            includeHistory: Bool = true, exportedAt: Date = .now) -> LibraryArchive {
        LibraryArchive(
            version: LibraryArchive.currentVersion,
            exportedAt: exportedAt,
            savedItems: saved.map {
                .init(canonicalKey: $0.canonicalKey, platformID: $0.platformID, urlString: $0.urlString,
                      title: $0.title, savedAt: $0.savedAt, thumbnailURLString: $0.thumbnailURLString,
                      creatorName: $0.creatorName, mediaType: $0.mediaTypeRawValue,
                      totalDuration: $0.totalDuration, playbackPosition: $0.playbackPosition,
                      lastPlayedAt: $0.lastPlayedAt, isFavorite: $0.isFavorite, tags: $0.tags,
                      availability: $0.availabilityRawValue)
            },
            collections: collections.map {
                .init(id: $0.id, name: $0.name, sortOrder: $0.sortOrder, createdAt: $0.createdAt,
                      description: $0.collectionDescription, symbolName: $0.symbolName,
                      coverArtworkURLString: $0.coverArtworkURLString)
            },
            memberships: memberships.map { .init(collectionID: $0.collectionID, canonicalKey: $0.itemKey) },
            history: includeHistory ? history.map {
                .init(canonicalKey: $0.canonicalKey, platformID: $0.platformID, urlString: $0.urlString,
                      title: $0.title, position: $0.position, totalDuration: $0.totalDuration,
                      updatedAt: $0.updatedAt)
            } : []
        )
    }

    static func encode(_ archive: LibraryArchive) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(archive)
    }

    static func decodeAndValidate(_ data: Data) throws -> LibraryArchive {
        guard data.count <= maximumBytes else { throw LibraryArchiveError.fileTooLarge }
        let archive: LibraryArchive
        do {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            archive = try decoder.decode(LibraryArchive.self, from: data)
        } catch {
            throw LibraryArchiveError.malformedData
        }
        guard archive.version == LibraryArchive.currentVersion else {
            throw LibraryArchiveError.unsupportedVersion(archive.version)
        }
        let recordCount = archive.savedItems.count + archive.collections.count + archive.memberships.count + archive.history.count
        guard recordCount <= maximumRecords else { throw LibraryArchiveError.tooManyRecords }
        let savedKeys = Set(archive.savedItems.map(\.canonicalKey))
        let collectionIDs = Set(archive.collections.map(\.id))
        guard archive.memberships.allSatisfy({ savedKeys.contains($0.canonicalKey) && collectionIDs.contains($0.collectionID) }) else {
            throw LibraryArchiveError.invalidMembership
        }
        let urls = archive.savedItems.map(\.urlString) + archive.history.map(\.urlString)
        guard urls.allSatisfy({ value in
            guard let url = URL(string: value), url.scheme?.lowercased() == "https", url.host != nil else { return false }
            return url.user == nil && url.password == nil
        }) else { throw LibraryArchiveError.invalidURL }
        return archive
    }
}
