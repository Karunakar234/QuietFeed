import SwiftUI
import WebKit

#if canImport(UIKit)
import UIKit

struct WebViewContainer: UIViewRepresentable {
    let model: WebModel
    let colorScheme: ColorScheme
    /// A reel, TikTok or YouTube player page: the page never pans sideways or bounces, so the video stays put.
    var holdsVideoStill = false
    /// Called for each tap on the page (YouTube's player shows QuietFeed's bars on touch). The tap still
    /// reaches the page; this only observes it.
    var onTouch: (() -> Void)? = nil

    @MainActor final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var holdsVideoStill = false
        var offsetObservation: NSKeyValueObservation?
        var onTouch: (() -> Void)?
        var tapRecognizer: UITapGestureRecognizer?

        @objc func tapped() { onTouch?() }

        // Observe alongside the page's own gestures; never take a tap away from it.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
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
                guard coordinator.holdsVideoStill, scrollView.contentOffset.x != 0 else { return }
                scrollView.contentOffset.x = 0
            }
        }
        applyVideoLock(to: model.webView, context: context)
        let tap = UITapGestureRecognizer(target: coordinator, action: #selector(Coordinator.tapped))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.delegate = coordinator
        model.webView.addGestureRecognizer(tap)
        coordinator.tapRecognizer = tap
        coordinator.onTouch = onTouch
        return model.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        applyAppearance(to: uiView)
        applyVideoLock(to: uiView, context: context)
        context.coordinator.onTouch = onTouch
    }

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.offsetObservation = nil
        // The web view is reused by the next screen; remove this screen's observer.
        if let tap = coordinator.tapRecognizer { uiView.removeGestureRecognizer(tap) }
        coordinator.tapRecognizer = nil
        coordinator.onTouch = nil
    }

    private func applyVideoLock(to webView: WKWebView, context: Context) {
        guard context.coordinator.holdsVideoStill != holdsVideoStill else { return }
        context.coordinator.holdsVideoStill = holdsVideoStill
        let scrollView = webView.scrollView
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
