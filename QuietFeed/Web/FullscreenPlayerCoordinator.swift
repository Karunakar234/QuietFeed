#if os(iOS)
import Observation
import MediaPlayer
import SwiftUI
import UIKit
import WebKit

/// The iPhone YouTube in-window player through `PlayerEngine`. Everything acts on the same page video
/// in the same web view through the standard media element API (InWindowFullscreen.js); nothing is
/// reloaded or recreated. Quality and captions stay in YouTube's own settings: the page offers no
/// public interface for either, so they are not claimed.
@MainActor
final class InWindowVideoEngine: PlayerEngine {
    weak var model: WebModel?

    var capabilities: PlayerCapabilities {
        guard let model, WebModel.keepsVideoFullscreenInWindow(platformID: model.platform.id) else { return [] }
        return [.playPause, .seek, .rate, .fillMode, .rotation]
    }

    func state() async -> PlayerEngineState? {
        guard let body = await model?.inWindowFullscreenCall("state") as? [String: Any] else { return nil }
        var state = PlayerEngineState()
        state.isPlaying = body["playing"] as? Bool ?? false
        state.position = (body["position"] as? Double).flatMap { $0.isFinite ? $0 : nil } ?? 0
        state.duration = (body["duration"] as? Double).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        state.rate = (body["rate"] as? Double).flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 1
        if let w = body["width"] as? Double, let h = body["height"] as? Double, VideoShape.classify(width: w, height: h) != nil {
            state.videoSize = CGSize(width: w, height: h)
        }
        return state
    }

    func play() async -> Bool { await call("play") }
    func pause() async -> Bool { await call("pause") }
    func seek(by seconds: Double) async -> Bool {
        guard seconds.isFinite else { return false }
        return await call("seekBy", seconds)
    }
    func setRate(_ rate: Double) async -> Bool {
        await model?.playerAction(.speed, value: rate) == "ok"
    }
    func setQuality(_ label: String) async -> Bool { false }
    func setCaptions(_ languageCode: String?) async -> Bool { false }
    func setFill(_ fill: Bool) async -> Bool { await call("setFill", fill) }

    private func call(_ name: String, _ argument: Any? = nil) async -> Bool {
        await model?.inWindowFullscreenCall(name, argument: argument) as? Bool == true
    }
}

/// What QuietFeed's own full screen labels may show, all read from the page itself and validated.
/// The bands are where the provider's visible controls sit; labels go only between them.
struct FullscreenInfo: Equatable {
    var title: String?
    var channel: String?
    var chapter: String?
    var position: Double
    var duration: Double?
    var isLive: Bool
    struct Timeline: Equatable {
        let id: Int
        let page: String
        let start, end, buffered: Double
        let edge: Bool
    }
    struct Chapter: Equatable {
        let start: Double
        let title: String
    }
    struct Track: Equatable, Identifiable {
        let id: Int
        let name: String
        let selected: Bool
    }
    var chapters: [Chapter] = []
    var captions: [Track] = []
    var audio: [Track] = []
    var timeline: Timeline?
    var stats: String?
    /// Clear space between QuietFeed's header and the first control of YouTube's top row.
    static let rowGap: CGFloat = 12
    private var topControlLeft: CGFloat?
    private var topControlY: CGFloat?
    private var viewportWidth: CGFloat?
    /// Left edge of the provider's leftmost visible control, so QuietFeed's rows share its margin.
    var margin: CGFloat?
    /// YouTube's own fullscreen actions the floating action bar may press. Like, dislike and save
    /// need a signed-in YouTube session, read from the page's own `LOGGED_IN` flag.
    struct PageActions: Equatable {
        /// Pressed state; nil when the page has no such button.
        var like: Bool?
        var dislike: Bool?
        var save = false
    }
    var actions: PageActions?
    /// Bottom edge of the provider's top controls and top edge of its bottom controls, in points.
    var topBand: CGFloat
    var bottomBand: CGFloat

    init?(_ body: [String: Any], currentPage: URL?) {
        // A reply about a page the view has already left is discarded.
        guard let page = body["page"] as? String, let currentPage, page == currentPage.absoluteString,
              let top = body["topBand"] as? Double, let bottom = body["bottomBand"] as? Double,
              let height = body["height"] as? Double, height > 0, top.isFinite, bottom.isFinite,
              (0...height).contains(top), (0...height).contains(bottom), bottom > top,
              let position = body["position"] as? Double, position.isFinite, position >= 0 else { return nil }
        func text(_ key: String) -> String? {
            guard let value = body[key] as? String, !value.isEmpty, value.count <= 120 else { return nil }
            return value
        }
        title = SavedVideoTitle.pageTitle(text("title"), platformName: "YouTube")
        channel = text("channel")
        chapter = text("chapter")
        self.position = position
        duration = (body["duration"] as? Double).flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        isLive = body["live"] as? Bool ?? false
        if let range = body["timeline"] as? [String: Any], let id = range["id"] as? Int,
           let start = range["start"] as? Double, let end = range["end"] as? Double,
           let buffered = range["buffered"] as? Double, start >= 0, start <= position, position <= end,
           end > start, end < 1e10, buffered >= position, buffered <= end {
            timeline = Timeline(id: id, page: page, start: start, end: end, buffered: buffered,
                                edge: range["edge"] as? Bool == true)
        }
        if let range = timeline, let extras = body["extras"] as? [String: Any] {
            func tracks(_ name: String) -> [Track] {
                let rows = extras[name] as? [[String: Any]] ?? []
                return rows.prefix(48).compactMap { row in
                    guard let id = row["id"] as? Int, id > 0, let name = row["name"] as? String,
                          !name.isEmpty, name.count <= 80 else { return nil }
                    return Track(id: id, name: name, selected: row["selected"] as? Bool == true)
                }
            }
            captions = tracks("captions")
            audio = tracks("audio")
            let rows = extras["chapters"] as? [[String: Any]] ?? []
            chapters = rows.prefix(100).compactMap { row in
                guard let start = row["start"] as? Double, start >= range.start, start < range.end,
                      let title = row["title"] as? String, !title.isEmpty, title.count <= 80 else { return nil }
                return Chapter(start: start, title: title)
            }
        }
        if let pixels = body["pixels"] as? [Int], pixels.count == 2, pixels.allSatisfy({ (1...65536).contains($0) }),
           let rate = body["rate"] as? Double, rate.isFinite {
            stats = "\(pixels[0]) × \(pixels[1]) · " + String(format: "%.2g×", rate)
        }
        if let width = body["viewportWidth"] as? Double, width.isFinite, width > 0,
           let left = body["topControlLeft"] as? Double, left.isFinite, (0...width).contains(left) {
            viewportWidth = CGFloat(width)
            topControlLeft = CGFloat(left)
            if let y = body["topControlY"] as? Double, y.isFinite, y >= 0, y <= top {
                topControlY = CGFloat(y)
            }
            if let margin = body["margin"] as? Double, margin.isFinite, margin >= 0, margin < width / 4 {
                self.margin = CGFloat(margin)
            }
        }
        topBand = top
        bottomBand = bottom
        if let row = body["actions"] as? [String: Any], row["signedIn"] as? Bool == true {
            actions = PageActions(like: row["like"] as? Bool, dislike: row["dislike"] as? Bool,
                                  save: row["save"] as? Bool == true)
        }
    }

    /// Anchor extra controls to the measured provider row. During rotation wait
    /// for the next viewport sample so they never cover CC or Settings.
    func headerAnchor(width: CGFloat, controlsWidth: CGFloat) -> CGPoint? {
        guard let left = topControlLeft, let y = topControlY, let viewportWidth,
              abs(width - viewportWidth) <= 2, left >= width / 2,
              left >= controlsWidth + Self.rowGap else { return nil }
        return CGPoint(x: left - controlsWidth, y: max(22, y))
    }

