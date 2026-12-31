import CoreGraphics
import Foundation
import Testing
@testable import QuietFeed

struct VideoShapeTests {
    @Test(arguments: [
        (1920.0, 1080.0, VideoShape.wide),     // 16:9
        (2560.0, 1080.0, VideoShape.wide),     // 21:9
        (1080.0, 1920.0, VideoShape.vertical), // 9:16
        (1080.0, 1080.0, VideoShape.square),   // 1:1
        (1080.0, 1040.0, VideoShape.square),   // near-square stays upright
    ])
    func classifiesAfterRotation(width: Double, height: Double, expected: VideoShape) {
        #expect(VideoShape.classify(width: width, height: height) == expected)
    }

    @Test func invalidSizesAreUnknownAndAssumeSixteenByNine() {
        #expect(VideoShape.classify(width: 0, height: 720) == nil)
        #expect(VideoShape.classify(width: .nan, height: 720) == nil)
        #expect(VideoShape.classify(width: .infinity, height: 720) == nil)
        #expect(VideoShape.effective(nil) == .wide)
        #expect(PlayerMode.fullscreen(for: nil) == .landscapeFullscreen)
    }

    @Test func onlyWideVideoOpensLandscape() {
        #expect(PlayerMode.fullscreen(for: .wide) == .landscapeFullscreen)
        #expect(PlayerMode.fullscreen(for: .vertical) == .portraitFullscreen)
        #expect(PlayerMode.fullscreen(for: .square) == .portraitFullscreen)
    }
}

struct PlayerStateMachineTests {
    @Test func rejectsInvalidTransitions() {
        var machine = PlayerStateMachine()
        var results: [Bool] = []
        for target in [PlayerMode.mini, .landscapeFullscreen, .portraitFullscreen, .mini, .inline,
                       .portraitFullscreen, .mini, .landscapeFullscreen, .inline] {
            results.append(machine.perform(target))
        }
        #expect(results == [true, false, false, false, true, true, false, true, true])
        #expect(machine.mode == .inline)
    }

    @Test func everyAllowedPairIsSymmetric() {
        for from in PlayerMode.allCases {
            #expect(!PlayerStateMachine.isAllowed(from: from, to: from))
            for to in PlayerMode.allCases where PlayerStateMachine.isAllowed(from: from, to: to) {
                #expect(PlayerStateMachine.isAllowed(from: to, to: from))
            }
        }
    }

    @Test func rejectsOverlappingTransitions() throws {
        var machine = PlayerStateMachine()
        let begun = machine.begin(.landscapeFullscreen)
        let drag = try #require(begun)
        let overlapping = machine.begin(.portraitFullscreen)
        let performed = machine.perform(.mini)
        let committed = machine.commit(drag)
        let again = machine.commit(drag)
        #expect(overlapping == nil)
        #expect(!performed)
        #expect(committed)
        #expect(machine.mode == .landscapeFullscreen)
        #expect(!again, "A committed transition cannot commit twice")
    }

    @Test func cancelSpringsBackAndStaleTransitionsAreRefused() throws {
        var machine = PlayerStateMachine()
        let firstBegun = machine.begin(.portraitFullscreen)
        let first = try #require(firstBegun)
        let cancelled = machine.cancel(first)
        let modeAfterCancel = machine.mode
        let secondBegun = machine.begin(.landscapeFullscreen)
        let second = try #require(secondBegun)
        let staleCommit = machine.commit(first)
        let staleCancel = machine.cancel(first)
        let committed = machine.commit(second)
        #expect(cancelled)
        #expect(modeAfterCancel == .inline)
        #expect(!staleCommit)
        #expect(!staleCancel)
        #expect(committed)
        #expect(machine.mode == .landscapeFullscreen)
    }

    @Test func pageTruthVoidsTheTransitionInFlight() throws {
        var machine = PlayerStateMachine()
        let begun = machine.begin(.mini)
        let drag = try #require(begun)
        machine.reconcile(to: .landscapeFullscreen)
        let committed = machine.commit(drag)
        #expect(machine.mode == .landscapeFullscreen)
        #expect(!machine.isTransitioning)
        #expect(!committed)
    }
}

