import Foundation
import Testing
import UIKit
import WebKit
@testable import QuietFeed

/// Live diagnostic, not a regression test: loads m.youtube.com in a real web view and records how
/// the page's theme follows a Light/Dark switch. Needs the network, so it only runs when
/// `QF_LIVE_PROBES=1` is set in the scheme's test environment.
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["QF_LIVE_PROBES"] == "1"))
struct YouTubeAppearanceProbe {
    private final class Loader: NSObject, WKNavigationDelegate {
        var finished: CheckedContinuation<Void, Never>?
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            finished?.resume(); finished = nil
        }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            finished?.resume(); finished = nil
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            finished?.resume(); finished = nil
        }
    }

    /// Mean brightness (0 black … 1 white) of what the web view actually draws.
    private func brightness(_ webView: WKWebView) async -> String {
        let config = WKSnapshotConfiguration()
        guard let image = try? await webView.takeSnapshot(configuration: config), let cg = image.cgImage else { return "n/a" }
        let width = 40, height = 80
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return "n/a" }
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        var total = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            total += 0.2126 * Double(pixels[i]) + 0.7152 * Double(pixels[i + 1]) + 0.0722 * Double(pixels[i + 2])
        }
        return String(format: "%.2f", total / Double(width * height) / 255)
    }

    private func theme(_ webView: WKWebView) async -> String {
        let script = """
        JSON.stringify({
          mediaDark: matchMedia('(prefers-color-scheme: dark)').matches,
          htmlDark: document.documentElement.hasAttribute('dark'),
          htmlAttrs: Array.prototype.map.call(document.documentElement.attributes, function (a) { return a.name; }).join(','),
          ytBase: getComputedStyle(document.documentElement).getPropertyValue('--yt-spec-base-background').trim(),
          pref: (document.cookie.match(/PREF=([^;]*)/) || [])[1] || '',
          bodyBg: getComputedStyle(document.body).backgroundColor
        })
        """
        let page = (try? await webView.evaluateJavaScript(script) as? String) ?? "unavailable"
        return "brightness=\(await brightness(webView)) \(page)"
    }

    @Test func themeFollowsAppearanceSwitch() async throws {
        let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.applicationNameForUserAgent = "Version/17.0 Mobile/15E148 Safari/604.1"
        let webView = WKWebView(frame: window.bounds, configuration: config)
        window.addSubview(webView)
        window.isHidden = false
        let loader = Loader()
        webView.navigationDelegate = loader

        webView.overrideUserInterfaceStyle = .light
        await withCheckedContinuation { continuation in
            loader.finished = continuation
            webView.load(URLRequest(url: URL(string: "https://m.youtube.com/")!))
        }
        try await Task.sleep(for: .seconds(3))
        let lightLoad = await theme(webView)

        webView.overrideUserInterfaceStyle = .dark
        try await Task.sleep(for: .seconds(3))
        let afterLiveSwitch = await theme(webView)

        // The same switch made on the window rather than only the web view.
        window.overrideUserInterfaceStyle = .dark
        try await Task.sleep(for: .seconds(3))
        let afterWindowSwitch = await theme(webView)

        await withCheckedContinuation { continuation in
            loader.finished = continuation
            webView.reload()
        }
        try await Task.sleep(for: .seconds(3))
        let afterReload = await theme(webView)

        // YouTube's own dark-theme flag (PREF f6 bit 0x400), then reload.
        let store = webView.configuration.websiteDataStore.httpCookieStore
        let cookie = try #require(HTTPCookie(properties: [
            .domain: ".youtube.com", .path: "/", .name: "PREF", .value: "f6=400", .secure: "TRUE",
            .expires: Date.now.addingTimeInterval(3600)
        ]))
        await store.setCookie(cookie)
        await withCheckedContinuation { continuation in
            loader.finished = continuation
            webView.reload()
        }
        try await Task.sleep(for: .seconds(3))
        let afterPrefDark = await theme(webView)

        print("[QF-PROBE] light load: \(lightLoad)")
        print("[QF-PROBE] after PREF f6=400 + reload: \(afterPrefDark)")
        print("[QF-PROBE] after switch to dark, no reload: \(afterLiveSwitch)")
        print("[QF-PROBE] after window switch to dark, no reload: \(afterWindowSwitch)")
        print("[QF-PROBE] after reload in dark: \(afterReload)")
        print("[QF-PROBE] web view trait: \(webView.traitCollection.userInterfaceStyle.rawValue)")
        #expect(lightLoad != "unavailable")
    }
}
