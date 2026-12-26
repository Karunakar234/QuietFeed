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
    private(set) var isSearchLaunch = false
    private(set) var startURL: URL?
    private(set) var resumePosition: Double?
    private(set) var resumeShouldPlay = false
    private(set) var isMinimized = false
    private(set) var isVideoFullscreen = false
    private var inPictureInPicture = false
    private(set) var sleepDeadline: Date?
    @ObservationIgnored private weak var playbackOwner: WebModel?
    private var playbackOwnerRevision = 0
    @ObservationIgnored private var pendingMusicResumeKey: BrowserSessionKey?
    // A temporary provider visit can return to the exact retained music account.
    @ObservationIgnored private var suspendedMusic: (platform: Platform, key: BrowserSessionKey)?
    @ObservationIgnored private var sleepTask: Task<Void, Never>?

    func bindPlaybackOwner(_ owner: WebModel?) {
        guard let owner, owner.platform.id == platform?.id else { return }
        playbackOwner = owner
        playbackOwnerRevision &+= 1
    }

    /// The timer follows this open page through track changes, minimization and PiP.
    /// No persistent alarm or background execution entitlement is required.
    func startSleepTimer(minutes: Int) {
        guard platform != nil, (1...180).contains(minutes) else { return }
        cancelSleepTimer()
        let seconds = minutes * 60
        sleepDeadline = Date.now.addingTimeInterval(TimeInterval(seconds))
        sleepTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(seconds)) } catch { return }
            guard !Task.isCancelled, let self else { return }
            self.sleepDeadline = nil
            self.sleepTask = nil
            self.playbackOwner?.pauseForListeningBreak()
        }
    }

    func cancelSleepTimer() {
        sleepTask?.cancel()
        sleepTask = nil
        sleepDeadline = nil
    }

    private func releasePlaybackOwner() {
        cancelSleepTimer()
        playbackOwner = nil
        playbackOwnerRevision &+= 1
        inPictureInPicture = false
        isVideoFullscreen = false
        nowPlaying = nil
    }

    /// WebKit can send the fullscreen exit after PiP entry. Resolve both flags
    /// together to keep that late exit from discarding the current presentation.
    private func syncPresentation() {
        guard platform != nil else { return }
        let presentation: PlaybackPresentation = inPictureInPicture ? .pictureInPicture
            : isVideoFullscreen ? .fullscreen : isMinimized ? .minimized : .inline
        _ = playbackStateMachine.present(presentation, generation: playbackSnapshot.generation)
    }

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
    private var visitRevision = 0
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
        let preferences = BrowserSessionPreferences(defaults: defaults)
        if preferences.restoresPreviousSessions {
            if let data = defaults.data(forKey: RecoveryKey.browserSessions) {
                if let saved = try? JSONDecoder().decode([BrowserSessionSummary].self, from: data) {
                    for summary in saved where !summary.key.isPrivate {
                        var restored = summary
                        restored.pageTitle = Self.sanitizedRestorationTitle(restored.pageTitle)
                        restored.lastSafeURL = Self.sanitizedRestorationURL(restored.lastSafeURL)
                        restored.lifecycleState = .evicted
                        restored.isPlayingMedia = false
                        if let existing = restoredSessionSummaries[restored.key],
                           existing.lastAccessedAt >= restored.lastAccessedAt {
                            continue
                        } else {
                            restoredSessionSummaries[restored.key] = restored
                        }
                    }
                    sessionSummaries = restoredSessionSummaries.values.sorted {
                        $0.lastAccessedAt > $1.lastAccessedAt
                    }
                } else {
                    defaults.removeObject(forKey: RecoveryKey.browserSessions)
                }
            }
        } else {
            defaults.removeObject(forKey: RecoveryKey.browserSessions)
        }
    }

    /// Changes whenever a different page is opened, so the screen builds a fresh web view for it.
    var openID: String {
        "\(platform?.id ?? "")|\(startURL?.absoluteString ?? "")|\(resumePosition ?? -1)|\(resumeShouldPlay)|\(visitRevision)"
    }

    var preloadedPlatformID: String? {
        cachedSessions.values.max(by: { $0.summary.lastAccessedAt < $1.summary.lastAccessedAt })?.summary.key.platformID
    }
    var webViewPresentation: WebViewPresentation { isMinimized ? .miniPlayer : .fullPage }
    var playbackSnapshot: PlaybackSnapshot { playbackStateMachine.snapshot }
    /// Read the existing owner only; never create a player or acquire a route from CarPlay.
    var hasRoutedVideo: Bool {
        _ = playbackOwnerRevision
        guard let owner = playbackOwner, owner.platform.id == platform?.id,
              owner.canOfferAirPlayVideo else { return false }
        return owner.airPlayVideoRouted
    }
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
                pageTitle: model.containsSearch ? nil : Self.sanitizedRestorationTitle(model.webView.title),
                lastSafeURL: model.containsSearch ? nil : Self.sanitizedRestorationURL(model.currentURL ?? model.requestedStartURL),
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
            .filter { !$0.summary.isPinned && !$0.summary.isPlayingMedia && $0.summary.key != suspendedMusic?.key }
            .map(\.summary.key)
        guard !removable.isEmpty else { return }
        removable.forEach { evict($0, refresh: false, preserveRestoration: true) }
        refreshSessionSummaries()
    }

    /// Whether `model` is the page kept in the background, so closing mustn't shut it down.
    func shouldPreserveMusicIntent(_ model: WebModel) -> Bool {
        guard let key = suspendedMusic?.key else { return false }
        return key.platformID == model.platform.id && key.dataStoreID == model.dataStoreID
    }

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
        let resumeMusic = pendingMusicResumeKey == key
        pendingMusicResumeKey = nil
        cached.model.unpark(resumeMusic: resumeMusic)
        webViewReuseCount += 1
        refreshSessionSummaries()
        return cached.model
    }

    /// Opens a platform full screen, at its home or at `url`. Opening the platform that's
    /// already in the mini-player, without a new page, expands it instead of reloading.
    func open(_ platform: Platform, at url: URL? = nil, resumePosition: Double? = nil,
              resumeShouldPlay: Bool = false, returnFocusToPlatformID: String? = nil,
              isSearch: Bool = false, forceNewVisit: Bool = false) {
        guard !cleanupPlatformIDs.contains(platform.id) else { return }
        pendingMusicResumeKey = nil
        if self.platform?.id == platform.id && url == nil && !forceNewVisit {
            expand()
            return
        }
        // An explicit new music provider replaces the previous listening session.
        let replacesMusic = ["youtube", "youtube_music", "spotify", "pandora", "amazon_music"].contains(platform.id)
        if replacesMusic {
            suspendedMusic = nil
        } else if let previous = self.platform, previous.id != platform.id,
           ["youtube", "youtube_music"].contains(previous.id),
           playbackSnapshot.phase == .playing,
           let owner = playbackOwner, let account = owner.dataStoreID {
            suspendedMusic = (previous, BrowserSessionKey(platformID: previous.id, dataStoreID: account))
        }
        releasePlaybackOwner()
        // A repeated explicit URL still needs a fresh view and event handlers.
        visitRevision += 1
        if self.platform?.id != platform.id { activeDataStoreID = nil }
        self.platform = platform
        playbackStateMachine.begin(platformID: platform.id, mediaKey: url?.absoluteString)
        isSearchLaunch = isSearch
        startURL = url
        self.resumePosition = resumePosition
        self.resumeShouldPlay = resumeShouldPlay
        pendingFocusReturnPlatformID = returnFocusToPlatformID
        isMinimized = false
        recoveryPlatformID = nil
        defaults.set(platform.id, forKey: RecoveryKey.platformID)
        defaults.set(Date.now, forKey: RecoveryKey.savedAt)
    }

    /// Consumes an evicted card before rebuilding its page. A still-cached page remains in the
    /// pool and is handed to PlatformScreen through the normal exact-account take path.
    @discardableResult
    func restore(_ platform: Platform, from summary: BrowserSessionSummary) -> Bool {
        guard platform.id == summary.key.platformID,
              !cleanupPlatformIDs.contains(platform.id),
              !cleanupDataStoreIDs.contains(summary.key.dataStoreID) else { return false }
        restoredSessionSummaries[summary.key] = nil
        refreshSessionSummaries()
        open(platform, at: summary.lastSafeURL, forceNewVisit: true)
        return true
    }

    @discardableResult
    func minimize(ifVideoEligible isEligible: Bool = true) -> Bool {
        guard platform != nil, !isVideoFullscreen, isEligible else { return false }
        isMinimized = true
        syncPresentation()
        return true
    }

    func expand() {
        isMinimized = false
        syncPresentation()
    }

    func setVideoFullscreen(_ active: Bool) {
        guard platform != nil else { return }
        isVideoFullscreen = active
        syncPresentation()
    }

    func setPictureInPicture(_ active: Bool) {
        guard platform != nil else { return }
        inPictureInPicture = active
        syncPresentation()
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

    func close(restorePreviousMusic: Bool = false) {
        pendingMusicResumeKey = nil
        let previousMusic = suspendedMusic
        suspendedMusic = nil
        let returnPlatformID = pendingFocusReturnPlatformID
        releasePlaybackOwner()
        platform = nil
        isSearchLaunch = false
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
        // "Resume music after closing another provider" (QF-247, on by default).
        if restorePreviousMusic, PlaybackContinuity.restoresMusicAfterProvider(defaults), let previousMusic,
           cachedSessions[previousMusic.key] != nil,
           !cleanupPlatformIDs.contains(previousMusic.key.platformID),
           !cleanupDataStoreIDs.contains(previousMusic.key.dataStoreID) {
            open(previousMusic.platform, forceNewVisit: true)
            pendingMusicResumeKey = previousMusic.key
            minimize()
        }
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
        cachedSessions.keys.filter { cachedSessions[$0]?.summary.isPinned == false }.forEach { evict($0) }
        restoredSessionSummaries = restoredSessionSummaries.filter { $0.value.isPinned }
        refreshSessionSummaries()
    }

    /// Rebuilds an open platform with another account after its selection is persisted.
    /// Changing the identity releases the old PlatformScreen and its WebModel first.
    func accountDidChange(platformID: String) {
        if suspendedMusic?.key.platformID == platformID { suspendedMusic = nil }
        discardPreloaded(platformID: platformID)
        guard platform?.id == platformID else { return }
        activeDataStoreID = nil
        // An account switch always starts on a clean provider page.
        isSearchLaunch = false
        startURL = nil
        resumePosition = nil
        resumeShouldPlay = false
        releasePlaybackOwner()
        playbackStateMachine.begin(platformID: platformID)
        visitRevision += 1
        isMinimized = false
        isVideoFullscreen = false
    }

    /// Releases only pages using the account being deleted. Another account on the same
    /// platform remains open and signed in.
    func beginAccountCleanup(platformID: String, dataStoreID: UUID) {
        if suspendedMusic?.key.dataStoreID == dataStoreID { suspendedMusic = nil }
        cleanupDataStoreIDs.insert(dataStoreID)
        removeCachedSessions { $0.dataStoreID == dataStoreID }
        if platform?.id == platformID, activeDataStoreID == dataStoreID {
            close()
        }
    }

    func endAccountCleanup(dataStoreID: UUID) {
        cleanupDataStoreIDs.remove(dataStoreID)
    }

    /// Applies the person's restart-restoration choice immediately. Live cached pages keep
    /// working during this launch; only evicted restart cards and persisted metadata are removed.
    func restorationPreferenceDidChange(_ enabled: Bool) {
        if !enabled { restoredSessionSummaries.removeAll() }
        refreshSessionSummaries(persistRestoration: enabled)
    }

    func discardRecovery() {
        recoveryPlatformID = nil
        defaults.removeObject(forKey: RecoveryKey.platformID)
        defaults.removeObject(forKey: RecoveryKey.savedAt)
    }

    /// Prevents a page from reopening or being speculatively preloaded while its data store is
    /// being removed. The caller must balance this with `endCleanup` after every outcome.
    func beginCleanup(platformIDs: Set<String>) {
        if let suspendedMusic, platformIDs.contains(suspendedMusic.key.platformID) { self.suspendedMusic = nil }
        cleanupPlatformIDs.formUnion(platformIDs)
        if let activeID = platform?.id, platformIDs.contains(activeID) { close() }
        removeCachedSessions { platformIDs.contains($0.platformID) }
    }

    func endCleanup(platformIDs: Set<String>) {
        cleanupPlatformIDs.subtract(platformIDs)
    }

    /// Applies a reduced cache preference immediately instead of waiting for the next parked page.
    /// The pool policy continues to protect pinned and playing sessions.
    func cacheLimitDidChange(to maximumCachedSessions: Int) {
        enforceCacheLimit(maximumCachedSessions: maximumCachedSessions)
    }

    private func enforceCacheLimit(maximumCachedSessions: Int? = nil) {
        let maximum = maximumCachedSessions
            ?? BrowserSessionPreferences(defaults: defaults).maximumCachedSessions
        let policy = BrowserSessionPoolPolicy(maximumCachedSessions: maximum)
        var changed = false
        while let candidate = policy.evictionCandidate(in: cachedSessions.values.map { cached in
            var summary = cached.summary
            if summary.key == suspendedMusic?.key { summary.isPlayingMedia = true }
            return summary
        }) {
            evict(candidate, refresh: false, preserveRestoration: true)
            changed = true
        }
        if changed { refreshSessionSummaries() }
    }

    private func evict(
        _ key: BrowserSessionKey,
        refresh: Bool = true,
        preserveRestoration: Bool = false
    ) {
        guard var cached = cachedSessions.removeValue(forKey: key) else { return }
        if suspendedMusic?.key == key { suspendedMusic = nil }
        if pendingMusicResumeKey == key { pendingMusicResumeKey = nil }
        _ = cached.stateMachine.handle(.evict)
        cached.summary.lifecycleState = cached.stateMachine.state
        cached.summary.isPlayingMedia = false
        let keepsSummary = preserveRestoration
            && !key.isPrivate
            && BrowserSessionPreferences(defaults: defaults).restoresPreviousSessions
        restoredSessionSummaries[key] = keepsSummary ? cached.summary : nil
        cached.model.shutdown()
        webViewEvictionCount += 1
        if refresh { refreshSessionSummaries() }
    }

    private func removeCachedSessions(where shouldRemove: (BrowserSessionKey) -> Bool) {
        let cachedKeys = cachedSessions.keys.filter(shouldRemove)
        cachedKeys.forEach { evict($0, refresh: false) }
        let restoredKeys = restoredSessionSummaries.keys.filter(shouldRemove)
        for key in restoredKeys { restoredSessionSummaries[key] = nil }
        if !cachedKeys.isEmpty || !restoredKeys.isEmpty { refreshSessionSummaries() }
    }

    private func refreshSessionSummaries(persistRestoration: Bool? = nil) {
        var combined = restoredSessionSummaries
        for cached in cachedSessions.values { combined[cached.summary.key] = cached.summary }
        sessionSummaries = combined.values.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.lastAccessedAt > rhs.lastAccessedAt
        }
        let shouldPersist = persistRestoration
            ?? BrowserSessionPreferences(defaults: defaults).restoresPreviousSessions
        guard shouldPersist else {
            defaults.removeObject(forKey: RecoveryKey.browserSessions)
            return
        }
        let persistent = Array(sessionSummaries.filter { !$0.key.isPrivate }.prefix(12))
        if let data = try? JSONEncoder().encode(persistent) {
            defaults.set(data, forKey: RecoveryKey.browserSessions)
        }
    }

    static func sanitizedRestorationURL(_ url: URL?) -> URL? {
        guard let url,
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              ["http", "https"].contains(components.scheme?.lowercased() ?? ""),
              components.host?.isEmpty == false else { return nil }
        components.user = nil
        components.password = nil
        components.query = nil
        components.fragment = nil
        return components.url
    }

    static func sanitizedRestorationTitle(_ title: String?) -> String? {
        guard let title else { return nil }
        let withoutControls = title.unicodeScalars.map {
            CharacterSet.controlCharacters.contains($0) ? " " : String($0)
        }.joined()
        let collapsed = withoutControls.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !collapsed.isEmpty else { return nil }
        return String(collapsed.prefix(160))
    }
}
