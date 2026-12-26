import Testing
import WebKit
#if canImport(UIKit)
import UIKit
#endif
@testable import QuietFeed

@MainActor
@Suite struct FullscreenPresentationTests {
    @Test func staleReadsCannotRelockAfterResetOrNewerRead() {
        var state = FullscreenPresentation()
        let old = state.beginRead()
        let new = state.beginRead()
        let acceptedOld = state.receive(.html, seeking: true, revision: old)
        #expect(!acceptedOld)
        let acceptedNew = state.receive(.provider, seeking: true, revision: new)
        #expect(acceptedNew)
        #expect(state.active && state.seeking)
        state.reset()
        let acceptedAfterReset = state.receive(.native, seeking: false, revision: new)
        #expect(!acceptedAfterReset)
        #expect(!state.active && !state.seeking)
    }

    @Test func overlappingSignalsHoldUntilBothExit() {
        var state = FullscreenPresentation()
        state.systemActive = true
        let html = state.beginRead()
        state.receive(.html, seeking: true, revision: html)
        state.systemActive = false
        #expect(state.active && state.seeking)
        state.systemActive = true
        let exit = state.beginRead()
        state.receive(.inline, seeking: true, revision: exit)
        #expect(state.active && !state.seeking)
        state.systemActive = false
        #expect(!state.active)
    }

    #if canImport(UIKit)
    @Test func repeatedAcquireAndOwnerReplacementRestoreOriginalPolicies() {
        let a = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        let b = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
        a.allowsBackForwardNavigationGestures = true
        a.scrollView.alwaysBounceVertical = true
        a.scrollView.bounces = true
        a.scrollView.refreshControl = UIRefreshControl()
        b.scrollView.isScrollEnabled = false
        b.scrollView.bounces = false
        let lock = FullscreenScrollLock()
        lock.acquire(a)
        lock.acquire(a)
        #expect(!a.scrollView.isScrollEnabled && !a.scrollView.bounces)
        #expect(!a.allowsBackForwardNavigationGestures)
        #expect(a.scrollView.refreshControl?.isEnabled == false)
        lock.acquire(b)
        #expect(a.allowsBackForwardNavigationGestures)
        #expect(a.scrollView.isScrollEnabled && a.scrollView.alwaysBounceVertical)
        #expect(a.scrollView.refreshControl?.isEnabled == true)
        lock.release()
        lock.release()
        #expect(!b.scrollView.isScrollEnabled && !b.scrollView.bounces)
    }
    #endif
}
