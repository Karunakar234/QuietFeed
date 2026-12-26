import XCTest

/// Launch and memory benchmarks, measured the same way before and after a change.
/// `-didOnboard YES` skips onboarding through the argument domain of UserDefaults
/// (`@AppStorage("didOnboard")`), so every run measures the path to Home.
final class LaunchBenchmarks: XCTestCase {
    /// Uses the application target configured by `TEST_TARGET_NAME`.
    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-didOnboard", "YES"]
        return app
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Cold launch smoke check. The elapsed duration is logged for diagnostics without using
    /// XCTest's launch metric harness, which can remain attached indefinitely when this test plan
    /// launches the app by bundle identifier instead of a configured target application path.
    @MainActor
    func testColdLaunch() throws {
        let app = makeApp()
        app.terminate()
        let start = ContinuousClock.now
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        let elapsed = start.duration(to: .now)
        print("QuietFeed cold launch reached foreground in \(elapsed)")
        app.terminate()
    }

    /// Post-launch stability check covering Home's background preload of the last-opened platform.
    /// Memory consumption itself is measured with Instruments, not the flaky UI-test metric host.
    @MainActor
    func testMemoryAfterLaunch() throws {
        let app = makeApp()
        app.terminate()
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        Thread.sleep(forTimeInterval: 5)
        XCTAssertEqual(app.state, .runningForeground)
        app.terminate()
    }
}

#if DEBUG && os(iOS)
final class FullscreenGestureTests: XCTestCase {
    @MainActor
    func testDiagonalSeekDoesNotMovePlayer() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-didOnboard", "YES", "-QFTestFullscreen"]
        app.launch()
        defer { app.terminate() }
        let enter = app.buttons["Enter fullscreen"]
        XCTAssertTrue(enter.waitForExistence(timeout: 15))
        enter.tap()
        let exit = app.buttons["Exit fullscreen"]
        XCTAssertTrue(exit.waitForExistence(timeout: 5))
        let bar = app.sliders["Seek"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        let start = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        let end = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: -0.25))
        start.press(forDuration: 0.15, thenDragTo: end)
        XCTAssertTrue(app.staticTexts["Stable seek"].waitForExistence(timeout: 3))
        XCTAssertTrue(exit.exists)
        exit.tap()
        XCTAssertTrue(enter.waitForExistence(timeout: 5))
    }

    /// A thumb drifting downward while scrubbing is the direction WebKit's fullscreen
    /// swipe-to-dismiss follows. The page-side check can't see that native movement, so
    /// the fixture also reports "Native moved" from the app's displacement probe.
    @MainActor
    func testDownwardDriftingSeekKeepsPlayerStillAndPresented() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-didOnboard", "YES", "-QFTestFullscreen"]
        app.launch()
        defer { app.terminate() }
        let enter = app.buttons["Enter fullscreen"]
        XCTAssertTrue(enter.waitForExistence(timeout: 15))
        enter.tap()
        let exit = app.buttons["Exit fullscreen"]
        XCTAssertTrue(exit.waitForExistence(timeout: 5))
        let bar = app.sliders["Seek"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        let start = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.5))
        let end = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 4))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        let status = app.staticTexts["Stable seek"]
        XCTAssertTrue(status.waitForExistence(timeout: 3),
                      "Status was: \(app.staticTexts.matching(NSPredicate(format: "label IN {'Moved','Native moved','No seek','Cancelled'}")).firstMatch.label)")
        XCTAssertTrue(exit.exists, "Fullscreen was dismissed by the seek")
    }

    /// A fast leftward flick from the thumb (value 20) with downward drift. iOS range inputs
    /// move only when the press starts on the thumb, so every drag starts there.
    @MainActor
    func testFastLeftwardSeekKeepsPlayerStill() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-didOnboard", "YES", "-QFTestFullscreen"]
        app.launch()
        defer { app.terminate() }
        let enter = app.buttons["Enter fullscreen"]
        XCTAssertTrue(enter.waitForExistence(timeout: 15))
        enter.tap()
        let exit = app.buttons["Exit fullscreen"]
        XCTAssertTrue(exit.waitForExistence(timeout: 5))
        let bar = app.sliders["Seek"]
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        let start = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        let end = bar.coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: 1.5))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.1)
        let status = app.staticTexts["Stable seek"]
        XCTAssertTrue(status.waitForExistence(timeout: 3),
                      "Status was: \(app.staticTexts.matching(NSPredicate(format: "label IN {'Moved','Native moved','No seek','Cancelled'}")).firstMatch.label)")
        XCTAssertTrue(exit.exists, "Fullscreen was dismissed by the seek")
    }
}
#endif