struct RotationPolicyTests {
    @Test func manualChangeIgnoresThePhoneUntilItMatches() {
        var policy = RotationPolicy()
        policy.manualChange(to: .landscape)
        let reports = [policy.physical(.portrait), policy.physical(.portrait)]
        let matching = policy.physical(.landscape)
        let awaiting = policy.awaiting
        let after = policy.physical(.portrait)
        #expect(reports == [nil, nil])
        #expect(matching == nil, "Matching only re-arms auto-rotation")
        #expect(awaiting == nil)
        #expect(after == .portrait)
    }

    @Test func rotationLockNeverReportsAMatchSoTheButtonStateHolds() {
        var policy = RotationPolicy()
        policy.manualChange(to: .landscape)
        var reports: [InterfaceOrientation?] = []
        for _ in 0..<5 { reports.append(policy.physical(.portrait)) }
        #expect(reports.allSatisfy { $0 == nil })
        #expect(policy.awaiting == .landscape)
    }

    @Test func autoRotationFollowsOnlyWideVideo() {
        #expect(RotationPolicy.autoTransition(mode: .inline, shape: .wide, physical: .landscape, hasVideo: true)
                == .landscapeFullscreen)
        #expect(RotationPolicy.autoTransition(mode: .inline, shape: nil, physical: .landscape, hasVideo: true)
                == .landscapeFullscreen)
        #expect(RotationPolicy.autoTransition(mode: .inline, shape: .wide, physical: .landscape, hasVideo: false) == nil)
        #expect(RotationPolicy.autoTransition(mode: .inline, shape: .vertical, physical: .landscape, hasVideo: true) == nil)
        #expect(RotationPolicy.autoTransition(mode: .landscapeFullscreen, shape: .wide, physical: .portrait, hasVideo: true)
                == .inline)
        #expect(RotationPolicy.autoTransition(mode: .portraitFullscreen, shape: .wide, physical: .landscape, hasVideo: true)
                == .landscapeFullscreen)
        #expect(RotationPolicy.autoTransition(mode: .portraitFullscreen, shape: .vertical, physical: .landscape, hasVideo: true) == nil)
        #expect(RotationPolicy.autoTransition(mode: .portraitFullscreen, shape: .square, physical: .landscape, hasVideo: true) == nil)
        #expect(RotationPolicy.autoTransition(mode: .mini, shape: .wide, physical: .landscape, hasVideo: true) == nil)
    }

    @Test func requiredOrientations() {
        #expect(RotationPolicy.requiredOrientation(for: .landscapeFullscreen) == .landscape)
        #expect(RotationPolicy.requiredOrientation(for: .portraitFullscreen) == .portrait)
        #expect(RotationPolicy.requiredOrientation(for: .inline) == nil)
        #expect(RotationPolicy.requiredOrientation(for: .mini) == nil)
    }
}

struct GestureCoordinatorTests {
    @Test func priorityOrder() {
        #expect(GestureCoordinator.resolve([.tap, .swipe, .seekBar]) == .seekBar)
        #expect(GestureCoordinator.resolve([.tap, .doubleTap]) == .doubleTap)
        #expect(GestureCoordinator.resolve([.swipe, .pinch, .hold]) == .pinch)
        #expect(GestureCoordinator.resolve([.button, .pinch]) == .button)
        #expect(GestureCoordinator.resolve([]) == nil)
        #expect(PlayerGesture.allCases.sorted() == [.seekBar, .button, .pinch, .hold, .doubleTap, .swipe, .tap])
    }

