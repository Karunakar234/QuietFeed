import CoreGraphics
import Foundation

enum PlaybackPhase: String, Equatable, Sendable {
    case idle
    case loading
    case ready
    case playing
    case paused
    case buffering
    case seeking
    case interrupted
    case completed
    case failed
}

enum PlaybackPresentation: String, Equatable, Sendable {
    case inline
    case minimized
    case fullscreen
    case pictureInPicture
}

/// What the page's media session reports as playing. Ephemeral: it is never persisted, and it is
/// cleared when the page closes or another platform opens.
struct NowPlayingInfo: Equatable, Sendable {
    let platformID: String
    let title: String
    let creator: String?
    let thumbnailURL: URL?
    let duration: Double?
    /// From the page's media session. Transient: not saved with the media record.
    var album: String? = nil
}

struct PlaybackSnapshot: Equatable, Sendable {
    var generation = 0
    var platformID: String?
    var mediaKey: String?
    var phase: PlaybackPhase = .idle
    var presentation: PlaybackPresentation = .inline
    var position: Double = 0
    var duration: Double?
    var userIntendsPlayback = false
    var lastError: String?

    var progress: Double? {
        guard let duration, duration.isFinite, duration > 0, position.isFinite else { return nil }
        return min(max(position / duration, 0), 1)
    }
}

/// Pure state machine used by the single WebKit playback owner. Presentation changes never
/// replace the media session, and callbacks from an older generation are ignored.
struct PlaybackStateMachine: Equatable, Sendable {
    private(set) var snapshot = PlaybackSnapshot()
    private(set) var rejectedTransitionCount = 0

    @discardableResult
    mutating func begin(platformID: String, mediaKey: String? = nil) -> Int {
        snapshot = PlaybackSnapshot(
            generation: snapshot.generation + 1,
            platformID: platformID,
            mediaKey: mediaKey,
            phase: .loading
        )
        return snapshot.generation
    }

    @discardableResult
    mutating func transition(
        to phase: PlaybackPhase,
        generation: Int,
        position: Double? = nil,
        duration: Double? = nil,
        error: String? = nil
    ) -> Bool {
        guard generation == snapshot.generation, isAllowed(from: snapshot.phase, to: phase) else {
            rejectedTransitionCount += 1
            return false
        }
        snapshot.phase = phase
        if let position, position.isFinite, position >= 0 { snapshot.position = position }
        if let duration, duration.isFinite, duration > 0 { snapshot.duration = duration }
        if phase == .playing { snapshot.userIntendsPlayback = true }
        if phase == .paused || phase == .completed || phase == .failed || phase == .idle { snapshot.userIntendsPlayback = false }
        snapshot.lastError = error
        return true
    }

    mutating func present(_ presentation: PlaybackPresentation, generation: Int) -> Bool {
        guard generation == snapshot.generation, snapshot.phase != .idle else {
            rejectedTransitionCount += 1
            return false
        }
        snapshot.presentation = presentation
        return true
    }

    mutating func end() {
        let nextGeneration = snapshot.generation + 1
        snapshot = PlaybackSnapshot(generation: nextGeneration)
    }

    private func isAllowed(from old: PlaybackPhase, to new: PlaybackPhase) -> Bool {
        if old == new { return true }
        if new == .failed || new == .idle { return true }
        switch old {
        case .idle: return new == .loading
        case .loading: return [.ready, .playing, .paused, .buffering].contains(new)
        case .ready: return [.playing, .paused, .buffering, .seeking].contains(new)
        case .playing: return [.paused, .buffering, .seeking, .interrupted, .completed].contains(new)
        case .paused: return [.playing, .buffering, .seeking, .interrupted, .completed].contains(new)
        case .buffering: return [.playing, .paused, .seeking, .interrupted, .completed].contains(new)
        case .seeking: return [.playing, .paused, .buffering, .interrupted, .completed].contains(new)
        case .interrupted: return [.playing, .paused, .buffering].contains(new)
        case .completed: return [.playing, .seeking].contains(new)
        case .failed: return [.loading, .ready, .playing, .paused].contains(new)
        }
    }
}

enum PlaybackCapabilityAvailability: String, Equatable, Sendable {
    case verified
    case providerControlled
    case unavailable

    var isAvailable: Bool { self != .unavailable }
}

struct PlatformPlaybackCapabilities: Equatable, Sendable {
    let inlinePlayback: PlaybackCapabilityAvailability
    let fullscreen: PlaybackCapabilityAvailability
    let inAppMiniPlayer: PlaybackCapabilityAvailability
    let pictureInPicture: PlaybackCapabilityAvailability
    let backgroundAudio: PlaybackCapabilityAvailability
    let metadata: PlaybackCapabilityAvailability
    let playbackPosition: PlaybackCapabilityAvailability
    let seeking: PlaybackCapabilityAvailability
    let externalControls: PlaybackCapabilityAvailability
    let airPlay: PlaybackCapabilityAvailability
    let restoration: PlaybackCapabilityAvailability

