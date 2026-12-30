import CoreGraphics
import Foundation

// Pure presentation policy for the single provider player (QF-PLAYER-001). Nothing here owns a web
// view or touches UIKit, so every rule is unit-tested. `FullscreenPlayerCoordinator` applies them.

// MARK: - Video shape

/// The shape of the picture as the page reports it (WebKit's videoWidth/videoHeight already include
/// the track's rotation transform).
enum VideoShape: String, Equatable, Sendable {
    case wide, vertical, square

    /// Within 10% of 1:1 counts as square, so a slightly cropped square video never rotates.
    static func classify(width: Double, height: Double) -> VideoShape? {
        guard width.isFinite, height.isFinite, width > 0, height > 0 else { return nil }
        let ratio = width / height
        if ratio > 1.1 { return .wide }
        if ratio < 1 / 1.1 { return .vertical }
        return .square
    }

    /// An unknown picture is treated as 16:9 until the page reports its real size.
    static func effective(_ shape: VideoShape?) -> VideoShape { shape ?? .wide }
}

// MARK: - Modes and the state machine

enum PlayerMode: String, Equatable, Sendable, CaseIterable {
    case mini, inline, landscapeFullscreen, portraitFullscreen

    var isFullscreen: Bool { self == .landscapeFullscreen || self == .portraitFullscreen }

    /// The full screen mode a picture of this shape opens in. Vertical and square never rotate.
    static func fullscreen(for shape: VideoShape?) -> PlayerMode {
        VideoShape.effective(shape) == .wide ? .landscapeFullscreen : .portraitFullscreen
    }
}

/// One mode at a time and at most one transition in flight. An interactive transition (a drag that
/// follows the finger) holds the machine until it commits or springs back, so a rotation or a second
/// gesture arriving mid-animation is rejected instead of overlapping.
struct PlayerStateMachine: Equatable, Sendable {
    struct Transition: Equatable, Sendable {
        let id: Int
        let from: PlayerMode
        let to: PlayerMode
    }

    private(set) var mode: PlayerMode = .inline
    private(set) var pending: Transition?
    private var nextID = 0

    /// Mini and full screen never reach each other directly; both pass through inline.
    static func isAllowed(from: PlayerMode, to: PlayerMode) -> Bool {
        switch (from, to) {
        case (.mini, .inline), (.inline, .mini): true
        case (.inline, .landscapeFullscreen), (.inline, .portraitFullscreen): true
        case (.landscapeFullscreen, .inline), (.portraitFullscreen, .inline): true
        case (.landscapeFullscreen, .portraitFullscreen), (.portraitFullscreen, .landscapeFullscreen): true
        default: false
        }
    }

    var isTransitioning: Bool { pending != nil }

    func canBegin(_ target: PlayerMode) -> Bool {
        pending == nil && target != mode && Self.isAllowed(from: mode, to: target)
    }

    /// Starts a transition, or returns nil if it is invalid, a no-op, or another one is in flight.
    mutating func begin(_ target: PlayerMode) -> Transition? {
        guard canBegin(target) else { return nil }
        nextID &+= 1
        let transition = Transition(id: nextID, from: mode, to: target)
        pending = transition
        return transition
    }

    /// Completes the transition in flight. A stale or superseded transition is refused.
    @discardableResult
    mutating func commit(_ transition: Transition) -> Bool {
        guard pending == transition, mode == transition.from else { return false }
        mode = transition.to
        pending = nil
        return true
    }

    /// Springs back: the mode stays where it was.
    @discardableResult
    mutating func cancel(_ transition: Transition) -> Bool {
        guard pending == transition else { return false }
        pending = nil
        return true
    }

    /// Begin and commit in one step, for changes that have no interactive phase (a button, a rotation).
    @discardableResult
    mutating func perform(_ target: PlayerMode) -> Bool {
        guard let transition = begin(target) else { return false }
        return commit(transition)
    }

    /// The page or the session changed presentation on its own (YouTube's own button, the page
    /// leaving fullscreen, the session minimizing). That is the truth; any transition in flight is void.
    mutating func reconcile(to observed: PlayerMode) {
        pending = nil
        mode = observed
    }
}

// MARK: - Orientation rules

enum InterfaceOrientation: String, Equatable, Sendable {
    case portrait, landscape
}

/// After a button or swipe changes orientation, the phone's physical position is ignored until it
/// matches the new orientation; from then on physical rotation drives the player again.
struct RotationPolicy: Equatable, Sendable {
    private(set) var awaiting: InterfaceOrientation?

    mutating func manualChange(to target: InterfaceOrientation) { awaiting = target }

    mutating func clear() { awaiting = nil }

    /// Returns the orientation to act on, or nil while a manual change is still waiting for the phone.
    mutating func physical(_ orientation: InterfaceOrientation) -> InterfaceOrientation? {
        if let awaiting {
            if orientation == awaiting { self.awaiting = nil }
            return nil
        }
        return orientation
    }