    @Test func swipeTable() {
        typealias G = GestureCoordinator
        #expect(G.swipeOutcome(mode: .inline, shape: .wide, direction: .up) == .transition(.landscapeFullscreen))
        #expect(G.swipeOutcome(mode: .inline, shape: .vertical, direction: .up) == .transition(.portraitFullscreen))
        #expect(G.swipeOutcome(mode: .inline, shape: .wide, direction: .down) == .transition(.mini))
        #expect(G.swipeOutcome(mode: .landscapeFullscreen, shape: .wide, direction: .down) == .transition(.inline))
        #expect(G.swipeOutcome(mode: .landscapeFullscreen, shape: .wide, direction: .up) == .relatedVideos)
        #expect(G.swipeOutcome(mode: .portraitFullscreen, shape: .wide, direction: .up) == .transition(.inline))
        #expect(G.swipeOutcome(mode: .portraitFullscreen, shape: .wide, direction: .down) == nil)
        #expect(G.swipeOutcome(mode: .portraitFullscreen, shape: .vertical, direction: .down) == .transition(.inline))
        #expect(G.swipeOutcome(mode: .portraitFullscreen, shape: .vertical, direction: .up) == nil)
        #expect(G.swipeOutcome(mode: .mini, shape: .wide, direction: .up) == .transition(.inline))
        #expect(G.swipeOutcome(mode: .mini, shape: .wide, direction: .left) == .close)
        #expect(G.swipeOutcome(mode: .landscapeFullscreen, shape: .wide, direction: .left) == nil)
    }

    @Test func directionNeedsAClearAxis() {
        #expect(GestureCoordinator.direction(of: CGSize(width: 2, height: 5)) == nil)
        #expect(GestureCoordinator.direction(of: CGSize(width: 10, height: 12)) == nil)
        #expect(GestureCoordinator.direction(of: CGSize(width: 3, height: -30)) == .up)
        #expect(GestureCoordinator.direction(of: CGSize(width: 3, height: 30)) == .down)
        #expect(GestureCoordinator.direction(of: CGSize(width: -40, height: 4)) == .left)
    }

    @Test func seekBarAndButtonsOutrankSwipes() {
        let size = CGSize(width: 800, height: 400)
        #expect(GestureCoordinator.protectedGesture(at: CGPoint(x: 400, y: 380), in: size) == .seekBar)
        #expect(GestureCoordinator.protectedGesture(at: CGPoint(x: 400, y: 20), in: size) == .button)
        #expect(GestureCoordinator.protectedGesture(at: CGPoint(x: 400, y: 200), in: size) == nil)
        #expect(GestureCoordinator.protectedGesture(at: .zero, in: .zero) == .button)
    }

    @Test func completesPastThirtyPercentOrOnAFlick() {
        let p = GestureCoordinator.progress(translation: CGSize(width: 0, height: 150), direction: .down, extent: 400)
        #expect(abs(p - 0.375) < 0.0001)
        #expect(GestureCoordinator.progress(translation: CGSize(width: 0, height: -50), direction: .down, extent: 400) == 0)
        #expect(GestureCoordinator.progress(translation: CGSize(width: 0, height: 900), direction: .down, extent: 400) == 1)
        #expect(GestureCoordinator.completes(progress: 0.31, velocity: .zero, direction: .down))
        #expect(!GestureCoordinator.completes(progress: 0.29, velocity: .zero, direction: .down))
        #expect(GestureCoordinator.completes(progress: 0.05, velocity: CGPoint(x: 0, y: 1200), direction: .down))
        #expect(!GestureCoordinator.completes(progress: 0.05, velocity: CGPoint(x: 0, y: -1200), direction: .down))
        #expect(GestureCoordinator.completes(progress: 0.05, velocity: CGPoint(x: 0, y: -1200), direction: .up))
    }

    @Test func pinchZoomKeepsThePointUnderTheFingers() {
        let size = CGRect(x: 0, y: 0, width: 800, height: 400)
        let mid = CGPoint(x: 600, y: 100)
        let zoomed = VideoZoom().pinched(anchor: mid, location: mid, factor: 2, in: size)
        #expect(zoomed.scale == 2)
        // The picture point under the fingers (600, 100) stays at (600, 100).
        #expect(zoomed.offset == CGPoint(x: -600, y: -100))
        #expect(zoomed.percent == 200)
        // Continuous between steps, capped at 8× and never below the original fit.
        #expect(VideoZoom().pinched(anchor: mid, location: mid, factor: 1.37, in: size).percent == 137)
        #expect(zoomed.pinched(anchor: mid, location: mid, factor: 10, in: size).scale == 8)
        #expect(zoomed.pinched(anchor: mid, location: mid, factor: 0.2, in: size) == VideoZoom())
        #expect(VideoZoom().pinched(anchor: mid, location: mid, factor: .nan, in: size) == VideoZoom())
    }

