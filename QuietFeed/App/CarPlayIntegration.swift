import Foundation

enum QuietFeedCarPlaySigningMode: String {
    case audio, video, audioAndVideo

    var allowsAudio: Bool { self != .video }
    var allowsVideo: Bool { self != .audio }

    init(configuredValue: String?) {
        self = configuredValue.flatMap(Self.init(rawValue:)) ?? .audio
    }
}

enum QuietFeedCarPlayVoiceMatch: Equatable {
    case match(UUID), invalid, noMatch, ambiguous
}

nonisolated enum QuietFeedCarPlayVoiceCommand: String, CaseIterable, Sendable {
    case resume, pause, next, previous
}

/// CarPlay presents media only through Apple's system-controlled interface.
/// Keep account pages, feeds, and provider web views on the phone.
enum QuietFeedCarPlayPolicy {
    static func canAccess(onboarded: Bool, appLockEnabled: Bool, focusBlocks: Bool) -> Bool {
        onboarded && !appLockEnabled && !focusBlocks
    }

    static func canSelectOffline(canAccess: Bool, hasWebSession: Bool) -> Bool {
        canAccess && !hasWebSession
    }

    static func canShowWebsitePlayback(canAccess: Bool, capabilities: PlatformPlaybackCapabilities?,
                                       phase: PlaybackPhase) -> Bool {
        guard canAccess, let capabilities,
              capabilities.backgroundAudio.isAvailable, capabilities.externalControls.isAvailable else { return false }
        return phase == .playing || phase == .paused || phase == .buffering
    }

    static func supportsVideoProvider(_ id: String) -> Bool {
        id == "youtube" || id == "youtube_music" || PlatformPlaybackCapabilities.streamingVideoIDs.contains(id)
    }

    /// A vehicle's static support flag is not a parked-state signal. CarPlay
    /// alone decides whether it may render video or continue as audio.
    static func canShowVideo(canAccess: Bool, videoProfile: Bool, vehicleSupportsVideo: Bool,
                             routedVideo: Bool, phase: PlaybackPhase) -> Bool {
        guard canAccess, videoProfile, vehicleSupportsVideo, routedVideo else { return false }
        return phase == .playing || phase == .paused || phase == .buffering
    }

    /// Prefer a unique exact match; never guess between similarly named tracks.
    static func voiceMatch(_ query: String, tracks: [(id: UUID, title: String)],
                           locale: Locale = .current) -> QuietFeedCarPlayVoiceMatch {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 200 else { return .invalid }
        func normalized(_ text: String) -> String {
            text.trimmingCharacters(in: .whitespacesAndNewlines)
                .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: locale)
        }
        let key = normalized(trimmed)
        guard !key.isEmpty else { return .invalid }
        let exact = tracks.filter { normalized($0.title) == key }
        if exact.count == 1 { return .match(exact[0].id) }
        if exact.count > 1 { return .ambiguous }
        let partial = tracks.filter { normalized($0.title).contains(key) }
        if partial.count == 1 { return .match(partial[0].id) }
        return partial.isEmpty ? .noMatch : .ambiguous
    }

    static func adjacentTrack(in ids: [UUID], current: UUID, offset: Int) -> UUID? {
        guard offset == -1 || offset == 1, let index = ids.firstIndex(of: current),
              ids.indices.contains(index + offset) else { return nil }
        return ids[index + offset]
    }
}

#if os(iOS) && canImport(CarPlay)
import CarPlay
import CoreMedia
import MediaPlayer
import Observation

enum QuietFeedCarPlayVoiceError: Error, LocalizedError {
    case unavailable, invalidQuery, noMatch, ambiguous, playbackUnavailable

    var errorDescription: String? {
        switch self {
        case .unavailable: "QuietFeed audio is not available in a connected CarPlay session."
        case .invalidQuery: "Enter a track title between 1 and 200 characters."
        case .noMatch: "No imported audio matches that title."
        case .ambiguous: "More than one imported track matches. Try a more specific title."
        case .playbackUnavailable: "That audio playback action is unavailable."
        }
    }
}