    /// What turning the phone does in each mode. Only wide video follows the phone; vertical and
    /// square video stay in portrait full screen.
    static func autoTransition(mode: PlayerMode, shape: VideoShape?, physical: InterfaceOrientation,
                               hasVideo: Bool) -> PlayerMode? {
        let wide = VideoShape.effective(shape) == .wide
        switch (mode, physical) {
        case (.inline, .landscape): return wide && hasVideo ? .landscapeFullscreen : nil
        case (.landscapeFullscreen, .portrait): return .inline
        case (.portraitFullscreen, .landscape): return wide ? .landscapeFullscreen : nil
        default: return nil
        }
    }

    /// The interface orientation each mode needs on iPhone; nil means "no requirement".
    static func requiredOrientation(for mode: PlayerMode) -> InterfaceOrientation? {
        switch mode {
        case .landscapeFullscreen: .landscape
        case .portraitFullscreen: .portrait
        case .inline, .mini: nil
        }
    }
}

// MARK: - Gestures

/// The only place gesture conflicts are resolved. Lower raw value wins.
enum PlayerGesture: Int, Comparable, CaseIterable, Sendable {
    case seekBar, button, pinch, hold, doubleTap, swipe, tap

    static func < (lhs: PlayerGesture, rhs: PlayerGesture) -> Bool { lhs.rawValue < rhs.rawValue }
}

enum SwipeDirection: Equatable, Sendable { case up, down, left, right }

enum SwipeOutcome: Equatable, Sendable {
    case transition(PlayerMode)
    case relatedVideos
    case close
}

enum GestureCoordinator {
    /// Apply the current sensitivity only to new motion. A vertical move never changes the target.
    static func scrubDelta(horizontal: CGFloat, vertical: CGFloat, width: CGFloat, duration: Double) -> Double {
        guard width > 0, duration.isFinite, duration > 0, horizontal.isFinite, vertical.isFinite else { return 0 }
        let distance = abs(vertical)
        let factor = distance >= 144 ? 0.1 : distance >= 96 ? 0.25 : distance >= 48 ? 0.5 : 1.0
        return Double(horizontal / width) * duration * factor
    }

    /// The winning gesture when several recognise the same touch.
    static func resolve(_ candidates: Set<PlayerGesture>) -> PlayerGesture? { candidates.min() }

    /// What a vertical or sideways swipe on the video means in each mode.
    static func swipeOutcome(mode: PlayerMode, shape: VideoShape?, direction: SwipeDirection) -> SwipeOutcome? {
        let wide = VideoShape.effective(shape) == .wide
        switch (mode, direction) {
        case (.inline, .up): return .transition(PlayerMode.fullscreen(for: shape))
        case (.inline, .down): return .transition(.mini)
        case (.landscapeFullscreen, .down): return .transition(.inline)
        case (.landscapeFullscreen, .up): return .relatedVideos
        case (.portraitFullscreen, .up): return wide ? .transition(.inline) : nil
        case (.portraitFullscreen, .down): return wide ? nil : .transition(.inline)
        case (.mini, .up): return .transition(.inline)
        case (.mini, .left), (.mini, .right): return .close
        default: return nil
        }
    }

    /// The direction of a drag once it is clearly vertical or horizontal; nil while ambiguous.
    static func direction(of translation: CGSize, minimum: CGFloat = 10) -> SwipeDirection? {
        let dx = translation.width, dy = translation.height
        guard max(abs(dx), abs(dy)) >= minimum else { return nil }
        if abs(dy) > abs(dx) * 1.5 { return dy < 0 ? .up : .down }
        if abs(dx) > abs(dy) * 1.5 { return dx < 0 ? .left : .right }
        return nil
    }

    /// In full screen the provider keeps its top row of buttons and its seek bar at the edges. A swipe
    /// starting there belongs to them (seek bar and buttons outrank swipes).
    static func protectedGesture(at point: CGPoint, in size: CGSize) -> PlayerGesture? {
        guard size.width > 0, size.height > 0 else { return .button }
        let y = point.y / size.height
        if y >= 0.78 { return .seekBar }
        if y <= 0.14 { return .button }
        return nil
    }

    /// How far a drag has gone toward finishing, from 0 to 1, measured along its direction.
    static func progress(translation: CGSize, direction: SwipeDirection, extent: CGFloat) -> CGFloat {
        guard extent > 0 else { return 0 }
        let along: CGFloat = switch direction {
        case .up: -translation.height
        case .down: translation.height
        case .left: -translation.width
        case .right: translation.width
        }
        return min(max(along / extent, 0), 1)
    }

