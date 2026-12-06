import Foundation
import Observation
import WebKit

/// The platform that's open over the tabs, and whether it's shrunk into the mini-player.
/// One platform is open at a time; opening another one replaces it.
@MainActor
@Observable
final class PlayerSession {
    enum WebViewPresentation: Equatable {
        case fullPage
        case miniPlayer
    }

    private enum RecoveryKey {
        static let platformID = "recoverablePlatformID"
        static let savedAt = "recoverablePlatformSavedAt"
        static let browserSessions = "browserSessionRestorationMetadata.v1"
    }

    private(set) var platform: Platform?
    /// The page to open instead of the platform's home, such as a recommended search.
    private(set) var startURL: URL?
    private(set) var resumePosition: Double?
    private(set) var resumeShouldPlay = false
    private(set) var isMinimized = false
    private(set) var isVideoFullscreen = false
    /// The track the page reports as playing (YouTube Music). Ephemeral; see `NowPlayingInfo`.
    private(set) var nowPlaying: NowPlayingInfo?
    private(set) var playbackStateMachine = PlaybackStateMachine()
    private(set) var recoveryPlatformID: String?
    private(set) var activeDataStoreID: UUID?
    /// Changes after closing a page that was opened from a visible Home platform control.
    /// Home uses this to return VoiceOver focus without coupling the browser to its view tree.
    private(set) var focusReturnRequest = 0
    private(set) var focusReturnPlatformID: String?
    private var pendingFocusReturnPlatformID: String?
    private var accountRevision = 0
    @ObservationIgnored private let defaults: UserDefaults

    private struct CachedBrowserSession {
        let model: WebModel
        var summary: BrowserSessionSummary
        var stateMachine: BrowserSessionStateMachine
    }