    /// Landscape header width in YouTube's top strip: from QuietFeed's leading margin to a clear gap
    /// before YouTube's right-anchored top row. Nil when the measurement is stale (another viewport),
    /// the row reaches the left half, or too little room is left for a readable title.
    func headerWidth(width: CGFloat, leading: CGFloat) -> CGFloat? {
        guard let left = topControlLeft, let viewportWidth, abs(width - viewportWidth) <= 2,
              left >= viewportWidth / 2 else { return nil }
        let available = left - Self.rowGap - leading
        return available >= 160 ? available : nil
    }

    /// "1:05 / 3:20", or the time left as "-2:15". Live and unknown durations show nothing.
    func timeLabel(remaining: Bool) -> String? {
        guard !isLive, let duration else { return nil }
        if remaining { return "-" + Self.clock(max(0, duration - position)) }
        return Self.clock(position) + " / " + Self.clock(duration)
    }

    static func clock(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0, seconds < 1e10 else { return "–" }
        let total = Int(seconds.rounded(.down))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}

/// Applies the pure player rules (PlayerPresentation.swift) to the one provider page: chooses
/// landscape or portrait full screen from the picture's shape, follows the phone where allowed,
/// and owns the full screen swipe and pinch. Orientation goes only through OrientationManager;
/// gesture conflicts only through GestureCoordinator.
@MainActor
@Observable
final class FullscreenPlayerCoordinator {
    private(set) var machine = PlayerStateMachine()
    private(set) var shape: VideoShape?
    /// A short label (fit or fill, rotation refused), shown over the video and announced.
    private(set) var notice: String?
    /// The page's own title, channel, chapter and time for QuietFeed's labels; nil when unknown.
    private(set) var info: FullscreenInfo?
    /// The time an undo returns to, offered for three seconds after a jump of more than a minute.
    private(set) var undoTarget: Double?
    /// Screen lock: every touch is held back except Tap to Unlock.
    private(set) var isScreenLocked = false
    @ObservationIgnored private var undoTask: Task<Void, Never>?

    @ObservationIgnored let engine = InWindowVideoEngine()
    @ObservationIgnored private weak var model: WebModel?
    @ObservationIgnored private var entryIsAutomatic = false
    @ObservationIgnored private var orientationChosenByPerson = false
    @ObservationIgnored private var fillChoice: Bool?
    @ObservationIgnored private var deferredPhysical: UIDeviceOrientation?
    @ObservationIgnored private var noticeTask: Task<Void, Never>?
    @ObservationIgnored private lazy var gestures = FullscreenGestureBridge(coordinator: self)
    @ObservationIgnored private var observing = false

    @ObservationIgnored private var handoff: (deadline: ContinuousClock.Instant, action: @MainActor () -> Void)?

    func leaveForPlaybackAction(_ action: @escaping @MainActor () -> Void) {
        guard toolsVisible, let model, model.isVideoFullscreen else { return }
        let deadline = ContinuousClock.Instant.now.advanced(by: .seconds(2))
        handoff = (deadline, action)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            if self?.handoff?.deadline == deadline { self?.handoff = nil }
        }
        toolsVisible = false
        collapse()
    }

    var toolsVisible = false {
        didSet {
            guard toolsVisible != oldValue else { return }
            gestures.setEnabled(!toolsVisible && !isScreenLocked && model?.fullscreenControlActive != true)
        }
    }
    var orientationLocked = false
    @ObservationIgnored private var startingBrightness: CGFloat?

    private func restoreBrightness() {
        if let startingBrightness, UserDefaults.standard.bool(forKey: "fullscreenRestoreBrightness") {
            scene?.screen.brightness = startingBrightness
        }
        startingBrightness = nil
    }

    var brightness: CGFloat {
        get { scene?.screen.brightness ?? 0.5 }
        set {
            guard let screen = scene?.screen, abs(screen.brightness - newValue) > 0.001 else { return }
            if startingBrightness == nil { startingBrightness = screen.brightness }
            screen.brightness = min(1, max(0, newValue))
        }
    }

    func changeSpeed(_ rate: Double) {
        Task { [weak self] in
            guard let self, self.toolsVisible else { return }
            if await self.engine.setRate(rate) == false { self.show("Speed unavailable") }
        }
    }

    var mode: PlayerMode { machine.mode }

    /// The rotate button rotates wide (or not yet measured) video only.
    var offersRotation: Bool {
        mode.isFullscreen && engine.capabilities.contains(.rotation) && VideoShape.effective(shape) == .wide
            && OrientationManager.shared.forcesRotation
    }

    private var scene: UIWindowScene? { model?.webView.window?.windowScene }

    func attach(_ model: WebModel?) {
        guard self.model !== model else { return }
        detach()
        self.model = model
        engine.model = model
        guard let model, WebModel.keepsVideoFullscreenInWindow(platformID: model.platform.id) else { return }
        model.onFullscreenControl = { [weak self] active in
            guard let self else { return }
            self.gestures.setEnabled(!active && !self.isScreenLocked && !self.toolsVisible)
        }
        OrientationManager.shared.startObserving()
        observing = true
    }

    /// Dismissal: never leave the app locked sideways or the page carrying gestures.
    func detach() {
        handoff = nil
        forgetZoom()
        restoreBrightness()
        orientationLocked = false
        model?.onFullscreenControl = nil
        info = nil
        undoTask?.cancel()
        noticeTask?.cancel()
        notice = nil
        deferredPhysical = nil
        gestures.remove()
        toolsVisible = false
        isScreenLocked = false
        undoTarget = nil
        if machine.mode.isFullscreen || OrientationManager.shared.mask != OrientationManager.defaultMask {
            OrientationManager.shared.restore(in: scene, physical: UIDevice.current.orientation)
        }
        machine.reconcile(to: .inline)
        if observing { OrientationManager.shared.stopObserving() }
        observing = false
        model = nil
        engine.model = nil
    }

    // MARK: Page and session events

    func pageFullscreenChanged(_ active: Bool) {
        guard let model, engine.capabilities.contains(.rotation) else { return }
        if active {
            shape = model.fullscreenVideoSize.flatMap { VideoShape.classify(width: $0.width, height: $0.height) }
            let target = PlayerMode.fullscreen(for: shape)
            machine.reconcile(to: target)
            fillChoice = nil
            forgetZoom()
            orientationChosenByPerson = false
            applyOrientation(for: target, manual: !entryIsAutomatic)
            entryIsAutomatic = false
            gestures.install(on: model.webView)
            gestures.setEnabled(!model.fullscreenControlActive && !isScreenLocked)
            applyPreferences()
        } else {
            restoreBrightness()
            orientationLocked = false
            let next = handoff
            handoff = nil
            gestures.remove()
            toolsVisible = false
            entryIsAutomatic = false
            fillChoice = nil
            forgetZoom()
            info = nil
            undoTask?.cancel()
            undoTarget = nil
            isScreenLocked = false
            if machine.mode.isFullscreen { machine.reconcile(to: .inline) }
            OrientationManager.shared.restore(in: scene, physical: UIDevice.current.orientation)
            if let next, next.deadline > .now { next.action() }
        }
    }

    func minimizedChanged(_ minimized: Bool) {
        guard !machine.mode.isFullscreen else { return }
        machine.reconcile(to: minimized ? .mini : .inline)
    }