    @Test func zoomedPictureNeverShowsEmptySpace() {
        let size = CGRect(x: 0, y: 0, width: 800, height: 400)
        let zoomed = VideoZoom(scale: 2, offset: CGPoint(x: -400, y: -200))
        // Panning stops at the picture's edges: offset stays within [size - size × scale, 0].
        #expect(zoomed.panned(by: CGSize(width: 900, height: 900), in: size).offset == .zero)
        #expect(zoomed.panned(by: CGSize(width: -900, height: -900), in: size).offset == CGPoint(x: -800, y: -400))
        #expect(zoomed.panned(by: CGSize(width: 50, height: -20), in: size).offset == CGPoint(x: -350, y: -220))
        // Two fingers moving together pan as they zoom.
        let moved = zoomed.pinched(anchor: CGPoint(x: 400, y: 200), location: CGPoint(x: 450, y: 200), factor: 1, in: size)
        #expect(moved.offset == CGPoint(x: -350, y: -200))
        // At 1× there is nothing to pan.
        #expect(VideoZoom().panned(by: CGSize(width: 50, height: 50), in: size) == VideoZoom())
    }

    @Test func zoomStaysInsideTheVideosOwnShape() {
        // Landscape: a 16:9 picture on a wider screen keeps black bars at the sides.
        let landscape = VideoZoom.pictureFrame(video: CGSize(width: 1920, height: 1080), in: CGSize(width: 900, height: 360))
        #expect(landscape == CGRect(x: 130, y: 0, width: 640, height: 360))
        // Portrait: bars above and below. An unmeasured video is taken as 16:9; a vertical one keeps its shape.
        #expect(VideoZoom.pictureFrame(video: nil, in: CGSize(width: 400, height: 900)) == CGRect(x: 0, y: 337.5, width: 400, height: 225))
        #expect(VideoZoom.pictureFrame(video: CGSize(width: 1080, height: 1920), in: CGSize(width: 900, height: 360)).width == 202.5)
        #expect(VideoZoom.pictureFrame(video: nil, in: .zero) == .zero)
        // At 2× the picture may move only until its edge meets the frame's edge, never into the bars.
        let zoomed = VideoZoom(scale: 2, offset: CGPoint(x: -450, y: -180))
        #expect(zoomed.panned(by: CGSize(width: 900, height: 900), in: landscape).offset == CGPoint(x: -130, y: 0))
        #expect(zoomed.panned(by: CGSize(width: -900, height: -900), in: landscape).offset == CGPoint(x: -770, y: -360))
        #expect(zoomed.panned(by: .zero, in: landscape).frame == landscape)
        // Zooming at the frame's centre keeps the centre still.
        let centre = CGPoint(x: 450, y: 180)
        let pinched = VideoZoom().pinched(anchor: centre, location: centre, factor: 3, in: landscape)
        #expect(pinched.offset == CGPoint(x: -900, y: -360))
    }
}

#if os(iOS)
struct FullscreenInfoTests {
    private let page = URL(string: "https://m.youtube.com/watch?v=abcdefghijk")!

    private func body(_ overrides: [String: Any] = [:]) -> [String: Any] {
        var value: [String: Any] = ["page": page.absoluteString, "title": "A Talk - YouTube", "channel": "Some Channel",
                                    "chapter": "Intro", "position": 65.4, "duration": 200.0, "live": false,
                                    "topBand": 60.0, "bottomBand": 330.0, "height": 400.0]
        value.merge(overrides) { $1 }
        return value
    }

