import Foundation
import WebKit

/// What a platform page provides to its extra tabs: its navigation rules, its account's website data,
/// and where finished sign-ins and closed pop-ups report back.
@MainActor
protocol BrowserTabOwner: AnyObject {
    func tabDecision(for url: URL) -> NavigationGuard.Decision
    func tabDidFinishLoad(_ tab: BrowserTab)
    func tabRequestsPopup(_ tab: BrowserTab, configuration: WKWebViewConfiguration,
                          navigationAction: WKNavigationAction) -> WKWebView?
    func tabDidClose(_ tab: BrowserTab)
    func openOutsideApp(_ url: URL)
}

/// One extra tab of a platform page (QF-AUTH-BROWSER-001): a pop-up the page opened, a sign-in tab, or
/// a page opened in a new tab. It shares the page's account-specific website data store, so a sign-in
/// completed here is the page's sign-in. No QuietFeed script runs in it: no filters, skins, ad handling,
/// or media controls on sign-in pages. (Approved channels, while on, is the exception: see `WebModel`.) Its title and host are sanitised for display.
@MainActor
@Observable
final class BrowserTab: NSObject, Identifiable {
    let id = UUID()
    let kind: BrowserTabKind
    let parentID: UUID?
    let platformID: String
    @ObservationIgnored let webView: WKWebView
    @ObservationIgnored weak var owner: BrowserTabOwner?

    private(set) var title = ""
    /// The page's host, shown as the verified domain. Never a path or query.
    private(set) var host = ""
    /// True only when WebKit reports every resource on the page came over a secure connection.
    private(set) var isSecure = false
    private(set) var progress = 0.0
    private(set) var isLoading = false
    private(set) var canGoBack = false
    private(set) var canGoForward = false
    private(set) var loadError: String?
    /// Set once the tab has left a sign-in page for the platform's own page. Not proof of sign-in.
    private(set) var reachedPlatform = false

    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    @ObservationIgnored private var lastLinkTap: Date?

    init(kind: BrowserTabKind, parentID: UUID?, platformID: String, webView: WKWebView, owner: BrowserTabOwner) {
        self.kind = kind
        self.parentID = parentID
        self.platformID = platformID
        self.webView = webView
        self.owner = owner
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        #if DEBUG
        webView.isInspectable = true
        #endif
        observations = [
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.refresh(from: view) }
            },
            webView.observe(\.url, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.refresh(from: view) }
            },
            webView.observe(\.title, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.refresh(from: view) }
            },
            webView.observe(\.hasOnlySecureContent, options: [.new]) { [weak self] view, _ in
                MainActor.assumeIsolated { self?.refresh(from: view) }
            }
        ]
    }

    func load(_ url: URL) {
        webView.load(URLRequest(url: url))
    }

    func reload() {
        loadError = nil
        if webView.url == nil, let url = webView.backForwardList.currentItem?.initialURL {
            webView.load(URLRequest(url: url))
        } else {
            webView.reload()
        }
    }

    /// Stops loading and releases the page. Website data stays: closing a tab is not signing out.
    func tearDown() {
        observations.forEach { $0.invalidate() }
        observations = []
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
    }

    private func refresh(from view: WKWebView) {
        progress = view.estimatedProgress
        isLoading = view.isLoading
        canGoBack = view.canGoBack
        canGoForward = view.canGoForward
        isSecure = view.hasOnlySecureContent && view.url?.scheme?.lowercased() == "https"
        host = view.url?.host?.lowercased() ?? host
        title = Self.displayTitle(view.title, url: view.url, platformID: platformID)
    }

    /// Sign-in pages can greet a person by name or address, so their titles are never shown or kept.
    static func displayTitle(_ title: String?, url: URL?, platformID: String) -> String {
        if AuthenticationRoutes.isSignInPage(url, platformID: platformID) { return "Sign in" }
        let trimmed = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return url?.host?.lowercased() ?? "New Tab" }
        return String(trimmed.prefix(80))
    }
}