    /// The page measured the picture (on entry, or when autoplay changes it). An unmeasured entry assumed
    /// 16:9; a vertical or square picture corrects to portrait. A person's rotate choice is kept.
    func videoSizeChanged(_ size: CGSize?) {
        guard machine.mode.isFullscreen,
              let size, let measured = VideoShape.classify(width: size.width, height: size.height) else { return }
        // A different picture (autoplay, a source change) starts at the original fit.
        if zoom.isZoomed { resetZoom() }
        shape = measured
        let target = PlayerMode.fullscreen(for: measured)
        guard !orientationLocked, !isScreenLocked, target != machine.mode, !machine.isTransitioning else { return }
        if orientationChosenByPerson && measured == .wide { return }
        guard machine.perform(target) else { return }
        applyOrientation(for: target, manual: false)
    }

    /// The phone turned. Ignored until it matches a manual change, and while a drag is in flight
    /// (re-evaluated when the drag settles).
    func physicalChange(_ device: UIDeviceOrientation, isWatchPage: Bool) async {
        guard let model, engine.capabilities.contains(.rotation) else { return }
        // A locked screen holds its orientation as well as its touches.
        guard !isScreenLocked, !orientationLocked, !toolsVisible, model.fullscreenControlActive == false else { return }
        guard !machine.isTransitioning else { deferredPhysical = device; return }
        guard let orientation = OrientationManager.shared.physicalChange(device, holding: machine.mode, in: scene)
        else { return }
        switch machine.mode {
        case .inline:
            guard orientation == .landscape, isWatchPage, !model.isPictureInPictureActive else { return }
            // Measure first so a vertical video is never turned sideways.
            let measured = await engine.state()?.videoSize.flatMap { VideoShape.classify(width: $0.width, height: $0.height) }
            guard machine.mode == .inline,
                  RotationPolicy.autoTransition(mode: .inline, shape: measured, physical: .landscape, hasVideo: true) != nil
            else { return }
            entryIsAutomatic = true
            if await model.inWindowFullscreenCall("enter") as? Bool != true { entryIsAutomatic = false }
        case .landscapeFullscreen, .portraitFullscreen:
            guard let next = RotationPolicy.autoTransition(mode: machine.mode, shape: shape, physical: orientation,
                                                           hasVideo: true) else { return }
            if next == .inline {
                _ = await model.inWindowFullscreenCall("exit")
            } else if machine.perform(next) {
                orientationChosenByPerson = false
                applyOrientation(for: next, manual: false)
            }
        case .mini:
            return
        }
    }

    // MARK: Controls

    /// Reads the labels' values while they are on screen.
    func refreshInfo() async {
        guard machine.mode.isFullscreen, let model,
              let body = await model.inWindowFullscreenCall("info", argument: toolsVisible) as? [String: Any] else {
            if info != nil { info = nil }
            return
        }
        guard !Task.isCancelled, self.model === model, model.isVideoFullscreen, machine.mode.isFullscreen else { return }
        let next = FullscreenInfo(body, currentPage: model.webView.url)
        // The page's picture lost its zoom (autoplay reused the player with a new element): follow it.
        if zoom.isZoomed, let applied = body["zoom"] as? Double, applied <= 1.001 { forgetZoom() }
        if next != info { info = next }
    }

