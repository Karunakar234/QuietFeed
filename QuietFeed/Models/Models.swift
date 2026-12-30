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

/// A signed-in session. `id` is also the identifier of its private website data store,
/// so each account keeps its own cookies.
@Model
final class Account {
    @Attribute(.unique) var id: UUID
    var platformID: String
    var label: String
    var isActive: Bool
    var createdAt: Date

    /// Canonical video keys and whole seconds only. Removed with this account.
    var youtubeMomentsData: Data?

    func moments(for key: String) -> [Int] {
        guard platformID == "youtube", let data = youtubeMomentsData,
              let records = try? JSONDecoder().decode([String: [Int]].self, from: data) else { return [] }
        return records[key] ?? []
    }

    enum MomentError: Error { case invalidMoment }

    func setMoment(_ second: Int, for key: String, saved: Bool) throws {
        guard platformID == "youtube", key.hasPrefix("youtube:video:"), (0...604800).contains(second) else {
            throw MomentError.invalidMoment
        }
        var records = try youtubeMomentsData.map {
            try JSONDecoder().decode([String: [Int]].self, from: $0)
        } ?? [:]
        var values = Set(records[key] ?? [])
        if saved { values.insert(second) } else { values.remove(second) }
        records[key] = values.isEmpty ? nil : values.sorted()
        if records.isEmpty { youtubeMomentsData = nil }
        else { youtubeMomentsData = try JSONEncoder().encode(records) }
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
