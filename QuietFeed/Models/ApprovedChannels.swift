import Foundation
import Observation

/// One YouTube channel a parent allows: its permanent id, its @handle, or both. Never a display name,
/// because anyone can copy a name.
struct ApprovedChannel: Codable, Hashable, Identifiable, Sendable {
    /// `UC…`, 24 characters, compared exactly.
    let channelID: String?
    /// Without the @, lowercased: YouTube treats handles as case-insensitive.
    let handle: String?

    var id: String { channelID ?? "@" + (handle ?? "") }
    /// The handle where there is one, since a person can read it.
    var title: String { handle.map { "@" + $0 } ?? channelID ?? "" }

    /// Nil unless every value given is well formed and there is at least one. This is the only way in, for
    /// typed text, saved data and page messages alike.
    init?(channelID: String?, handle: String?) {
        let id = channelID.flatMap { $0.isEmpty ? nil : $0 }
        let name = handle.flatMap { $0.isEmpty ? nil : $0 }
        guard id != nil || name != nil,
              (id.map { Self.isChannelID($0) } ?? true),
              (name.map { Self.isHandle($0) } ?? true) else { return nil }
        self.channelID = id
        self.handle = name?.lowercased()
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        guard let channel = Self(channelID: try values.decodeIfPresent(String.self, forKey: .channelID),
                                 handle: try values.decodeIfPresent(String.self, forKey: .handle)) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not a channel"))
        }
        self = channel
    }

    /// The same rule the page script uses: ids decide when both sides have one, because a handle can move
    /// to another channel.
    func matches(_ other: ApprovedChannel) -> Bool {
        if let channelID, let otherID = other.channelID { return channelID == otherID }
        guard let handle, let otherHandle = other.handle else { return false }
        return handle == otherHandle
    }

    private static func isChannelID(_ text: String) -> Bool {
        text.range(of: "\\AUC[A-Za-z0-9_-]{22}\\z", options: .regularExpression) != nil
    }

    /// Letters are limited to a–z on purpose: a handle in another alphabet can look identical to a different one.
    private static func isHandle(_ text: String) -> Bool {
        text.range(of: "\\A[A-Za-z0-9._-]{3,30}\\z", options: .regularExpression) != nil
    }

    // MARK: Typed or pasted text

    enum InputError: Error, Equatable {
        case empty, videoLink, otherSite, namedLink, unreadable

        var message: String {
            switch self {
            case .empty: "Type a channel’s @handle or paste its link."
            case .videoLink: "That’s a link to a video or playlist. Open the channel’s own page and copy that link."
            case .otherSite: "That isn’t a youtube.com link."
            case .namedLink: "That kind of link doesn’t say which channel it is. Use the @handle shown on the channel’s page."
            case .unreadable: "That isn’t a channel QuietFeed can read. Use an @handle, like @SesameStreet, or a youtube.com/channel/UC… link."
            }
        }
    }

    /// Reads `@handle`, a youtube.com channel link, or a bare `UC…` id. Everything else is refused with a reason.
    static func parse(_ input: String) -> Result<ApprovedChannel, InputError> {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return .failure(.empty) }
        if text.hasPrefix("@") {
            return ApprovedChannel(channelID: nil, handle: String(text.dropFirst())).map { .success($0) } ?? .failure(.unreadable)
        }
        if let channel = ApprovedChannel(channelID: text, handle: nil) { return .success(channel) }
        guard text.contains("/") || text.contains(".") else { return .failure(.unreadable) }

        let address = text.contains("://") ? text : "https://" + text
        guard let parts = URLComponents(string: address), let host = parts.host?.lowercased(),
              ["https", "http"].contains(parts.scheme?.lowercased() ?? "") else { return .failure(.unreadable) }
        if host == "youtu.be" { return .failure(.videoLink) }
        // Exact hosts, no user name and no port, so youtube.com.example.com and youtube.com@example.com don't pass.
        guard ["youtube.com", "www.youtube.com", "m.youtube.com"].contains(host),
              parts.user == nil, parts.password == nil, parts.port == nil else { return .failure(.otherSite) }

        let path = parts.path.split(separator: "/").map(String.init)
        guard let first = path.first else { return .failure(.unreadable) }
        if first.hasPrefix("@") {
            return ApprovedChannel(channelID: nil, handle: String(first.dropFirst())).map { .success($0) } ?? .failure(.unreadable)
        }
        switch first {
        case "channel":
            guard path.count > 1, let channel = ApprovedChannel(channelID: path[1], handle: nil) else { return .failure(.unreadable) }
            return .success(channel)
        case "watch", "shorts", "playlist", "live", "embed", "clip", "v": return .failure(.videoLink)
        case "c", "user": return .failure(.namedLink)
        default: return .failure(.unreadable)
        }
    }
}

