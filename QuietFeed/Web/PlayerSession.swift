import Foundation
import Observation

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
    }

    private(set) var platform: Platform?
    /// The page to open instead of the platform's home, such as a recommended search.
    private(set) var startURL: URL?
    private(set) var resumePosition: Double?
    private(set) var resumeShouldPlay = false
    private(set) var isMinimized = false
    private(set) var isVideoFullscreen = false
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

    /// One platform's home, loaded in the background before it's opened (the one the person
    /// opened last), so opening it shows the page straight away instead of a loading screen.
    @ObservationIgnored private var preloaded: WebModel?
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
    }

    /// Changes whenever a different page is opened, so the screen builds a fresh web view for it.
    var openID: String {
        "\(platform?.id ?? "")|\(startURL?.absoluteString ?? "")|\(resumePosition ?? -1)|\(resumeShouldPlay)|\(accountRevision)"
    }

    var preloadedPlatformID: String? { preloaded?.platform.id }
    var webViewPresentation: WebViewPresentation { isMinimized ? .miniPlayer : .fullPage }
    var playbackSnapshot: PlaybackSnapshot { playbackStateMachine.snapshot }
    var playbackCapabilities: PlatformPlaybackCapabilities? {
        platform.map { PlatformPlaybackCapabilities.forPlatform($0.id) }
    }

    /// Keeps `model` loading in the background, replacing any earlier one.
    func preload(_ model: WebModel) {
        guard !cleanupPlatformIDs.contains(model.platform.id) else {
            model.shutdown()
            return
        }
        if let dataStoreID = model.dataStoreID, cleanupDataStoreIDs.contains(dataStoreID) {
            model.shutdown()
            return
        }
        if preloaded !== model { preloaded?.shutdown() }
        preloaded = model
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
        guard preloaded?.platform.id == platformID else { return }
        preloaded?.shutdown()
        preloaded = nil
    }

    /// Releases only the speculative background page. The platform currently on screen and its
    /// signed-in session remain untouched.
    func handleMemoryWarning() {
        preloaded?.shutdown()
        preloaded = nil
    }

    /// Whether `model` is the page kept in the background, so closing mustn't shut it down.
    func isPreloaded(_ model: WebModel) -> Bool { preloaded === model }

    /// The preloaded page, if it's this platform's home in this account. Handed over once.
    func takePreloaded(platformID: String, startURL: URL?, dataStoreID: UUID) -> WebModel? {
        guard !cleanupPlatformIDs.contains(platformID), !cleanupDataStoreIDs.contains(dataStoreID) else { return nil }
        guard let model = preloaded, model.platform.id == platformID,
              model.dataStoreID == dataStoreID,
              model.requestedStartURL == startURL else { return nil }
        preloaded = nil
        model.unpark()
        return model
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
        if self.platform?.id != platform.id { activeDataStoreID = nil }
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
        // Only one page in the background at a time: a different platform frees the preloaded one.
        if preloaded?.platform.id != platform.id {
            preloaded?.shutdown()
            preloaded = nil
        }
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
    func close() {
        let returnPlatformID = pendingFocusReturnPlatformID
        platform = nil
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
        if preloaded?.dataStoreID == dataStoreID {
            preloaded?.shutdown()
            preloaded = nil
        }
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
        if let preloadedID = preloaded?.platform.id, platformIDs.contains(preloadedID) {
            preloaded?.shutdown()
            preloaded = nil
        }
    }

    func endCleanup(platformIDs: Set<String>) {
        cleanupPlatformIDs.subtract(platformIDs)
    }
}