    func seekJumped(from time: Double) {
        guard machine.mode.isFullscreen, !isScreenLocked else { return }
        undoTask?.cancel()
        undoTarget = time
        undoTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            self?.undoTarget = nil
        }
    }

    func undoSeek() {
        guard let target = undoTarget else { return }
        undoTask?.cancel()
        undoTarget = nil
        Task {
            if await model?.inWindowFullscreenCall("undoSeek", argument: target) as? Bool != true {
                show("Can't return to that time")
            }
        }
    }

    var allowsMotion: Bool {
        !toolsVisible && !isScreenLocked && model?.fullscreenControlActive == false &&
        !UIAccessibility.isVoiceOverRunning && !UIAccessibility.isSwitchControlRunning
    }

    func applyPreferences() {
        guard let model else { return }
        let defaults = UserDefaults.standard
        let skip = defaults.object(forKey: "fullscreenSkipSeconds") as? Int ?? 10
        let hold = defaults.bool(forKey: "fullscreenHoldSpeed")
        Task { [weak self, weak model] in
            guard let self, let model, self.model === model, model.isVideoFullscreen else { return }
            let enabled = !UIAccessibility.isVoiceOverRunning && !UIAccessibility.isSwitchControlRunning
            let options: [String: Any] = ["skip": enabled ? skip : 0, "hold": hold && enabled,
                "center": enabled && defaults.bool(forKey: "fullscreenCenterTap"),
                "swipe": enabled && defaults.bool(forKey: "fullscreenHorizontalSeek")]
            _ = await model.inWindowFullscreenCall("configure", argument: options)
            // A new key: the old one was mostly written by the former pinch-to-fill gesture, and landscape
            // now opens on the whole 16:9 picture unless the person picks Fill in the Playback panel.
            if let fill = defaults.object(forKey: "fullscreenFillChoice") as? Bool,
               self.model === model, model.isVideoFullscreen, self.fillChoice == nil {
                _ = await self.engine.setFill(fill)
            }
        }
    }

    func selectTrack(_ range: FullscreenInfo.Timeline, kind: String, track: Int) {
        guard let model else { return }
        Task { [weak self, weak model] in
            guard let self, let model, self.model === model, model.isVideoFullscreen,
                  self.toolsVisible, model.webView.url?.absoluteString == range.page else { return }
            let request: [String: Any] = ["page": range.page, "id": range.id, "kind": kind, "track": track]
            let result = await model.inWindowFullscreenCall("selectTrack", argument: request)
            guard self.model === model, self.toolsVisible else { return }
            if result as? Bool != true { self.show("Track unavailable") }
            await self.refreshInfo()
        }
    }

    func precisionSeek(_ range: FullscreenInfo.Timeline, to time: Double? = nil) {
        guard let model, !isScreenLocked, time != nil || range.edge else { return }
        var request: [String: Any] = ["id": range.id, "page": range.page, "edge": time == nil]
        if let time { request["time"] = time }
        Task { [weak self, weak model] in
            guard let self, let model, self.model === model, model.isVideoFullscreen,
                  !self.isScreenLocked, model.webView.url?.absoluteString == range.page else { return }
            let result = await model.inWindowFullscreenCall("precisionSeek", argument: request)
            guard self.model === model, model.isVideoFullscreen else { return }
            if result as? Bool != true { self.show("Seek unavailable") }
            await self.refreshInfo()
        }
    }

    /// Continuous pinch zoom of the picture (1× to 8×). Only the video element is transformed.
    private(set) var zoom = VideoZoom()
    @ObservationIgnored private var zoomInFlight = false
    @ObservationIgnored private var zoomPending = false

    /// Applies a zoom from a gesture. Page updates are coalesced: one call in flight, then the latest.
    func applyZoom(_ next: VideoZoom, announce: Bool = false) {
        guard machine.mode.isFullscreen, next != zoom || announce else { return }
        zoom = next
        showZoom(announce: announce)
        guard !zoomInFlight else { zoomPending = true; return }
        zoomInFlight = true
        Task { [weak self] in
            while let self, let model = self.model {
                self.zoomPending = false
                let z = self.zoom
                let frame: [String: Double] = ["x": z.frame.minX, "y": z.frame.minY, "width": z.frame.width, "height": z.frame.height]
                _ = await model.inWindowFullscreenCall("setZoom", argument: ["scale": z.scale, "x": z.offset.x, "y": z.offset.y,
                                                                             "frame": frame])
                if !self.zoomPending { break }
            }
            self?.zoomInFlight = false
        }
    }

    /// The box the zoomed picture stays inside: the current video's own shape, fitted to the screen.
    func zoomFrame(in size: CGSize) -> CGRect {
        VideoZoom.pictureFrame(video: model?.fullscreenVideoSize, in: size)
    }

    /// Back to the original fit, from the Playback panel.
    func resetZoom() {
        applyZoom(VideoZoom(), announce: true)
    }

    /// Forgets the zoom without touching the page (exit, a new video: the page clears its own).
    private func forgetZoom() {
        zoom = VideoZoom()
        zoomPending = false
    }

    /// The temporary percentage over the video. VoiceOver hears it only when the gesture ends.
    private func showZoom(announce: Bool) {
        noticeTask?.cancel()
        notice = zoom.isZoomed ? "\(zoom.percent)%" : "Fit"
        if announce { UIAccessibility.post(notification: .announcement, argument: notice) }
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }

    /// Presses YouTube's own like or dislike toggle and refreshes the pressed state the page confirms.
    func pressPageAction(_ kind: String) {
        guard machine.mode.isFullscreen, let model, ["like", "dislike"].contains(kind) else { return }
        Task { [weak self] in
            let result = await model.inWindowFullscreenCall("pressAction", argument: kind)
            guard let self, self.model === model else { return }
            if !(result is Bool) { self.show("YouTube didn't respond") }
            await self.refreshInfo()
        }
    }

    /// YouTube's Save opens its own playlist sheet in the page, so leave full screen first and press
    /// it once the page is back.
    func saveToPlaylist() {
        guard info?.actions?.save == true else { return }
        leaveFullscreen { [weak self] model in
            if await model.inWindowFullscreenCall("pressAction", argument: "save") as? Bool != true {
                self?.show("Save unavailable")
            }
        }
    }

    /// Leaves full screen, waits up to two seconds for the page to confirm, then runs `action` on the
    /// same page. Panels that read the watch page (Save's playlist sheet, comments) only work inline.
    func leaveFullscreen(then action: @escaping @MainActor (WebModel) async -> Void) {
        guard machine.mode.isFullscreen, let model else { return }
        collapse()
        Task { [weak self] in
            for _ in 0..<20 where model.isVideoFullscreen { try? await Task.sleep(for: .milliseconds(100)) }
            guard let self, self.model === model, !model.isVideoFullscreen else { return }
            await action(model)
        }
    }

    /// The system share sheet for the watch page, presented by UIKit so it outlives the overlay,
    /// which hides with YouTube's controls.
    func share(_ url: URL) {
        guard let model, let root = model.webView.window?.rootViewController else { return }
        var top = root
        while let next = top.presentedViewController { top = next }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        if let popover = sheet.popoverPresentationController {
            popover.sourceView = model.webView
            popover.sourceRect = CGRect(x: model.webView.bounds.midX, y: model.webView.bounds.maxY - 80, width: 1, height: 1)
        }
        top.present(sheet, animated: true)
    }

    func lockScreen() {
        guard machine.mode.isFullscreen, !isScreenLocked else { return }
        isScreenLocked = true
        undoTarget = nil
        gestures.setEnabled(false)
        UIAccessibility.post(notification: .announcement, argument: "Screen locked")
    }

    func unlockScreen() {
        guard isScreenLocked else { return }
        isScreenLocked = false
        gestures.setEnabled(model?.fullscreenControlActive != true)
        UIAccessibility.post(notification: .announcement, argument: "Screen unlocked")
    }

    /// Collapse: leave full screen. The page's own exit runs, so YouTube's state stays consistent.
    func collapse() {
        guard let model else { return }
        Task { [weak self, weak model] in
            guard let self, let model, self.model === model, model.isVideoFullscreen else { return }
            if await model.inWindowFullscreenCall("exit") as? Bool != true, self.model === model {
                self.handoff = nil
                if model.isVideoFullscreen { self.show("Use the video’s exit button") }
            }
        }
    }

    /// The rotate button: landscape and portrait full screen for wide video. Works with rotation lock on.
    func toggleRotation() {
        let target: PlayerMode = machine.mode == .landscapeFullscreen ? .portraitFullscreen : .landscapeFullscreen
        guard !orientationLocked, offersRotation, machine.perform(target) else { return }
        orientationChosenByPerson = true
        applyOrientation(for: target, manual: true)
    }

    func pinch(fill: Bool) {
        guard machine.mode.isFullscreen, engine.capabilities.contains(.fillMode), fillChoice != fill else { return }
        fillChoice = fill
        Task {
            guard await engine.setFill(fill) else { fillChoice = nil; return }
            UserDefaults.standard.set(fill, forKey: "fullscreenFillChoice")
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            show(fill ? "Fill Screen" : "Fit to Screen")
        }
    }

    // MARK: Swipes (driven by FullscreenGestureBridge)

    func swipeOutcome(_ direction: SwipeDirection) -> SwipeOutcome? {
        guard let outcome = GestureCoordinator.swipeOutcome(mode: machine.mode, shape: shape, direction: direction)
        else { return nil }
        // Only leaving full screen is offered here. YouTube's related videos row is the provider's own and
        // stays hidden in this presentation, so swipe up in landscape does nothing.
        guard case .transition(let target) = outcome, target == .inline, machine.canBegin(target) else { return nil }
        return outcome
    }

    func cancelPendingSwipe() {
        if machine.isTransitioning { machine.reconcile(to: machine.mode) }
    }

    func beginSwipe(_ direction: SwipeDirection) -> PlayerStateMachine.Transition? {
        guard case .transition(let target)? = swipeOutcome(direction) else { return nil }
        return machine.begin(target)
    }

    func finishSwipe(_ transition: PlayerStateMachine.Transition, completed: Bool) {
        if completed, machine.commit(transition) {
            Task {
                if await model?.inWindowFullscreenCall("exit") as? Bool != true, model?.isVideoFullscreen == true {
                    // The page refused; it is still presenting, so the mode follows it back.
                    machine.reconcile(to: transition.from)
                }
            }
        } else {
            machine.cancel(transition)
        }
        if let device = deferredPhysical {
            deferredPhysical = nil
            Task { await physicalChange(device, isWatchPage: true) }
        }
    }

    // MARK: Private

    private func applyOrientation(for mode: PlayerMode, manual: Bool) {
        // The screen's shape changes, so a zoom's position no longer fits it.
        if zoom.isZoomed { resetZoom() }
        guard let orientation = RotationPolicy.requiredOrientation(for: mode), let scene else { return }
        OrientationManager.shared.lock(orientation, manual: manual, physical: UIDevice.current.orientation,
                                       in: scene) { [weak self] in
            self?.rotationRefused()
        }
    }

    /// Rotation failed: stay usable in portrait full screen.
    private func rotationRefused() {
        guard machine.mode == .landscapeFullscreen else { return }
        machine.reconcile(to: .portraitFullscreen)
        show("Rotation unavailable. Playing in portrait.")
    }

    private func show(_ text: String) {
        noticeTask?.cancel()
        notice = text
        UIAccessibility.post(notification: .announcement, argument: text)
        noticeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            self?.notice = nil
        }
    }
}

/// Feeds page, session and phone events to the coordinator, and shows its short notices. Kept out of
/// PlatformScreen's body so the screen still type-checks quickly.
struct FullscreenPlayerEvents: ViewModifier {
    let coordinator: FullscreenPlayerCoordinator
    let model: WebModel?
    let isActive: Bool
    let isMinimized: Bool
    let isWatchPage: Bool