/// The parent's list of YouTube channels and whether it is in force. Off by default.
///
/// Turning it off and every change to the list go through `ownerCheck`, the device's own Face ID, Touch ID or
/// passcode prompt. On a device with no passcode there is nothing to check, so changes are open to anyone holding
/// it, and the settings screen says so. Adding from a page is refused in that case.
@MainActor
@Observable
final class ApprovedChannelsStore {
    enum OwnerCheck: Sendable { case confirmed, noPasscode, refused }
    typealias Authenticator = (_ reason: String) async -> OwnerCheck

    enum AddResult: Equatable { case added, alreadyListed, full, refused, noPasscode }

    static let limit = 200
    /// After one successful check, more list edits are accepted for this long, so adding ten channels isn't ten prompts.
    static let editingWindow: TimeInterval = 120

    private enum Key {
        static let enabled = "approvedChannelsEnabled"
        static let channels = "approvedChannelsList"
    }

    private(set) var isEnabled: Bool
    private(set) var channels: [ApprovedChannel]
    private(set) var isAuthenticating = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let ownerCheck: Authenticator
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var editingUntil: Date?

    init(defaults: UserDefaults = .standard, now: @escaping () -> Date = { .now }, ownerCheck: @escaping Authenticator) {
        self.defaults = defaults
        self.now = now
        self.ownerCheck = ownerCheck
        // A saved value of the wrong type means the data was damaged. Something was saved, so it stays on:
        // the safe mistake is showing too little.
        let saved = defaults.object(forKey: Key.enabled)
        isEnabled = saved == nil ? false : (saved as? Bool ?? true)
        channels = Self.read(defaults.object(forKey: Key.channels))
    }

    /// Damaged data gives an empty list and never touches the switch; one damaged entry loses only itself.
    private static func read(_ saved: Any?) -> [ApprovedChannel] {
        struct Lossy: Decodable {
            let channel: ApprovedChannel?
            init(from decoder: Decoder) throws { channel = try? ApprovedChannel(from: decoder) }
        }
        guard let data = saved as? Data, let entries = try? JSONDecoder().decode([Lossy].self, from: data) else { return [] }
        var result: [ApprovedChannel] = []
        for channel in entries.compactMap(\.channel) where result.count < limit && !result.contains(where: { $0.matches(channel) }) {
            result.append(channel)
        }
        return result
    }

    private func save() {
        defaults.set(isEnabled, forKey: Key.enabled)
        if let data = try? JSONEncoder().encode(channels) { defaults.set(data, forKey: Key.channels) }
    }

    /// Turning it on needs no check, because it only restricts. Turning it off always asks again.
    @discardableResult
    func setEnabled(_ enabled: Bool) async -> Bool {
        guard enabled != isEnabled else { return true }
        if !enabled {
            guard await confirmOwner(reason: "Turn off Approved channels") else { return false }
        }
        isEnabled = enabled
        editingUntil = nil
        save()
        return true
    }

    /// From the settings screen.
    func add(_ channel: ApprovedChannel) async -> AddResult {
        if channels.contains(where: { covers($0, channel) }) { return .alreadyListed }
        guard hasRoom(for: channel) else { return .full }
        guard await confirmEditing(reason: "Change the approved channels") else { return .refused }
        return insert(channel)
    }

