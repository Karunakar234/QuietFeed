#if os(iOS)
import Observation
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
        topBand = top
        bottomBand = bottom
    }

    /// "1:05 / 3:20", or the time left as "-2:15". Live and unknown durations show nothing.
    func timeLabel(remaining: Bool) -> String? {
        guard !isLive, let duration else { return nil }
        if remaining { return "-" + Self.clock(max(0, duration - position)) }
        return Self.clock(position) + " / " + Self.clock(duration)
    }

    static func clock(_ seconds: Double) -> String {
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
        OrientationManager.shared.startObserving()
        observing = true
    }

    /// Dismissal: never leave the app locked sideways or the page carrying gestures.
    func detach() {
        gestures.remove()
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
            orientationChosenByPerson = false
            applyOrientation(for: target, manual: !entryIsAutomatic)
            entryIsAutomatic = false
            gestures.install(on: model.webView)
        } else {
            gestures.remove()
            entryIsAutomatic = false
            fillChoice = nil
            info = nil
            undoTask?.cancel()
            undoTarget = nil
            isScreenLocked = false
            if machine.mode.isFullscreen { machine.reconcile(to: .inline) }
            OrientationManager.shared.restore(in: scene, physical: UIDevice.current.orientation)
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
        shape = measured
        let target = PlayerMode.fullscreen(for: measured)
        guard target != machine.mode, !machine.isTransitioning else { return }
        if orientationChosenByPerson && measured == .wide { return }
        guard machine.perform(target) else { return }
        applyOrientation(for: target, manual: false)
    }

    /// The phone turned. Ignored until it matches a manual change, and while a drag is in flight
    /// (re-evaluated when the drag settles).
    func physicalChange(_ device: UIDeviceOrientation, isWatchPage: Bool) async {
        guard let model, engine.capabilities.contains(.rotation) else { return }
        // A locked screen holds its orientation as well as its touches.
        guard !isScreenLocked else { return }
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
              let body = await model.inWindowFullscreenCall("info") as? [String: Any] else {
            if info != nil { info = nil }
            return
        }
        let next = FullscreenInfo(body, currentPage: model.webView.url)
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
        gestures.setEnabled(true)
        UIAccessibility.post(notification: .announcement, argument: "Screen unlocked")
    }

    /// Collapse: leave full screen. The page's own exit runs, so YouTube's state stays consistent.
    func collapse() {
        Task { _ = await model?.inWindowFullscreenCall("exit") }
    }

    /// The rotate button: landscape and portrait full screen for wide video. Works with rotation lock on.
    func toggleRotation() {
        let target: PlayerMode = machine.mode == .landscapeFullscreen ? .portraitFullscreen : .landscapeFullscreen
        guard offersRotation, machine.perform(target) else { return }
        orientationChosenByPerson = true
        applyOrientation(for: target, manual: true)
    }

    func pinch(fill: Bool) {
        guard machine.mode.isFullscreen, engine.capabilities.contains(.fillMode), fillChoice != fill else { return }
        fillChoice = fill
        Task {
            guard await engine.setFill(fill) else { fillChoice = nil; return }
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

/// QuietFeed's additions to YouTube's full screen controls: collapse, title and channel at the top,
/// time and chapter at the bottom. They sit only in the free space between the provider's measured
/// control bands, appear and hide with those controls, and show nothing the page did not show.
struct FullscreenInfoOverlay: View {
    let coordinator: FullscreenPlayerCoordinator
    let isLandscape: Bool
    @AppStorage("fullscreenShowsRemainingTime") private var showsRemaining = false

    var body: some View {
        ZStack {
            // Keeps the refresh task alive before the first reply; never takes touches.
            Color.clear.allowsHitTesting(false).accessibilityHidden(true)
            if let info = coordinator.info {
                GeometryReader { area in
                    let maxWidth = area.size.width * (isLandscape ? 0.5 : 0.62)
                    VStack(alignment: .leading, spacing: 0) {
                        topRow(info, maxWidth: maxWidth)
                            .padding(.top, info.topBand + Space.s8)
                        Spacer(minLength: Space.s8)
                        bottomRow(info, maxWidth: maxWidth)
                            .padding(.bottom, max(0, area.size.height - info.bottomBand) + Space.s8)
                    }
                    .padding(.leading, isLandscape ? Space.s48 : Space.s12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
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

    private func topRow(_ info: FullscreenInfo, maxWidth: CGFloat) -> some View {
        HStack(spacing: Space.s8) {
            Button { coordinator.collapse() } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: Layout.minTap, height: Layout.minTap)
                    .background(.black.opacity(0.45), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Exit Full Screen")
            Button { coordinator.lockScreen() } label: {
                Image(systemName: "lock")
                    .font(.system(size: 22, weight: .semibold))
                    .frame(width: Layout.minTap, height: Layout.minTap)
                    .background(.black.opacity(0.45), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Lock Screen")
            .accessibilityHint("Ignores touches until you tap Unlock")
            if info.title != nil || info.channel != nil {
                VStack(alignment: .leading, spacing: 2) {
                    if let title = info.title {
                        Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
                    }
                    if let channel = info.channel {
                        Text(channel).font(.caption).opacity(0.8).lineLimit(1)
                    }
                }
                .padding(.horizontal, Space.s12)
                .padding(.vertical, Space.s4)
                .background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityElement(children: .combine)
            }
        }
        .foregroundStyle(.white)
        .frame(maxWidth: maxWidth, alignment: .leading)
    }

    @ViewBuilder
    private func bottomRow(_ info: FullscreenInfo, maxWidth: CGFloat) -> some View {
        let time = info.timeLabel(remaining: showsRemaining)
        if time != nil || info.chapter != nil || coordinator.undoTarget != nil {
            HStack(spacing: Space.s8) {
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
                    .accessibilityHint("Returns to \(FullscreenInfo.clock(target))")
                    .transition(.opacity)
                }
                if let time {
                    Button { showsRemaining.toggle() } label: {
                        Text(time)
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            .padding(.horizontal, Space.s12)
                            .frame(minHeight: Layout.minTap)
                            .background(.black.opacity(0.45), in: Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showsRemaining ? "Time remaining" : "Elapsed time")
                    .accessibilityValue(time)
                    .accessibilityHint(showsRemaining ? "Shows elapsed time" : "Shows time remaining")
                }
                if let chapter = info.chapter {
                    Text(chapter)
                        .font(.footnote)
                        .lineLimit(1)
                        .padding(.horizontal, Space.s12)
                        .padding(.vertical, Space.s4)
                        .background(.black.opacity(0.45), in: Capsule())
                        .accessibilityLabel("Chapter: \(chapter)")
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: maxWidth, alignment: .leading)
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
    private var pinchSnapped = false
    private var startOffset: CGFloat = 0

    init(coordinator: FullscreenPlayerCoordinator) {
        self.coordinator = coordinator
    }

    func install(on view: UIView) {
        guard self.view !== view || pan == nil else { return }
        remove()
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = self
        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.delegate = self
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(pinch)
        self.view = view
        self.pan = pan
        self.pinch = pinch
    }

    func setEnabled(_ enabled: Bool) {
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
        pan = nil
        pinch = nil
        view = nil
    }

    // MARK: UIGestureRecognizerDelegate

    func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard let view, let coordinator else { return false }
        if recognizer === pinch { return true }
        guard recognizer === pan, let pan else { return false }
        let velocity = pan.velocity(in: view)
        let translation = pan.translation(in: view)
        let start = CGPoint(x: pan.location(in: view).x - translation.x, y: pan.location(in: view).y - translation.y)
        // Seek bar and buttons outrank swipes.
        if let owner = GestureCoordinator.protectedGesture(at: start, in: view.bounds.size),
           GestureCoordinator.resolve([owner, .swipe]) != .swipe { return false }
        guard let direction = GestureCoordinator.direction(of: CGSize(width: velocity.x, height: velocity.y), minimum: 1)
        else { return false }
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

    @objc private func handlePinch(_ pinch: UIPinchGestureRecognizer) {
        switch pinch.state {
        case .began:
            pinchSnapped = false
        case .changed:
            guard !pinchSnapped, let fill = GestureCoordinator.pinchFill(scale: pinch.scale) else { return }
            pinchSnapped = true
            coordinator?.pinch(fill: fill)
        default:
            pinchSnapped = false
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