    func body(content: Content) -> some View {
        content
            .task(id: model.map(ObjectIdentifier.init)) { coordinator.attach(model) }
            .onDisappear { coordinator.detach() }
            .onChange(of: model?.fullscreenVideoSize) { _, size in coordinator.videoSizeChanged(size) }
            .onChange(of: model?.fullscreenSeekJump?.sequence) { _, _ in
                if let jump = model?.fullscreenSeekJump { coordinator.seekJumped(from: jump.from) }
            }
            .onChange(of: isMinimized, initial: true) { _, minimized in coordinator.minimizedChanged(minimized) }
            // Physical rotation only while the app is in front on a watch page (full screen is always one).
            .task(id: isActive && isWatchPage) {
                guard isActive && isWatchPage else { return }
                for await _ in NotificationCenter.default.notifications(named: UIDevice.orientationDidChangeNotification) {
                    await coordinator.physicalChange(UIDevice.current.orientation, isWatchPage: true)
                }
            }
            .overlay {
                ZStack {
                    if let notice = coordinator.notice {
                        Text(notice)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, Space.s16)
                            .padding(.vertical, Space.s8)
                            .background(.black.opacity(0.62), in: Capsule())
                            .transition(.opacity)
                    }
                }
                .accessibilityHidden(true)
                .allowsHitTesting(false)
                .animation(.easeOut(duration: 0.2), value: coordinator.notice)
            }
    }
}

/// QuietFeed's additions to YouTube's full screen controls: title and channel at the top, and
/// actions below YouTube's clock, chapter and seek bar in both orientations.
struct FullscreenInfoOverlay: View {
    let coordinator: FullscreenPlayerCoordinator
    let isLandscape: Bool
    let destinations: [FullscreenDestination]
    @Binding var queueAutoplay: Bool
    let offersAirPlay: Bool
    /// QuietFeed's comments panel for this watch page, when it has one.
    var onComments: (() -> Void)?
    /// The watch page to share, when it can be shared.
    var shareURL: URL?