    /// From a page's "Ask a parent to add it", after the person confirmed the channel in QuietFeed's own prompt.
    /// Always a fresh check, and only a real one: a page's request never rides on an open editing window.
    func addFromPage(_ channel: ApprovedChannel) async -> AddResult {
        if channels.contains(where: { covers($0, channel) }) { return .alreadyListed }
        guard hasRoom(for: channel) else { return .full }
        switch await runCheck(reason: "Add \(channel.title) to the approved channels") {
        case .confirmed: return insert(channel)
        case .noPasscode: return .noPasscode
        case .refused: return .refused
        }
    }

    @discardableResult
    func remove(_ channel: ApprovedChannel) async -> Bool {
        guard channels.contains(channel) else { return true }
        guard await confirmEditing(reason: "Change the approved channels") else { return false }
        channels.removeAll { $0 == channel }
        save()
        return true
    }

    /// Closes the editing window: the settings screen went away or the app left the screen.
    func endEditing() { editingUntil = nil }

    /// For "Delete my data". While the list is in force it needs the owner first, or it would be a way round it.
    func confirmReset() async -> Bool {
        guard isEnabled else { return true }
        return await confirmOwner(reason: "Delete QuietFeed’s data, including Approved channels")
    }

    /// Call only after `confirmReset()`.
    func reset() {
        isEnabled = false
        channels = []
        editingUntil = nil
        defaults.removeObject(forKey: Key.enabled)
        defaults.removeObject(forKey: Key.channels)
    }

    // MARK: The page

    /// What the page script needs, as JSON.
    var pageOptions: String {
        struct Entry: Encodable { let id: String?; let handle: String? }
        struct Options: Encodable { let enabled: Bool; let channels: [Entry] }
        let options = Options(enabled: isEnabled, channels: isEnabled ? channels.map { Entry(id: $0.channelID, handle: $0.handle) } : [])
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(options) else { return "{\"enabled\":\(isEnabled),\"channels\":[]}" }
        return String(decoding: data, as: UTF8.self)
    }

    /// While the list is in force, a YouTube page may only be on hosts the script covers, or on YouTube's own
    /// sign-in hosts. YouTube TV, Kids, Music and the rest play video the script can't check.
    static func allowsHost(_ host: String) -> Bool {
        let host = host.lowercased()
        guard host == "youtube.com" || host.hasSuffix(".youtube.com") else { return true }
        return ["youtube.com", "www.youtube.com", "m.youtube.com", "accounts.youtube.com", "consent.youtube.com"].contains(host)
    }

    // MARK: Private

    /// Whether `listed` already says everything `channel` does. An entry with only a handle doesn't cover
    /// one that also carries the id, so the fuller entry can replace it.
    private func covers(_ listed: ApprovedChannel, _ channel: ApprovedChannel) -> Bool {
        listed.matches(channel) && (channel.channelID == nil || listed.channelID != nil) && (channel.handle == nil || listed.handle != nil)
    }

    private func hasRoom(for channel: ApprovedChannel) -> Bool {
        channels.count < Self.limit || channels.contains { $0.matches(channel) }
    }

    /// Checked again here because the list may have changed while the system prompt was up.
    private func insert(_ channel: ApprovedChannel) -> AddResult {
        if channels.contains(where: { covers($0, channel) }) { return .alreadyListed }
        guard hasRoom(for: channel) else { return .full }
        // Everything this one replaces goes, keeping its place in the list.
        let index = channels.firstIndex { $0.matches(channel) }
        channels.removeAll { $0.matches(channel) }
        channels.insert(channel, at: min(index ?? channels.count, channels.count))
        save()
        return .added
    }

    private func confirmEditing(reason: String) async -> Bool {
        if let editingUntil, now() < editingUntil { return true }
        guard await confirmOwner(reason: reason) else { return false }
        editingUntil = now().addingTimeInterval(Self.editingWindow)
        return true
    }

    private func confirmOwner(reason: String) async -> Bool {
        await runCheck(reason: reason) != .refused
    }

    private func runCheck(reason: String) async -> OwnerCheck {
        guard !isAuthenticating else { return .refused }
        isAuthenticating = true
        defer { isAuthenticating = false }
        return await ownerCheck(reason)
    }
}