    static let streamingVideoIDs: Set<String> = [
        "netflix", "amazon_prime", "hbo_max",
        "disney_plus", "hulu", "paramount_plus", "peacock",
        "aha", "etv_win", "sun_nxt", "apple_tv", "tubi", "pluto_tv", "zee5", "twitch", "crunchyroll",
        "dailymotion"
    ]

    /// The in-app music bar is independent of lock-screen command registration.
    static let musicDockIDs: Set<String> = ["youtube_music", "spotify", "pandora", "amazon_music"]

    static func forPlatform(_ id: String) -> Self {
        switch id {
        case "youtube":
            return .init(inlinePlayback: .verified, fullscreen: .providerControlled,
                         inAppMiniPlayer: .verified, pictureInPicture: .providerControlled,
                         backgroundAudio: .providerControlled, metadata: .providerControlled,
                         playbackPosition: .verified, seeking: .providerControlled,
                         externalControls: .providerControlled, airPlay: .providerControlled,
                         restoration: .verified)
        case "youtube_music":
            return .init(inlinePlayback: .verified, fullscreen: .unavailable,
                         inAppMiniPlayer: .providerControlled, pictureInPicture: .providerControlled,
                         backgroundAudio: .providerControlled, metadata: .providerControlled,
                         playbackPosition: .verified, seeking: .providerControlled,
                         externalControls: .providerControlled, airPlay: .providerControlled,
                         restoration: .verified)
        case "spotify", "pandora", "amazon_music":
            return .init(inlinePlayback: .providerControlled, fullscreen: .unavailable,
                         inAppMiniPlayer: .providerControlled, pictureInPicture: .unavailable,
                         backgroundAudio: .providerControlled, metadata: .providerControlled,
                         playbackPosition: .providerControlled, seeking: .providerControlled,
                         externalControls: .providerControlled, airPlay: .providerControlled,
                         restoration: .providerControlled)
        case let service where streamingVideoIDs.contains(service):
            // Dailymotion plays in a cross-origin player frame (geo.dailymotion.com, seen 2026-12-31), out of reach
            // of the main-frame PiP request, so QuietFeed does not offer system PiP there.
            let supportsPiP = ["twitch", "tubi", "pluto_tv"].contains(service)
            return .init(inlinePlayback: .providerControlled, fullscreen: .providerControlled,
                         inAppMiniPlayer: .providerControlled,
                         pictureInPicture: supportsPiP ? .providerControlled : .unavailable,
                         backgroundAudio: service == "twitch" ? .providerControlled : .unavailable,
                         metadata: .providerControlled,
                         playbackPosition: .providerControlled, seeking: .providerControlled,
                         externalControls: .unavailable, airPlay: .providerControlled,
                         restoration: .providerControlled)
        case "instagram", "facebook", "reddit":
            return .init(inlinePlayback: .providerControlled, fullscreen: .providerControlled,
                         inAppMiniPlayer: .unavailable, pictureInPicture: .unavailable,
                         backgroundAudio: .unavailable, metadata: .providerControlled,
                         playbackPosition: .providerControlled, seeking: .providerControlled,
                         externalControls: .unavailable, airPlay: .providerControlled,
                         restoration: .providerControlled)
        default:
            return .init(inlinePlayback: .providerControlled, fullscreen: .providerControlled,
                         inAppMiniPlayer: .unavailable, pictureInPicture: .unavailable,
                         backgroundAudio: .unavailable, metadata: .providerControlled,
                         playbackPosition: .providerControlled, seeking: .providerControlled,
                         externalControls: .unavailable, airPlay: .providerControlled,
                         restoration: .providerControlled)
        }
    }
}

struct PlaybackProgressPersistencePolicy: Equatable, Sendable {
    var minimumInterval: TimeInterval = 15
    var minimumPositionChange: Double = 5
    private(set) var lastSavedAt: Date?
    private(set) var lastSavedPosition: Double?

    mutating func shouldPersist(position: Double, at date: Date = .now, force: Bool = false) -> Bool {
        guard position.isFinite, position >= 0 else { return false }
        let elapsed = lastSavedAt.map { date.timeIntervalSince($0) } ?? .infinity
        let moved = lastSavedPosition.map { abs(position - $0) } ?? .infinity
        guard force || (elapsed >= minimumInterval && moved >= minimumPositionChange) else { return false }
        lastSavedAt = date
        lastSavedPosition = position
        return true
    }
}

struct MiniPlayerLayout: Equatable, Sendable {
    enum CompactTransport: Equatable, Sendable {
        case menu, essentials, full

        init(width: CGFloat) {
            if width >= 5 * Layout.minTap { self = .full }
            else if width >= 3 * Layout.minTap { self = .essentials }
            else { self = .menu }
        }
    }

    struct Insets: Equatable, Sendable {
        var top: CGFloat = 0
        var leading: CGFloat = 0
        var bottom: CGFloat = 0
        var trailing: CGFloat = 0
    }