/// References to the objects already composed in StillfeedApp. No second
/// WebView, media library, player or provider account store is created.
@MainActor
@Observable
final class QuietFeedCarPlayServices {
    static let shared = QuietFeedCarPlayServices()
    private(set) var audio: OfflineAudioLibrary?
    private final class SessionReference {
        weak var value: PlayerSession?
        init(_ value: PlayerSession) { self.value = value }
    }
    private var sessions: [SessionReference] = []
    private final class SceneReference {
        weak var value: QuietFeedCarPlaySceneDelegate?
        init(_ value: QuietFeedCarPlaySceneDelegate) { self.value = value }
    }
    private var voiceScenes: [SceneReference] = []

    func registerVoiceScene(_ scene: QuietFeedCarPlaySceneDelegate) {
        voiceScenes.removeAll { $0.value == nil || $0.value === scene }
        voiceScenes.append(SceneReference(scene))
    }

    func unregisterVoiceScene(_ scene: QuietFeedCarPlaySceneDelegate) {
        voiceScenes.removeAll { $0.value == nil || $0.value === scene }
    }

    private func voiceScene() throws -> QuietFeedCarPlaySceneDelegate {
        let connected = voiceScenes.compactMap(\.value).filter(\.isConnected)
        guard connected.count == 1, let scene = connected.first, canSelectOffline else {
            throw QuietFeedCarPlayVoiceError.unavailable
        }
        return scene
    }

    func playImportedAudio(named query: String) throws {
        try voiceScene().playImportedAudio(named: query)
    }

    func controlImportedAudio(_ command: QuietFeedCarPlayVoiceCommand) throws {
        try voiceScene().controlImportedAudio(command)
    }

    private var activeSessions: [PlayerSession] {
        sessions.compactMap(\.value).filter { $0.platform != nil }
    }
    private(set) var appLock: AppLock?
    private(set) var focus: FocusSessionStore?
    var onboarded = UserDefaults.standard.bool(forKey: "didOnboard")

    func configure(audio: OfflineAudioLibrary, appLock: AppLock, focus: FocusSessionStore) {
        self.audio = audio
        self.appLock = appLock
        self.focus = focus
    }

    func register(session: PlayerSession) {
        sessions.removeAll { $0.value == nil }
        guard !sessions.contains(where: { $0.value === session }) else { return }
        sessions.append(SessionReference(session))
    }

    var canAccess: Bool {
        guard let appLock, let focus else { return false }
        return QuietFeedCarPlayPolicy.canAccess(onboarded: onboarded,
                                              appLockEnabled: appLock.isEnabled,
                                              focusBlocks: focus.isActive && focus.blocksPlatforms)
    }

    var canSelectOffline: Bool {
        QuietFeedCarPlayPolicy.canSelectOffline(canAccess: canAccess, hasWebSession: !activeSessions.isEmpty)
    }

    var routedVideoSnapshot: PlaybackSnapshot? {
        let active = activeSessions
        guard active.count == 1, let session = active.first,
              session.hasRoutedVideo else { return nil }
        return session.playbackSnapshot
    }

    var canShowWebsitePlayback: Bool {
        let active = activeSessions
        guard active.count == 1, let session = active.first else { return false }
        return QuietFeedCarPlayPolicy.canShowWebsitePlayback(canAccess: canAccess,
            capabilities: session.playbackCapabilities, phase: session.playbackSnapshot.phase)
    }
}

@MainActor
final class QuietFeedCarPlaySceneDelegate: NSObject, CPTemplateApplicationSceneDelegate, CPSearchTemplateDelegate, CPSessionConfigurationDelegate {
    private let services = QuietFeedCarPlayServices.shared
    private weak var controller: CPInterfaceController?
    private var root: CPListTemplate?
    private var vehicleConfiguration: CPSessionConfiguration?
    // Video modes require a matching Apple-approved signed provisioning profile.
    private let signingMode = QuietFeedCarPlaySigningMode(
        configuredValue: Bundle.main.object(forInfoDictionaryKey: "QuietFeedCarPlayMode") as? String)

    private var videoSnapshot: PlaybackSnapshot? {
        guard #available(iOS 27.0, *), let snapshot = services.routedVideoSnapshot,
              QuietFeedCarPlayPolicy.canShowVideo(canAccess: services.canAccess, videoProfile: signingMode.allowsVideo,
                  vehicleSupportsVideo: vehicleConfiguration?.supportsVideoPlayback == true,
                  routedVideo: true, phase: snapshot.phase) else { return nil }
        return snapshot
    }