    /// A small LRU pool of parked pages. `PlayerSession` remains the only owner, which prevents
    /// screens, prewarming, and playback from creating competing WebViews for one account.
    @ObservationIgnored private var cachedSessions: [BrowserSessionKey: CachedBrowserSession] = [:]
    @ObservationIgnored private var restoredSessionSummaries: [BrowserSessionKey: BrowserSessionSummary] = [:]
    private(set) var sessionSummaries: [BrowserSessionSummary] = []
    private(set) var webViewCreationCount = 0
    private(set) var webViewReuseCount = 0
    private(set) var webViewEvictionCount = 0
    private(set) var cleanupPlatformIDs: Set<String> = []
    @ObservationIgnored private var cleanupDataStoreIDs: Set<UUID> = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedAt = defaults.object(forKey: RecoveryKey.savedAt) as? Date
        if let savedAt, Date.now.timeIntervalSince(savedAt) < 24 * 60 * 60 {
            recoveryPlatformID = defaults.string(forKey: RecoveryKey.platformID)
        } else {
            defaults.removeObject(forKey: RecoveryKey.platformID)
            defaults.removeObject(forKey: RecoveryKey.savedAt)
        }
        if BrowserSessionPreferences(defaults: defaults).restoresPreviousSessions,
           let data = defaults.data(forKey: RecoveryKey.browserSessions),
           let saved = try? JSONDecoder().decode([BrowserSessionSummary].self, from: data) {
            for summary in saved where !summary.key.isPrivate {
                var restored = summary
                restored.lifecycleState = .evicted
                restored.isPlayingMedia = false
                if let existing = restoredSessionSummaries[restored.key],
                   existing.lastAccessedAt >= restored.lastAccessedAt {
                    continue
                } else {
                    restoredSessionSummaries[restored.key] = restored
                }
            }
            sessionSummaries = restoredSessionSummaries.values.sorted { $0.lastAccessedAt > $1.lastAccessedAt }
        }
    }

    /// Changes whenever a different page is opened, so the screen builds a fresh web view for it.
    var openID: String {
        "\(platform?.id ?? "")|\(startURL?.absoluteString ?? "")|\(resumePosition ?? -1)|\(resumeShouldPlay)|\(accountRevision)"
    }

    var preloadedPlatformID: String? {
        cachedSessions.values.max(by: { $0.summary.lastAccessedAt < $1.summary.lastAccessedAt })?.summary.key.platformID
    }
    var webViewPresentation: WebViewPresentation { isMinimized ? .miniPlayer : .fullPage }
    var playbackSnapshot: PlaybackSnapshot { playbackStateMachine.snapshot }
    var playbackCapabilities: PlatformPlaybackCapabilities? {
        platform.map { PlatformPlaybackCapabilities.forPlatform($0.id) }
    }

    /// Keeps `model` in the bounded pool. A second page for the same account replaces the stale
    /// page while unrelated recently used sessions remain available for instant return.
    func preload(_ model: WebModel) {
        guard !cleanupPlatformIDs.contains(model.platform.id) else {
            model.shutdown()
            return
        }
        if let dataStoreID = model.dataStoreID, cleanupDataStoreIDs.contains(dataStoreID) {
            model.shutdown()
            return
        }
        guard let dataStoreID = model.dataStoreID else {
            model.shutdown()
            return
        }
        let key = BrowserSessionKey(platformID: model.platform.id, dataStoreID: dataStoreID)
        restoredSessionSummaries[key] = nil
        if let existing = cachedSessions[key], existing.model !== model { existing.model.shutdown() }
        var machine = cachedSessions[key]?.stateMachine ?? BrowserSessionStateMachine()
        if machine.state == .uninitialized { _ = machine.handle(.beginPrewarming) }
        _ = machine.handle(.background)
        cachedSessions[key] = CachedBrowserSession(
            model: model,
            summary: BrowserSessionSummary(
                key: key,
                platformName: model.platform.name,
                pageTitle: model.webView.title,
                lastSafeURL: Self.safeRestorationURL(model.currentURL ?? model.requestedStartURL),
                lastAccessedAt: .now,
                isPinned: cachedSessions[key]?.summary.isPinned ?? false,
                isPlayingMedia: false,
                lifecycleState: machine.state
            ),
            stateMachine: machine
        )
        refreshSessionSummaries()
        enforceCacheLimit()
    }

    func registerActiveDataStore(_ id: UUID, platformID: String) {
        guard platform?.id == platformID else { return }
        activeDataStoreID = id
    }

    func releaseActiveDataStore(_ id: UUID) {
        if activeDataStoreID == id { activeDataStoreID = nil }
    }

    /// Releases the background page if it belongs to `platformID`, so its website data is no
    /// longer in use (WebKit won't delete data a live page holds).
    func discardPreloaded(platformID: String) {
        removeCachedSessions { $0.platformID == platformID }
    }

    /// Releases only the speculative background page. The platform currently on screen and its
    /// signed-in session remain untouched.
    func handleMemoryWarning() {
        let removable = cachedSessions.values
            .filter { !$0.summary.isPinned && !$0.summary.isPlayingMedia }
            .map(\.summary.key)
        removable.forEach(evict)
    }

    /// Whether `model` is the page kept in the background, so closing mustn't shut it down.
    func isPreloaded(_ model: WebModel) -> Bool {
        cachedSessions.values.contains { $0.model === model }
    }

    /// The preloaded page, if it's this platform's home in this account. Handed over once.
    func takePreloaded(platformID: String, startURL: URL?, dataStoreID: UUID) -> WebModel? {
        guard !cleanupPlatformIDs.contains(platformID), !cleanupDataStoreIDs.contains(dataStoreID) else { return nil }
        let key = BrowserSessionKey(platformID: platformID, dataStoreID: dataStoreID)
        guard var cached = cachedSessions[key] else { return nil }
        let requestedPageMatches = startURL == nil
            || cached.model.currentURL == startURL
            || cached.model.requestedStartURL == startURL
        guard requestedPageMatches else { return nil }
        cachedSessions[key] = nil
        _ = cached.stateMachine.handle(.activate)
        cached.model.unpark()
        webViewReuseCount += 1
        refreshSessionSummaries()
        return cached.model
    }

    /// Opens a platform full screen, at its home or at `url`. Opening the platform that's
    /// already in the mini-player, without a new page, expands it instead of reloading.
    func open(_ platform: Platform, at url: URL? = nil, resumePosition: Double? = nil,
              resumeShouldPlay: Bool = false, returnFocusToPlatformID: String? = nil) {
        guard !cleanupPlatformIDs.contains(platform.id) else { return }
        if self.platform?.id == platform.id && url == nil {
            isMinimized = false
            _ = playbackStateMachine.present(.inline, generation: playbackSnapshot.generation)
            return
        }
        if self.platform?.id != platform.id {
            activeDataStoreID = nil
            nowPlaying = nil
        }
        self.platform = platform
        playbackStateMachine.begin(platformID: platform.id, mediaKey: url?.absoluteString)
        startURL = url
        self.resumePosition = resumePosition
        self.resumeShouldPlay = resumeShouldPlay
        pendingFocusReturnPlatformID = returnFocusToPlatformID
        isMinimized = false
        recoveryPlatformID = nil
        defaults.set(platform.id, forKey: RecoveryKey.platformID)
        defaults.set(Date.now, forKey: RecoveryKey.savedAt)
    }

    @discardableResult
    func minimize(ifVideoEligible isEligible: Bool = true) -> Bool {
        guard platform != nil, isEligible else { return false }
        isMinimized = true
        _ = playbackStateMachine.present(.minimized, generation: playbackSnapshot.generation)
        return true
    }

    func expand() {
        isMinimized = false
        _ = playbackStateMachine.present(.inline, generation: playbackSnapshot.generation)
    }

    func setVideoFullscreen(_ active: Bool) {
        isVideoFullscreen = active
        _ = playbackStateMachine.present(active ? .fullscreen : .inline, generation: playbackSnapshot.generation)
    }

    func setPictureInPicture(_ active: Bool) {
        _ = playbackStateMachine.present(active ? .pictureInPicture : (isMinimized ? .minimized : .inline),
                                          generation: playbackSnapshot.generation)
    }

    func receivePlaybackEvent(
        _ phase: PlaybackPhase,
        generation: Int,
        position: Double,
        duration: Double?,
        error: String? = nil
    ) {
        _ = playbackStateMachine.transition(to: phase, generation: generation, position: position,
                                            duration: duration, error: error)
    }

    /// Closes the platform. Its web view is released, so playback stops.
    func receiveNowPlaying(_ info: NowPlayingInfo) {
        guard platform?.id == info.platformID else { return }
        nowPlaying = info
    }

    func close() {
        let returnPlatformID = pendingFocusReturnPlatformID
        platform = nil
        nowPlaying = nil
        startURL = nil
        resumePosition = nil
        resumeShouldPlay = false
        isMinimized = false
        isVideoFullscreen = false
        activeDataStoreID = nil
        pendingFocusReturnPlatformID = nil
        playbackStateMachine.end()
        if let returnPlatformID {
            focusReturnPlatformID = returnPlatformID
            focusReturnRequest += 1
        }
        discardRecovery()
    }

    func recordWebViewCreation() {
        webViewCreationCount += 1
    }

    func setPinned(_ pinned: Bool, key: BrowserSessionKey) {
        if var cached = cachedSessions[key] {
            cached.summary.isPinned = pinned
            cachedSessions[key] = cached
        } else if var restored = restoredSessionSummaries[key] {
            restored.isPinned = pinned
            restoredSessionSummaries[key] = restored
        } else {
            return
        }
        refreshSessionSummaries()
    }

    func closeCachedSession(_ key: BrowserSessionKey) {
        if cachedSessions[key] != nil {
            evict(key)
        } else {
            restoredSessionSummaries[key] = nil
            refreshSessionSummaries()
        }
    }

    func closeInactiveSessions() {
        cachedSessions.keys.filter { cachedSessions[$0]?.summary.isPinned == false }.forEach(evict)
        restoredSessionSummaries = restoredSessionSummaries.filter { $0.value.isPinned }
        refreshSessionSummaries()
    }

    /// Rebuilds an open platform with another account after its selection is persisted.
    /// Changing the identity releases the old PlatformScreen and its WebModel first.
    func accountDidChange(platformID: String) {
        discardPreloaded(platformID: platformID)
        guard platform?.id == platformID else { return }
        activeDataStoreID = nil
        accountRevision += 1
        isMinimized = false
        isVideoFullscreen = false
    }

    /// Releases only pages using the account being deleted. Another account on the same
    /// platform remains open and signed in.
    func beginAccountCleanup(platformID: String, dataStoreID: UUID) {
        cleanupDataStoreIDs.insert(dataStoreID)
        removeCachedSessions { $0.dataStoreID == dataStoreID }
        if platform?.id == platformID, activeDataStoreID == dataStoreID {
            close()
        }
    }

    func endAccountCleanup(dataStoreID: UUID) {
        cleanupDataStoreIDs.remove(dataStoreID)
    }

    func discardRecovery() {
        recoveryPlatformID = nil
        defaults.removeObject(forKey: RecoveryKey.platformID)
        defaults.removeObject(forKey: RecoveryKey.savedAt)
    }

    /// Prevents a page from reopening or being speculatively preloaded while its data store is
    /// being removed. The caller must balance this with `endCleanup` after every outcome.
    func beginCleanup(platformIDs: Set<String>) {
        cleanupPlatformIDs.formUnion(platformIDs)
        if let activeID = platform?.id, platformIDs.contains(activeID) { close() }
        removeCachedSessions { platformIDs.contains($0.platformID) }
    }

    func endCleanup(platformIDs: Set<String>) {
        cleanupPlatformIDs.subtract(platformIDs)
    }

    private var cachePolicy: BrowserSessionPoolPolicy {
        BrowserSessionPoolPolicy(maximumCachedSessions: BrowserSessionPreferences(defaults: defaults).maximumCachedSessions)
    }

    private func enforceCacheLimit() {
        while let candidate = cachePolicy.evictionCandidate(in: cachedSessions.values.map(\.summary)) {
            evict(candidate)
        }
    }

    private func evict(_ key: BrowserSessionKey) {
        guard var cached = cachedSessions.removeValue(forKey: key) else { return }
        _ = cached.stateMachine.handle(.evict)
        cached.model.shutdown()
        webViewEvictionCount += 1
        refreshSessionSummaries()
    }

    private func removeCachedSessions(where shouldRemove: (BrowserSessionKey) -> Bool) {
        cachedSessions.keys.filter(shouldRemove).forEach(evict)
        let restoredKeys = restoredSessionSummaries.keys.filter(shouldRemove)
        for key in restoredKeys { restoredSessionSummaries[key] = nil }
        if !restoredKeys.isEmpty { refreshSessionSummaries() }
    }

    private func refreshSessionSummaries() {
        var combined = restoredSessionSummaries
        for cached in cachedSessions.values { combined[cached.summary.key] = cached.summary }
        sessionSummaries = combined.values.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.lastAccessedAt > rhs.lastAccessedAt
        }
        let persistent = Array(sessionSummaries.filter { !$0.key.isPrivate }.prefix(12))
        if let data = try? JSONEncoder().encode(persistent) {
            defaults.set(data, forKey: RecoveryKey.browserSessions)
        }
    }

    private static func safeRestorationURL(_ url: URL?) -> URL? {
        guard let url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return nil }
        return url
    }
}