    /// Bounds are the current SwiftUI window after safe areas and keyboard avoidance.
    struct Window: Equatable, Sendable {
        let video: CGSize
        let insets: Insets
        let dock: CGSize
        let dockCenter: CGPoint
        let besideFooter: Bool
        let stacked: Bool
        let compact: Bool
        let showsTimes: Bool

        init(bounds: CGSize, keyboard: Bool, largeText: Bool,
             footerShowsLabels: Bool = true, safeAreaBottom: CGFloat = 0,
             viewport: SapphireViewport? = nil, rightToLeft: Bool = false) {
            let width = bounds.width.isFinite ? max(0, bounds.width) : 0
            let height = bounds.height.isFinite ? max(0, bounds.height) : 0
            let sidebar = min(width, viewport?.sidebarWidth ?? 0)
            let contentWidth = width - sidebar
            let margin = min(12, contentWidth / 12)
            let available = max(0, contentWidth - 2 * margin)
            // Keep navigation clear whenever space permits. Release top clearance
            // first when a keyboard or a short multitasking window reduces height.
            let footerClearance = UnifiedFooterMetrics.contentClearance(
                showsLabels: footerShowsLabels,
                safeAreaBottom: safeAreaBottom,
                hasMiniPlayer: true
            )
            let bottom = min(keyboard ? UnifiedFooterMetrics.miniPlayerGap : footerClearance,
                             max(0, height - 96))
            let top = min(110, max(0, height - bottom - 120))
            // clampedCenter uses physical minX/maxX, even in a right-to-left window.
            insets = Insets(top: top, leading: margin + (rightToLeft ? 0 : sidebar),
                            bottom: bottom, trailing: margin + (rightToLeft ? sidebar : 0))
            let preferred = min(240, max(184, width * 0.30))
            let room = max(0, height - top - bottom)
            video = MiniPlayerLayout.size(preferredWidth: preferred,
                                          availableWidth: min(available, room * MiniPlayerLayout.aspectRatio))
            // Music shares the phone's bottom row or occupies the tablet content column.
            besideFooter = viewport?.phoneWide == true && !keyboard && width >= 640 && !largeText
            let column = besideFooter ? width / 2 : contentWidth
            // RootView applies the sidebar as a leading inset. In RTL that inset is on
            // the physical trailing edge, so mirror the content column—not the whole window.
            let leadingSidebar = rightToLeft ? 0 : sidebar
            let center = besideFooter ? width / 4 : leadingSidebar + column / 2
            let dockWidth = viewport?.tablet == true || besideFooter
                ? max(0, column - 2 * margin) : min(UnifiedFooterMetrics.maximumWidth, available)
            let offset = besideFooter || sidebar > 0
                ? (keyboard ? UnifiedFooterMetrics.miniPlayerGap :
                    max(0, UnifiedFooterMetrics.safeAreaPadding(safeAreaBottom: safeAreaBottom)))
                : bottom
            let wantsStack = largeText || (!besideFooter && dockWidth < 360)
            let dockRoom = max(0, height - offset)
            let dockHeight: CGFloat = besideFooter ? UnifiedFooterMetrics.compactHeight : (wantsStack ? (largeText ? 184 : 144) : 96)
            showsTimes = dockWidth >= 280 && !largeText
            let useCompact = dockWidth < 212 || dockRoom < dockHeight
            compact = useCompact
            stacked = wantsStack && !useCompact
            dock = CGSize(width: dockWidth, height: min(dockRoom, useCompact ? 64 : dockHeight))
            dockCenter = CGPoint(
                x: besideFooter && rightToLeft ? width - center : center,
                y: dockRoom - dock.height / 2
            )
        }
    }

    static let minimumWidth: CGFloat = 160
    static let maximumWidth: CGFloat = 240
    static let aspectRatio: CGFloat = 16 / 9

    static func size(preferredWidth: CGFloat, availableWidth: CGFloat) -> CGSize {
        let availableWidth = availableWidth.isFinite ? max(0, availableWidth) : 0
        let preferred = preferredWidth.isFinite ? preferredWidth : minimumWidth
        let idealWidth = min(max(preferred, minimumWidth), maximumWidth)
        let width = min(idealWidth, availableWidth)
        return CGSize(width: width, height: width / aspectRatio)
    }

    static func clampedCenter(_ proposed: CGPoint, size: CGSize, in bounds: CGRect, insets: Insets) -> CGPoint {
        let halfWidth = size.width / 2
        let halfHeight = size.height / 2
        let minimumX = bounds.minX + insets.leading + halfWidth
        let maximumX = bounds.maxX - insets.trailing - halfWidth
        let minimumY = bounds.minY + insets.top + halfHeight
        let maximumY = bounds.maxY - insets.bottom - halfHeight
        return CGPoint(
            x: minimumX <= maximumX ? min(max(proposed.x, minimumX), maximumX) : bounds.midX,
            y: minimumY <= maximumY ? min(max(proposed.y, minimumY), maximumY) : bounds.midY
        )
    }
}
