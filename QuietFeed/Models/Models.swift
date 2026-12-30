import Foundation
import SwiftData

enum PlatformStartPage: String, CaseIterable, Identifiable {
    case home
    case search
    case subscriptions

    var id: Self { self }
    var title: String {
        switch self {
        case .home: "Home"
        case .search: "Search"
        case .subscriptions: "Subscriptions"
        }
    }
}

/// One per platform: whether it's on the home screen and which filters are on.
@Model
final class PlatformSetting {
    @Attribute(.unique) var platformID: String
    var isEnabled: Bool
    var ruleToggles: [String: Bool]
    var sortOrder: Int
    /// Starred on Home; favourites sort ahead of the rest. Defaults keep existing stores migrating cleanly.
    var isFavorite: Bool = false
    /// When the platform was last opened, for Home's "Jump back in" row.
    var lastOpenedAt: Date? = nil
    /// Where a normal launcher opens this platform. Direct links always take precedence.
    var startPageRawValue: String = PlatformStartPage.home.rawValue

    var startPage: PlatformStartPage {
        get { PlatformStartPage(rawValue: startPageRawValue) ?? .home }
        set { startPageRawValue = newValue.rawValue }
    }

    func preferredStartURL(for platform: Platform) -> URL? {
        guard platform.id == "youtube" else { return nil }
        switch startPage {
        case .home: return nil
        case .search: return URL(string: "https://m.youtube.com/results")
        case .subscriptions: return URL(string: "https://m.youtube.com/feed/subscriptions")
        }
    }

    init(platformID: String, isEnabled: Bool = false, ruleToggles: [String: Bool] = [:], sortOrder: Int = 0) {
        self.platformID = platformID
        self.isEnabled = isEnabled
        self.ruleToggles = ruleToggles
        self.sortOrder = sortOrder
    }
}

struct YouTubeMoment: Codable, Identifiable {
    let key: String
    let second: Int
    var title: String?
    var label: String?
    var id: String { key + "@" + String(second) }

    var url: URL? {
        guard key.hasPrefix("youtube:video:"), (0...604800).contains(second) else { return nil }
        let video = String(key.dropFirst("youtube:video:".count))
        guard video.wholeMatch(of: #/[a-zA-Z0-9_-]{1,128}/#) != nil else { return nil }
        return URL(string: "https://m.youtube.com/watch?v=" + video)
    }

    func matches(_ query: String, displayTitle: String) -> Bool {
        let clock = String(format: "%d:%02d", second / 60, second % 60)
        let fields = [label ?? "", displayTitle, clock].joined(separator: " ")
        return query.split(whereSeparator: { $0.isWhitespace }).allSatisfy {
            fields.localizedStandardContains(String($0))
        }
    }
}

struct YouTubeCreator: Codable, Identifiable {
    let path: String
    let name: String
    var id: String { path.hasPrefix("@") ? path.lowercased() : path }

    enum Destination: String { case home = "", videos = "/videos", playlists = "/playlists" }

    func url(_ destination: Destination = .home) -> URL? {
        guard path.wholeMatch(of: #/@[\p{L}\p{N}\p{M}_.-]{1,64}|channel\/UC[A-Za-z0-9_-]{22}/#) != nil else { return nil }
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "m.youtube.com"
        parts.path = "/" + path + destination.rawValue
        return parts.url
    }
}

/// A signed-in session. `id` is also the identifier of its private website data store,
/// so each account keeps its own cookies.
@Model
final class Account {
    @Attribute(.unique) var id: UUID
    var platformID: String
    var label: String
    var isActive: Bool
    var createdAt: Date

    var youtubePlaylistsData: Data?

    func youtubePlaylists() throws -> [YouTubePlaylist] {
        guard platformID == "youtube", let data = youtubePlaylistsData else { return [] }
        return try JSONDecoder().decode([YouTubePlaylist].self, from: data)
    }

    var pinnedCreatorsData: Data?

    var pinnedCreators: [YouTubeCreator] {
        guard platformID == "youtube", let data = pinnedCreatorsData,
              let rows = try? JSONDecoder().decode([YouTubeCreator].self, from: data) else { return [] }
        return rows.filter { $0.url() != nil }
    }

