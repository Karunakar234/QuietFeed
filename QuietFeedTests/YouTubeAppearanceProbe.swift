import Foundation
import Testing
import UIKit
import WebKit
@testable import QuietFeed

/// Live diagnostic, not a regression test: loads m.youtube.com in a real dark web view and records
/// the rendered provider state under QuietFeed's single Obsidian appearance. Needs the network, so it only runs when
/// `QF_LIVE_PROBES=1` is set in the scheme's test environment.
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["QF_LIVE_PROBES"] == "1"))
struct YouTubeObsidianAppearanceProbe {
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

    @Test func providerLoadsUnderObsidianAppearance() async throws {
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

        window.overrideUserInterfaceStyle = .dark
        webView.overrideUserInterfaceStyle = .dark
        await withCheckedContinuation { continuation in
            loader.finished = continuation
            webView.load(URLRequest(url: URL(string: "https://m.youtube.com/")!))
        }
        try await Task.sleep(for: .seconds(3))
        let darkLoad = await theme(webView)

        print("[QF-PROBE] Obsidian dark load: \(darkLoad)")
        print("[QF-PROBE] web view trait: \(webView.traitCollection.userInterfaceStyle.rawValue)")
        #expect(darkLoad != "unavailable")
        #expect(webView.traitCollection.userInterfaceStyle == .dark)
    }
}