    @Test func fullscreenExtrasRespectTheMeasuredTopRowAndRotation() throws {
        let portrait = try #require(FullscreenInfo(body(["viewportWidth": 390.0, "height": 844.0,
            "topControlLeft": 288.0, "topControlY": 72.0, "topBand": 94.0]), currentPage: page))
        #expect(portrait.headerAnchor(width: 390, controlsWidth: 96) == CGPoint(x: 192, y: 72))
        #expect(portrait.headerAnchor(width: 844, controlsWidth: 96) == nil)
        let wide = try #require(FullscreenInfo(body(["viewportWidth": 844.0, "topControlLeft": 694.0,
            "topControlY": 21.0]), currentPage: page))
        #expect(wide.headerAnchor(width: 844, controlsWidth: 52) == CGPoint(x: 642, y: 22))
        #expect(try #require(FullscreenInfo(body(), currentPage: page)).headerAnchor(width: 844, controlsWidth: 52) == nil)
    }

    @Test func landscapeHeaderEndsBeforeTheProviderTopRow() throws {
        func available(_ left: Double, width: CGFloat = 880) throws -> CGFloat? {
            let data = body(["viewportWidth": 880.0, "topControlLeft": left])
            let info = try #require(FullscreenInfo(data, currentPage: page))
            return info.headerWidth(width: width, leading: 30)
        }
        // A right-anchored row: the header runs from the margin to a clear gap before it.
        #expect(try available(754) == 754 - FullscreenInfo.rowGap - 30)
        // A row reaching the left half, a stale viewport or no measurement leaves the header below the band.
        #expect(try available(420) == nil)
        #expect(try available(754, width: 405) == nil)
        #expect(try available(.nan) == nil)
    }

    @Test func pageActionsNeedASignedInYouTubePage() throws {
        let signedIn: [String: Any] = ["signedIn": true, "like": true, "dislike": false, "save": true]
        let info = try #require(FullscreenInfo(body(["actions": signedIn]), currentPage: page))
        #expect(info.actions == FullscreenInfo.PageActions(like: true, dislike: false, save: true))
        let missing: [String: Any] = ["signedIn": true, "like": NSNull(), "dislike": NSNull(), "save": false]
        #expect(try #require(FullscreenInfo(body(["actions": missing]), currentPage: page)).actions
                == FullscreenInfo.PageActions(like: nil, dislike: nil, save: false))
        for state in [false as Any, NSNull()] {
            var row = signedIn
            row["signedIn"] = state
            #expect(try #require(FullscreenInfo(body(["actions": row]), currentPage: page)).actions == nil)
        }
        #expect(try #require(FullscreenInfo(body(), currentPage: page)).actions == nil)
    }

    @Test func marginFollowsTheProviderControls() throws {
        let measured = try #require(FullscreenInfo(body(["viewportWidth": 880.0, "topControlLeft": 710.0, "margin": 28.0]),
                                                   currentPage: page))
        #expect(measured.margin == 28)
        let wide = try #require(FullscreenInfo(body(["viewportWidth": 880.0, "topControlLeft": 710.0, "margin": 400.0]),
                                               currentPage: page))
        #expect(wide.margin == nil, "a margin past a quarter of the width is not a margin")
        #expect(try #require(FullscreenInfo(body(), currentPage: page)).margin == nil)
    }

    @Test func readsOnlyWhatThePageShows() throws {
        let info = try #require(FullscreenInfo(body(), currentPage: page))
        #expect(info.title == "A Talk")
        #expect(info.channel == "Some Channel")
        #expect(info.chapter == "Intro")
        #expect(info.timeLabel(remaining: false) == "1:05 / 3:20")
        #expect(info.timeLabel(remaining: true) == "-2:14")
        let bare = try #require(FullscreenInfo(body(["channel": NSNull(), "chapter": NSNull(), "title": "YouTube"]),
                                               currentPage: page))
        #expect(bare.title == nil && bare.channel == nil && bare.chapter == nil)
    }

    @Test func liveAndUnknownDurationsShowNoTime() throws {
        #expect(try #require(FullscreenInfo(body(["live": true]), currentPage: page)).timeLabel(remaining: false) == nil)
        #expect(try #require(FullscreenInfo(body(["duration": NSNull()]), currentPage: page)).timeLabel(remaining: true) == nil)
        #expect(FullscreenInfo.clock(3725) == "1:02:05")
    }

    @Test func filtersTrackNamesAndOutOfWindowChapters() throws {
        let range: [String: Any] = ["id": 1, "start": 20.0, "end": 80.0, "buffered": 75.0]
        let extras: [String: Any] = [
            "captions": [["name": "English", "id": 1], ["name": "", "id": 2]],
            "chapters": [["start": 10.0, "title": "Expired"], ["start": 50.0, "title": "Part two"]]
        ]
        let value = body(["timeline": range, "extras": extras])
        let info = try #require(FullscreenInfo(value, currentPage: page))
        #expect(info.captions.map(\.name) == ["English"])
        #expect(info.chapters.map(\.title) == ["Part two"])
    }

    @Test func refusesStalePagesAndUnmeasuredControls() {
        #expect(FullscreenInfo(body(), currentPage: URL(string: "https://m.youtube.com/watch?v=zzzzzzzzzzz")) == nil)
        #expect(FullscreenInfo(body(), currentPage: nil) == nil)
        #expect(FullscreenInfo(body(["topBand": NSNull()]), currentPage: page) == nil)
        #expect(FullscreenInfo(body(["topBand": 300.0, "bottomBand": 200.0]), currentPage: page) == nil)
        #expect(FullscreenInfo(body(["bottomBand": 900.0]), currentPage: page) == nil)
        #expect(FullscreenInfo(body(["position": Double.nan]), currentPage: page) == nil)
        #expect(FullscreenInfo(body(["title": String(repeating: "x", count: 121)]), currentPage: page)?.title == nil)
    }
}
#endif