    func setPinnedCreator(_ creator: YouTubeCreator, pinned: Bool) throws {
        guard platformID == "youtube", creator.url() != nil else { return }
        var rows = try pinnedCreatorsData.map { try JSONDecoder().decode([YouTubeCreator].self, from: $0) } ?? []
        rows.removeAll { $0.id == creator.id }
        if pinned { rows.insert(creator, at: 0) }
        if rows.isEmpty { pinnedCreatorsData = nil }
        else { pinnedCreatorsData = try JSONEncoder().encode(rows) }
    }

    /// Explicit bookmarks stay on the account and are removed with it.
    var youtubeMomentsData: Data?

    enum MomentError: Error { case invalidMoment }

    private func readMoments() throws -> [YouTubeMoment] {
        guard platformID == "youtube", let data = youtubeMomentsData else { return [] }
        let decoder = JSONDecoder()
        if let rows = try? decoder.decode([YouTubeMoment].self, from: data) { return rows }
        // Before named bookmarks, the account stored a map of video keys to seconds.
        let legacy = try decoder.decode([String: [Int]].self, from: data)
        return legacy.keys.sorted().flatMap { key in
            Set(legacy[key] ?? []).sorted().map { YouTubeMoment(key: key, second: $0) }
        }
    }

    var savedMoments: [YouTubeMoment] {
        ((try? readMoments()) ?? []).filter { $0.url != nil }
    }

    func moments(for key: String) -> [Int] {
        savedMoments.filter { $0.key == key }.map { $0.second }.sorted()
    }

    func setMoment(_ second: Int, for key: String, saved: Bool, title: String? = nil) throws {
        let row = YouTubeMoment(key: key, second: second, title: title.map { String($0.prefix(180)) })
        guard platformID == "youtube", row.url != nil else { throw MomentError.invalidMoment }
        var rows = try readMoments()
        if saved {
            if let index = rows.firstIndex(where: { $0.id == row.id }) {
                if let title = row.title { rows[index].title = title }
            } else { rows.insert(row, at: 0) }
        } else { rows.removeAll { $0.id == row.id } }
        if rows.isEmpty { youtubeMomentsData = nil }
        else { youtubeMomentsData = try JSONEncoder().encode(rows) }
    }

    func renameMoment(_ id: String, label: String) throws {
        var rows = try readMoments()
        guard let index = rows.firstIndex(where: { $0.id == id }) else { throw MomentError.invalidMoment }
        let clean = label.trimmingCharacters(in: .whitespacesAndNewlines)
        rows[index].label = clean.isEmpty ? nil : String(clean.prefix(80))
        youtubeMomentsData = try JSONEncoder().encode(rows)
    }

    init(id: UUID = UUID(), platformID: String, label: String, isActive: Bool = true, createdAt: Date = .now) {
        self.id = id
        self.platformID = platformID
        self.label = label
        self.isActive = isActive
        self.createdAt = createdAt
    }
}

/// Keeps the per-platform active-account invariant in one place. Existing installations
/// retain their active Main account and its UUID-backed WebKit store.
enum AccountSelection {
    static func activeAccount(for platformID: String, in accounts: [Account]) -> Account? {
        let platformAccounts = accounts.filter { $0.platformID == platformID }
        return platformAccounts.first(where: \.isActive)
            ?? platformAccounts.sorted { $0.createdAt < $1.createdAt }.first
    }

    static func restorationAccount(for key: BrowserSessionKey, in accounts: [Account]) -> Account? {
        accounts.first {
            $0.platformID == key.platformID && $0.id == key.dataStoreID
        }
    }

    static func select(_ selected: Account, in accounts: [Account]) {
        for account in accounts where account.platformID == selected.platformID {
            account.isActive = account.id == selected.id
        }
    }

    /// Repairs legacy data only when necessary; it never replaces an existing account UUID.
    @discardableResult
    static func ensureActiveAccount(for platformID: String, in accounts: [Account]) -> Account? {
        guard let selected = activeAccount(for: platformID, in: accounts) else { return nil }
        select(selected, in: accounts)
        return selected
    }
}