    var body: some View {
        ZStack {
            // Keeps the refresh task alive before the first reply; never takes touches.
            Color.clear.allowsHitTesting(false).accessibilityHidden(true)
            if coordinator.toolsVisible {
                FullscreenTools(coordinator: coordinator, destinations: destinations, shareURL: isLandscape ? nil : shareURL)
            } else if let info = coordinator.info {
                GeometryReader { area in
                    let width = area.size.width
                    let leading: CGFloat = isLandscape ? min(88, width * 0.075) : 28
                    let extraWidth: CGFloat = offersAirPlay ? 96 : 52
                    let anchor = info.headerAnchor(width: width, controlsWidth: extraWidth)
                    let available = info.headerWidth(width: width, leading: leading)
                    let reserved = anchor == nil ? 0 : extraWidth
                    let shared = isLandscape ? available.map { $0 - reserved }.flatMap { $0 >= 160 ? $0 : nil } : nil
                    let rowWidth = isLandscape ? min(shared ?? width * 0.58, width * 0.58) : max(0, width - leading - Space.s8)
                    ZStack(alignment: .topLeading) {
                        LinearGradient(colors: [.black.opacity(0.4), .black.opacity(0.16), .black.opacity(0.32)],
                                       startPoint: .top, endPoint: .bottom)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        if let anchor {
                            headerControls
                                .offset(x: anchor.x, y: anchor.y - 22)
                        }
                        topRow(info, maxWidth: rowWidth)
                            .frame(width: rowWidth, height: shared == nil ? nil : info.topBand, alignment: .leading)
                            .padding(.top, shared == nil ? info.topBand + (isLandscape ? Space.s8 : 0) : Space.s4)
                            .padding(.leading, leading)
                            .allowsHitTesting(false)
                        if let target = coordinator.undoTarget {
                            Button { coordinator.undoSeek() } label: {
                                Label("Undo Seek", systemImage: "arrow.uturn.backward")
                                    .font(.footnote.weight(.semibold))
                                    .padding(.horizontal, Space.s12)
                                    .frame(minHeight: Layout.minTap)
                                    .background(Theme.color.accent.opacity(0.85), in: Capsule())
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.white)
                            .accessibilityHint("Returns to \(FullscreenInfo.clock(target))")
                            .padding(.leading, leading)
                            .padding(.bottom, max(0, area.size.height - info.bottomBand) + Space.s8)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        }
                        // Matches the reserved space in InWindowFullscreen.js. Keep hit targets
                        // below the timeline even while the provider is measuring its controls.
                        actionBar(info.actions)
                            .padding(.leading, isLandscape ? min(96, width * 0.085) : 6)
                            .padding(.bottom, isLandscape ? 12 : 28)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    }
                }
                .ignoresSafeArea()
            }
        }
        .task {
            // Refresh about once a second while on screen; cancelled when the controls hide.
            while !Task.isCancelled {
                await coordinator.refreshInfo()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private var headerControls: some View {
        HStack(spacing: 0) {
            Button {
                queueAutoplay.toggle()
            } label: {
                Capsule()
                    .fill(.white.opacity(0.34))
                    .frame(width: 36, height: 20)
                    .overlay(alignment: queueAutoplay ? .trailing : .leading) {
                        Image(systemName: queueAutoplay ? "play.fill" : "pause.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(width: 20, height: 20)
                            .background(.white, in: Circle())
                    }
                    .frame(width: 52, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Autoplay queued videos")
            .accessibilityValue(queueAutoplay ? "On" : "Off")
            .accessibilityHint("Plays the next video in your QuietFeed queue.")
            if offersAirPlay {
                QuietFeedVideoRoutePicker().frame(width: 44, height: 44)
            }
        }
    }

    /// YouTube-style header: bold title with the channel underneath, plain text over the video's own
    /// top scrim. QuietFeed's extras live in the ••• panel instead of buttons here.
    @ViewBuilder
    private func topRow(_ info: FullscreenInfo, maxWidth: CGFloat) -> some View {
        if maxWidth > 120 && (info.title != nil || info.channel != nil) {
            VStack(alignment: .leading, spacing: 4) {
                if let title = info.title {
                    Text(title).font(.headline.weight(.bold)).lineLimit(1)
                }
                if let channel = info.channel {
                    Text(channel).font(.caption).opacity(0.8).lineLimit(1)
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.6), radius: 3)
            .frame(maxWidth: maxWidth, alignment: .leading)
            .accessibilityElement(children: .combine)
        }
    }

    /// The reference's floating translucent action bar. Each button appears only when it works here:
    /// like, dislike and save press YouTube's own buttons (signed in only), comments opens QuietFeed's
    /// panel, share uses the system sheet, and ••• opens QuietFeed's Playback panel.
    private func actionBar(_ actions: FullscreenInfo.PageActions?) -> some View {
        HStack(spacing: 0) {
            if let liked = actions?.like {
                barButton(liked ? "hand.thumbsup.fill" : "hand.thumbsup", label: "Like", selected: liked) {
                    coordinator.pressPageAction("like")
                }
            }
            if let disliked = actions?.dislike {
                barButton(disliked ? "hand.thumbsdown.fill" : "hand.thumbsdown", label: "Dislike", selected: disliked) {
                    coordinator.pressPageAction("dislike")
                }
            }
            if let onComments {
                barButton("text.bubble", label: "Comments") { onComments() }
            }
            if actions?.save == true {
                barButton("bookmark", label: "Save to playlist") { coordinator.saveToPlaylist() }
                    .accessibilityHint("Leaves full screen and opens YouTube's playlist options")
            }
            if isLandscape, let shareURL {
                barButton("arrowshape.turn.up.right", label: "Share") { coordinator.share(shareURL) }
            }
            barButton("ellipsis", label: "More options") { coordinator.toolsVisible = true }
                .accessibilityHint("Lock screen, rotate, precision seek and playback settings")
        }
        .padding(.horizontal, Space.s4)
        .background(Color(white: 0.13).opacity(0.94), in: Capsule())
        .environment(\.colorScheme, .dark)
        .foregroundStyle(.white)
    }

    private func barButton(_ symbol: String, label: String, selected: Bool = false,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .frame(width: isLandscape ? 48 : 46, height: 46)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The provider retains its timeline. This panel commits a single seek on release.
struct FullscreenDestination: Identifiable {
    let id: String
    let symbol: String
    let action: @MainActor () -> Void
}

private struct FullscreenTools: View {
    let coordinator: FullscreenPlayerCoordinator
    let destinations: [FullscreenDestination]
    let shareURL: URL?
    @AppStorage("fullscreenSkipSeconds") private var skip = 10
    @AppStorage("fullscreenHoldSpeed") private var hold = false
    @AppStorage("fullscreenCenterTap") private var centerTap = false
    @AppStorage("fullscreenHorizontalSeek") private var horizontalSeek = false
    @AppStorage("fullscreenDismissSwipe") private var swipe = true
    @AppStorage("fullscreenPinch") private var pinch = true
    @AppStorage("fullscreenRestoreBrightness") private var restore = false
    @AppStorage("fullscreenBrightnessGesture") private var brightnessGesture = false
    @State private var brightness: Double = 0.5

    var body: some View {
        GeometryReader { area in
            ZStack {
                Color.black.opacity(0.35).ignoresSafeArea()
                    .onTapGesture { coordinator.toolsVisible = false }
                    .accessibilityHidden(true)
                VStack(spacing: 8) {
                    HStack {
                        Text("Playback").font(.headline)
                        Spacer()
                        // An explicit, labelled 44 pt target so VoiceOver and UI automation find it.
                        Button { coordinator.toolsVisible = false } label: {
                            Image(systemName: "xmark")
                                .frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.tint)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Close playback settings")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityIdentifier("fullscreen-tools-close")
                    }
                    if let info = coordinator.info, let range = info.timeline {
                        PrecisionTimeline(coordinator: coordinator, info: info, range: range)
                            .id(range.id)
                    }
                    ScrollView {
                        VStack(spacing: 12) {
                            if let shareURL {
                                Button { coordinator.share(shareURL) } label: {
                                    Label("Share", systemImage: "arrowshape.turn.up.right")
                                        .frame(maxWidth: .infinity, minHeight: Layout.minTap)
                                }
                            }
                            // QuietFeed's extras that used to sit as separate buttons over the video.
                            HStack {
                                Button {
                                    coordinator.toolsVisible = false
                                    coordinator.lockScreen()
                                } label: {
                                    Label("Lock Screen", systemImage: "lock")
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                }
                                .accessibilityHint("Ignores touches until you tap Unlock")
                                if coordinator.offersRotation && !coordinator.orientationLocked {
                                    let landscape = coordinator.mode == .landscapeFullscreen
                                    Button { coordinator.toggleRotation() } label: {
                                        Label("Rotate", systemImage: landscape ? "rectangle.portrait.rotate"
                                                                               : "rectangle.landscape.rotate")
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                    }
                                    .accessibilityLabel(landscape ? "Rotate to portrait" : "Rotate to landscape")
                                }
                                // In the always-visible top row: in landscape the lower rows need a scroll.
                                if coordinator.zoom.isZoomed {
                                    Button { coordinator.resetZoom() } label: {
                                        Label("Reset Zoom", systemImage: "arrow.down.right.and.arrow.up.left")
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                    }
                                    .accessibilityValue("\(coordinator.zoom.percent)%")
                                }
                            }
                            .buttonStyle(.bordered)
                            if let info = coordinator.info, let range = info.timeline {
                                PlaybackTrackMenus(coordinator: coordinator, info: info, range: range)
                            }
                            ForEach(destinations) { item in
                                Button {
                                    coordinator.leaveForPlaybackAction(item.action)
                                } label: {
                                    Label(item.id, systemImage: item.symbol)
                                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                }
                            }
                            if let stats = coordinator.info?.stats {
                                Text(stats).font(.caption.monospacedDigit())
                            }
                            HStack {
                                Button("Fit") { coordinator.pinch(fill: false) }
                                Button("Fill") { coordinator.pinch(fill: true) }
                                Spacer()
                                Menu("Speed") {
                                    ForEach([0.5, 0.75, 1, 1.25, 1.5, 1.75, 2], id: \.self) { rate in
                                        Button(String(format: "%.2f×", rate)) { coordinator.changeSpeed(rate) }
                                    }
                                }.disabled(coordinator.info?.isLive != false)
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.large)
                            HStack {
                                Image(systemName: "sun.max")
                                Slider(value: $brightness, in: 0...1) { Text("Screen brightness") }
                                    .onChange(of: brightness) { _, value in coordinator.brightness = CGFloat(value) }
                            }
                            HStack {
                                Image(systemName: "speaker.wave.2")
                                PlaybackVolume().frame(height: 44)
                            }
                            Picker("Extra double-tap seek", selection: $skip) {
                                Text("Off").tag(0)
                                ForEach([5, 10, 15, 30], id: \.self) { Text("\($0) s").tag($0) }
                            }
                            .pickerStyle(.menu)
                            .onChange(of: skip) { _, _ in coordinator.applyPreferences() }
                            Toggle("Hold for 2×", isOn: $hold)
                                .onChange(of: hold) { _, _ in coordinator.applyPreferences() }
                            Toggle("Double-tap center to play or pause", isOn: $centerTap)
                                .onChange(of: centerTap) { _, _ in coordinator.applyPreferences() }
                            Toggle("Swipe horizontally to seek", isOn: $horizontalSeek)
                                .onChange(of: horizontalSeek) { _, _ in coordinator.applyPreferences() }
                            Toggle("Lock orientation", isOn: Binding(
                                get: { coordinator.orientationLocked },
                                set: { coordinator.orientationLocked = $0 }))
                            Toggle("Swipe left edge for brightness", isOn: $brightnessGesture)
                            Toggle("Restore brightness on exit", isOn: $restore)
                            Toggle("Swipe to exit", isOn: $swipe)
                            Toggle("Pinch to zoom (1× to 8×)", isOn: $pinch)
                            Text("YouTube handles its own gestures first. These settings apply to QuietFeed gestures.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 12)
                .frame(width: min(390, area.size.width * 0.92), height: min(570, area.size.height * 0.90))
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24))
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(.white.opacity(0.25)))
                .environment(\.colorScheme, .dark)
                .tint(.cyan)
                // A container, not one element: the escape action alone hid the header row (the
                // title and close button) from VoiceOver.
                .accessibilityElement(children: .contain)
                .accessibilityAction(.escape) { coordinator.toolsVisible = false }
            }
        }
        .onAppear { brightness = Double(coordinator.brightness) }
        .accessibilityAddTraits(.isModal)
    }
}

private struct PlaybackTrackMenus: View {
    let coordinator: FullscreenPlayerCoordinator
    let info: FullscreenInfo
    let range: FullscreenInfo.Timeline

    var body: some View {
        if !info.chapters.isEmpty {
            Menu("Jump to chapter") {
                ForEach(info.chapters.indices, id: \.self) { index in
                    let chapter = info.chapters[index]
                    Button(FullscreenInfo.clock(chapter.start) + "  " + chapter.title) {
                        coordinator.precisionSeek(range, to: chapter.start)
                    }
                }
            }.frame(minHeight: 44)
        }
        if !info.captions.isEmpty { tracks(info.captions, audio: false) }
        if info.audio.count > 1 { tracks(info.audio, audio: true) }
    }

    private func tracks(_ options: [FullscreenInfo.Track], audio: Bool) -> some View {
        Menu(audio ? "Audio language" : "Captions") {
            if !audio { Button("Off") { coordinator.selectTrack(range, kind: "captions", track: 0) } }
            ForEach(options) { track in
                Button((track.selected ? "✓ " : "") + track.name) {
                    coordinator.selectTrack(range, kind: audio ? "audio" : "captions", track: track.id)
                }
            }
        }.frame(minHeight: 44)
    }
}

private struct PlaybackVolume: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView { MPVolumeView(frame: .zero) }
    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}

private struct PrecisionTimeline: View {
    @AppStorage("fullscreenShowsRemainingTime") private var showsRemaining = false
    let coordinator: FullscreenPlayerCoordinator
    let info: FullscreenInfo
    let range: FullscreenInfo.Timeline
    private struct Preview {
        var position: Double
        var x: CGFloat
    }
    @GestureState private var preview: Preview?

    var body: some View {
        let duration = range.end - range.start
        let target = preview?.position ?? info.position
        VStack(spacing: 0) {
            HStack {
                if info.isLive {
                    Text("−" + FullscreenInfo.clock(max(0, range.end - target)))
                        .font(.footnote.monospacedDigit())
                } else {
                    Button { showsRemaining.toggle() } label: {
                        Text(showsRemaining ? "−" + FullscreenInfo.clock(max(0, range.end - target)) :
                            FullscreenInfo.clock(target) + " / " + FullscreenInfo.clock(range.end))
                            .font(.footnote.monospacedDigit())
                            .frame(minHeight: Layout.minTap)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(showsRemaining ? "Shows elapsed time" : "Shows time remaining")
                }
                Spacer()
                if range.edge {
                    Button("Go Live") { coordinator.precisionSeek(range) }.frame(minHeight: 44)
                }
            }
            GeometryReader { area in
                let width = max(1, area.size.width)
                let progress = min(1, max(0, (target - range.start) / duration))
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.18)).frame(height: 5)
                    Capsule().fill(.white.opacity(0.42))
                        .frame(width: width * CGFloat((range.buffered - range.start) / duration), height: 5)
                    Capsule().fill(.cyan).frame(width: width * CGFloat(progress), height: 5)
                    ForEach(info.chapters.indices, id: \.self) { index in
                        let fraction = (info.chapters[index].start - range.start) / duration
                        Rectangle().fill(.black).frame(width: 2, height: 5)
                            .offset(x: width * CGFloat(fraction))
                    }
                    Circle().fill(.white).frame(width: 16, height: 16)
                        .offset(x: (width - 16) * CGFloat(progress))
                }
                .frame(width: width, height: 44)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .updating($preview) { value, state, _ in
                        let x = value.location.x
                        let start = range.start + duration * Double(value.startLocation.x / width)
                        let delta = GestureCoordinator.scrubDelta(horizontal: x - (state?.x ?? value.startLocation.x),
                            vertical: value.translation.height, width: width, duration: duration)
                        let position = min(range.end, max(range.start, (state?.position ?? start) + delta))
                        state = Preview(position: position, x: x)
                    }
                    .onEnded { value in
                        let tap = range.start + duration * Double(value.location.x / width)
                        coordinator.precisionSeek(range, to: min(range.end, max(range.start, preview?.position ?? tap)))
                    })
                .accessibilityElement()
                .accessibilityLabel("Seek")
                .accessibilityValue(FullscreenInfo.clock(target))
                .accessibilityAdjustableAction { direction in
                    coordinator.precisionSeek(range, to: min(range.end, max(range.start, target + (direction == .increment ? 5 : -5))))
                }
            }.frame(height: 44)
            Text("Drag up for finer control").font(.caption2)
        }
    }
}

/// Screen lock: a clear layer takes every touch so nothing reaches the video or QuietFeed's controls.
/// A tap reveals Tap to Unlock for a few seconds; with VoiceOver or Switch Control it stays.
struct FullscreenLockOverlay: View {
    let coordinator: FullscreenPlayerCoordinator
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl
    @State private var showsUnlock = true
    @State private var hideTask: Task<Void, Never>?

    var body: some View {
        ZStack(alignment: .bottom) {
            Color.black.opacity(0.001)
                .contentShape(Rectangle())
                .onTapGesture { reveal() }
                .accessibilityHidden(true)
            if showsUnlock || voiceOver || switchControl {
                Button { coordinator.unlockScreen() } label: {
                    Label("Tap to Unlock", systemImage: "lock.open")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, Space.s16)
                        .frame(minHeight: Layout.minTap)
                        .background(.black.opacity(0.62), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.bottom, Space.s48)
                .transition(.opacity)
            }
        }
        .ignoresSafeArea()
        .onAppear { reveal() }
        .onDisappear { hideTask?.cancel() }
    }

    private func reveal() {
        hideTask?.cancel()
        withAnimation(.easeOut(duration: 0.2)) { showsUnlock = true }
        hideTask = Task {
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.2)) { showsUnlock = false }
        }
    }
}

/// UIKit recognizers on the web view while it presents full screen video. They recognise alongside
/// WebKit's own, so the provider keeps its taps, double taps and seek bar; GestureCoordinator decides
/// which touches a swipe may claim. The video follows the finger and springs back unless the swipe
/// completes, and a new touch interrupts any animation in flight.
@MainActor
final class FullscreenGestureBridge: NSObject, UIGestureRecognizerDelegate {
    private weak var coordinator: FullscreenPlayerCoordinator?
    private weak var view: UIView?
    private var pan: UIPanGestureRecognizer?
    private var pinch: UIPinchGestureRecognizer?
    private var transition: PlayerStateMachine.Transition?
    private var direction: SwipeDirection?
    private var animator: UIViewPropertyAnimator?
    private var brightnessStart: CGFloat?
    /// The zoom and finger midpoint when the current pinch began.
    private var pinchStart: (zoom: VideoZoom, anchor: CGPoint)?
    /// A one-finger drag that pans a zoomed picture instead of swiping to exit.
    private var zoomPanStart: VideoZoom?
    private var startOffset: CGFloat = 0

    init(coordinator: FullscreenPlayerCoordinator) {
        self.coordinator = coordinator
    }

    func install(on view: UIView) {
        guard self.view !== view || pan == nil else { return }
        remove()
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.cancelsTouchesInView = false
        pan.delegate = self
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.cancelsTouchesInView = false
        pinch.delegate = self
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(pinch)
        self.view = view
        self.pan = pan
        self.pinch = pinch
    }

    func setEnabled(_ enabled: Bool) {
        if !enabled {
            // WebKit can identify a control after UIKit has already started a pan.
            if let transition { coordinator?.finishSwipe(transition, completed: false) }
            transition = nil
            direction = nil
            if let view {
                animator?.stopAnimation(true)
                animator = nil
                if pendingSettle != nil { coordinator?.cancelPendingSwipe() }
                pendingSettle = nil
                resetAppearance(of: view)
            }
        }
        pan?.isEnabled = enabled
        pinch?.isEnabled = enabled
    }

    func remove() {
        animator?.stopAnimation(true)
        animator = nil
        pendingSettle = nil
        if let transition { coordinator?.finishSwipe(transition, completed: false) }
        transition = nil
        if let view {
            resetAppearance(of: view)
            pan.map(view.removeGestureRecognizer)
            pinch.map(view.removeGestureRecognizer)
        }
        brightnessStart = nil
        pan = nil
        pinch = nil
        view = nil
    }

    // MARK: UIGestureRecognizerDelegate

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let view, let coordinator, coordinator.allowsMotion else { return false }
        let point = touch.location(in: view)
        guard GestureCoordinator.protectedGesture(at: point, in: view.bounds.size) == nil else { return false }
        if let info = coordinator.info, point.y <= info.topBand + 12 || point.y >= info.bottomBand - 22 { return false }
        if gestureRecognizer === pan, coordinator.engine.model?.videoFullscreenControls == true,
           coordinator.info == nil { return false }
        return true
    }

    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard let view, let coordinator, coordinator.allowsMotion else { return false }
        if recognizer === pinch { return UserDefaults.standard.object(forKey: "fullscreenPinch") as? Bool ?? true }
        guard recognizer === pan, let pan else { return false }
        let velocity = pan.velocity(in: view)
        let translation = pan.translation(in: view)
        let start = CGPoint(x: pan.location(in: view).x - translation.x, y: pan.location(in: view).y - translation.y)
        // Seek bar and buttons outrank swipes.
        if let owner = GestureCoordinator.protectedGesture(at: start, in: view.bounds.size),
           GestureCoordinator.resolve([owner, .swipe]) != .swipe { return false }
        // A zoomed picture pans in any direction; swipe to exit returns at the original fit.
        zoomPanStart = coordinator.zoom.isZoomed ? coordinator.zoom : nil
        if zoomPanStart != nil { brightnessStart = nil; return true }
        guard let direction = GestureCoordinator.direction(of: CGSize(width: velocity.x, height: velocity.y), minimum: 1)
        else { return false }
        brightnessStart = nil
        if start.x > 24, start.x < view.bounds.width * 0.2,
           direction == .up || direction == .down,
           UserDefaults.standard.bool(forKey: "fullscreenBrightnessGesture") {
            brightnessStart = coordinator.brightness
            return true
        }
        if UserDefaults.standard.object(forKey: "fullscreenDismissSwipe") as? Bool == false { return false }
        return coordinator.swipeOutcome(direction) != nil
    }

    func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        // Never block WebKit's own recognizers; a two-finger pinch already rules out the one-finger pan.
        true
    }

