import SwiftUI
import WebKit

#if canImport(UIKit)
import UIKit

struct WebViewContainer: UIViewRepresentable {
    let model: WebModel
    let colorScheme: ColorScheme
    /// A reel or TikTok player page: the page never pans sideways or bounces, so the video stays put.
    var holdsVideoStill = false
    /// A video page (YouTube watch and Shorts) whose panel must not slide sideways; vertical scrolling is unchanged.
    var locksSideways = false
    /// A video in QuietFeed's in-window full screen: the page behind it neither scrolls, pans nor stays zoomed,
    /// so the video stays fixed. Touches still reach the page (play, seek, the provider's controls).
    var freezesPage = false

    @MainActor final class Coordinator {
        var holdsVideoStill = false
        var locksSideways = false
        var freezesPage = false
        var offsetObservation: NSKeyValueObservation?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        applyAppearance(to: model.webView)
        let scrollView = model.webView.scrollView
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.contentInset = .zero
        scrollView.scrollIndicatorInsets = .zero
        scrollView.automaticallyAdjustsScrollIndicatorInsets = false
        scrollView.isDirectionalLockEnabled = true
        scrollView.scrollsToTop = true
        scrollView.refreshControl?.tintColor = UIColor(Theme.color.accent)
        // Sideways drags on a video page must not move it: snap any horizontal offset straight back.
        let coordinator = context.coordinator
        coordinator.offsetObservation = scrollView.observe(\.contentOffset, options: [.new]) { scrollView, _ in
            MainActor.assumeIsolated {
                guard coordinator.holdsVideoStill || coordinator.locksSideways || coordinator.freezesPage,
                      scrollView.contentOffset.x != 0 else { return }
                scrollView.contentOffset.x = 0
            }
        }
        applyVideoLock(to: model.webView, context: context)
        return model.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        applyAppearance(to: uiView)
        applyVideoLock(to: uiView, context: context)
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.offsetObservation = nil
        // The web view outlives this container (mini player, Home): never leave it frozen.
        if coordinator.freezesPage { uiView.scrollView.isScrollEnabled = true }
    }

    private func applyVideoLock(to webView: WKWebView, context: Context) {
        let coordinator = context.coordinator
        let scrollView = webView.scrollView
        coordinator.locksSideways = locksSideways
        if coordinator.freezesPage != freezesPage {
            coordinator.freezesPage = freezesPage
            scrollView.isScrollEnabled = !freezesPage
            if freezesPage, scrollView.zoomScale != scrollView.minimumZoomScale {
                scrollView.setZoomScale(scrollView.minimumZoomScale, animated: false)
            }
        }
        if (locksSideways || freezesPage), scrollView.contentOffset.x != 0 { scrollView.contentOffset.x = 0 }
        guard coordinator.holdsVideoStill != holdsVideoStill else { return }
        coordinator.holdsVideoStill = holdsVideoStill
        // The page's own feed (reels, Shorts, TikTok) still scrolls inside it; only the outer view is held.
        scrollView.bounces = !holdsVideoStill
        scrollView.alwaysBounceHorizontal = false
        if holdsVideoStill, scrollView.contentOffset.x != 0 { scrollView.contentOffset.x = 0 }
    }

    private func applyAppearance(to webView: WKWebView) {
        let style: UIUserInterfaceStyle = colorScheme == .dark ? .dark : .light
        guard webView.overrideUserInterfaceStyle != style else { return }

        // Let standards-based sites react through prefers-color-scheme while preserving
        // the existing page, playback session, and scroll position.
        UIView.performWithoutAnimation {
            webView.overrideUserInterfaceStyle = style
        }
    }
}
#elseif canImport(AppKit)
import AppKit

struct WebViewContainer: NSViewRepresentable {
    let model: WebModel
    let colorScheme: ColorScheme
    var holdsVideoStill = false
    var locksSideways = false
    var freezesPage = false

    func makeNSView(context: Context) -> WKWebView {
        applyAppearance(to: model.webView)
        return model.webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        applyAppearance(to: nsView)
    }

    private func applyAppearance(to webView: WKWebView) {
        webView.appearance = NSAppearance(
            named: colorScheme == .dark ? .darkAqua : .aqua
        )
    }
}
#endif