    private var canSelectOffline: Bool { signingMode.allowsAudio && services.canSelectOffline }
    private var canShowWebsiteAudio: Bool { signingMode.allowsAudio && services.canShowWebsitePlayback }
    private var canShowCurrentMedia: Bool { videoSnapshot != nil || canShowWebsiteAudio }
    private var connection = UUID()
    private var ownedTrack: UUID?
    private var commandRevision = UUID()
    private var commandTargets: [(MPRemoteCommand, Any)] = []
    private var metadataID: String?
    private weak var activeSearch: CPSearchTemplate?
    private var searchResults: [String: UUID] = [:]

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                  didConnect interfaceController: CPInterfaceController) {
        disconnect()
        connection = UUID()
        controller = interfaceController
        vehicleConfiguration = CPSessionConfiguration(delegate: self)
        let list = CPListTemplate(title: "QuietFeed", sections: sections())
        root = list
        interfaceController.setRootTemplate(list, animated: false, completion: nil)
        services.registerVoiceScene(self)
        observe(connection: connection)
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                  didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        guard controller === interfaceController else { return }
        disconnect()
    }

    func sessionConfiguration(_ sessionConfiguration: CPSessionConfiguration,
                              limitedUserInterfacesChanged limitedUserInterfaces: CPLimitableUserInterface) {
        guard vehicleConfiguration === sessionConfiguration else { return }
        refresh()
    }

    func sessionConfiguration(_ sessionConfiguration: CPSessionConfiguration,
                              contentStyleChanged contentStyle: CPContentStyle) {
        guard vehicleConfiguration === sessionConfiguration else { return }
        refresh()
    }

    private func disconnect() {
        services.unregisterVoiceScene(self)
        connection = UUID()
        relinquishAudio(stop: true)
        controller = nil
        root = nil
        vehicleConfiguration = nil
        activeSearch = nil
        searchResults.removeAll()
    }

    private func observe(connection id: UUID) {
        guard connection == id, controller != nil else { return }
        withObservationTracking {
            _ = services.canAccess
            _ = canSelectOffline
            _ = canShowWebsiteAudio
            _ = videoSnapshot
            _ = services.audio?.tracks
            _ = services.audio?.playingTrackID
            _ = services.audio?.isPlaying
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.connection == id, self.controller != nil else { return }
                self.refresh()
                self.observe(connection: id)
            }
        }
    }

    private func refresh() {
        if !canSelectOffline {
            relinquishAudio(stop: true)
        } else if let ownedTrack, services.audio?.playingTrackID != ownedTrack {
            relinquishAudio(stop: false)
        }
        if !canSelectOffline {
            activeSearch = nil
            searchResults.removeAll()
        }
        if !services.canAccess || (!canSelectOffline && !canShowCurrentMedia) {
            if controller?.topTemplate !== root {
                controller?.popToRootTemplate(animated: false, completion: nil)
            }
        } else if !canSelectOffline, controller?.topTemplate is CPSearchTemplate {
            controller?.popToRootTemplate(animated: false, completion: nil)
        }
        publishMetadata()
        root?.updateSections(sections())
    }

    private func sections() -> [CPListSection] {
        guard services.canAccess else {
            return [CPListSection(items: [CPListItem(text: "Media unavailable", detailText: "QuietFeed privacy or Focus settings")])]
        }
        var result: [CPListSection] = []
        if #available(iOS 27.0, *), let snapshot = videoSnapshot {
            let item = CPListItem(text: "Current video", detailText: "Video when permitted by your vehicle")
            item.playbackConfiguration = CPPlaybackConfiguration(preferredPresentation: .video,
                playbackAction: .none,
                elapsedTime: CMTime(seconds: snapshot.position.isFinite ? max(0, snapshot.position) : 0, preferredTimescale: 600),
                duration: CMTime(seconds: snapshot.duration.flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 0, preferredTimescale: 600))
            let currentConnection = connection
            item.handler = { [weak self] _, completion in
                defer { completion() }
                guard let self, self.connection == currentConnection else { return }
                if self.videoSnapshot?.generation != snapshot.generation { self.refresh() }
                // The configured system presentation owns route selection and
                // rendering. Do not push a custom video view or issue a play command.
            }
            result.append(CPListSection(items: [item]))
        } else if canShowWebsiteAudio {
            let item = CPListItem(text: "Now Playing", detailText: "Current website audio")
            let currentConnection = connection
            item.handler = { [weak self] _, completion in
                defer { completion() }
                guard let self, self.connection == currentConnection, self.canShowWebsiteAudio else { return }
                self.showNowPlaying()
            }
            result.append(CPListSection(items: [item]))
        }
        guard canSelectOffline, let audio = services.audio else {
            if result.isEmpty {
                result.append(CPListSection(items: [CPListItem(text: signingMode.allowsVideo ? "No routed video" : "No available audio", detailText: signingMode.allowsVideo ? "Select a compatible AirPlay display on iPhone while parked" : nil)]))
            }
            return result
        }
        if audio.tracks.isEmpty {
            result.append(CPListSection(items: [CPListItem(text: "No imported audio", detailText: nil)]))
        } else {
            let search = CPListItem(text: "Search offline audio", detailText: nil)
            let searchConnection = connection
            search.handler = { [weak self] _, completion in
                defer { completion() }
                guard let self, self.connection == searchConnection,
                      self.canSelectOffline else { return }
                self.showSearch()
            }
            var shortcuts = [search]
            if let id = ownedTrack, audio.playingTrackID == id, CPListTemplate.maximumItemCount > 1 {
                let playing = CPListItem(text: "Now Playing", detailText: nil)
                playing.handler = { [weak self] _, completion in
                    defer { completion() }
                    guard let self, self.connection == searchConnection, self.canSelectOffline,
                          self.ownedTrack == id, self.services.audio?.playingTrackID == id else { return }
                    self.showNowPlaying()
                }
                shortcuts.insert(playing, at: 0)
            }
            let limit = max(0, min(20 - shortcuts.count, CPListTemplate.maximumItemCount - shortcuts.count))
            let items = audio.tracks.prefix(limit).map { track in
                let detail = audio.playingTrackID == track.id
                    ? (audio.isPlaying ? "Playing" : "Paused") : nil
                let item = CPListItem(text: track.title, detailText: detail)
                let id = track.id
                let currentConnection = connection
                item.handler = { [weak self] _, completion in
                    defer { completion() }
                    guard let self, self.connection == currentConnection, self.select(id) else { return }
                    self.showNowPlaying()
                }
                return item
            }
            result.append(CPListSection(items: shortcuts + items, header: "Offline Audio", sectionIndexTitle: nil))
        }
        return result
    }

    private func showSearch() {
        let search = CPSearchTemplate()
        search.delegate = self
        activeSearch = search
        searchResults.removeAll()
        controller?.pushTemplate(search, animated: true, completion: nil)
    }

    func searchTemplate(_ searchTemplate: CPSearchTemplate, updatedSearchText: String,
                        completionHandler: @escaping ([CPListItem]) -> Void) {
        guard activeSearch === searchTemplate, canSelectOffline, let audio = services.audio else {
            completionHandler([])
            return
        }
        searchResults.removeAll()
        let query = updatedSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = Array(audio.tracks.lazy.filter { query.isEmpty || $0.title.localizedStandardContains(query) }.prefix(20))
        let results = matches.map { track in
            let item = CPListItem(text: track.title, detailText: nil)
            let token = UUID().uuidString
            item.userInfo = token
            searchResults[token] = track.id
            return item
        }
        completionHandler(results)
    }

    func searchTemplate(_ searchTemplate: CPSearchTemplate, selectedResult: CPListItem,
                        completionHandler: @escaping () -> Void) {
        defer { completionHandler() }
        guard activeSearch === searchTemplate, controller?.topTemplate === searchTemplate,
              let token = selectedResult.userInfo as? String, let id = searchResults[token],
              select(id) else { return }
        showNowPlaying()
    }

    var isConnected: Bool { controller != nil }

    func playImportedAudio(named query: String) throws {
        guard isConnected, canSelectOffline, let audio = services.audio else {
            throw QuietFeedCarPlayVoiceError.unavailable
        }
        switch QuietFeedCarPlayPolicy.voiceMatch(query, tracks: audio.tracks.map { ($0.id, $0.title) }) {
        case .match(let id):
            guard select(id) else { throw QuietFeedCarPlayVoiceError.playbackUnavailable }
        case .invalid: throw QuietFeedCarPlayVoiceError.invalidQuery
        case .noMatch: throw QuietFeedCarPlayVoiceError.noMatch
        case .ambiguous: throw QuietFeedCarPlayVoiceError.ambiguous
        }
    }

    func controlImportedAudio(_ command: QuietFeedCarPlayVoiceCommand) throws {
        let action: Command
        switch command {
        case .resume: action = .play
        case .pause: action = .pause
        case .next: action = .next
        case .previous: action = .previous
        }
        // Reuse the existing owner, privacy and revision checks. Never direct
        // this command to a phone-owned track or a provider's WebView.
        guard handle(action, revision: commandRevision) else {
            throw QuietFeedCarPlayVoiceError.playbackUnavailable
        }
    }

    @discardableResult
    private func select(_ id: UUID) -> Bool {
        guard controller != nil, canSelectOffline, let audio = services.audio,
              audio.tracks.contains(where: { $0.id == id }), audio.playTrack(id: id) else { return false }
        if ownedTrack != id {
            relinquishAudio(stop: false)
            ownedTrack = id
            metadataID = "quietfeed-carplay-" + UUID().uuidString
            registerCommands()
        }
        publishMetadata()
        root?.updateSections(sections())
        return true
    }

    private func showNowPlaying() {
        guard let controller, controller.topTemplate !== CPNowPlayingTemplate.shared else { return }
        controller.pushTemplate(CPNowPlayingTemplate.shared, animated: true, completion: nil)
    }

    private enum Command: Equatable, Sendable { case play, pause, toggle, next, previous }

    private func registerCommands() {
        let center = MPRemoteCommandCenter.shared()
        let pairs: [(MPRemoteCommand, Command)] = [
            (center.playCommand, .play), (center.pauseCommand, .pause),
            (center.togglePlayPauseCommand, .toggle),
            (center.nextTrackCommand, .next), (center.previousTrackCommand, .previous)
        ]
        let revision = commandRevision
        for (command, action) in pairs {
            let target = command.addTarget { [weak self] _ in
                // Remote commands may arrive off the main actor. Revalidate the
                // connection, ownership, current track and privacy before acting.
                if Thread.isMainThread {
                    return MainActor.assumeIsolated {
                        self?.handle(action, revision: revision) == true ? .success : .commandFailed
                    }
                }
                Task { @MainActor in _ = self?.handle(action, revision: revision) }
                return .success // accepted for dispatch; playback state reports the outcome
            }
            commandTargets.append((command, target))
        }
    }

    private func handle(_ command: Command, revision: UUID) -> Bool {
        guard revision == commandRevision, controller != nil, canSelectOffline,
              let audio = services.audio, let id = ownedTrack, audio.playingTrackID == id else { return false }
        let success: Bool
        switch command {
        case .play: success = audio.setPlayback(true, trackID: id)
        case .pause: success = audio.setPlayback(false, trackID: id)
        case .toggle: success = audio.setPlayback(!audio.isPlaying, trackID: id)
        case .next, .previous:
            guard let next = QuietFeedCarPlayPolicy.adjacentTrack(in: audio.tracks.map(\.id),
                current: id, offset: command == .next ? 1 : -1) else { return false }
            return select(next)
        }
        publishMetadata()
        return success
    }

    private func publishMetadata() {
        guard let id = ownedTrack, let metadataID, canSelectOffline,
              let audio = services.audio, audio.playingTrackID == id,
              let track = audio.tracks.first(where: { $0.id == id }) else { return }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: "QuietFeed",
            MPMediaItemPropertyPlaybackDuration: audio.playbackDuration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: audio.playbackPosition,
            MPNowPlayingInfoPropertyPlaybackRate: audio.isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyExternalContentIdentifier: metadataID
        ]
    }

    private func relinquishAudio(stop: Bool) {
        commandRevision = UUID()
        for (command, target) in commandTargets { command.removeTarget(target) }
        commandTargets.removeAll()
        if let metadataID,
           MPNowPlayingInfoCenter.default().nowPlayingInfo?[MPNowPlayingInfoPropertyExternalContentIdentifier] as? String == metadataID {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        }
        metadataID = nil
        if stop, let ownedTrack { services.audio?.stopPlayback(ifTrackID: ownedTrack) }
        ownedTrack = nil
    }
}
#endif