    /// Completes past 30% of the distance, or on a fast flick in the swipe's direction.
    static func completes(progress: CGFloat, velocity: CGPoint, direction: SwipeDirection) -> Bool {
        let flick: CGFloat = switch direction {
        case .up: -velocity.y
        case .down: velocity.y
        case .left: -velocity.x
        case .right: velocity.x
        }
        return progress >= 0.3 || flick >= 900
    }

}

// MARK: - Zoom

/// Continuous zoom of the full screen picture, in screen points. The video element (the whole screen)
/// is drawn `scale` times larger with its top-left corner at `offset`. The zoomed picture is shown only
/// inside `frame`, the picture's own box at 1× (16:9 for most videos), so the visible shape never
/// changes and the bars beside it stay black. Only the video element is transformed; the page's
/// controls, captions and the web view keep their positions.
struct VideoZoom: Equatable, Sendable {
    static let range: ClosedRange<CGFloat> = 1...8
    var scale: CGFloat = 1
    var offset: CGPoint = .zero
    var frame: CGRect = .zero

    var isZoomed: Bool { scale > 1.001 }
    var percent: Int { Int((scale * 100).rounded()) }

    /// The whole picture fitted inside the screen, centred. An unmeasured video is taken as 16:9.
    static func pictureFrame(video: CGSize?, in size: CGSize) -> CGRect {
        guard size.width > 0, size.height > 0 else { return .zero }
        var aspect: CGFloat = 16 / 9
        if let video, video.width > 0, video.height > 0 { aspect = video.width / video.height }
        let width = min(size.width, size.height * aspect)
        let height = min(size.height, size.width / aspect)
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }

    /// A pinch that began at `anchor` with this zoom, now at `location` with `factor`: the picture point
    /// under the fingers at the start stays under them, so two-finger movement also pans.
    func pinched(anchor: CGPoint, location: CGPoint, factor: CGFloat, in frame: CGRect) -> VideoZoom {
        guard factor.isFinite, factor > 0 else { return self }
        let next = min(Self.range.upperBound, max(Self.range.lowerBound, scale * factor))
        let picture = CGPoint(x: (anchor.x - offset.x) / scale, y: (anchor.y - offset.y) / scale)
        return VideoZoom(scale: next, offset: CGPoint(x: location.x - picture.x * next,
                                                      y: location.y - picture.y * next)).clamped(to: frame)
    }

    /// One-finger panning of a zoomed picture.
    func panned(by delta: CGSize, in frame: CGRect) -> VideoZoom {
        VideoZoom(scale: scale, offset: CGPoint(x: offset.x + delta.width, y: offset.y + delta.height)).clamped(to: frame)
    }

    /// The enlarged picture always covers its frame: no empty space inside the 16:9 box.
    func clamped(to frame: CGRect) -> VideoZoom {
        guard isZoomed, frame.width > 0, frame.height > 0 else { return VideoZoom() }
        // The 1× picture fills `frame`; scaled about the screen's origin and moved by `offset`, its
        // edges must stay outside the frame's: offset in [(1 - scale) × max edge, (1 - scale) × min edge].
        func limit(_ value: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
            min((1 - scale) * low, max((1 - scale) * high, value))
        }
        return VideoZoom(scale: scale,
                         offset: CGPoint(x: limit(offset.x, frame.minX, frame.maxX), y: limit(offset.y, frame.minY, frame.maxY)),
                         frame: frame)
    }
}

// MARK: - Engine

/// What the current player can actually do. The UI hides anything not listed here.
struct PlayerCapabilities: OptionSet, Sendable {
    let rawValue: Int
    static let playPause = PlayerCapabilities(rawValue: 1 << 0)
    static let seek = PlayerCapabilities(rawValue: 1 << 1)
    static let rate = PlayerCapabilities(rawValue: 1 << 2)
    static let quality = PlayerCapabilities(rawValue: 1 << 3)
    static let captions = PlayerCapabilities(rawValue: 1 << 4)
    static let fillMode = PlayerCapabilities(rawValue: 1 << 5)
    static let rotation = PlayerCapabilities(rawValue: 1 << 6)
}

struct PlayerEngineState: Equatable, Sendable {
    var isPlaying = false
    var position: Double = 0
    var duration: Double?
    var rate: Double = 1
    var videoSize: CGSize?
}

/// The transport surface a player offers QuietFeed. Calls return false when the player refused
/// or the capability is missing; callers must not assume success.
@MainActor
protocol PlayerEngine: AnyObject {
    var capabilities: PlayerCapabilities { get }
    func state() async -> PlayerEngineState?
    func play() async -> Bool
    func pause() async -> Bool
    func seek(by seconds: Double) async -> Bool
    func setRate(_ rate: Double) async -> Bool
    func setQuality(_ label: String) async -> Bool
    func setCaptions(_ languageCode: String?) async -> Bool
    func setFill(_ fill: Bool) async -> Bool
}