extension BrowserTab: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .cancel }
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        guard isMainFrame else {
            // Embedded frames (CAPTCHA, passkey, consent widgets) follow WebKit's own rules, https only.
            let scheme = url.scheme?.lowercased() ?? ""
            return ["https", "about", "blob", "data"].contains(scheme) ? .allow : .cancel
        }
        if navigationAction.navigationType == .linkActivated { lastLinkTap = .now }
        switch owner?.tabDecision(for: url) ?? .cancel {
        case .allow, .authentication:
            AuthLog.redirect(platformID, url: url, decision: "allow")
            return .allow
        case .redirect(let destination):
            webView.load(URLRequest(url: destination))
            return .cancel
        case .external(let outside):
            // Only a link the person tapped may leave the app; a page's script cannot.
            if let tap = lastLinkTap, Date.now.timeIntervalSince(tap) < 10 {
                lastLinkTap = nil
                AuthLog.redirect(platformID, url: outside, decision: "external")
                owner?.openOutsideApp(outside)
            } else {
                AuthLog.redirect(platformID, url: outside, decision: "blocked")
            }
            return .cancel
        case .cancel:
            AuthLog.redirect(platformID, url: url, decision: "cancel")
            return .cancel
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loadError = nil
        refresh(from: webView)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        refresh(from: webView)
        if !AuthenticationRoutes.isSignInPage(webView.url, platformID: platformID),
           owner?.tabDecision(for: webView.url ?? URL(fileURLWithPath: "/")) == .allow {
            reachedPlatform = true
        }
        owner?.tabDidFinishLoad(self)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    private func fail(_ error: Error) {
        refresh(from: webView)
        let code = (error as NSError).code
        // A cancelled load is a redirect or a new navigation replacing it, not a failure.
        guard code != NSURLErrorCancelled else { return }
        loadError = code == NSURLErrorNotConnectedToInternet || code == NSURLErrorNetworkConnectionLost
            ? "You're offline. Check your connection and try again."
            : (error as NSError).domain == NSURLErrorDomain && (-1206 ... -1200).contains(code)
                ? "This page's secure connection couldn't be verified, so it wasn't opened."
                : "This page couldn't load."
        AuthLog.result(platformID, kind: kind, outcome: "load-failed", reason: "\(code)")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        loadError = "This page stopped. Try again."
    }
}

extension BrowserTab: WKUIDelegate {
    /// A pop-up from this tab (a provider's sign-in can open one more step) becomes its own child tab.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        owner?.tabRequestsPopup(self, configuration: configuration, navigationAction: navigationAction)
    }

    /// The page closed its own window (`window.close()`), as sign-in pop-ups do when they finish.
    func webViewDidClose(_ webView: WKWebView) {
        owner?.tabDidClose(self)
    }
}

/// Sanitised sign-in and tab diagnostics, DEBUG builds only. Each line carries the platform, the
/// method or tab kind, an origin (`https://host`, no path or query), and a short outcome code.
/// Never: full URLs, titles, page text, credentials, cookies, tokens, or account data.
enum AuthLog {
    static func auth(_ platformID: String, method: String, url: URL?) {
        emit("[QF-AUTH] platform=\(platformID) method=\(method) origin=\(AuthenticationRoutes.sanitizedOrigin(url))")
    }

    static func popup(_ platformID: String, url: URL?, decision: String) {
        emit("[QF-AUTH-POPUP] platform=\(platformID) origin=\(AuthenticationRoutes.sanitizedOrigin(url)) decision=\(decision)")
    }

    static func redirect(_ platformID: String, url: URL?, decision: String) {
        emit("[QF-AUTH-REDIRECT] platform=\(platformID) origin=\(AuthenticationRoutes.sanitizedOrigin(url)) decision=\(decision)")
    }

    static func result(_ platformID: String, kind: BrowserTabKind, outcome: String, reason: String = "none") {
        emit("[QF-AUTH-RESULT] platform=\(platformID) tab=\(kind.rawValue) outcome=\(outcome) reason=\(reason)")
    }

    static func tab(_ platformID: String, event: String, kind: BrowserTabKind, count: Int) {
        emit("[QF-TAB] platform=\(platformID) event=\(event) kind=\(kind.rawValue) tabs=\(count)")
    }

    private static func emit(_ line: String) {
        #if DEBUG
        print(line)
        #endif
    }
}