    // MARK: Handlers

    @objc private func handlePan(_ pan: UIPanGestureRecognizer) {
        guard let view, let coordinator else { return }
        if let zoomPanStart {
            let moved = pan.translation(in: view)
            switch pan.state {
            case .changed:
                coordinator.applyZoom(zoomPanStart.panned(by: CGSize(width: moved.x, height: moved.y),
                                                         in: coordinator.zoomFrame(in: view.bounds.size)))
            case .ended, .cancelled, .failed:
                self.zoomPanStart = nil
            default:
                break
            }
            return
        }
        if let brightnessStart {
            if pan.state == .changed {
                coordinator.brightness = brightnessStart - pan.translation(in: view).y / max(1, view.bounds.height)
            } else if pan.state != .began {
                self.brightnessStart = nil
            }
            return
        }
        switch pan.state {
        case .began:
            // Interrupt a spring in flight; continue from where the video is now.
            if let animator {
                animator.stopAnimation(true)
                self.animator = nil
                runPendingSettle()
            }
            startOffset = view.transform.ty
            let velocity = pan.velocity(in: view)
            guard let direction = GestureCoordinator.direction(of: CGSize(width: velocity.x, height: velocity.y), minimum: 1),
                  let transition = coordinator.beginSwipe(direction) else {
                cancel(pan)
                return
            }
            self.direction = direction
            self.transition = transition
            view.layer.masksToBounds = true
        case .changed:
            guard let direction else { return }
            let raw = pan.translation(in: view)
            let translation = CGSize(width: 0, height: raw.y + startOffset)
            let progress = GestureCoordinator.progress(translation: translation, direction: direction,
                                                       extent: view.bounds.height)
            let signed = direction == .up ? -progress : progress
            apply(progress: progress, offset: signed * view.bounds.height, to: view)
        case .ended, .cancelled, .failed:
            guard let direction, let transition else { return }
            let raw = pan.translation(in: view)
            let progress = GestureCoordinator.progress(translation: CGSize(width: 0, height: raw.y + startOffset),
                                                       direction: direction, extent: view.bounds.height)
            let completed = pan.state == .ended
                && GestureCoordinator.completes(progress: progress, velocity: pan.velocity(in: view), direction: direction)
            self.transition = nil
            self.direction = nil
            settle(view, completed: completed) { [weak coordinator] in
                coordinator?.finishSwipe(transition, completed: completed)
            }
        default:
            break
        }
    }

