import Foundation

enum BrowserSessionLifecycleState: String, Codable, CaseIterable, Sendable {
    case uninitialized
    case prewarming
    case loading
    case active
    case backgrounded
    case playingMedia
    case suspended
    case evicted
    case restoring
    case failed
    case closed
}

enum BrowserSessionEvent: Equatable, Sendable {
    case beginPrewarming
    case beginLoading
    case activate
    case background
    case beginPlayback
    case endPlayback
    case suspend
    case evict
    case restore
    case fail
    case close
}

struct BrowserSessionStateMachine: Equatable, Sendable {
    private(set) var state: BrowserSessionLifecycleState = .uninitialized
    private(set) var generation = 0

    @discardableResult
    mutating func handle(_ event: BrowserSessionEvent, generation expectedGeneration: Int? = nil) -> Bool {
        if let expectedGeneration, expectedGeneration != generation { return false }
        guard let destination = destination(for: event), destination != state else { return false }
        state = destination
        if event == .restore || event == .evict || event == .close { generation += 1 }
        return true
    }

    private func destination(for event: BrowserSessionEvent) -> BrowserSessionLifecycleState? {
        switch (state, event) {
        case (.uninitialized, .beginPrewarming): .prewarming
        case (.uninitialized, .beginLoading), (.prewarming, .beginLoading), (.restoring, .beginLoading): .loading
        case (.prewarming, .activate), (.loading, .activate), (.backgrounded, .activate),
             (.suspended, .activate), (.playingMedia, .activate): .active
        case (.active, .background), (.loading, .background), (.playingMedia, .background): .backgrounded
        case (.active, .beginPlayback), (.backgrounded, .beginPlayback): .playingMedia
        case (.playingMedia, .endPlayback): .active
        case (.active, .suspend), (.backgrounded, .suspend): .suspended
        case (.prewarming, .evict), (.loading, .evict), (.active, .evict),
             (.backgrounded, .evict), (.suspended, .evict), (.failed, .evict): .evicted
        case (.evicted, .restore), (.failed, .restore): .restoring
        case (.prewarming, .fail), (.loading, .fail), (.active, .fail),
             (.backgrounded, .fail), (.playingMedia, .fail), (.restoring, .fail): .failed
        case (_, .close) where state != .closed: .closed
        default: nil
        }
    }
}

struct BrowserSessionKey: Hashable, Codable, Sendable {
    let platformID: String
    let dataStoreID: UUID
    var isPrivate = false
}

struct BrowserSessionSummary: Identifiable, Equatable, Codable, Sendable {
    var id: BrowserSessionKey { key }
    let key: BrowserSessionKey
    var platformName: String
    var pageTitle: String?
    var lastSafeURL: URL?
    var lastAccessedAt: Date
    var isPinned: Bool
    var isPlayingMedia: Bool
    var lifecycleState: BrowserSessionLifecycleState

    var sanitizedHost: String? { lastSafeURL?.host() }
}

struct BrowserSessionPoolPolicy: Equatable, Sendable {
    var maximumCachedSessions: Int

    init(maximumCachedSessions: Int) {
        self.maximumCachedSessions = min(max(maximumCachedSessions, 1), 5)
    }

    func evictionCandidate(in sessions: [BrowserSessionSummary]) -> BrowserSessionKey? {
        guard sessions.count > maximumCachedSessions else { return nil }
        return sessions
            .filter { !$0.isPinned && !$0.isPlayingMedia && !$0.key.isPrivate }
            .min { $0.lastAccessedAt < $1.lastAccessedAt }?
            .key
    }
}

struct BrowserSessionPreferences: Equatable, Sendable {
    static let restoreKey = "browserRestorePreviousSessions"
    static let maximumCachedKey = "browserMaximumCachedSessions"
    static let prewarmingKey = "browserPlatformPrewarming"
    static let previewsKey = "browserSessionPreviews"

    var restoresPreviousSessions: Bool
    var maximumCachedSessions: Int
    var allowsPrewarming: Bool
    var showsSessionPreviews: Bool

    init(defaults: UserDefaults = .standard) {
        defaults.register(defaults: [
            Self.restoreKey: true,
            Self.maximumCachedKey: 2,
            Self.prewarmingKey: false,
            Self.previewsKey: true
        ])
        restoresPreviousSessions = defaults.bool(forKey: Self.restoreKey)
        maximumCachedSessions = min(max(defaults.integer(forKey: Self.maximumCachedKey), 1), 5)
        allowsPrewarming = defaults.bool(forKey: Self.prewarmingKey)
        showsSessionPreviews = defaults.bool(forKey: Self.previewsKey)
    }
}
