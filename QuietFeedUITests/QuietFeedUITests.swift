import XCTest

/// Launch and memory benchmarks, measured the same way before and after a change.
/// `-didOnboard YES` skips onboarding through the argument domain of UserDefaults
/// (`@AppStorage("didOnboard")`), so every run measures the path to Home.
final class LaunchBenchmarks: XCTestCase {
    /// QuietFeed is built and installed as this target's dependency; it's addressed by bundle ID.
    private func makeApp() -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "com.kanna.quietfeed.C9FZNLX6D3")
        app.launchArguments = ["-didOnboard", "YES"]
        return app
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Cold launch to the first frame, five runs (XCTest's standard launch metric).
    @MainActor
    func testColdLaunch() throws {
        let app = makeApp()
        // XCTApplicationLaunchMetric records nothing when launch() merely activates an app that
        // survived the previous iteration. Give every iteration the same terminated starting
        // state so all five iterations emit exactly one launch metric.
        app.terminate()
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            app.launch()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
            app.terminate()
        }
    }

    /// Memory while the app launches and idles on Home for 5 seconds, which covers Home's
    /// background preload of the last-opened platform.
    @MainActor
    func testMemoryAfterLaunch() throws {
        let app = makeApp()
        measure(metrics: [XCTMemoryMetric(application: app)]) {
            app.launch()
            _ = app.wait(for: .runningForeground, timeout: 10)
            Thread.sleep(forTimeInterval: 5)
            app.terminate()
        }
    }
}