struct PrecisionScrubbingTests {
    @Test func movementUsesOnlyNewHorizontalDistance() {
        for (height, seconds) in [(0, 100.0), (48, 50.0), (96, 25.0), (144, 10.0)] {
            #expect(GestureCoordinator.scrubDelta(horizontal: 100, vertical: CGFloat(-height),
                                                   width: 200, duration: 200) == seconds)
        }
        #expect(GestureCoordinator.scrubDelta(horizontal: 0, vertical: 200, width: 200, duration: 500) == 0)
        #expect(GestureCoordinator.scrubDelta(horizontal: 20, vertical: 10, width: 0, duration: 100) == 0)
        #expect(GestureCoordinator.scrubDelta(horizontal: -20, vertical: 60, width: 100, duration: 100) == -10)
    }
}

struct QueueFullscreenWindowTests {
    @Test func normalTimeoutCannotBeRevived() {
        let start = ContinuousClock.now
        var window = QueueFullscreenWindow(start: start)
        #expect(window.isOpen(at: start.advanced(by: .seconds(14))))
        window.observePreRoll(at: start.advanced(by: .seconds(15)))
        #expect(!window.isOpen(at: start.advanced(by: .seconds(15))))
    }

    @Test func activePreRollRenewsOnlyUntilTheHardLimit() {
        let start = ContinuousClock.now
        var window = QueueFullscreenWindow(start: start)
        for second in stride(from: 5, through: 85, by: 5) {
            let now = start.advanced(by: .seconds(second))
            #expect(window.isOpen(at: now))
            window.observePreRoll(at: now)
        }
        #expect(window.isOpen(at: start.advanced(by: .seconds(89))))
        #expect(!window.isOpen(at: start.advanced(by: .seconds(90))))
    }

    @Test func stalledPreRollDoesNotWaitForTheHardLimit() {
        let start = ContinuousClock.now
        var window = QueueFullscreenWindow(start: start)
        window.observePreRoll(at: start.advanced(by: .seconds(10)))
        #expect(window.isOpen(at: start.advanced(by: .seconds(24))))
        #expect(!window.isOpen(at: start.advanced(by: .seconds(25))))
    }
}