    /// Continuous zoom around the midpoint between the fingers, kept on release.
    @objc private func handlePinch(_ pinch: UIPinchGestureRecognizer) {
        guard let view, let coordinator else { return }
        switch pinch.state {
        case .began:
            pinchStart = (coordinator.zoom, pinch.location(in: view))
        case .changed:
            guard let pinchStart else { return }
            coordinator.applyZoom(pinchStart.zoom.pinched(anchor: pinchStart.anchor, location: pinch.location(in: view),
                                                          factor: pinch.scale, in: coordinator.zoomFrame(in: view.bounds.size)))
        default:
            if pinchStart != nil { coordinator.applyZoom(coordinator.zoom, announce: true) }
            pinchStart = nil
        }
    }

    // MARK: Motion

    private func apply(progress: CGFloat, offset: CGFloat, to view: UIView) {
        let reduce = UIAccessibility.isReduceMotionEnabled
        let scale = reduce ? 1 : 1 - 0.12 * progress
        view.transform = CGAffineTransform(translationX: 0, y: reduce ? 0 : offset * 0.6).scaledBy(x: scale, y: scale)
        view.layer.cornerRadius = 28 * progress
        view.alpha = reduce ? 1 - 0.4 * progress : 1
    }

    /// Springs back to rest. Layout and rotation happen only once the view is untransformed again.
    private func settle(_ view: UIView, completed: Bool, then: @escaping @MainActor () -> Void) {
        let duration = UIAccessibility.isReduceMotionEnabled ? 0.01 : (completed ? 0.2 : 0.4)
        let animator = UIViewPropertyAnimator(duration: duration, dampingRatio: completed ? 1 : 0.82) {
            view.transform = .identity
            view.layer.cornerRadius = 0
            view.alpha = 1
        }
        animator.isInterruptible = true
        animator.addCompletion { [weak self, weak view] position in
            MainActor.assumeIsolated {
                if position == .end, let view { self?.resetAppearance(of: view) }
                self?.animator = nil
                self?.runPendingSettle()
            }
        }
        self.animator = animator
        if completed {
            // Leave full screen once the view is at rest, so the rotation lays out an untransformed view.
            pendingSettle = then
        } else {
            then()
        }
        animator.startAnimation()
    }

    /// A settled swipe's completion. Also run when a new touch interrupts the spring, since a stopped
    /// animator never calls its completion.
    private var pendingSettle: (@MainActor () -> Void)?
    private func runPendingSettle() {
        let action = pendingSettle
        pendingSettle = nil
        action?()
    }

    private func resetAppearance(of view: UIView) {
        view.transform = .identity
        view.layer.cornerRadius = 0
        view.layer.masksToBounds = false
        view.alpha = 1
    }

    private func cancel(_ recognizer: UIGestureRecognizer) {
        recognizer.isEnabled = false
        recognizer.isEnabled = true
    }
}
#endif
