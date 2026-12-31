import AVFAudio
import CryptoKit
import Foundation
import Observation
import os
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif
import WebKit

/// Ordinary navigation gets 15 seconds. Active pre-roll updates can renew that
/// window, but never revive an expired request or wait indefinitely.
struct QueueFullscreenWindow {
    private var deadline: ContinuousClock.Instant
    private let limit: ContinuousClock.Instant

    init(start: ContinuousClock.Instant = ContinuousClock.now) {
        deadline = start.advanced(by: .seconds(15))
        limit = start.advanced(by: .seconds(90))
    }

    func isOpen(at now: ContinuousClock.Instant = ContinuousClock.now) -> Bool {
        now < deadline
    }

    mutating func observePreRoll(at now: ContinuousClock.Instant = ContinuousClock.now) {
        guard isOpen(at: now) else { return }
        deadline = min(limit, now.advanced(by: .seconds(15)))
    }
}

/// Owns one filtered web view: one platform, one account, the rules that are switched on.
@MainActor
@Observable
final class WebModel: NSObject {
    let platform: Platform
    private(set) var state: WebState = .loading(progress: 0)
    /// Provider-side sign-in state from the last read-only check. Reset on every navigation.
    private(set) var authStatus: ProviderAuthStatus = .unknown
    /// Bumped on every navigation so a check that finishes late can't write a stale result.
    private(set) var authCheckGeneration = 0
    @ObservationIgnored private var authCheckTask: Task<Void, Never>?
    /// Whether a delayed sign-in check is scheduled and has not been superseded or cancelled.
    var hasPendingAuthCheck: Bool { authCheckTask != nil }
    private(set) var isSingleItem = false
    private(set) var canGoBack = false
    private(set) var canGoForward = false
    private(set) var currentURL: URL?
    private(set) var queueCompletion: String?
    private(set) var queuedFullscreenPage: URL?
    @ObservationIgnored private var queueNavigation: (navigation: WKNavigation, page: URL, window: QueueFullscreenWindow, committed: Bool)?
    private(set) var airPlayVideoRouted = false
    private var airPlayVideoAvailable = false

    var canOfferAirPlayVideo: Bool { airPlayVideoAvailable && isAirPlayVideoPage }

    private var isAirPlayVideoPage: Bool {
        guard !hasShutdown, activeTab == nil, let url = currentURL,
              let link = WatchLaterLinkValidator.validate(url, platforms: [platform]),
              link.hasStableContentID else { return false }
        return QuietFeedCarPlayPolicy.supportsVideoProvider(platform.id)
    }

    private func clearAirPlayVideoStatus() {
        airPlayVideoAvailable = false
        airPlayVideoRouted = false
    }
    private(set) var facebookNavigationIDs: Set<String> = []
    /// Instagram bottom tabs found in the page (ids only, never routes or names).
    private(set) var instagramNavigationIDs: Set<String> = []
    /// Instagram top-row controls found in the page (`ProviderHeaderControl` raw values). Nil until the page reports.
    private(set) var instagramHeaderIDs: Set<String>?
    /// True while the page is the person's own profile (decided in the page; the path is never sent).
    private(set) var instagramOnProfile = false
    /// Whether the page behind the status bar is light (Facebook's white feed). A dark page gets a light status scrim. Only this single tone is reported.
    private(set) var pageTopIsLight = false
    /// The person's Instagram profile picture for the footer's account tab (Instagram's CDN over HTTPS only;
    /// never stored or logged). Read from the page's own profile tab.
    private(set) var instagramAvatarURL: URL?

    nonisolated static func instagramAvatarURL(_ raw: String?) -> URL? {
        guard let raw, raw.count <= 4096, let url = URL(string: raw), url.scheme == "https",
              let host = url.host?.lowercased(),
              host == "cdninstagram.com" || host.hasSuffix(".cdninstagram.com")
                || host == "fbcdn.net" || host.hasSuffix(".fbcdn.net") else { return nil }
        return url
    }

    func pressInstagramDestination(_ id: String) {
        guard !hasShutdown, platform.id == "instagram",
              let destination = PlatformTabs.instagramDestinations.first(where: { $0.id == id }) else { return }
        if instagramNavigationIDs.contains(id) {
            // Instagram's own link: keeps its in-page routing and Back history.
            webView.evaluateJavaScript("window.__quietfeedInstagramHeader?.press('\(id)')")
        } else if let url = PlatformTabs.instagramURL(for: destination) {
            open(url)
        }
    }
    @ObservationIgnored private var facebookChromeConfiguration = ""
    /// True while QuietFeed draws Facebook's header (the default immersive layout): the page hides its own.
    @ObservationIgnored private var facebookHeaderReplaced = true

    func setFacebookHeaderReplaced(_ replaced: Bool) {
        guard platform.id == "facebook", !hasShutdown, facebookHeaderReplaced != replaced else { return }
        facebookHeaderReplaced = replaced
        webView.evaluateJavaScript("window.__quietfeedFacebook?.setHeaderReplaced(\(replaced))")
    }

    /// Space taken by QuietFeed's floating header and footer over a full-screen page. The scroll insets
    /// make the page begin just below the header (home, a new page, the top of the feed) and end above
    /// the footer, while content still scrolls beneath both; the obscured insets tell WebKit those
    /// edges are covered, so pinned site headers stay clear of the capsule.
    ///
    /// `chromeHidden` (QF-SOCIAL-039): while the bars are scrolled away, only the obscured insets shrink to
    /// `top`/`bottom` (the status bar), so pinned site bars (YouTube's chips row and bottom bar) move into the
    /// freed space and the page uses the entire screen. The scroll insets stay, so the page doesn't jump.
    func setOverlayInsets(top: CGFloat, bottom: CGFloat, chromeHidden: Bool = false) {
        #if canImport(UIKit)
        let insets = UIEdgeInsets(top: max(0, top), left: 0, bottom: max(0, bottom), right: 0)
        let scrollView = webView.scrollView
        if chromeHidden {
            if webView.obscuredContentInsets != insets { webView.obscuredContentInsets = insets }
            return
        }
        guard scrollView.contentInset != insets || webView.obscuredContentInsets != insets else { return }
        // At the top of the page, keep the first content just below the header.
        let wasAtTop = scrollView.contentOffset.y <= -scrollView.contentInset.top + 1
        scrollView.contentInset = insets
        scrollView.verticalScrollIndicatorInsets = insets
        webView.obscuredContentInsets = insets
        if wasAtTop { scrollView.contentOffset.y = -insets.top }
        #endif
    }

    /// A new page (home included) opens at its top, just below the floating header.
    private func revealTopBelowHeader() {
        #if canImport(UIKit)
        let scrollView = webView.scrollView
        guard scrollView.contentInset.top > 0,
              scrollView.contentOffset.y > -scrollView.contentInset.top,
              scrollView.contentOffset.y < 1 else { return }
        scrollView.contentOffset.y = -scrollView.contentInset.top
        #endif
    }

    /// Facebook's "What's on your mind?" row, shown in QuietFeed's header while the page offers it.
    /// The avatar is the person's own picture from Facebook's image CDN; it is kept in memory only
    /// and never logged or stored.
    struct FacebookComposer: Equatable {
        let avatar: URL?
        let hasPhotos: Bool
    }
    private(set) var facebookComposer: FacebookComposer?
    /// The signed-in person's picture for the header's Profile button, kept in memory only (never stored or logged).
    private(set) var facebookAvatarURL: URL?
    /// Unread counts Facebook shows in its own tab labels, by destination ID (QuietFeed's footer badges).
    private(set) var facebookBadges: [String: Int] = [:]

    /// Only whole, positive counts for recognized badge destinations; anything else is dropped.
    nonisolated static func facebookBadges(_ raw: Any?, recognized: Set<String>) -> [String: Int] {
        guard let raw = raw as? [String: Any] else { return [:] }
        var badges: [String: Int] = [:]
        for (id, value) in raw.prefix(PlatformTabs.facebookDestinations.count)
        where recognized.contains(id) && PlatformTabs.facebookBadgeIDs.contains(id) {
            guard let number = value as? NSNumber, number.doubleValue == number.doubleValue.rounded() else { continue }
            let count = number.intValue
            if count > 0 { badges[id] = min(count, 999) }
        }
        return badges
    }

    /// Scrolls the page back to its top, as re-tapping the current tab does in Facebook's app.
    func scrollFacebookToTop(animated: Bool) {
        #if canImport(UIKit)
        guard platform.id == "facebook", !hasShutdown else { return }
        let scrollView = webView.scrollView
        scrollView.setContentOffset(CGPoint(x: 0, y: -scrollView.adjustedContentInset.top), animated: animated)
        #endif
    }
    /// The visible reel's playback state while a Facebook Reels page is open; nil elsewhere.
    private(set) var facebookReels: FacebookReels.Status?
    /// Counts Likes Facebook confirmed after a double tap; the screen animates on each change.
    private(set) var facebookReelsLikes = 0
    /// Counts single taps on a reel; the screen shows its hidden Reels header briefly on each change.
    private(set) var facebookReelsTaps = 0

    /// Reloads the visible reel through its own video element, keeping the position (no page reload).
    func retryFacebookReel() {
        guard platform.id == "facebook" else { return }
        webView.evaluateJavaScript("window.__quietfeedFacebookReels?.command('retry')")
    }

    /// QuietFeed's glass playback controls on a reel: `toggle`, `mute`, `skip` (± seconds) or `seekTo` (seconds).
    /// They act on the visible reel's own video element; values travel as arguments, never as script text.
    func facebookReelCommand(_ name: String, value: Double = 0) {
        guard platform.id == "facebook", !hasShutdown, ["toggle", "mute", "skip", "seekTo"].contains(name) else { return }
        Task { @MainActor [weak self] in
            guard let self, !self.hasShutdown else { return }
            _ = try? await self.webView.callAsyncJavaScript(
                "return window.__quietfeedFacebookReels?.command(name, value) ?? false;",
                arguments: ["name": name, "value": value], in: nil, contentWorld: .page)
        }
    }

    /// The visible reel's position, length and state, read while QuietFeed's controls are on screen.
    func facebookReelSnapshot() async -> FacebookReels.Snapshot? {
        guard platform.id == "facebook", !hasShutdown, activeTab == nil,
              !Task.isCancelled, let url = webView.url else { return nil }
        let result = try? await webView.callAsyncJavaScript(
            "return window.__quietfeedFacebookReels?.snapshot() ?? null;", arguments: [:], in: nil, contentWorld: .page)
        guard !hasShutdown, activeTab == nil, !Task.isCancelled,
              webView.url == url else { return nil }
        return FacebookReels.Snapshot(result as? [String: Any])
    }

    /// Only an HTTPS image on Facebook's CDN is accepted as the avatar.
    nonisolated static func facebookAvatarURL(_ raw: String?) -> URL? {
        guard let raw, raw.count <= 4096, let url = URL(string: raw), url.scheme == "https",
              let host = url.host?.lowercased(),
              host == "fbcdn.net" || host.hasSuffix(".fbcdn.net") else { return nil }
        return url
    }

    // A parked search must not put a query back into persistent session summaries.
    private(set) var containsSearch = false
    private(set) var searchOutcome = "Not requested"
    private var websiteRequest: UUID?

    func cancelWebsiteSearch() {
        guard websiteRequest != nil else { return }
        websiteRequest = nil
        searchOutcome = "Cancelled"
        webView.evaluateJavaScript("window.__quietFeedSearchRequest = null; window.__quietFeedEndSearch?.()")
    }

    /// Explicit handoff only. The site renders its own suggestions here (live rows for the native panel come from
    /// `providerSuggestions(for:)`, YouTube hosts only). Never
    /// submit the form, or inject a query into an authentication or embedded frame.
    func openWebsiteSearch(_ text: String) async -> Bool {
        guard !hasShutdown, activeTab == nil, text.count <= 200,
              let host = platform.baseUrl.host?.lowercased(),
              webView.url?.scheme == "https", webView.url?.host?.lowercased() == host else { return false }
        guard !Task.isCancelled else { return false }
        let request = UUID()
        containsSearch = true
        websiteRequest = request
        searchOutcome = "Waiting for website"
        let result = try? await webView.callAsyncJavaScript(Self.websiteSearchScript,
            arguments: ["expectedHost": host, "query": text, "requestID": request.uuidString], in: nil, contentWorld: .page)
        guard websiteRequest == request, !Task.isCancelled, !hasShutdown, activeTab == nil else { return false }
        websiteRequest = nil
        let opened = result as? Bool == true
        searchOutcome = opened ? "Website field opened" : "Website field unavailable"
        return opened
    }

    private var suggestionRequest: UUID?

    /// Live suggestions from the provider's own search box in this signed-in page (QF-244). The text
    /// stays in memory for the native search panel only; nothing is submitted or persisted.
    func providerSuggestions(for text: String) async -> ProviderSuggestionResult {
        guard !hasShutdown, activeTab == nil, text.count <= 200,
              ProviderSuggestionResult.supports(platform.id),
              let host = platform.baseUrl.host?.lowercased(),
              webView.url?.scheme == "https", webView.url?.host?.lowercased() == host else { return .unavailable }
        let request = UUID()
        suggestionRequest = request
        containsSearch = true
        let reply = try? await webView.callAsyncJavaScript(Self.providerSuggestionsScript,
            arguments: ["expectedHost": host, "query": text, "requestID": request.uuidString], in: nil, contentWorld: .page)
        guard suggestionRequest == request, !Task.isCancelled, !hasShutdown,
                  activeTab == nil, webView.url?.scheme == "https",
                  webView.url?.host?.lowercased() == host else { return .stale }
        let result = ProviderSuggestionResult.parse(reply)
        switch result {
        case .stale, .unavailable:
            // One bounded retry for a provider header that was replaced during rendering.
            try? await Task.sleep(for: .milliseconds(250))
            guard suggestionRequest == request, !Task.isCancelled, !hasShutdown,
                  activeTab == nil, webView.url?.scheme == "https",
                  webView.url?.host?.lowercased() == host else { return .stale }
            let retry = try? await webView.callAsyncJavaScript(Self.providerSuggestionsScript,
                arguments: ["expectedHost": host, "query": text, "requestID": request.uuidString], in: nil, contentWorld: .page)
            guard suggestionRequest == request, !Task.isCancelled, !hasShutdown,
                  activeTab == nil, webView.url?.scheme == "https",
                  webView.url?.host?.lowercased() == host else { return .stale }
            return ProviderSuggestionResult.parse(retry)
        default:
            return result
        }
    }

    /// Ends suggestion requests and clears the provider box QuietFeed typed into. If QuietFeed opened
    /// the provider's search box, its single Back control closes it again (checked live 2026-12-21).
    func cancelProviderSuggestions(restorePage: Bool = true) {
        guard let request = suggestionRequest else { return }
        suggestionRequest = nil
        guard restorePage else {
            webView.evaluateJavaScript("if (window.__quietFeedSuggestRequest === '\(request.uuidString)') { window.__quietFeedSuggestRequest = null; delete window.__quietFeedSuggestOpened; document.getElementById('quietfeed-suggest-header')?.remove(); }")
            return
        }
        webView.evaluateJavaScript("""
        (() => { if (window.__quietFeedSuggestRequest !== '\(request.uuidString)') return;
          window.__quietFeedSuggestRequest = null; document.getElementById('quietfeed-suggest-header')?.remove();
          const f = document.querySelector('ytmusic-search-box input#input,yt-searchbox input[name="search_query"],ytm-searchbox input');
          if (f && f.value) { Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set.call(f,'');
            f.dispatchEvent(new Event('input',{bubbles:true})); f.blur(); }
          if (window.__quietFeedSuggestOpened) { delete window.__quietFeedSuggestOpened;
            const back = [...new Set(document.querySelectorAll('ytm-mobile-topbar-renderer button[aria-label="Back" i],ytmusic-search-box button[aria-label="Back" i],ytmusic-nav-bar button[aria-label="Back" i]'))];
            if (back.length === 1) back[0].click(); } })()
        """)
    }

    private static let pageNavigationSource = closedDialogSource + "\n" + BundledScript.source("PageDraft")
    static let providerSuggestionsScript = pageNavigationSource + "\n" + BundledScript.source("ProviderSuggestions")
    static let websiteSearchScript = pageNavigationSource + "\n" + BundledScript.source("WebsiteSearch")

    enum SiteShortcut: String, CaseIterable {
        case continueWatching = "Continue Watching"
        case watchlist = "Watchlist"
        case episodes = "Episodes"
        case skipIntro = "Skip Intro"
        case skipRecap = "Skip Recap"
        case nextEpisode = "Next Episode"
        case subtitles = "Audio & Subtitles"
        case live = "Live TV"
        case messages = "Messages"
        case notifications = "Notifications"
        case saved = "Saved"
        case following = "Following"
    }

    /// Return only known labels. Re-check the document and target on every tap.
    func siteShortcuts(social: Bool, request: UUID, selecting shortcut: SiteShortcut? = nil) async -> [SiteShortcut] {
        guard !hasShutdown, activeTab == nil, !Task.isCancelled,
              let url = webView.url, url.scheme == "https",
              let host = platform.baseUrl.host, url.host == host else { return [] }
        let result = try? await webView.callAsyncJavaScript(Self.siteShortcutScript,
            arguments: ["expectedHost": host, "social": social, "requestID": request.uuidString, "selection": shortcut?.rawValue ?? ""],
            in: nil, contentWorld: .page)
        guard !hasShutdown, activeTab == nil, !Task.isCancelled,
              let labels = result as? [String] else { return [] }
        return SiteShortcut.allCases.filter { labels.contains($0.rawValue) }
    }

    /// Shared by every script that must not act through an open dialog (see Scripts/ClosedDialog.js).
    static let closedDialogSource = BundledScript.source("ClosedDialog")
    static let siteShortcutScript = pageNavigationSource + "\n" + BundledScript.source("SiteShortcut")

    @ObservationIgnored private var tiktokPromotionConfiguration = "false"

    /// The person's own profile address, learned when QuietFeed opens Profile and Facebook redirects it
    /// (so the header keeps its "Profile" title). Memory only: never stored, logged or reported.
    private(set) var facebookProfilePath: String?
    @ObservationIgnored private var facebookProfileExpected: Date?

    /// The current Facebook destination, including the person's own profile address once learned.
    var facebookActiveDestinationID: String? {
        PlatformTabs.activeFacebookDestinationID(for: currentURL, profilePath: facebookProfilePath)
    }
    var facebookHeaderTitle: String? {
        PlatformTabs.facebookHeaderTitle(for: currentURL, profilePath: facebookProfilePath)
    }

    private func noteFacebookProfile(_ url: URL?) {
        guard platform.id == "facebook", let expected = facebookProfileExpected else { return }
        guard Date() < expected else { facebookProfileExpected = nil; return }
        guard url?.scheme == "https", let host = url?.host,
              ["facebook.com", "m.facebook.com", "www.facebook.com"].contains(host),
              let path = url.map({ "/" + $0.path.split(separator: "/").joined(separator: "/") }), path != "/" else { return }
        // Still on the request (`/profile.php` without an id) or a known section: keep waiting for the redirect.
        if path == "/profile.php" && url?.query == nil { return }
        if PlatformTabs.activeFacebookDestinationID(for: url) != nil && path != "/profile.php" { return }
        facebookProfilePath = path == "/profile.php" ? nil : path
        facebookProfileExpected = nil
    }

    /// Check the current document before following a shortcut. A missing tab can also mean an editor
    /// is open. Only the bridge's explicit "missing" result permits a same-session fallback.
    func facebookAction(_ id: String, animated: Bool) async -> String? {
        guard platform.id == "facebook", !hasShutdown else { return nil }
        let generation = authCheckGeneration
        let source = currentURL
        let allowReselect = !isSingleItem && id == facebookActiveDestinationID && !FacebookReels.isReelPage(source)
        let fallback: URL?
        switch id {
        case "search":
            fallback = URL(string: "/search/", relativeTo: source)?.absoluteURL
        case "compose", "photo":
            fallback = nil
        default:
            guard let destination = PlatformTabs.facebookDestinations.first(where: { $0.id == id }) else { return nil }
            fallback = PlatformTabs.facebookURL(for: destination, currentURL: source)
        }
        facebookProfileExpected = id == "profile" ? Date().addingTimeInterval(15) : nil
        let result = try? await webView.callAsyncJavaScript("""
            const bridge = window.__quietfeedFacebook;
            if (!bridge) return 'unavailable';
            if (action === 'search') return bridge.search();
            if (action === 'compose' || action === 'photo') return bridge.compose(action === 'photo');
            return bridge.press(action, allowReselect);
            """, arguments: ["action": id, "allowReselect": allowReselect], in: nil, contentWorld: .page)
        guard !hasShutdown, generation == authCheckGeneration, source == currentURL else { return nil }
        switch (result as? String) ?? "" {
        case "pressed": return nil
        case "scroll" where allowReselect:
            facebookProfileExpected = nil
            if !isSingleItem { scrollFacebookToTop(animated: animated) }
            return nil
        case "missing":
            if let fallback, fallback.scheme == "https", let host = fallback.host,
               ["facebook.com", "m.facebook.com", "www.facebook.com"].contains(host) {
                open(fallback)
                return nil
            }
        case "draft", "editing":
            facebookProfileExpected = nil
            return "Finish your draft or close the keyboard before using this shortcut."
        case "sheet":
            facebookProfileExpected = nil
            return "Close the open panel or leave fullscreen before using this shortcut."
        default: break
        }
        facebookProfileExpected = nil
        return "This control is unavailable on the current Facebook page. Try again when the page is ready."
    }

    /// A Groups filter chip (Feed, Your groups, Discover). Presses Facebook's own control for that view; only
    /// the bridge's explicit "missing" result opens the view's path in place. Drafts and panels block it.
    func facebookGroupsFilter(_ id: String, animated: Bool) async -> String? {
        guard platform.id == "facebook", !hasShutdown,
              let fallback = PlatformTabs.facebookGroupsFilterURL(id, currentURL: currentURL) else { return nil }
        let generation = authCheckGeneration
        let source = currentURL
        let result = try? await webView.callAsyncJavaScript(
            "return window.__quietfeedFacebook?.groupsFilter?.(filter) ?? 'unavailable';",
            arguments: ["filter": id], in: nil, contentWorld: .page)
        guard !hasShutdown, generation == authCheckGeneration, source == currentURL else { return nil }
        switch (result as? String) ?? "" {
        case "pressed": return nil
        case "scroll":
            scrollFacebookToTop(animated: animated)
            return nil
        case "missing":
            open(fallback)
            return nil
        case "draft", "editing":
            return "Finish your draft or close the keyboard before using this shortcut."
        case "sheet":
            return "Close the open panel or leave fullscreen before using this shortcut."
        default:
            return "This control is unavailable on the current Facebook page. Try again when the page is ready."
        }
    }

    /// Where YouTube Music's own top bar keeps the slot QuietFeed's controls sit in.
    private(set) var siteNavAnchor: SiteNavAnchor = .missing
    private(set) var isVideoFullscreen = false {
        didSet {
            guard oldValue != isVideoFullscreen else { return }
            if isVideoFullscreen { cancelQueueFullscreen() }
            videoFullscreenControls = nil
            fullscreenVideoSize = nil
            fullscreenSeekJump = nil
        }
    }
    /// The presented picture's size (after rotation) in iPhone in-window fullscreen, as the page
    /// reports it; nil until reported or when unknown. Drives landscape versus portrait full screen.
    private(set) var fullscreenVideoSize: CGSize?
    /// The latest jump of more than a minute in in-window fullscreen (iPhone): the time it left.
    /// `sequence` changes on every report so two jumps from the same time are both seen.
    private(set) var fullscreenSeekJump: (from: Double, sequence: Int)?
    /// Whether the provider's own player controls show in in-window fullscreen (iPhone), as the page
    /// reports them; nil until reported, or when the page has no recognised control.
    private(set) var videoFullscreenControls: Bool?
    /// Counts taps on an in-window fullscreen player (iPhone); the screen shows its rotate button briefly on each.
    private(set) var videoFullscreenTaps = 0
    @ObservationIgnored private var presentation = FullscreenPresentation()
    private static let presentationWorld = WKContentWorld.world(name: "QuietFeed.Presentation")

    @ObservationIgnored var onFullscreenControl: ((Bool) -> Void)?
    private(set) var fullscreenControlActive = false {
        didSet {
            if oldValue != fullscreenControlActive { onFullscreenControl?(fullscreenControlActive) }
        }
    }

    private func resetFullscreen() {
        presentation.reset()
        fullscreenControlActive = false
        isVideoFullscreen = false
    }

    private func reconcileFullscreen() {
        guard !hasShutdown, !isParkedForAudioRecovery, !Self.isRunningOnMac else { return }
        presentation.systemActive = webView.fullscreenState != .notInFullscreen
        guard isVideoFullscreen != presentation.active else { return }
        isVideoFullscreen = presentation.active
        #if DEBUG
        print("[QF-FULLSCREEN] provider=\(platform.id) active=\(isVideoFullscreen) mode=\(presentation.mode.rawValue)")
        #if os(iOS)
        if isVideoFullscreen, let view = webView {
            let fixture = platform.id == FullscreenFixture.platform.id
            displacementProbe.onDisplaced = { [weak view] amount in
                print("[QF-FULLSCREEN] container moved \(Int(amount.rounded()))pt while presented")
                // The offline fixture shows native movement to its UI test; real pages are never written to.
                if fixture { view?.evaluateJavaScript("window.__qfNativeDisplaced = true") }
            }
            displacementProbe.start(view)
        } else {
            displacementProbe.stop()
        }
        #endif
        #endif
    }
    #if DEBUG && os(iOS)
    @ObservationIgnored private let displacementProbe = FullscreenDisplacementProbe()
    #endif

    /// Notifications carry no authority. Read the live document, never apply
    /// a queued message from the page that previously occupied this web view.
    private func refreshFullscreen() {
        guard !hasShutdown, !isParkedForAudioRecovery, !Self.isRunningOnMac,
              !primeUnfilteredComparison, let view = webView,
              let url = view.url, url.scheme == "https", let host = url.host,
              navGuard.isTrustedMessageOrigin(host: host, isMainFrame: true) else { return }
        let revision = presentation.beginRead()
        var options = "null"
        #if os(iOS)
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "fullscreenHTMLGestures"), !Self.keepsVideoFullscreenInWindow(platformID: platform.id),
           !UIAccessibility.isVoiceOverRunning, !UIAccessibility.isSwitchControlRunning {
            let seconds = defaults.object(forKey: "fullscreenSkipSeconds") as? Int ?? 10
            let hold = defaults.bool(forKey: "fullscreenHoldSpeed")
            options = "{skip: \(seconds), hold: \(hold)}"
        }
        #endif
        view.evaluateJavaScript("window.__qfReadPresentation?.(\(options))", in: nil, in: Self.presentationWorld) {
            [weak self, weak view] result in
            guard let self, let view, view === self.webView, !self.hasShutdown,
                  !self.isParkedForAudioRecovery else { return }
            guard case let .success(value) = result, let state = value as? [String: Any],
                  let raw = state["mode"] as? String, let mode = FullscreenPresentation.Mode(rawValue: raw),
                  let seeking = state["seeking"] as? Bool else { return }
            let wasSeeking = self.presentation.seeking
            guard self.presentation.receive(mode, seeking: seeking, revision: revision) else {
                #if DEBUG
                print("[QF-FULLSCREEN-RECOVERY] stale document read ignored")
                #endif
                return
            }
            #if DEBUG
            if wasSeeking != seeking { print("[QF-SEEK] active=\(seeking)") }
            #endif
            // A video may end while the person is holding the timeline.
            if seeking && self.platform.id == "youtube" { self.queueCompletion = nil }
            self.fullscreenControlActive = mode != .inline && (seeking || state["control"] as? Bool == true)
            self.reconcileFullscreen()
        }
    }

    private(set) var isPictureInPictureActive = false
    /// True while the person is scrolling down through the page: the screen hides its own bar
    /// and margins so the site gets the whole screen, leaving just a Close button.
    private(set) var isImmersive = false
    /// True while an ad with no Skip control is playing and Strict Ad-Free Mode is on (QF-ZERO-ADS-001).
    /// Playback is never touched; the screen offers a way out until the ad ends.
    private(set) var adNoticeActive = false
    /// Prime media reported as playing but not advancing (the engine's deadlock check). Only offers
    /// user-controlled recovery; nothing reloads or resumes automatically.
    private(set) var primePlaybackStalled = false
    /// V6.09: the stall banner is a lease the page renews every 5 s while it still measures a stall.
    @ObservationIgnored private var primeStallLease = PrimeUILease()
    @ObservationIgnored private var primeStallExpiry: Task<Void, Never>?
    @ObservationIgnored private var primeKnownFrames: [UUID: WKFrameInfo] = [:]
    @ObservationIgnored private var primeSettingsRevision = 0

    @ObservationIgnored private var primeMainRulesPending = false

    // A single revision covers the main page and the bounded set of child frames.
    // A queued task must still own its frame after each WebKit suspension.
    private func syncPrimeFrame(_ frame: WKFrameInfo?, id: UUID?) {
        let revision = primeSettingsRevision
        let deadline = ContinuousClock.now.advanced(by: .seconds(2))
        Task { @MainActor [weak self] in
            guard let self, !self.hasShutdown, !self.primeUnfilteredComparison,
                  self.primeSettingsRevision == revision, ContinuousClock.now < deadline,
                  let host = self.webView.url?.host,
                  self.navGuard.isTrustedMessageOrigin(host: host, isMainFrame: true) else { return }
            if let id, self.primeKnownFrames[id] !== frame { return }
            let target = id?.uuidString.lowercased() ?? "main"
            do {
                let response = try await self.webView.callAsyncJavaScript(
                    "return window.__stillfeed?.beginPrimeSettings(revision, frameID) ?? null;",
                    arguments: ["revision": revision, "frameID": target],
                    in: frame, contentWorld: .page)
                guard let ticket = response as? String, UUID(uuidString: ticket) != nil,
                      !self.hasShutdown, self.primeSettingsRevision == revision,
                      ContinuousClock.now < deadline, self.webView.url?.host == host else { return }
                if let id, self.primeKnownFrames[id] !== frame { return }
                let rules = self.navGuard.rules
                var payload: [String: Any] = [
                    "mode": self.primeRequestedAdMode,
                    "enabled": rules.contains { $0.action == FilterRule.Action.skipAds },
                    "revision": revision, "ticket": ticket, "rulesJSON": NSNull()
                ]
                if id == nil && self.primeMainRulesPending {
                    payload["rulesJSON"] = Self.json(rules)
                }
                let result = try await self.webView.callAsyncJavaScript(
                    "return window.__stillfeed?.syncPrimeSettings(mode, enabled, revision, ticket, rulesJSON) ?? false;",
                    arguments: payload, in: frame, contentWorld: .page)
                if id == nil, self.primeSettingsRevision == revision, result as? Bool == true {
                    self.primeMainRulesPending = false
                }
            } catch {
                // A transient failure cannot evict a live frame. Reconcile on foreground
                // or the next settings change. Gone and navigation still clear ownership.
                return
            }
        }
    }

    private func syncKnownPrimeFrames() {
        guard platform.id == "amazon_prime", !primeUnfilteredComparison, !hasShutdown else { return }
        primeSettingsRevision += 1
        syncPrimeFrame(nil, id: nil)
        for (id, frame) in primeKnownFrames { syncPrimeFrame(frame, id: id) }
    }

    /// Shows or clears "Playback stuck". An active report expires on its own, so lost JavaScript,
    /// a closed tab or a suspended page never leaves the banner up. Nothing reloads or plays.
    private func setPrimeStall(_ active: Bool) {
        primeStallExpiry?.cancel()
        primeStallExpiry = nil
        if active {
            primeStallLease.renew(at: .now)
            primeStallExpiry = Task { @MainActor [weak self] in
                try? await Task.sleep(for: PrimeUILease.duration)
                guard !Task.isCancelled, let self, !self.primeStallLease.isActive(at: .now) else { return }
                self.setPrimeStall(false)
            }
        } else {
            primeStallLease.clear()
        }
        if primePlaybackStalled != active { primePlaybackStalled = active }
    }

    private func clearPrimeFrameState() {
        primeKnownFrames.removeAll()
        primeSettingsRevision += 1
    }

    /// The page's extra tabs: pop-ups it opened, sign-in tabs, and Open in New Tab (QF-AUTH-BROWSER-001).
    private(set) var tabs: [BrowserTab] = []
    /// The tab on screen over the page; nil shows the page itself.
    private(set) var activeTabID: UUID?
    var activeTab: BrowserTab? { tabs.first { $0.id == activeTabID } }
    @ObservationIgnored private var tabList = BrowserTabList<UUID>()

    @ObservationIgnored private(set) var webView: WKWebView!
    @ObservationIgnored private var navGuard: NavigationGuard
    /// The first page to load, when it isn't the platform's home.
    @ObservationIgnored private let startURL: URL?
    var requestedStartURL: URL? { startURL }
    @ObservationIgnored private let insights: WeeklyInsightsStore
    @ObservationIgnored private var observations: [NSKeyValueObservation] = []
    @ObservationIgnored private var notificationObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var lastScrollY: CGFloat = 0
    /// How far the current scroll has gone in one direction (positive = down the page).
    @ObservationIgnored private var scrollRun: CGFloat = 0
    /// True while the person's scroll is moving the page (dragging or decelerating); false about half
    /// a second after it settles. Facebook's floating bars hide only while this and `isImmersive` hold.
    private(set) var isScrollActive = false
    @ObservationIgnored private var scrollSettleTask: Task<Void, Never>?
    /// Updated for every offset without allocating work. One settle task observes this timestamp.
    @ObservationIgnored private var lastScrollActivityAt: TimeInterval = 0
    /// When the person last tapped a link in the page; leaving the app needs a recent tap.
    @ObservationIgnored private var lastLinkTap: Date?
    private static let externalLinkGrace: TimeInterval = 10
    /// When the page's web content process last ended unexpectedly, within `crashWindow`.
    @ObservationIgnored private var processTerminations: [Date] = []
    private static let crashWindow: TimeInterval = 60
    private static let maxCrashReloads = 2
    /// Automatic retries used since the last successful load (see `LoadFailurePolicy`).
    @ObservationIgnored private var failedAttempts = 0
    @ObservationIgnored private var pathOnline: Bool?
    @ObservationIgnored private var hasShutdown = false
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var recoveryGeneration = RecoveryGeneration()
    @ObservationIgnored private var playbackPosition: Double?
    @ObservationIgnored private var playbackWasPlaying = false
    /// The album the page last reported for the current track. Transient, reset on navigation.
    @ObservationIgnored private var nowPlayingAlbum: String?
    @ObservationIgnored private var playbackProgressHandler: ((URL, Double, Bool, MediaMetadata?, String?) -> Void)?
    @ObservationIgnored private var playbackStateHandler: ((PlaybackPhase, Double, Double?) -> Void)?
    @ObservationIgnored private var isApplicationActive = true
    @ObservationIgnored private var backgroundGeneration = 0
    @ObservationIgnored private var pictureInPictureRequest: String?
    @ObservationIgnored private var pictureInPictureCloseTask: Task<Void, Never>?
    @ObservationIgnored private var restorePlaybackAfterLoad = false
    // Initial page events can report zero before didFinish. Keep the requested
    // position independent of that live telemetry until the first restore.
    @ObservationIgnored private var initialResume: (position: Double, play: Bool)?
    @ObservationIgnored private var wasPlayingBeforeAudioInterruption = false
    @ObservationIgnored private var interruptedPageURL: URL?
    @ObservationIgnored private var audioRecoveryGeneration = 0
    @ObservationIgnored private var isParkedForAudioRecovery = false
    @ObservationIgnored private var systemAudioInterruptionActive = false {
        didSet {
            // Even a short interruption ends the countdown and any pending return.
            if systemAudioInterruptionActive {
                queueCompletion = nil
                cancelQueueFullscreen()
            }
        }
    }
    @ObservationIgnored private var loadStartedAt: ContinuousClock.Instant?
    @ObservationIgnored private var diagnostics: PlaybackDiagnostics {
        didSet { persistNewestHealthEvent(previous: oldValue) }
    }
    /// WebKit can occasionally leave a navigation pending without calling a success or failure
    /// delegate. Bound that state so the browser remains recoverable instead of appearing frozen.
    @ObservationIgnored private var loadWatchdogTask: Task<Void, Never>?
    private static let loadTimeout: Duration = .seconds(25)
    /// Page loads as signpost intervals, so Instruments (os_signpost / Points of Interest)
    /// shows how long each platform takes from navigation start to finish or failure.
    private static let signposter = OSSignposter(subsystem: "com.kanna.quietfeed", category: .pointsOfInterest)
    @ObservationIgnored private var loadInterval: OSSignpostIntervalState?

    private func endLoadInterval(_ outcome: StaticString) {
        guard let loadInterval else { return }
        Self.signposter.endInterval("Page load", loadInterval, "\(outcome)")
        self.loadInterval = nil
    }
    #if canImport(UIKit)
    @ObservationIgnored private var refreshControl: UIRefreshControl?
    #endif

    private static let engineSource: String = {
        guard let url = Bundle.main.url(forResource: "FilterEngine", withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8) else {
            assertionFailure("FilterEngine.js missing from the bundle")
            return ""
        }
        #if DEBUG
        #if targetEnvironment(simulator)
        let environment = "simulator"
        #else
        let environment = "native"
        #endif
        let digest = SHA256.hash(data: Data(source.utf8)).map { String(format: "%02x", $0) }.joined()
        print("[QF-ENGINE] environment=\(environment) sha256=\(digest) bytes=\(source.utf8.count)")
        #endif
        return source
    }()

    /// Versioned YouTube skin (QF-PLATFORM-SKIN-002, QF-OBSIDIAN-SKIN-003). It maps YouTube's own
    /// theme variables to the `--qf-*` Obsidian Glass tokens and restyles the original chips, cards,
    /// search, menus, sheets, buttons, and player progress. Layout changes are limited to an allowlist
    /// checked by `Tests/js/skin-rules.js`: inset feed cards, and the provider's top and bottom bars,
    /// which QuietFeed's capsule and navigation replace (QF-UNIFIED-HEADER-010). Sign-in, account, and
    /// consent pages keep YouTube's look.
    static let youTubeStyleVersion = 15
    static let youTubeStyleSource = """
    (function () {
        var VERSION = '\(youTubeStyleVersion)';
        var STYLE_ID = 'qf-youtube-style';
        var CSS = [
            'html:root { --qf-bg: var(--qf-feed-bg); --qf-border: var(--qf-feed-edge); --qf-surface: var(--qf-feed-card); --qf-chip: var(--qf-feed-card); --qf-cyan: var(--qf-feed-accent); }',
            ':root, html, [dark], ytm-app { --yt-spec-base-background: var(--qf-bg) !important; --yt-spec-raised-background: var(--qf-raised) !important; --yt-spec-menu-background: var(--qf-elevated) !important; --yt-spec-general-background-a: var(--qf-bg) !important; --yt-spec-general-background-b: var(--qf-raised) !important; --yt-spec-general-background-c: var(--qf-panel) !important; --yt-spec-brand-background-solid: var(--qf-raised) !important; --yt-spec-brand-background-primary: var(--qf-raised) !important; --yt-spec-brand-background-secondary: var(--qf-panel) !important; --yt-spec-snackbar-background: var(--qf-elevated) !important; --yt-spec-text-primary: var(--qf-text) !important; --yt-spec-text-secondary: var(--qf-text2) !important; --yt-spec-call-to-action: var(--qf-cyan) !important; --yt-spec-themed-blue: var(--qf-cyan) !important; --yt-spec-outline: var(--qf-hairline) !important; --yt-spec-10-percent-layer: var(--qf-hairline) !important; --yt-spec-badge-chip-background: var(--qf-chip) !important; --yt-spec-touch-response: var(--qf-pressed) !important; --yt-spec-icon-inactive: var(--qf-text2) !important; --yt-spec-icon-active-other: var(--qf-text) !important; --paper-toggle-button-checked-bar-color: var(--qf-cyan); --paper-toggle-button-checked-button-color: var(--qf-cyan); --paper-checkbox-checked-color: var(--qf-cyan); --paper-radio-button-checked-color: var(--qf-cyan); --paper-slider-active-color: var(--qf-cyan); --paper-slider-knob-color: var(--qf-cyan); --paper-slider-secondary-color: rgba(167, 178, 192, 0.45); --paper-progress-active-color: var(--qf-cyan); --paper-spinner-color: var(--qf-cyan); --paper-tabs-selection-bar-color: var(--qf-cyan); }',
            'html, body, ytm-app { background-color: var(--qf-bg) !important; color: var(--qf-text); font-family: var(--qf-font); }',
            'input, textarea, button { font-family: var(--qf-font); }',
            'input[type="checkbox"], input[type="radio"], input[type="range"], progress { accent-color: var(--qf-cyan); }',
            '.yt-spec-button-shape-next--mono.yt-spec-button-shape-next--filled { background: var(--qf-cyan) !important; color: var(--qf-bg) !important; }',
            '.yt-spec-button-shape-next--tonal { background: var(--qf-chip) !important; color: var(--qf-text) !important; }',
            '.yt-spec-button-shape-next--outline { border-color: var(--qf-hairline) !important; color: var(--qf-text) !important; }',
            '.ytSpecButtonShapeNextFilled.ytSpecButtonShapeNextMono { background: var(--qf-cyan) !important; color: var(--qf-bg) !important; }',
            '.ytSpecButtonShapeNextTonal { background: var(--qf-chip) !important; color: var(--qf-text) !important; }',
            '.ytSpecButtonShapeNextOutline { border-color: var(--qf-border) !important; color: var(--qf-text) !important; background: var(--qf-chip) !important; }',
            '.yt-spec-button-shape-next:active { background-color: var(--qf-pressed); }',
            'tp-yt-paper-dialog, yt-dialog-view-model { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius-large) !important; }',
            'tp-yt-paper-toast { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }',
            // QuietFeed's capsule is the only header row (QF-UNIFIED-HEADER-010). The bar's ⋮ and avatar still
            // respond to clicks from the capsule's page actions, and their sheets are YouTube's own.
            'ytm-mobile-topbar-renderer { display: none !important; }',
            // The page keeps the bar's height free at its top (captured: ytm-app); without the bar it is a gap.
            'ytm-app { padding-top: 0 !important; }',
            'ytm-feed-filter-chip-bar-renderer, .chip-bar { top: 0 !important; }',
            // The watch page's sticky player is fixed below the bar; its placeholder starts at the top (captured).
            '.sticky-player #player-container-id, .sticky-player .player-container { top: 0 !important; }',
            // YouTube's portrait-actions experiment puts its full-screen action row and "More videos" drawer on the
            // inline player: the row covers the full-screen button and the drawer spills over the description.
            // Hide both inline in portrait, as YouTube does without the experiment; real full screen keeps them.
            '@media (orientation: portrait) { body:not([faux-fullscreen="true"]) .enable-fullscreen-controls-for-portrait .fullscreen-action-menu, body:not([faux-fullscreen="true"]) .enable-fullscreen-controls-for-portrait .fullscreen-controls, body:not([faux-fullscreen="true"]) .fullscreen-controls-always-on .fullscreen-action-menu, body:not([faux-fullscreen="true"]) .fullscreen-controls-always-on .fullscreen-controls { display: none !important; } }',
            'ytm-feed-filter-chip-bar-renderer, ytm-chip-cloud-renderer, .chip-bar-contents { background: var(--qf-bg) !important; }',
            'ytm-pivot-bar-renderer { display: none !important; }',
            '.ytChipShapeChip { background: var(--qf-chip) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-border) !important; border-radius: var(--qf-radius-pill) !important; }',
            '.ytChipShapeChip.ytChipShapeActive { background: var(--qf-selected-chip) !important; color: var(--qf-selected-chip-text) !important; border-color: var(--qf-selected-chip-edge) !important; box-shadow: inset 0 1px 2px var(--qf-crystal-glint), 0 3px 9px var(--qf-shadow); }',
            'ytm-chip-cloud-chip-renderer .chip-container { background: var(--qf-chip) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-border) !important; border-radius: var(--qf-radius-pill) !important; }',
            'ytm-chip-cloud-chip-renderer .chip-container[aria-selected="true"], ytm-chip-cloud-chip-renderer[aria-selected="true"] .chip-container { background: var(--qf-selected-chip) !important; color: var(--qf-selected-chip-text) !important; border-color: var(--qf-selected-chip-edge) !important; }',
            'ytm-search :is(ytm-video-with-context-renderer, ytm-compact-video-renderer, ytm-playlist-renderer) :is(ytm-thumbnail, .video-thumbnail-container, .compact-media-item-image) { border-radius: var(--qf-radius) !important; }',
            // Keep clipping on the preview only. Menus and captions retain provider behavior.
            ':is(ytm-rich-item-renderer,ytm-media-item) :is(.ytLockupMetadataViewModelHost,.media-item-info) { column-gap: 8px; }',
            'ytm-rich-item-renderer, ytm-media-item { margin: 0 12px 13px !important; max-width: calc(100% - 24px) !important; }',
            'ytm-rich-item-renderer ytm-media-item { margin: 0 !important; max-width: 100% !important; }',
            'ytm-rich-item-renderer, ytm-media-item:not(ytm-rich-item-renderer *), ytd-rich-grid-media { box-sizing: border-box !important; background: var(--qf-surface) !important; border-radius: 22px !important; box-shadow: inset 0 0 0 1px var(--qf-border), inset 0 2px 2px var(--qf-crystal-glint), 0 5px 12px var(--qf-shadow) !important; padding-bottom: 0 !important; }',
            'ytm-rich-item-renderer :is(yt-lockup-view-model,.ytLockupViewModelHost,ytm-media-item) { max-width: 100% !important; background: transparent !important; padding-bottom: 0 !important; margin-bottom: 0 !important; }',
            ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(yt-thumbnail-view-model,.ytLockupViewModelContentImage,.media-item-thumbnail-container,ytm-thumbnail-cover,ytm-video-preview,ytm-video-preview-renderer,ytm-inline-playback-renderer,.video-preview,.inline-player-container,ytd-thumbnail) { border-radius: 22px 22px 0 0 !important; overflow: hidden !important; border: 0 !important; box-shadow: none !important; max-width: 100% !important; background-color: transparent !important; margin-bottom: 0 !important; }',
            ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(yt-thumbnail-view-model,.ytLockupViewModelContentImage,.media-item-thumbnail-container,ytm-thumbnail-cover,ytm-video-preview,ytm-video-preview-renderer,ytm-inline-playback-renderer,.video-preview,.inline-player-container,ytd-thumbnail) img { border-radius: 0 !important; }',
            ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytThumbnailViewModelImage,.video-thumbnail-img,.ytCoreImageHost):not([src]), :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(yt-thumbnail-view-model,.ytLockupViewModelContentImage,.media-item-thumbnail-container,ytm-thumbnail-cover,ytm-video-preview,ytm-video-preview-renderer,ytm-inline-playback-renderer,.video-preview,.inline-player-container,ytd-thumbnail)[aria-busy="true"] { background-color: var(--qf-panel) !important; border-radius: 22px 22px 0 0 !important; }',
            ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytLockupViewModelMetadata,.media-item-info,.media-item-metadata,:where(#details)) { box-sizing: border-box !important; padding: 10px 12px 12px !important; margin: 0 !important; background: transparent !important; min-height: 0 !important; }',
            ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytLockupMetadataViewModelHost,.ytLockupMetadataViewModelTextContainer,.media-item-info .media-item-metadata,.ytLockupMetadataViewModelAvatar,.ytLockupMetadataViewModelMenuButton) { margin: 0 !important; padding: 0 !important; min-height: 0 !important; }',
            ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytLockupMetadataViewModelTitle,.media-item-headline,:where(#video-title)) { font-size: max(16px, 1em) !important; font-weight: 600 !important; line-height: 1.28 !important; color: var(--qf-text) !important; }',
            ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytContentMetadataViewModelMetadataRow,.media-item-byline) { color: var(--qf-text2) !important; line-height: 1.35 !important; }',
            ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytLockupMetadataViewModelMenuButton,.media-item-menu) { margin-inline-start: auto !important; align-self: flex-start !important; }',
            'yt-thumbnail-badge-view-model [class*="BadgeShape"], ytm-thumbnail-overlay-time-status-renderer { background: rgba(0,0,0,0.76) !important; color: white !important; border: 0 !important; border-radius: var(--qf-radius-pill) !important; padding: 3px 7px !important; }',
            ':is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(.ytProgressBarLineProgressBarPlayed,.ytp-play-progress,.thumbnail-overlay-resume-playback-progress) { background: var(--qf-feed-accent) !important; max-height: 3px !important; }',
            'body[faux-fullscreen="true"] :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media), :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media):fullscreen, :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media):has(:fullscreen) { border-radius: 0 !important; box-shadow: none !important; background: transparent !important; margin: 0 !important; max-width: 100% !important; }',
            'body[faux-fullscreen="true"] :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(yt-thumbnail-view-model,.ytLockupViewModelContentImage,.media-item-thumbnail-container,ytm-thumbnail-cover,ytm-video-preview,ytm-video-preview-renderer,ytm-inline-playback-renderer,.video-preview,.inline-player-container,ytd-thumbnail), :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media) :is(yt-thumbnail-view-model,.ytLockupViewModelContentImage,.media-item-thumbnail-container,ytm-thumbnail-cover,ytm-video-preview,ytm-video-preview-renderer,ytm-inline-playback-renderer,.video-preview,.inline-player-container,ytd-thumbnail):is(:fullscreen,:has(:fullscreen)) { border-radius: 0 !important; overflow: visible !important; }',
            '@media (prefers-reduced-motion: no-preference) { :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media):not(:has(ytm-media-item)) { transition: scale 120ms ease-out; } :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media):active:not(:has(ytm-media-item,button:active,:fullscreen)) { scale: 0.988; } }',
            ':is(ytm-shorts-lockup-view-model,ytm-shorts-lockup-view-model-v2,ytd-reel-item-renderer)[aria-busy="true"] { background: var(--qf-panel) !important; border-radius: 18px !important; }',
            '@media (prefers-reduced-motion: no-preference) { :is(ytm-shorts-lockup-view-model,ytm-shorts-lockup-view-model-v2,ytd-reel-item-renderer) { transition: scale 120ms ease-out; } :is(ytm-shorts-lockup-view-model,ytm-shorts-lockup-view-model-v2,ytd-reel-item-renderer):active { scale: 0.988; } }',
            'ytm-reel-shelf-renderer .reel-shelf-items:has(> :is(ytm-shorts-lockup-view-model,ytm-shorts-lockup-view-model-v2)) { display: flex; flex-wrap: nowrap; gap: 10px; overflow-x: auto; scroll-snap-type: x proximity; }',
            'ytm-reel-shelf-renderer .reel-shelf-items > :is(ytm-shorts-lockup-view-model,ytm-shorts-lockup-view-model-v2) { flex: 0 0 clamp(128px,36vw,208px); scroll-snap-align: start; }',
            'ytm-shorts-lockup-view-model, ytm-shorts-lockup-view-model-v2, ytd-reel-item-renderer { border-radius: 18px !important; background: var(--qf-surface); box-shadow: inset 0 0 0 1px var(--qf-border) !important; }',
            ':is(ytm-shorts-lockup-view-model, ytm-shorts-lockup-view-model-v2, ytd-reel-item-renderer) img { border-radius: 18px !important; }',
            'ytm-reel-shelf-renderer:has(.reel-shelf-items:empty):not(:has([aria-busy="true"],ytm-continuation-item-renderer)) { display: none !important; }',
            'yt-searchbox input, ytm-searchbox input, input.searchbox-input { background: var(--qf-panel) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline) !important; border-radius: var(--qf-radius-pill) !important; caret-color: var(--qf-cyan); }',
            'ytm-comments-entry-point-header-renderer, ytm-slim-video-description-renderer, ytm-structured-description-content-renderer { background: var(--qf-surface) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }',
            // ytm-bottom-sheet-renderer also wraps each card's ⋮ button and bottom-sheet-container is only a wrapper,
            // so the open sheet is styled through its layout container (captured on the simulator).
            'ytm-menu-popup-renderer, ytm-engagement-panel { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); }',
            '.ytSpecBottomSheetLayoutContainer { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-border) !important; border-radius: var(--qf-radius-large) !important; }',
            'ytm-menu-popup-renderer { border-radius: var(--qf-radius) !important; }',
            'ytm-notification-action-renderer { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }',
            '.ytp-play-progress, .ytp-swatch-background-color, .ytProgressBarLineProgressBarPlayed { background: var(--qf-feed-accent) !important; }',
            '.ytp-scrubber-button, .ytProgressBarPlayheadProgressBarPlayheadDot { background: var(--qf-feed-accent) !important; }',
            '.ytp-load-progress, .ytProgressBarLineProgressBarLoaded { background: rgba(167, 178, 192, 0.45) !important; }',
            '.ytp-popup { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }'
        ].join('\\n');
        // Keep the original card, links and inline preview. Only the preview clips its corners.
        // Mobile lockups ship with both camel-case and hyphenated class names.
        var card = 'body:not([faux-fullscreen="true"]) :is(ytm-rich-item-renderer,ytm-media-item,ytd-rich-grid-media)';
        var feedCSS = [
            card + ' :is(.yt-lockup-view-model__content-image,.ytThumbnailViewModelHost):not(:fullscreen):not(:has(:fullscreen)) { border-radius: 22px 22px 0 0 !important; overflow: hidden !important; max-width: 100% !important; }',
            card + ' .yt-lockup-view-model__metadata { box-sizing: border-box !important; padding: 10px 12px 12px !important; margin: 0 !important; }',
            card + ' :is(.yt-lockup-metadata-view-model__text-container,.ytLockupMetadataViewModelTextContainer,.media-item-metadata,:where(#meta)) { min-width: 0 !important; }',
            card + ' :is(.yt-lockup-metadata-view-model,.ytLockupMetadataViewModelHost,.media-item-info) { column-gap: 10px !important; align-items: flex-start !important; }',
            card + ' :is(.yt-lockup-metadata-view-model__title,.ytLockupMetadataViewModelTitle,.media-item-headline,:where(#video-title)) { font-size: max(16px, 1em) !important; font-weight: 650 !important; line-height: 1.32 !important; color: var(--qf-text) !important; white-space: normal !important; overflow-wrap: anywhere !important; text-wrap: pretty; }',
            card + ' :is(.yt-content-metadata-view-model__metadata-row,.ytContentMetadataViewModelMetadataRow,.media-item-byline,:where(#metadata-line)) { font-size: max(13px, 0.875rem) !important; line-height: 1.45 !important; color: var(--qf-text2) !important; overflow-wrap: anywhere !important; }',
            card + ' :is(.yt-lockup-metadata-view-model__avatar,.ytLockupMetadataViewModelAvatar,.media-item-avatar,:where(#avatar-link)) img { border-radius: 50% !important; box-shadow: 0 0 0 2px var(--qf-raised), 0 0 0 3px var(--qf-feed-edge) !important; }',
            card + ' :is(.yt-lockup-metadata-view-model__menu-button,.ytLockupMetadataViewModelMenuButton,.media-item-menu) { flex-shrink: 0 !important; align-self: flex-start !important; }',
            card + ' :is(.yt-lockup-metadata-view-model__menu-button,.ytLockupMetadataViewModelMenuButton,.media-item-menu) :is(button,[role="button"]):not([role="dialog"] *) { min-width: 44px !important; min-height: 44px !important; border-radius: 50% !important; color: var(--qf-text) !important; }',
            card + ' :is(a,button,[role="button"]):focus-visible { outline: 3px solid var(--qf-blue) !important; outline-offset: -3px !important; }',
            card + ' :is(.yt-badge-shape__text,.ytBadgeShapeText,.badge-shape-wiz__text,ytm-thumbnail-overlay-time-status-renderer) { font-variant-numeric: tabular-nums; font-weight: 600; }',
            card + ' :is(.thumbnail-overlay-resume-playback-progress,.ytProgressBarLineProgressBarPlayed) { background: var(--qf-selected-chip) !important; }',
            '@media (max-width: 360px) { ' + card + ' :is(.yt-lockup-metadata-view-model,.ytLockupMetadataViewModelHost,.media-item-info) { column-gap: 6px !important; } }',
            '@media (prefers-contrast: more) { ' + card + ' :is(.yt-content-metadata-view-model__metadata-row,.ytContentMetadataViewModelMetadataRow,.media-item-byline) { color: var(--qf-text) !important; } }'
        ].join('\\n');
        // Sign-in, account, and consent pages keep the provider's own appearance.
        var NOT_IN_SCOPE = new RegExp('^/(signin|ServiceLogin|accounts|consent)', 'i');
        function inScope(loc) {
            if (!/^(m|www)[.]youtube[.]com$/.test(loc.hostname)) return false;
            return !NOT_IN_SCOPE.test(loc.pathname);
        }
        function apply() {
            var existing = document.getElementById(STYLE_ID);
            if (!inScope(location)) {
                if (existing && existing.parentNode) existing.parentNode.removeChild(existing);
                return;
            }
            var feed = location.pathname === '/' || location.pathname === '/feed/subscriptions';
            var scope = feed ? 'feed' : 'page';
            if (existing && existing.getAttribute('data-version') === VERSION &&
                existing.getAttribute('data-scope') === scope) return;
            var style = existing || document.createElement('style');
            style.id = STYLE_ID;
            style.setAttribute('data-version', VERSION);
            style.setAttribute('data-scope', scope);
            style.textContent = feed ? CSS + '\\n' + feedCSS : CSS;
            if (!existing) (document.head || document.documentElement).appendChild(style);
        }
        // One set of listeners per document, however many times the script is evaluated.
        if (!window.__qfYouTubeStyle) {
            window.__qfYouTubeStyle = true;
            ['pushState', 'replaceState'].forEach(function (name) {
                var original = history[name];
                history[name] = function () {
                    var result = original.apply(this, arguments);
                    apply();
                    return result;
                };
            });
            window.addEventListener('popstate', apply);
            document.addEventListener('DOMContentLoaded', apply);
            var queued = false;
            function queueAlign() {
                if (queued) return;
                queued = true;
                requestAnimationFrame(function () { queued = false; alignUnderPlayer(); });
            }
            window.addEventListener('scroll', queueAlign, { passive: true });
            window.addEventListener('resize', queueAlign);
        }
        // The watch page's pinned rows under the player (the "All · Related · For you" chips) keep YouTube's
        // offset for its 48px bar, which QuietFeed hides, so related videos showed through a gap between them
        // and the player. Pin each such row at the player's bottom edge. Only rows pinned lower than the player
        // are moved; it never changes the player or anything aligned already.
        function alignUnderPlayer() {
            if (!inScope(location) || location.pathname !== '/watch') return;
            var player = document.querySelector('.player-container');
            if (!player) return;
            // A tall (portrait) video makes YouTube's player and video taller than .player-container, so the row
            // is pinned at the lowest edge of any of them; otherwise it covered the video and its full-screen button.
            var edge = Math.round(player.getBoundingClientRect().bottom);
            var parts = player.querySelectorAll('#movie_player, .html5-video-player, video');
            for (var p = 0; p < parts.length; p++) {
                var rect = parts[p].getBoundingClientRect();
                if (rect.height > 0 && rect.bottom > edge) edge = Math.round(rect.bottom);
            }
            if (edge <= 0) return;
            var chips = document.querySelectorAll('.ytChipShapeChip, ytm-chip-cloud-chip-renderer, [class*="chip-bar"]');
            var seen = [];
            for (var i = 0; i < chips.length; i++) {
                for (var el = chips[i].parentElement; el && el !== document.body; el = el.parentElement) {
                    if (seen.indexOf(el) !== -1) break;
                    var style = getComputedStyle(el);
                    if (style.position !== 'sticky' && style.position !== 'fixed') continue;
                    seen.push(el);
                    var top = parseFloat(style.top);
                    // A row moved earlier follows the player when its height changes (rotation).
                    if (!(top > edge) && !el.hasAttribute('data-quietfeed-under-player')) break;
                    if (top !== edge) el.style.setProperty('top', edge + 'px', 'important');
                    el.setAttribute('data-quietfeed-under-player', '');
                    break;
                }
            }
        }
        apply();
        alignUnderPlayer();
    })();
    """

    /// Versioned YouTube Music skin (QF-PLATFORM-SKIN-002, QF-OBSIDIAN-SKIN-003). Its nav bar is hidden
    /// under QuietFeed's capsule (QF-UNIFIED-HEADER-010). It restyles the original search box, chips,
    /// rows, artwork, menus, guide, Now Playing progress, and the
    /// provider's own mini player, inset as a rounded glass card only while collapsed: the same bar hosts
    /// the expanded Now Playing controls, and YouTube Music marks that state with `player-page-open`
    /// (captured on the simulator, 2026-12-07). That inset is the only layout change, allowlisted in tests.
    static let youTubeMusicStyleVersion = 16
    static let youTubeMusicStyleSource = """
    (function () {
        var VERSION = '\(youTubeMusicStyleVersion)';
        var STYLE_ID = 'qf-youtube-music-style';
        var CSS = [
            'html:root { --qf-bg: var(--qf-feed-bg); --qf-border: var(--qf-feed-edge); --qf-surface: var(--qf-feed-card); --qf-chip: var(--qf-feed-card); --qf-cyan: var(--qf-feed-accent); }',
            ':root, html, [dark], ytmusic-app { --yt-spec-base-background: var(--qf-bg) !important; --yt-spec-raised-background: var(--qf-raised) !important; --yt-spec-menu-background: var(--qf-elevated) !important; --yt-spec-general-background-a: var(--qf-bg) !important; --yt-spec-general-background-b: var(--qf-raised) !important; --yt-spec-general-background-c: var(--qf-panel) !important; --yt-spec-brand-background-solid: var(--qf-raised) !important; --yt-spec-brand-background-primary: var(--qf-raised) !important; --yt-spec-brand-background-secondary: var(--qf-panel) !important; --yt-spec-snackbar-background: var(--qf-elevated) !important; --yt-spec-text-primary: var(--qf-text) !important; --yt-spec-text-secondary: var(--qf-text2) !important; --yt-spec-call-to-action: var(--qf-cyan) !important; --yt-spec-themed-blue: var(--qf-cyan) !important; --yt-spec-outline: var(--qf-hairline) !important; --yt-spec-10-percent-layer: var(--qf-hairline) !important; --yt-spec-badge-chip-background: var(--qf-chip) !important; --yt-spec-touch-response: var(--qf-pressed) !important; --yt-spec-icon-inactive: var(--qf-text2) !important; --yt-spec-icon-active-other: var(--qf-text) !important; --paper-toggle-button-checked-bar-color: var(--qf-cyan); --paper-toggle-button-checked-button-color: var(--qf-cyan); --paper-checkbox-checked-color: var(--qf-cyan); --paper-radio-button-checked-color: var(--qf-cyan); --paper-slider-active-color: var(--qf-cyan); --paper-slider-knob-color: var(--qf-cyan); --paper-slider-secondary-color: rgba(167, 178, 192, 0.45); --paper-progress-active-color: var(--qf-cyan); --paper-spinner-color: var(--qf-cyan); --paper-tabs-selection-bar-color: var(--qf-cyan); --ytmusic-general-background-a: var(--qf-bg) !important; --ytmusic-general-background-b: var(--qf-raised) !important; --ytmusic-general-background-c: var(--qf-panel) !important; --ytmusic-brand-background-solid: var(--qf-raised) !important; --ytmusic-text-primary: var(--qf-text) !important; --ytmusic-text-secondary: var(--qf-text2) !important; --ytmusic-player-bar-background: var(--qf-raised) !important; }',
            'html, body, ytmusic-app, ytmusic-app-layout { background-color: var(--qf-bg) !important; color: var(--qf-text); font-family: var(--qf-font); }',
            'input, textarea, button { font-family: var(--qf-font); }',
            'input[type="checkbox"], input[type="radio"], input[type="range"], progress { accent-color: var(--qf-cyan); }',
            '.yt-spec-button-shape-next--mono.yt-spec-button-shape-next--filled { background: var(--qf-cyan) !important; color: var(--qf-bg) !important; }',
            '.yt-spec-button-shape-next--tonal { background: var(--qf-chip) !important; color: var(--qf-text) !important; }',
            '.yt-spec-button-shape-next--outline { border-color: var(--qf-hairline) !important; color: var(--qf-text) !important; }',
            '.ytSpecButtonShapeNextFilled.ytSpecButtonShapeNextMono { background: var(--qf-cyan) !important; color: var(--qf-bg) !important; }',
            '.ytSpecButtonShapeNextTonal { background: var(--qf-chip) !important; color: var(--qf-text) !important; }',
            '.ytSpecButtonShapeNextOutline { border-color: var(--qf-border) !important; color: var(--qf-text) !important; background: var(--qf-chip) !important; }',
            '.yt-spec-button-shape-next:active { background-color: var(--qf-pressed); }',
            'tp-yt-paper-dialog, yt-dialog-view-model { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius-large) !important; }',
            'tp-yt-paper-toast { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }',
            // QuietFeed's capsule is the only header row (QF-UNIFIED-HEADER-010). The guide, ⋮, and profile controls
            // are pressed from the capsule; search uses QuietFeed's search, which loads YouTube Music's results.
            'ytmusic-nav-bar, ytmusic-app-layout > #nav-bar-background { display: none !important; }',
            // Content is offset by the bar's height (a variable on the layout); without the bar it is a gap.
            'ytmusic-app-layout { --ytmusic-nav-bar-height: 0px !important; }',
            // The ☰ guide lays its items out under its own header row with the same variable.
            'ytmusic-app-layout tp-yt-app-drawer#guide { --ytmusic-nav-bar-height: 64px !important; }',
            'ytmusic-browse-response .background-gradient { background: var(--qf-bg) !important; }',
            'ytmusic-search-box .search-box { background: var(--qf-panel) !important; border: 1px solid var(--qf-hairline) !important; border-radius: var(--qf-radius-pill) !important; }',
            'ytmusic-search-box input { color: var(--qf-text) !important; caret-color: var(--qf-cyan); }',
            'ytmusic-pivot-bar-renderer { background: var(--qf-bar) !important; border-top: 1px solid var(--qf-hairline); }',
            'ytmusic-pivot-bar-item-renderer { color: var(--qf-text2); }',
            'ytmusic-pivot-bar-item-renderer.iron-selected, ytmusic-pivot-bar-item-renderer[aria-selected="true"] { color: var(--qf-cyan) !important; }',
            'ytmusic-chip-cloud-chip-renderer .gradient-box { background: var(--qf-chip) !important; border: 1px solid var(--qf-border) !important; border-radius: var(--qf-radius-pill) !important; }',
            'ytmusic-chip-cloud-chip-renderer a { background: transparent !important; color: var(--qf-text) !important; }',
            'ytmusic-chip-cloud-chip-renderer[is-selected] .gradient-box, ytmusic-chip-cloud-chip-renderer.iron-selected .gradient-box { background: var(--qf-selected-chip) !important; border-color: var(--qf-selected-chip-edge) !important; box-shadow: inset 0 1px 2px var(--qf-crystal-glint), 0 3px 9px var(--qf-shadow); }',
            'ytmusic-chip-cloud-chip-renderer[is-selected] a, ytmusic-chip-cloud-chip-renderer.iron-selected a, ytmusic-chip-cloud-chip-renderer[is-selected] yt-formatted-string, ytmusic-chip-cloud-chip-renderer.iron-selected yt-formatted-string { color: var(--qf-selected-chip-text) !important; }',
            'ytmusic-two-row-item-renderer, ytmusic-player-queue-item { box-sizing: border-box; background: var(--qf-surface) !important; border-radius: 18px !important; box-shadow: inset 0 0 0 1px var(--qf-border), inset 0 2px 2px var(--qf-crystal-glint), 0 5px 12px var(--qf-shadow) !important; }',
            'ytmusic-two-row-item-renderer #details { padding: 8px 12px 10px; box-sizing: border-box; }',
            // Card subtitles and list secondary text kept YouTube Music's own light grey (built for its dark
            // theme), which was nearly unreadable on the light cards (simulator, 2026-12-27).
            'ytmusic-two-row-item-renderer .subtitle, ytmusic-two-row-item-renderer .subtitle a, ytmusic-two-row-item-renderer .subtitle yt-formatted-string, ytmusic-responsive-list-item-renderer .secondary-flex-columns, ytmusic-responsive-list-item-renderer .secondary-flex-columns a, ytmusic-responsive-list-item-renderer .secondary-flex-columns yt-formatted-string { color: var(--qf-text2) !important; }',
            // The ⋮ row buttons and the signed-out tastebuilder line are hard-coded #aaa in YouTube Music's
            // stylesheet (`--ytmusic-menu-renderer-overflow-button-color`, `.secondary-text`; live CSS, 2026-12-27).
            'ytmusic-menu-renderer { --ytmusic-menu-renderer-overflow-button-color: var(--qf-text2) !important; }',
            'ytmusic-responsive-list-item-renderer .save-to-library-button { color: var(--qf-text2) !important; }',
            // The variable alone left the row ⋮ near-white (simulator, v15); card ⋮ over artwork stay white.
            'ytmusic-responsive-list-item-renderer ytmusic-menu-renderer :is(#button, #button-shape) :is(button, yt-icon, .yt-icon-shape, svg) { color: var(--qf-text2) !important; fill: currentColor !important; }',
            'ytmusic-tastebuilder-shelf-renderer, ytmusic-tastebuilder-shelf-renderer .secondary-text { color: var(--qf-text2) !important; }',
            'ytmusic-two-row-item-renderer img { border-radius: 18px 18px 0 0 !important; }',
            'ytmusic-player-queue-item img { border-radius: 12px !important; }',
            'ytmusic-two-row-item-renderer[aria-busy="true"] { background: var(--qf-panel) !important; }',
            '@media (prefers-reduced-motion: no-preference) { ytmusic-two-row-item-renderer { transition: scale 120ms ease-out; } ytmusic-two-row-item-renderer:active { scale: 0.988; } }',
            'ytmusic-two-row-item-renderer ytmusic-thumbnail-renderer { border-radius: 18px 18px 0 0; border: 0 !important; box-shadow: none !important; }',
            'ytmusic-carousel ytmusic-responsive-list-item-renderer, ytmusic-shelf-renderer ytmusic-responsive-list-item-renderer, ytmusic-item-section-renderer ytmusic-responsive-list-item-renderer { background: var(--qf-surface) !important; border: 1px solid var(--qf-border); border-radius: var(--qf-radius) !important; }',
            // Search result rows sit in a vertical list with its own 16pt leading padding (captured); a matching
            // trailing margin and a gap make them even cards.
            'ytmusic-item-section-renderer ytmusic-responsive-list-item-renderer { margin: 0 16px 8px 0 !important; max-width: calc(100% - 16px) !important; }',
            'ytmusic-carousel-shelf-renderer #previous-items-button, ytmusic-carousel-shelf-renderer #next-items-button { background: var(--qf-chip) !important; border: 1px solid var(--qf-border); border-radius: var(--qf-radius-pill) !important; color: var(--qf-text) !important; }',
            'ytmusic-responsive-list-item-renderer img { border-radius: 8px; }',
            'ytmusic-search-page ytmusic-responsive-list-item-renderer :is(ytmusic-thumbnail-renderer, img) { border-radius: 12px; }',
            'ytmusic-search-page ytmusic-responsive-list-item-renderer :is(ytmusic-thumbnail-renderer, img)[class*="circle"], ytmusic-search-page ytmusic-responsive-list-item-renderer [class*="circle"] img { border-radius: 50%; }',
            'ytmusic-responsive-list-item-renderer:active, ytmusic-two-row-item-renderer:active { background-color: var(--qf-pressed); }',
            // Explore tiles (captured). The edge is an inset shadow, so a genre tile's coloured border stays.
            'ytmusic-navigation-button-renderer button { background: var(--qf-surface) !important; box-shadow: inset 0 0 0 1px var(--qf-border); border-radius: var(--qf-radius) !important; }',
            'ytmusic-guide-renderer { background: var(--qf-raised) !important; }',

            'ytmusic-guide-entry-renderer[active] { background: var(--qf-selected-fill) !important; }',
            'ytmusic-menu-popup-renderer, ytmusic-multi-page-menu-renderer, tp-yt-paper-listbox { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }',
            'ytmusic-player-bar { background: var(--qf-bar) !important; border-top: 1px solid var(--qf-border); box-shadow: 0 -6px 18px var(--qf-shadow); color: var(--qf-text); }',
            'ytmusic-player-bar:not([player-page-open]) { left: 12px !important; right: 12px !important; width: auto !important; bottom: 8px !important; border: 1px solid var(--qf-border) !important; border-radius: 20px !important; overflow: hidden; }',
            'ytmusic-player-bar #progress-bar, ytmusic-player-page #progress-bar { --paper-slider-active-color: var(--qf-feed-accent) !important; --paper-slider-knob-color: var(--qf-feed-accent) !important; --paper-progress-active-color: var(--qf-feed-accent) !important; --paper-slider-container-color: rgba(167, 178, 192, 0.25) !important; }',
            '#progress-bar #primaryProgress, #progress-bar .slider-knob-inner { background-color: var(--qf-feed-accent) !important; border-color: var(--qf-feed-accent) !important; }',
            'ytmusic-player-bar img { border-radius: 8px; }',
            'ytmusic-player-bar .title { color: var(--qf-text) !important; }',
            'ytmusic-player-bar .byline { color: var(--qf-text2) !important; }',
            'ytmusic-player-bar tp-yt-paper-icon-button, ytmusic-player-bar yt-icon-button { color: var(--qf-text) !important; }',
            'ytmusic-player-page { background: var(--qf-bg) !important; }',
            'tp-yt-paper-tab.iron-selected { color: var(--qf-text) !important; }'
        ].join('\\n');
        function inScope(loc) {
            return loc.hostname === 'music.youtube.com';
        }
        function apply() {
            var existing = document.getElementById(STYLE_ID);
            if (!inScope(location)) {
                if (existing && existing.parentNode) existing.parentNode.removeChild(existing);
                return;
            }
            if (existing) {
                if (existing.getAttribute('data-version') !== VERSION) {
                    existing.textContent = CSS;
                    existing.setAttribute('data-version', VERSION);
                }
                return;
            }
            var style = document.createElement('style');
            style.id = STYLE_ID;
            style.setAttribute('data-version', VERSION);
            style.textContent = CSS;
            (document.head || document.documentElement).appendChild(style);
        }
        // One set of listeners per document, however many times the script is evaluated.
        if (!window.__qfYouTubeMusicStyle) {
            window.__qfYouTubeMusicStyle = true;
            ['pushState', 'replaceState'].forEach(function (name) {
                var original = history[name];
                history[name] = function () {
                    var result = original.apply(this, arguments);
                    apply();
                    return result;
                };
            });
            window.addEventListener('popstate', apply);
            document.addEventListener('DOMContentLoaded', apply);
        }
        apply();
    })();
    """

    /// Obsidian Glass tokens for the provider skin, generated from the SwiftUI palette. It defines only
    /// `--qf-*` custom properties, so it changes nothing by itself; the skins above use them.
    static func obsidianTokensSource(reduceTransparency: Bool, increaseContrast: Bool) -> String {
        let css = jsonLiteral(ObsidianGlassWeb.tokenCSS(reduceTransparency: reduceTransparency, increaseContrast: increaseContrast))
        return """
        (function () {
            var ID = 'qf-obsidian-tokens';
            if (document.getElementById(ID)) return;
            var style = document.createElement('style');
            style.id = ID;
            style.textContent = \(css);
            (document.head || document.documentElement).appendChild(style);
        })();
        """
    }

    init(
        platform: Platform,
        dataStoreID: UUID,
        rules: [FilterRule],
        startURL: URL? = nil,
        initialPlaybackPosition: Double? = nil,
        initialPlaybackShouldPlay: Bool = false,
        insights: WeeklyInsightsStore
    ) {
        self.platform = platform
        self.startURL = startURL
        self.playbackPosition = initialPlaybackPosition
        self.playbackWasPlaying = initialPlaybackShouldPlay
        self.restorePlaybackAfterLoad = initialPlaybackPosition != nil
        if let position = initialPlaybackPosition, position.isFinite, position >= 0 {
            initialResume = (position, initialPlaybackShouldPlay)
        }
        self.insights = insights
        self.navGuard = NavigationGuard(platform: platform, rules: rules)
        self.diagnostics = PlaybackDiagnostics(
            platformName: platform.name,
            isOnline: true,
            enabledFilterNames: rules.map(\.title)
        )
        super.init()

        let config = WKWebViewConfiguration()
        #if DEBUG && os(iOS)
        if platform.id == FullscreenFixture.platform.id {
            config.websiteDataStore = .nonPersistent()
            config.preferences.isElementFullscreenEnabled = true
        } else {
            config.websiteDataStore = WKWebsiteDataStore(forIdentifier: dataStoreID)
        }
        #else
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: dataStoreID)
        #endif
        // WKWebView disables the HTML element Fullscreen API by default. YouTube and
        // YouTube Music check this preference before enabling their full-screen control.
        // iPhone/iPad then use WebKit's native controller; Mac is customized below.
        if Self.videoPlatformIDs.contains(platform.id) {
            config.preferences.isElementFullscreenEnabled = true
        }
        #if !os(macOS)
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        #endif
        config.allowsAirPlayForMediaPlayback = true
        // Add the Safari identity only on iPhone and iPad. Appending a mobile Safari token to
        // WebKit's desktop Mac user agent creates a mixed, unsupported identity that YouTube and
        // YouTube Music can reject before rendering.
        if !Self.isRunningOnMac {
            config.applicationNameForUserAgent = "Version/17.0 Mobile/15E148 Safari/604.1"
        }
        config.userContentController.add(WeakMessageHandler(target: self), name: "stillfeed")
        if !Self.isRunningOnMac && !primeUnfilteredComparison {
            config.userContentController.add(WeakMessageHandler(target: self),
                                             contentWorld: Self.presentationWorld, name: "qfPresentation")
        }
        // Network ad blocking (restored): known ad-network requests are blocked before they download.
        // Debug-only A/B isolation: retain the provider player, account and Skip rule.
        var installNetworkRules = true
        #if DEBUG
        if platform.id == "amazon_prime" {
            installNetworkRules = !primeUnfilteredComparison && !Self.primeIsolationEnabled(platformID: platform.id, arguments: ProcessInfo.processInfo.arguments, flag: "-QFPrimeNoNetworkRules")
            print("[QF-PRIME-CONFIG] networkRules=\(installNetworkRules) gestureMediaTypes=\(config.mediaTypesRequiringUserActionForPlayback.rawValue) airPlay=\(config.allowsAirPlayForMediaPlayback)")
            #if !os(macOS)
            print("[QF-PRIME-CONFIG] inline=\(config.allowsInlineMediaPlayback) pip=\(config.allowsPictureInPictureMediaPlayback)")
            #endif
        }
        #endif
        if installNetworkRules { AdBlocker.install(into: config.userContentController) }
        installScripts(rules, into: config.userContentController)

        let view = WKWebView(frame: .zero, configuration: config)
        if Self.videoPlatformIDs.contains(platform.id) {
            #if canImport(UIKit)
            view.underPageBackgroundColor = .black
            #elseif canImport(AppKit)
            view.underPageBackgroundColor = .black
            #endif
        }
        if Self.isRunningOnMac {
            view.customUserAgent = Self.macSafariUserAgent
        }
        view.navigationDelegate = self
        view.uiDelegate = self
        view.allowsBackForwardNavigationGestures = true
        webView = view
        #if DEBUG
        // Lets Safari's Web Inspector (Develop menu) inspect the page in debug builds.
        view.isInspectable = true
        #endif

        #if canImport(UIKit)
        // Pull down at the top of the page to reload, since Reload is out of sight while browsing.
        let refresh = UIRefreshControl()
        refresh.addAction(UIAction { [weak self] _ in self?.reload() }, for: .valueChanged)
        view.scrollView.refreshControl = refresh
        refreshControl = refresh
        #endif

        var obs = [
            view.observe(\.estimatedProgress, options: [.new]) { [weak self] _, change in
                let value = change.newValue ?? 0
                MainActor.assumeIsolated {
                    guard let self, !self.hasShutdown else { return }
                    self.progressChanged(value)
                }
            },
            view.observe(\.url, options: [.new]) { [weak self] _, change in
                let value = change.newValue ?? nil
                MainActor.assumeIsolated {
                    guard let self, !self.hasShutdown else { return }
                    if self.currentURL != value { self.clearAirPlayVideoStatus() }
                    // YouTube can change watch pages without starting a new WKNavigation.
                    // Returning to the old URL must not revive its countdown or restore.
                    if self.currentURL != value, self.platform.id == "youtube" {
                        self.queueCompletion = nil
                        if let request = self.queueNavigation, request.committed, request.page != value {
                            self.cancelQueueFullscreen()
                        }
                    }
                    self.currentURL = value
                    self.noteFacebookProfile(value)
                    self.urlChanged(value)
                }
            },
            view.observe(\.canGoBack, options: [.new]) { [weak self] _, change in
                let value = change.newValue ?? false
                MainActor.assumeIsolated {
                    guard let self, !self.hasShutdown else { return }
                    self.canGoBack = value
                }
            },
            view.observe(\.canGoForward, options: [.new]) { [weak self] _, change in
                let value = change.newValue ?? false
                MainActor.assumeIsolated {
                    guard let self, !self.hasShutdown else { return }
                    self.canGoForward = value
                }
            }
        ]
        #if canImport(UIKit)
        obs.append(view.scrollView.observe(\.contentOffset, options: [.new]) { [weak self] _, change in
            let y = change.newValue?.y ?? 0
            MainActor.assumeIsolated {
                guard let self, !self.hasShutdown else { return }
                self.scrolled(to: y)
            }
        })
        #endif
        if !Self.isRunningOnMac {
            obs.append(view.observe(\.fullscreenState, options: [.new]) { [weak self] _, _ in
                MainActor.assumeIsolated {
                    self?.reconcileFullscreen()
                    self?.refreshFullscreen()
                }
            })
        }
        observations = obs
        #if canImport(UIKit)
        let center = NotificationCenter.default
        notificationObservers.append(center.addObserver(
            forName: AVAudioSession.didBecomeInactiveNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            // QF-247: a deactivation QuietFeed requested itself (voice search, offline audio) gets no
            // resumption recommendation, so latching it blocked background playback and music
            // restoration until relaunch. Only system deactivations are interruptions.
            let deactivation = PlaybackContinuity.deactivation(from: notification)
            MainActor.assumeIsolated {
                guard let self, !self.hasShutdown, deactivation.isInterruption else { return }
                guard !self.systemAudioInterruptionActive else { return }
                self.systemAudioInterruptionActive = true
                self.backgroundGeneration += 1
                self.audioRecoveryGeneration += 1
                guard !self.isParkedForAudioRecovery, self.activeTab == nil else { return }
                if !self.wasPlayingBeforeAudioInterruption && self.playbackWasPlaying {
                    self.wasPlayingBeforeAudioInterruption = true
                    self.interruptedPageURL = self.webView.url
                    self.audioRecoveryGeneration += 1
                }
                self.diagnostics.record(.audioInterrupted)
                self.logPrimeLifecycle("audio-interrupted")
                if self.wasPlayingBeforeAudioInterruption {
                    self.playbackStateHandler?(.interrupted, self.playbackPosition ?? 0, nil)
                }
            }
        })
        notificationObservers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let options = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            MainActor.assumeIsolated {
                guard let self, !self.hasShutdown else { return }
                if type == AVAudioSession.InterruptionType.began.rawValue {
                    guard !self.systemAudioInterruptionActive else { return }
                    self.systemAudioInterruptionActive = true
                    self.backgroundGeneration += 1
                    self.audioRecoveryGeneration += 1
                    guard !self.isParkedForAudioRecovery, self.activeTab == nil else { return }
                    self.wasPlayingBeforeAudioInterruption = self.playbackWasPlaying
                    self.interruptedPageURL = self.playbackWasPlaying ? self.webView.url : nil
                    if self.wasPlayingBeforeAudioInterruption {
                        self.playbackStateHandler?(.interrupted, self.playbackPosition ?? 0, nil)
                    }
                } else if type == AVAudioSession.InterruptionType.ended.rawValue {
                    self.finishAudioInterruption(shouldResume: AVAudioSession.InterruptionOptions(rawValue: options).contains(.shouldResume))
                }
            }
        })
        // An active session means audio is flowing again (the person pressed Play, or the
        // provider resumed). Clear a latch whose resumption notice never arrived, without
        // starting anything, so later interruptions and background playback work again.
        notificationObservers.append(center.addObserver(
            forName: AVAudioSession.didBecomeActiveNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.hasShutdown, self.systemAudioInterruptionActive else { return }
                self.systemAudioInterruptionActive = false
                self.wasPlayingBeforeAudioInterruption = false
                self.interruptedPageURL = nil
                self.diagnostics.record(.staleInterruptionCleared)
            }
        })
        notificationObservers.append(center.addObserver(
            forName: AVAudioSession.resumptionRecommendationNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            MainActor.assumeIsolated { self?.handleAudioResumption(notification) }
        })
        notificationObservers.append(center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let reason = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            MainActor.assumeIsolated {
                guard let self, !self.hasShutdown else { return }
                self.diagnostics.record(.audioRouteChanged)
                // Never continue on the phone speaker after headphones disconnect.
                if reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue {
                    self.pauseForListeningBreak()
                }
            }
        })
        // Each extra tab is a full web view; under memory pressure the ones not on screen go first.
        notificationObservers.append(center.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.hasShutdown else { return }
                self.closeBackgroundTabs()
            }
        })
        #endif
        #if DEBUG && os(iOS)
        if platform.id == FullscreenFixture.platform.id {
            view.loadHTMLString(FullscreenFixture.html, baseURL: platform.baseUrl)
            return
        }
        #endif
        load(startURL ?? platform.baseUrl)
    }

    /// The account whose website data this page uses.
    var dataStoreID: UUID? { webView.configuration.websiteDataStore.identifier }

    private static var isRunningOnMac: Bool {
        #if os(macOS) || targetEnvironment(macCatalyst)
        true
        #elseif canImport(UIKit)
        ProcessInfo.processInfo.isiOSAppOnMac
        #else
        false
        #endif
    }

    /// iPhone YouTube plays fullscreen inside the web view (InWindowFullscreen.js) instead of
    /// AVKit's player, so scrubbing can't drag the player through AVKit's swipe-to-dismiss.
    static func keepsVideoFullscreenInWindow(platformID: String) -> Bool {
        #if os(iOS)
        !isRunningOnMac && UIDevice.current.userInterfaceIdiom == .phone && platformID == "youtube"
        #else
        false
        #endif
    }

    /// Calls one entry point of InWindowFullscreen.js's app API on the current watch page.
    /// iPhone YouTube only; the page answers with a plain value or nothing.
    func inWindowFullscreenCall(_ name: String, argument: Any? = nil) async -> Any? {
        guard Self.keepsVideoFullscreenInWindow(platformID: platform.id), !hasShutdown, activeTab == nil,
              ["enter", "exit", "setFill", "state", "info", "play", "pause", "seekBy", "undoSeek", "configure", "precisionSeek", "selectTrack", "pressAction", "setZoom"].contains(name),
              let url = webView.url, url.scheme == "https", url.host == platform.baseUrl.host else { return nil }
        let script = "const api = window.__quietfeedInWindowFullscreen; return api ? api[name](value) : null;"
        let result = try? await webView.callAsyncJavaScript(
            script, arguments: ["name": name, "value": argument ?? NSNull()], in: nil, contentWorld: .page)
        guard !hasShutdown else { return nil }
        return result
    }

    /// A coherent desktop Safari identity for native Mac, Catalyst, and iPad apps running on Mac.
    private static let macSafariUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 " +
        "(KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    /// Keep official Skip as the default; allow an explicit DEBUG comparison.
    func configurePrimeSkipOnly() {
        guard platform.id == "amazon_prime", !primeUnfilteredComparison else { return }
        syncKnownPrimeFrames()
    }

    /// Platforms whose pages play video: full screen and Picture in Picture.
    static let videoPlatformIDs = PlatformPlaybackCapabilities.streamingVideoIDs.union(["youtube", "youtube_music"])

    func loadHome() {
        guard !hasShutdown else { return }
        load(platform.baseUrl)
    }

    /// Opens `url` in this page, as a new history entry, through the same navigation policy as any load.
    func open(_ url: URL) {
        guard !hasShutdown else { return }
        load(url)
    }

    @ObservationIgnored private var requestedNavigation: WKNavigation?
    @ObservationIgnored private var searchNavigation: WKNavigation?
    private var successfulSearchResponse = false
    private var retryDestination: URL?

    func trackSearchLaunch(_ url: URL) {
        containsSearch = true
        guard let requestedNavigation, retryDestination == url,
              let account = dataStoreID, PlatformSearchHistory(accountID: account).enabled(for: platform.id),
              PlatformSearchRoute.supports(platform.id) else { return }
        searchNavigation = requestedNavigation
        successfulSearchResponse = false
    }

    func dismissPlaybackError() {
        guard state == .playbackError else { return }
        state = .loaded
    }

    func retryPage() {
        failedAttempts = 0
        retryTask?.cancel()
        reload()
    }

    private func load(_ url: URL) {
        cancelQueueFullscreen()
        audioRecoveryGeneration += 1
        interruptedPageURL = nil
        wasPlayingBeforeAudioInterruption = false
        cancelWebsiteSearch()
        cancelProviderSuggestions(restorePage: false)
        retryDestination = url
        searchNavigation = nil
        successfulSearchResponse = false
        recoveryGeneration.invalidate()
        state = .loading(progress: 0)
        requestedNavigation = webView.load(URLRequest(url: url))
        armLoadWatchdog()
    }

    func reload() {
        guard !hasShutdown else { return }
        recoveryGeneration.invalidate()
        state = .loading(progress: 0)
        isImmersive = false
        if let retryDestination {
            let tracking = searchNavigation != nil
            load(retryDestination)
            if tracking { trackSearchLaunch(retryDestination) }
        } else if webView.url == nil {
            loadHome()
        } else {
            webView.reload()
            armLoadWatchdog()
        }
    }

    private func armLoadWatchdog() {
        loadWatchdogTask?.cancel()
        loadWatchdogTask = Task { [weak self] in
            try? await Task.sleep(for: Self.loadTimeout)
            guard !Task.isCancelled, let self, case .loading = self.state else { return }
            self.webView.stopLoading()
            self.diagnostics.record(.loadTimedOut)
            self.endLoadInterval("timed out")
            #if canImport(UIKit)
            self.refreshControl?.endRefreshing()
            #endif
            self.state = .error("This page stopped responding. Reload to try again.")
        }
    }

    private func cancelLoadWatchdog() {
        loadWatchdogTask?.cancel()
        loadWatchdogTask = nil
    }

    /// Immediately silences the page before its SwiftUI container disappears. WebKit processes
    /// can outlive their view briefly, so relying on deallocation alone lets audio continue.
    func shutdown() {
        cancelWebsiteSearch()
        guard !hasShutdown else { return }
        exitPictureInPicture()
        hasShutdown = true
        clearAirPlayVideoStatus()
        logPrimeLifecycle("shutdown")
        cancelAuthCheck()
        setPrimeStall(false)
        if adNoticeActive { adNoticeActive = false }
        endLoadInterval("shutdown")
        clearPrimeFrameState()
        closeAllTabs(recheck: false)
        resetFullscreen()
        retryTask?.cancel()
        retryTask = nil
        recoveryGeneration.invalidate()
        diagnostics.record(.retryStopped)
        cancelLoadWatchdog()
        pictureInPictureCloseTask?.cancel()
        pictureInPictureCloseTask = nil
        scrollSettleTask?.cancel()
        scrollSettleTask = nil
        webView.evaluateJavaScript("""
        document.querySelectorAll('video, audio').forEach(function (media) {
          media.pause();
          media.removeAttribute('autoplay');
        });
        """)
        webView.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        webView.stopLoading()
        webView.navigationDelegate = nil
        webView.uiDelegate = nil
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "stillfeed")
        webView.configuration.userContentController.removeScriptMessageHandler(
            forName: "qfPresentation", contentWorld: Self.presentationWorld)
        observations.forEach { $0.invalidate() }
        observations.removeAll()
        notificationObservers.forEach(NotificationCenter.default.removeObserver)
        notificationObservers.removeAll()
    }

    /// Fixed lifecycle markers only; no URLs, account data or media identifiers.
    private func logPrimeLifecycle(_ event: String) {
        #if DEBUG
        guard platform.id == "amazon_prime" else { return }
        print("[QF-PRIME-ADS] event=lifecycle action=\(event)")
        #endif
    }

    #if canImport(UIKit)
    private func handleAudioResumption(_ notification: Notification) {
        guard let context = notification.userInfo?[AVAudioSession.resumptionContextKey] as? AVAudioSession.ResumptionContext else { return }
        finishAudioInterruption(shouldResume: context.recommendation == .shouldResume)
    }

    private func finishAudioInterruption(shouldResume: Bool) {
        guard !hasShutdown, systemAudioInterruptionActive else { return }
        systemAudioInterruptionActive = false
        diagnostics.record(.audioInterruptionEnded)
        logPrimeLifecycle("audio-interruption-ended")
        guard wasPlayingBeforeAudioInterruption else { return }
        wasPlayingBeforeAudioInterruption = false
        let interruptedURL = interruptedPageURL
        interruptedPageURL = nil
        let decision = PlaybackContinuity.decision(
            wasPlaying: true,
            systemRecommendsResume: shouldResume,
            enabled: PlaybackContinuity.resumesAfterInterruptions(),
            providerSupportsResume: PlaybackContinuity.supportsInterruptionResume(platform.id),
            samePage: interruptedURL != nil && webView.url == interruptedURL,
            parkedOrTabOpen: isParkedForAudioRecovery || activeTab != nil)
        guard decision == .resume, let interruptedURL else {
            diagnostics.record(.resumeBlocked)
            // Keep the session (page, position, queue) and show Paused: one tap on Play resumes.
            // Other providers own their transport, so their own status events stay authoritative.
            if decision == .stayPaused(.systemSaidDoNotResume) || decision == .stayPaused(.disabledInSettings) {
                playbackStateHandler?(.paused, playbackPosition ?? 0, nil)
            }
            return
        }
        diagnostics.record(.resumeRequested)
        resumeAfterInterruption(at: interruptedURL, generation: audioRecoveryGeneration)
    }

    /// Bounded, verified resume of the one player that was playing (QF-247). A deliberate pause,
    /// a new interruption, navigation, parking or a tab bumps `audioRecoveryGeneration` or changes
    /// the page, which ends the attempts. The current element continues from its own position, so
    /// nothing reloads or restarts; on failure the session stays intact for one-tap resume.
    private func resumeAfterInterruption(at interruptedURL: URL, generation: Int) {
        Task { @MainActor [weak self] in
            let recoveryID = UUID().uuidString
            for (attempt, delay) in PlaybackContinuity.resumeAttemptDelays.enumerated() {
                if delay > .zero {
                    do { try await Task.sleep(for: delay) } catch { return }
                }
                guard let self, !self.hasShutdown, !self.isParkedForAudioRecovery,
                      self.audioRecoveryGeneration == generation, !self.systemAudioInterruptionActive,
                      self.webView.url == interruptedURL, self.activeTab == nil else { return }
                // In the background, play() can be refused until the session is active again.
                // Ask once, only after a rejected attempt, never repeatedly.
                #if canImport(AVFAudio) && !os(macOS)
                if attempt == 1, !self.isApplicationActive {
                    AVAudioSession.sharedInstance().activate { _, _ in }
                }
                #endif
                let raw = try? await self.webView.callAsyncJavaScript(Self.interruptionResumeScript,
                    arguments: ["recoveryID": recoveryID, "attempt": attempt,
                                "hasRetry": attempt + 1 < PlaybackContinuity.resumeAttemptDelays.count],
                    in: nil, contentWorld: .page)
                // A tab can open while the page-side play promise is pending. Treat that
                // handoff as superseded just like navigation or parking; the replacement
                // page must own its own transport rather than inheriting a late success.
                guard !self.hasShutdown, !self.isParkedForAudioRecovery,
                      self.audioRecoveryGeneration == generation, self.activeTab == nil,
                      !self.systemAudioInterruptionActive, self.webView.url == interruptedURL else { return }
                let result = PlaybackContinuity.AttemptResult(scriptResult: raw)
                guard result != .superseded else { return }
                guard result != .pending else { return }
                if result == .playing {
                    self.diagnostics.record(.resumeSucceeded)
                    return
                }
                guard result.shouldRetry else { break }
            }
            guard let self, !self.hasShutdown, !self.isParkedForAudioRecovery,
                  self.audioRecoveryGeneration == generation, self.activeTab == nil,
                  !self.systemAudioInterruptionActive, self.webView.url == interruptedURL else { return }
            self.diagnostics.record(.resumeFailed)
            self.playbackStateHandler?(.paused, self.playbackPosition ?? 0, nil)
        }
    }

    /// One resume attempt. Never guesses between competing players or restarts an ended resource;
    /// "playing" is reported only after the element actually left the paused state.
    static let interruptionResumeScript = BundledScript.source("InterruptionResume")
    #endif

    /// A deliberate pause must invalidate both pending resume paths. WebKit's
    /// pause covers embedded players without needing access to their frames.
    func pauseForListeningBreak() {
        guard !hasShutdown else { return }
        queueCompletion = nil
        cancelQueueFullscreen()
        initialResume?.play = false
        backgroundGeneration += 1
        audioRecoveryGeneration += 1
        interruptedPageURL = nil
        wasPlayingBeforeAudioInterruption = false
        playbackWasPlaying = false
        webView.evaluateJavaScript("delete window.__quietfeedParkedMusic")
        webView.pauseAllMediaPlayback(completionHandler: nil)
        for tab in tabs { tab.webView.pauseAllMediaPlayback(completionHandler: nil) }
    }

    /// Closing keeps the page for an instant reopen: playback stops as it would on close, but
    /// the page stays loaded in the background.
    func park(preserveMusicIntent: Bool = false) {
        cancelQueueFullscreen()
        guard !hasShutdown else { return }
        cancelWebsiteSearch()
        if platform.id == "youtube" || platform.id == "youtube_music" {
            webView.evaluateJavaScript("window.__quietFeedEndSearch?.()")
        }
        exitPictureInPicture()
        logPrimeLifecycle("park")
        isParkedForAudioRecovery = true
        audioRecoveryGeneration += 1
        interruptedPageURL = nil
        wasPlayingBeforeAudioInterruption = false
        backgroundGeneration += 1
        resetFullscreen()
        let parkGeneration = audioRecoveryGeneration
        webView.evaluateJavaScript("""
        (() => {
            delete window.__quietfeedParkedMusic;
            const media = Array.from(document.querySelectorAll('video, audio'));
            const playing = media.filter(m => !m.paused && !m.ended && !m.error &&
                !m.muted && m.volume > 0 && m.currentSrc &&
                !m.closest('[hidden],[inert],[aria-hidden="true"],.ad-showing,.ad-interrupting,[data-preview="true"]'));
            if (\(preserveMusicIntent ? "true" : "false") && playing.length === 1) {
                const element = playing[0];
                const snapshot = {element, source: element.currentSrc, url: location.href};
                window.__quietfeedParkedMusic = snapshot;
                for (const event of ['loadstart', 'emptied', 'ended']) {
                    element.addEventListener(event, () => {
                        if (window.__quietfeedParkedMusic === snapshot) delete window.__quietfeedParkedMusic;
                    }, {once: true});
                }
            }
            media.forEach(m => m.pause());
        })();
        """) { [weak self] _, _ in
            guard let self, !self.hasShutdown, self.isParkedForAudioRecovery else { return }
            if self.audioRecoveryGeneration != parkGeneration {
                self.webView.evaluateJavaScript("delete window.__quietfeedParkedMusic")
            }
            self.webView.setAllMediaPlaybackSuspended(true, completionHandler: nil)
        }
    }

    /// Reopening a parked page lets it play again; nothing starts by itself.
    func unpark(resumeMusic: Bool = false) {
        guard !hasShutdown else { return }
        logPrimeLifecycle("unpark")
        isParkedForAudioRecovery = false
        isApplicationActive = true
        reconcileFullscreen()
        refreshFullscreen()
        backgroundGeneration += 1
        resetPictureInPicture()
        let generation = audioRecoveryGeneration
        webView.setAllMediaPlaybackSuspended(false) { [weak self] in
            guard let self, !self.hasShutdown, !self.isParkedForAudioRecovery,
                  self.audioRecoveryGeneration == generation else { return }
            let allowedToResume = resumeMusic && !self.systemAudioInterruptionActive
            self.webView.evaluateJavaScript("""
                (() => {
                    const saved = window.__quietfeedParkedMusic;
                    delete window.__quietfeedParkedMusic;
                    if (!\(allowedToResume ? "true" : "false") || !saved) return;
                    const m = saved.element;
                    if (!m.isConnected || m.currentSrc !== saved.source || location.href !== saved.url ||
                        m.ended || m.error || m.muted || m.volume <= 0) return;
                    if (m.paused) m.play().catch(() => {});
                })();
                """)
        }
    }

    func goBack() {
        cancelProviderSuggestions(restorePage: false)
        cancelWebsiteSearch()
        if webView.canGoBack { webView.goBack() } else { loadHome() }
    }

    /// Leaves Facebook Reels for the screen the person came from (Facebook restores its scroll position there),
    /// skipping any per-reel history entries; with no earlier Facebook screen, opens Facebook Home. The Reels
    /// coordinator pauses the reel as the route changes, so no audio carries over.
    func leaveFacebookReels() {
        cancelProviderSuggestions(restorePage: false)
        cancelWebsiteSearch()
        let back = webView.backForwardList.backList
        if let index = FacebookReels.exitIndex(in: back.map(\.url)) {
            webView.go(to: back[index])
        } else {
            loadHome()
        }
    }

    func goForward() {
        guard webView.canGoForward else { return }
        cancelProviderSuggestions(restorePage: false)
        cancelWebsiteSearch()
        webView.goForward()
    }

    /// Reveals the native browser toolbar without changing the website's scroll position.
    func revealBrowserControls() {
        scrollRun = 0
        isImmersive = false
    }

    /// Whether the page is a music player with next and previous songs.
    /// Only the selected provider's main document can operate its own player.
    enum PlayerAction: String {
        case inspect, previous, toggle, next, seek, speed, queue, lyrics, library, playlists, stations
    }

    struct MusicState: Decodable {
        let title: String
        let artist: String
        let artwork: String
        let playing: Bool
        let position: Double
        let duration: Double
        let seekable: Bool
        let previous: Bool
        let next: Bool
        let token: String

        var coverURL: URL? {
            guard let url = URL(string: artwork), url.scheme == "https", url.user == nil,
                  url.password == nil, let host = url.host?.lowercased(),
                  ["ytimg.com", "googleusercontent.com", "scdn.co", "spotifycdn.com",
                   "images-na.ssl-images-amazon.com", "m.media-amazon.com", "p-cdn.com"]
                    .contains(where: { host == $0 || host.hasSuffix("." + $0) }) else { return nil }
            return url
        }
    }

    func playerAction(_ action: PlayerAction, value: Double = 0, token: String = "") async -> String? {
        guard !Task.isCancelled, !hasShutdown, activeTab == nil, value.isFinite,
              platform.id == "youtube" || PlatformPlaybackCapabilities.musicDockIDs.contains(platform.id),
              let url = webView.url, url.scheme == "https", url.host == platform.baseUrl.host else { return nil }
        if action == .toggle || action == .next || action == .previous {
            audioRecoveryGeneration += 1
            wasPlayingBeforeAudioInterruption = false
            interruptedPageURL = nil
        }
        let result = try? await webView.callAsyncJavaScript(Self.playerActionScript,
            arguments: ["service": platform.id, "action": action.rawValue, "value": value, "token": token],
            in: nil, contentWorld: .page)
        guard !Task.isCancelled, !hasShutdown, activeTab == nil else { return nil }
        return result as? String
    }

    func musicState() async -> MusicState? {
        guard let json = await playerAction(.inspect), json.utf8.count < 16384 else { return nil }
        guard let state = try? JSONDecoder().decode(MusicState.self, from: Data(json.utf8)),
              (0...604800).contains(state.position), (0...604800).contains(state.duration) else { return nil }
        return state
    }

    // Native iPhone playback and the HTML Fullscreen API can overlap. Keep
    // chrome hidden until both have left fullscreen, regardless of event order.
    static let youtubePresentationSource = BundledScript.source("YoutubePresentation")

    static let playerActionScript = closedDialogSource + "\n" + BundledScript.source("PlayerAction")

    var hasTrackControls: Bool { TrackButtons.forPlatform(platform.id) != nil }

    /// The mini player's Next and Previous buttons; the same actions as the lock screen's.
    func nextTrack() { runTrackAction("nexttrack") }
    func previousTrack() { runTrackAction("previoustrack") }

    private func runTrackAction(_ action: String) {
        webView.evaluateJavaScript("window.__quietfeedTrack && window.__quietfeedTrack('\(action)');")
    }

    /// Clicks one item in YouTube Music's own ⋮ menu by its visible label (QF-HEADER-010). The label comes
    /// from a fixed list in the app, never from user input. Only the click is made: no link target, text
    /// or account data is read back or logged. Returns nothing; a missing control simply does nothing.
    static let youTubePlaylistPanelScript = BundledScript.source("YouTubePlaylistPanel")

    /// Collapses YouTube's playlist panel if it opened expanded over the landscape watch page's player,
    /// using YouTube's own Hide button. Only on YouTube watch pages; the page's own choice is kept after that.
    func collapseYouTubePlaylistPanel() async {
        guard PlatformTabs.isYouTubeWatchPage(platformID: platform.id, url: webView.url) else { return }
        _ = try? await webView.callAsyncJavaScript(Self.youTubePlaylistPanelScript, arguments: [:],
                                                   in: nil, contentWorld: .page)
    }

    func clickProviderMenuItem(labelled label: String) {
        guard platform.id == "youtube_music", ["Settings"].contains(label) else { return }
        let encoded = (try? JSONEncoder().encode(label)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
        webView.evaluateJavaScript("""
        (function (wanted) {
          var button = document.querySelector('ytmusic-nav-bar #menu-button');
          if (!button) return;
          button.click();
          // The menu renders on the next frame; the item is looked up once it is there.
          setTimeout(function () {
            var items = document.querySelectorAll('ytmusic-popup-container a[role="link"]');
            for (var i = 0; i < items.length; i++) {
              var label = items[i].querySelector('yt-formatted-string#label');
              if (label && label.textContent.trim() === wanted) { items[i].click(); return; }
            }
          }, 150);
        })(\(encoded));
        """)
    }

    /// Presses one of the provider's own header controls (QF-UNIFIED-HEADER-010). The provider's top bar is
    /// hidden under QuietFeed's capsule, but its controls still respond to a click, and the menus they open
    /// (sheets, the guide drawer, the account menu) are the provider's own. Selectors are fixed in the app
    /// (captured on the simulator, 2026-12-08); nothing is read back or logged.
    func pressProviderHeaderControl(_ control: ProviderHeaderControl) {
        let selectors: [String]
        switch (platform.id, control) {
        case ("youtube", .menu), ("youtube", .profile):
            // The last control in the bar's row that is not Search: ⋮ signed out, the avatar signed in.
            // Signed out on Home there is no ⋮, only the (hidden) Sign in pill, which is used then.
            selectors = [".mobile-topbar-header-content ytm-topbar-menu-button-renderer button",
                         ".mobile-topbar-header-content > button:not([aria-label*=\"earch\"])",
                         ".mobile-topbar-header-sign-in-button button", ".mobile-topbar-header-sign-in-button a",
                         ".mobile-topbar-header-sign-in-button"]
        case ("youtube_music", .menu):
            selectors = ["ytmusic-nav-bar #guide-button button", "ytmusic-nav-bar #guide-button"]
        case ("youtube_music", .moreMenu):
            selectors = ["ytmusic-nav-bar #menu-button button", "ytmusic-nav-bar #menu-button"]
        case ("youtube_music", .profile):
            // Signed out the bar keeps an inert settings button too, so Sign in is tried first.
            selectors = ["ytmusic-nav-bar a.sign-in-link",
                         "ytmusic-nav-bar ytmusic-settings-button button",
                         "ytmusic-nav-bar ytmusic-settings-button tp-yt-paper-icon-button",
                         "ytmusic-nav-bar ytmusic-settings-button"]
        case ("reddit", .menu):
            webView.evaluateJavaScript("window.__quietfeedRedditHeader?.press('menu')")
            return
        case ("instagram", .accountMenu), ("instagram", .create), ("instagram", .activity):
            webView.evaluateJavaScript("window.__quietfeedInstagramHeader?.press('\(control.rawValue)')")
            return
        default:
            return
        }
        guard let data = try? JSONEncoder().encode(selectors), let list = String(data: data, encoding: .utf8) else { return }
        webView.evaluateJavaScript("""
        (function (selectors) {
          for (var i = 0; i < selectors.length; i++) {
            var found = document.querySelectorAll(selectors[i]);
            if (found.length) { found[found.length - 1].click(); return; }
          }
        })(\(list));
        """)
    }

    /// Opens one row of YouTube Music's Settings sheet: the ⋮ menu, then Settings, then the row (QF-HEADER-011).
    /// Only fixed labels from the app reach this, and nothing is read back or logged.
    func openProviderSettingsRow(labelled label: String) {
        guard platform.id == "youtube_music", ["Language & location", "General"].contains(label) else { return }
        let encoded = (try? JSONEncoder().encode(label)).flatMap { String(data: $0, encoding: .utf8) } ?? "\"\""
        webView.evaluateJavaScript("""
        (function (wanted) {
          var menu = document.querySelector('ytmusic-nav-bar #menu-button');
          if (!menu) return;
          menu.click();
          setTimeout(function () {
            var items = document.querySelectorAll('ytmusic-popup-container a[role="link"]');
            for (var i = 0; i < items.length; i++) {
              var label = items[i].querySelector('yt-formatted-string#label');
              if (label && label.textContent.trim() === 'Settings') { items[i].click(); break; }
            }
          }, 150);
          setTimeout(function () {
            // The Settings sheet is not always inside the popup container, so every leaf is checked.
            var rows = document.querySelectorAll('*');
            for (var j = 0; j < rows.length; j++) {
              if (rows[j].children.length === 0 && rows[j].textContent.trim() === wanted) {
                var row = rows[j].closest('a, tp-yt-paper-item, button, [role="link"], [role="button"]') || rows[j];
                row.click();
                return;
              }
            }
          }, 1200);
        })(\(encoded));
        """)
    }

    /// Never fall back to the first video. It could be a different episode or a preview.
    func checkMiniVideo(toggle: Bool = false, skipSeconds: Int = 0) async -> Bool {
        guard skipSeconds == 0 || (platform.id == "youtube" && !toggle &&
              (skipSeconds == -10 || skipSeconds == 10)) else { return false }
        guard !hasShutdown, !Task.isCancelled, activeTab == nil, !isVideoFullscreen,
              !isPictureInPictureActive, let url = webView.url else { return false }
        let result = try? await webView.callAsyncJavaScript(Self.miniVideoStatusScript,
            arguments: ["toggle": toggle, "skipSeconds": skipSeconds], in: nil, contentWorld: .page)
        return !Task.isCancelled && !hasShutdown && activeTab == nil && !isVideoFullscreen &&
            !isPictureInPictureActive && webView.url == url && result as? Bool == true
    }

    static let miniVideoStatusScript = closedDialogSource + "\n" + BundledScript.source("MiniVideoStatus")

    /// Shows only the active video inside this same WebView while the in-app mini-player is
    /// visible. Removing the class restores the page and scroll position without navigating,
    /// reloading, or creating another media element.
    func setMiniPlayerMode(_ enabled: Bool, completion: ((Bool) -> Void)? = nil) {
        let streaming = PlatformPlaybackCapabilities.streamingVideoIDs.contains(platform.id)
        let pageURL = webView.url
        if enabled {
            guard !hasShutdown, activeTab == nil, !isVideoFullscreen, !isPictureInPictureActive,
                  let url = pageURL, let link = WatchLaterLinkValidator.validate(url, platforms: [platform]),
                  link.hasStableContentID || Self.isLiveChannel(platformID: platform.id, url: url) else {
                completion?(false)
                return
            }
        }
        webView.evaluateJavaScript("""
        (function () {
          \(Self.closedDialogSource)
          var selectedVideo = null;
          if (\(enabled ? "true" : "false")) {
            var streaming = \(streaming ? "true" : "false");
            if (document.fullscreenElement || document.pictureInPictureElement ||
                shownModal()) return false;
            var videos = Array.from(document.querySelectorAll('video'));
            // WebKit may report the video's presentation before the document catches up.
            if (videos.some(video => video.webkitDisplayingFullscreen ||
                ['fullscreen','picture-in-picture'].includes(video.webkitPresentationMode))) return false;
            // Rank just the visible portion. A muted preview below the fold must
            // not replace the movie the viewer is watching.
            var best = -1;
            videos.forEach(function (video) {
              if (video.ended || video.error || video.readyState < 2 || !video.videoWidth ||
                  video.closest('[hidden],[inert],[aria-hidden="true"]')) return;
              if (!renderedMedia(video)) return;
              var b = video.getBoundingClientRect();
              var w = Math.min(innerWidth, b.right) - Math.max(0, b.left);
              var h = Math.min(innerHeight, b.bottom) - Math.max(0, b.top);
              if (w <= 0 || h <= 0) return;
              if (streaming && (video.loop ||
                  video.closest('[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting') ||
                  (video.paused && !(video.currentTime > 0)) ||
                  w < Math.min(160, innerWidth * 0.65) || h < Math.min(90, innerHeight * 0.65))) return;
              var audible = !video.muted && video.volume > 0;
              var score = (video.paused ? 0 : audible ? 4 : 2) + w * h / (innerWidth * innerHeight);
              if (score > best) { selectedVideo = video; best = score; }
            });
            if (!selectedVideo) return false;
          }
          var styleID = 'quietfeed-mini-player-style';
          var style = document.querySelector('style#quietfeed-mini-player-style[data-quietfeed-owned]');
          if (!style && \(enabled ? "true" : "false")) {
            style = document.createElement('style');
            style.id = styleID;
            style.setAttribute('data-quietfeed-owned', '');
            style.textContent = `
              html.quietfeed-mini-player,
              html.quietfeed-mini-player body {
                overflow: hidden !important;
                background: #000 !important;
              }
              html.quietfeed-mini-player body > * {
                visibility: hidden !important;
              }
              html.quietfeed-mini-player .quietfeed-mini-player-path {
                visibility: visible !important;
                overflow: visible !important;
                clip: auto !important;
                clip-path: none !important;
                transform: none !important;
              }
              html.quietfeed-mini-player video.quietfeed-mini-player-video {
                visibility: visible !important;
                position: fixed !important;
                inset: 0 !important;
                width: 100vw !important;
                height: 100vh !important;
                max-width: none !important;
                max-height: none !important;
                object-fit: contain !important;
                background: #000 !important;
                z-index: 2147483647 !important;
              }
            `;
            (document.head || document.documentElement).appendChild(style);
          }
          document.querySelectorAll('.quietfeed-mini-player-path').forEach(function (element) {
            element.classList.remove('quietfeed-mini-player-path');
          });
          document.querySelectorAll('.quietfeed-mini-player-video').forEach(function (element) {
            element.classList.remove('quietfeed-mini-player-video');
          });
          // A provider may reload an episode on the same element and source URL.
          // Retire its pin until the user explicitly minimizes the current media again.
          window.__quietFeedMiniVideo?.listeners?.abort();
          if (\(enabled ? "true" : "false")) {
            var listeners = new AbortController();
            var pin = {element: new WeakRef(selectedVideo), streaming, url: location.href,
              source: selectedVideo.currentSrc, invalidated: false, listeners};
            window.__quietFeedMiniVideo = pin;
            ['loadstart', 'emptied'].forEach(function (name) {
              selectedVideo.addEventListener(name, function () {
                if (window.__quietFeedMiniVideo === pin) pin.invalidated = true;
              }, {signal: listeners.signal});
            });
            if (!document.documentElement.classList.contains('quietfeed-mini-player')) {
              // Remember dialogs the site had already hidden before mini mode hides everything.
              window.__quietFeedMiniClosedModals = new WeakMap();
              document.querySelectorAll('dialog[open],[aria-modal="true"]').forEach(function (m) {
                if (getComputedStyle(m).visibility === 'hidden')
                  window.__quietFeedMiniClosedModals.set(m, m.className + '|' + (m.getAttribute('style') || ''));
              });
            }
            selectedVideo.classList.add('quietfeed-mini-player-video');
            for (var element = selectedVideo.parentElement; element && element !== document.body; element = element.parentElement) {
              element.classList.add('quietfeed-mini-player-path');
            }
          } else {
            delete window.__quietFeedMiniVideo;
            delete window.__quietFeedMiniClosedModals;
            if (style) style.remove();
          }
          document.documentElement.classList.toggle('quietfeed-mini-player', \(enabled ? "true" : "false"));
          return true;
        })();
        """) { [weak self] result, _ in
            Task { @MainActor in
                guard let self else { completion?(false); return }
                if enabled && (self.webView.url != pageURL || self.activeTab != nil || self.hasShutdown) {
                    if !self.hasShutdown { self.setMiniPlayerMode(false) }
                    completion?(false)
                } else {
                    completion?(result as? Bool == true)
                }
            }
        }
    }

    /// Live channels may lack a resumable media ID. Never persist the channel as a video.
    static func isLiveChannel(platformID: String, url: URL) -> Bool {
        guard platformID == "twitch", url.scheme == "https",
              ["www.twitch.tv", "twitch.tv", "m.twitch.tv"].contains(url.host ?? ""),
              url.pathComponents.count == 2, let channel = url.pathComponents.last?.lowercased(),
              !["directory", "search", "settings", "downloads", "subscriptions", "inventory",
                "login", "signup", "videos", "browse", "wallet", "turbo", "friends"].contains(channel)
        else { return false }
        return channel.range(of: "^[a-z0-9_]{1,25}$", options: .regularExpression) != nil
    }

    /// Reads the title and URL together from the page, then validates that they describe the
    /// same canonical video that is still visible. This avoids saving a title left over from a
    /// previous single-page navigation.
    func currentSavedVideoMetadata(platforms: [Platform]) async -> (ValidatedWatchLaterLink, String)? {
        guard let currentURL = webView.url,
              let currentLink = WatchLaterLinkValidator.validate(currentURL, platforms: platforms) else { return nil }
        let value = try? await webView.callAsyncJavaScript("""
        return {
          url: window.location.href,
          title: document.querySelector('meta[property="og:title"]')?.content || document.title || ''
        };
        """, arguments: [:], in: nil, contentWorld: .page)
        guard !Task.isCancelled, !hasShutdown, activeTab == nil, webView.url == currentURL,
              let values = value as? [String: Any],
              let pageURLString = values["url"] as? String,
              let pageURL = URL(string: pageURLString),
              let pageLink = WatchLaterLinkValidator.validate(pageURL, platforms: platforms),
              pageLink.canonicalKey == currentLink.canonicalKey else { return nil }
        let platformName = platforms.first(where: { $0.id == pageLink.platformID })?.name ?? platform.name
        let title = SavedVideoTitle.pageTitle(values["title"] as? String, platformName: platformName)
            ?? SavedVideoTitle.fallback(platformName: platformName)
        return (pageLink, title)
    }

    struct QueueCard: Identifiable {
        let id: String
        let title: String
        let url: URL
        var channel = ""
        var duration = ""
        var creator: YouTubeCreator?

        static func validID(_ value: String) -> Bool {
            value.utf8.count == 11 && value.utf8.allSatisfy {
                (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45 || $0 == 95
            }
        }
    }

    func openQueuedVideo(_ url: URL, restoreFullscreen: Bool) {
        guard !hasShutdown else { return }
        open(url)
        if restoreFullscreen, let navigation = requestedNavigation,
           Self.keepsVideoFullscreenInWindow(platformID: platform.id) {
            queueNavigation = (navigation, url, QueueFullscreenWindow(), false)
        }
    }

    func cancelQueueFullscreen() {
        queueNavigation = nil
        queuedFullscreenPage = nil
    }

    func restoreQueueFullscreen(_ page: URL) async {
        guard queuedFullscreenPage == page else { return }
        let request = queueNavigation
        cancelQueueFullscreen()
        guard let request, request.committed, request.window.isOpen(),
              request.page == page, webView.url == page, !isVideoFullscreen,
              !hasShutdown, !isParkedForAudioRecovery, isApplicationActive, !systemAudioInterruptionActive,
              activeTab == nil, !isPictureInPictureActive, !Task.isCancelled else { return }
        _ = try? await webView.callAsyncJavaScript(
            "return window.__quietfeedRestoreQueueFullscreen?.(page) === true;",
            arguments: ["page": page.absoluteString], in: nil, contentWorld: .page)
    }

    func replayEndedYouTubeVideo(_ token: String, page: URL) async -> Bool {
        guard platform.id == "youtube", queueCompletion == token, webView.url == page,
              !hasShutdown, !isParkedForAudioRecovery, isApplicationActive, !systemAudioInterruptionActive,
              activeTab == nil, (!isVideoFullscreen || Self.keepsVideoFullscreenInWindow(platformID: platform.id)), !isPictureInPictureActive, !Task.isCancelled else { return false }
        let result = try? await webView.callAsyncJavaScript(
            "return await window.__quietfeedReplayEnded?.(token);",
            arguments: ["token": token], in: nil, contentWorld: .page)
        return result as? Bool == true
    }

    func canAdvanceYouTubeQueue(_ token: String, page: URL) async -> Bool {
        func stillCurrent() -> Bool {
            platform.id == "youtube" && queueCompletion == token && webView.url == page &&
            !hasShutdown && !isParkedForAudioRecovery && isApplicationActive && !systemAudioInterruptionActive &&
            activeTab == nil && (!isVideoFullscreen || Self.keepsVideoFullscreenInWindow(platformID: platform.id)) && !isPictureInPictureActive && !Task.isCancelled
        }
        guard stillCurrent() else { return false }
        let ready = try? await webView.callAsyncJavaScript(
            "return window.__quietfeedQueueReady?.(token) === true;",
            arguments: ["token": token], in: nil, contentWorld: .page)
        return stillCurrent() && ready as? Bool == true
    }

    func youtubeDiscussion(page: URL, reveal: Bool) async -> String? {
        func current() -> Bool {
            !Task.isCancelled && !hasShutdown && activeTab == nil && platform.id == "youtube" &&
            currentURL == page && webView.url == page && isApplicationActive &&
            !isVideoFullscreen && !isPictureInPictureActive
        }
        guard current(), let target = YouTubeShareTarget(page) else { return nil }
        let result = try? await webView.callAsyncJavaScript(BundledScript.source("YouTubeComments"),
            arguments: ["videoID": target.videoID, "reveal": reveal], in: nil, contentWorld: .defaultClient)
        guard current() else { return nil }
        if reveal { return (result as? Bool) == true ? "ok" : nil }
        return result as? String
    }

    var youtubeResultsPage: URL? {
        guard platform.id == "youtube", activeTab == nil, !hasShutdown, let page = currentURL,
              page.scheme == "https", page.host == "m.youtube.com", page.path == "/results",
              let parts = URLComponents(url: page, resolvingAgainstBaseURL: false),
              let queries = parts.queryItems?.filter({ $0.name == "search_query" }),
              queries.count == 1, queries.first?.value?.isEmpty == false else { return nil }
        return page
    }

    func youtubeSearchResults(page: URL, includeShorts: Bool) async -> [YouTubeResult] {
        guard !Task.isCancelled, youtubeResultsPage == page, webView.url == page else { return [] }
        let result = try? await webView.callAsyncJavaScript(
            Self.closedDialogSource + "\n" + BundledScript.source("YouTubeSearchResults"),
            arguments: ["includeShorts": includeShorts], in: nil, contentWorld: .defaultClient)
        guard !Task.isCancelled, youtubeResultsPage == page, webView.url == page,
              let rows = result as? [[String: Any]], rows.count <= 100 else { return [] }
        var seen = Set<String>()
        return rows.compactMap { fields in
            guard let data = try? JSONSerialization.data(withJSONObject: fields),
                  let row = try? JSONDecoder().decode(YouTubeResult.self, from: data),
                  row.url != nil, includeShorts || row.kind != .short,
                  !row.title.isEmpty, row.title.count <= 180, row.creator.count <= 80,
                  (0...604800).contains(row.seconds ?? 0), seen.insert(row.id).inserted else { return nil }
            return row
        }
    }

    func youtubeCreators() async -> [YouTubeCreator] {
        guard platform.id == "youtube", !hasShutdown, activeTab == nil, let page = webView.url else { return [] }
        let result = try? await webView.callAsyncJavaScript(BundledScript.source("YouTubeQueueCards"),
            arguments: ["creatorsOnly": true], in: nil, contentWorld: .defaultClient)
        guard !Task.isCancelled, !hasShutdown, activeTab == nil, webView.url == page,
              let rows = result as? [[String: String]] else { return [] }
        var seen = Set<String>()
        return rows.prefix(14).compactMap { row in
            guard let path = row["path"], let name = row["name"] else { return nil }
            let creator = YouTubeCreator(path: path, name: String(name.prefix(80)))
            guard creator.url() != nil, seen.insert(creator.id).inserted else { return nil }
            return creator
        }
    }

    func youtubeQueueCards() async -> [QueueCard] {
        guard platform.id == "youtube", !hasShutdown, activeTab == nil, let page = webView.url else { return [] }
        let result = try? await webView.callAsyncJavaScript(BundledScript.source("YouTubeQueueCards"),
            arguments: [:], in: nil, contentWorld: .defaultClient)
        guard !Task.isCancelled, !hasShutdown, activeTab == nil, webView.url == page,
              let rows = result as? [[String: String]] else { return [] }
        return rows.prefix(12).compactMap { row in
            guard let id = row["id"], QueueCard.validID(id),
                  let url = URL(string: "https://m.youtube.com/watch?v=\(id)"),
                  let link = WatchLaterLinkValidator.validate(url, platforms: [platform]), link.hasStableContentID,
                  let title = SavedVideoTitle.pageTitle(row["title"], platformName: platform.name) else { return nil }
            let creator = row["creator"].map { YouTubeCreator(path: $0, name: row["channel"] ?? $0) }
            return QueueCard(id: link.canonicalKey, title: title, url: link.url,
                             channel: row["channel"] ?? "", duration: row["duration"] ?? "",
                             creator: creator?.url() == nil ? nil : creator)
        }
    }

    func setPlaybackProgressHandler(_ handler: @escaping (URL, Double, Bool, MediaMetadata?, String?) -> Void) {
        playbackProgressHandler = handler
    }

    func setPlaybackStateHandler(_ handler: @escaping (PlaybackPhase, Double, Double?) -> Void) {
        playbackStateHandler = handler
    }

    /// Reports only coarse media state and playback time. It deliberately sends no URL, title,
    /// account, or media metadata to the native app.
    // The document-start script runs in the page world. Keep shared helpers private.
    private static let playbackStatusSource = "(() => {\n" + closedDialogSource + "\n" + BundledScript.source("PlaybackStatus") + "\n})();"

    /// Back in QuietFeed, the video returns from the floating window to the page and keeps playing.
    private func resetPictureInPicture() {
        pictureInPictureCloseTask?.cancel()
        pictureInPictureCloseTask = nil
        pictureInPictureRequest = nil
        isPictureInPictureActive = false
    }

    func exitPictureInPicture() {
        guard pictureInPictureRequest != nil || pictureInPictureCloseTask != nil else { return }
        resetPictureInPicture()
        webView.evaluateJavaScript("""
        (function () {
          const owner = window.__quietFeedPiP;
          if (!owner) return;
          const video = owner.video.deref();
          owner.detach();
          if (!video || owner.closed) return;
          if (video.webkitPresentationMode === 'picture-in-picture') {
            video.webkitSetPresentationMode('inline');
          } else if (document.pictureInPictureElement === video && document.exitPictureInPicture) {
            document.exitPictureInPicture().catch(function () {});
          }
        })();
        """)
    }

    func startPictureInPicture(completion: @escaping (Bool) -> Void) {
        guard !hasShutdown, activeTab == nil, !isVideoFullscreen, pictureInPictureRequest == nil,
              let url = webView.url, url.scheme == "https",
              WatchLaterLinkValidator.validate(url, platforms: [platform]) != nil,
              PlatformPlaybackCapabilities.forPlatform(platform.id).pictureInPicture.isAvailable else {
            completion(false)
            return
        }
        let request = UUID().uuidString
        pictureInPictureRequest = request
        pictureInPictureCloseTask?.cancel()
        pictureInPictureCloseTask = nil
        Task { @MainActor [weak self] in
            guard let self, !self.hasShutdown, self.pictureInPictureRequest == request else {
                completion(false)
                return
            }
            let value = try? await self.webView.callAsyncJavaScript("""
            \(Self.closedDialogSource)
            const selection = pictureInPictureSelection(music);
            if (!selection) return false;
            const {video, mini} = selection;
            const api = pictureInPictureAPI(video);
            if (!api) return false;
            window.__quietFeedPiP?.detach();
            const source = video.currentSrc, url = location.href;
            const events = ['enterpictureinpicture','leavepictureinpicture','webkitpresentationmodechanged'];
            const reloadEvents = ['loadstart','emptied'];
            const active = () => video.webkitPresentationMode === 'picture-in-picture' ||
              document.pictureInPictureElement === video;
            const detach = () => {
              events.forEach(name=>video.removeEventListener(name, report));
              reloadEvents.forEach(name=>video.removeEventListener(name, invalidate));
              if (window.__quietFeedPiP === owner) delete window.__quietFeedPiP;
            };
            const owner = {id: requestID, video: new WeakRef(video), source, url, mini, detach,
              wasActive: false, closed: false, invalidated: false};
            const invalidate = () => { owner.invalidated = true; };
            const report = () => {
              if (window.__quietFeedPiP !== owner) return;
              const showing = active();
              if (owner.closed) {
                // A provider can reopen its own presentation before delayed cleanup.
                if (showing) invalidate();
                return;
              }
              // WebKit may report inline mode on the way into PiP. It isn't a close.
              if (showing === owner.wasActive) return;
              owner.wasActive = showing;
              if (!showing) owner.closed = true;
              window.webkit?.messageHandlers?.stillfeed?.postMessage({
                type:'pictureInPictureStatus', active:showing, requestID
              });
            };
            window.__quietFeedPiP = owner;
            events.forEach(name=>video.addEventListener(name, report));
            reloadEvents.forEach(name=>video.addEventListener(name, invalidate));
            try {
              if (api === 'webkit') {
                video.webkitSetPresentationMode('picture-in-picture');
                for (let i=0; i<20 && !active() && window.__quietFeedPiP===owner; i++) {
                  await new Promise(resolve=>setTimeout(resolve,50));
                }
              } else if (api === 'standard') {
                await video.requestPictureInPicture();
              }
              if (window.__quietFeedPiP===owner && !owner.closed && active()) {
                // Some implementations resolve the request without dispatching an enter event.
                owner.wasActive = true;
                return true;
              }
            } catch {}
            detach();
            return false;
            """, arguments: ["music": self.platform.id == "youtube_music", "requestID": request],
                 in: nil, contentWorld: .page)
            guard self.pictureInPictureRequest == request else { completion(false); return }
            let succeeded = value as? Bool == true && !self.hasShutdown && self.activeTab == nil && self.webView.url == url
            if succeeded {
                self.isPictureInPictureActive = true
            } else {
                self.exitPictureInPicture()
            }
            completion(succeeded)
        }
    }

    func applicationWillResignActive() {
        guard !hasShutdown else { return }
        logPrimeLifecycle("app-inactive")
        backgroundGeneration += 1
        isApplicationActive = false
        cancelQueueFullscreen()
        notePlaybackBeforeBackground()
    }

    func applicationBecameActive(miniPlayerMode: Bool) {
        guard !hasShutdown else { return }
        logPrimeLifecycle("app-active")
        isApplicationActive = true
        reconcileFullscreen()
        refreshFullscreen()
        if platform.id == "amazon_prime" { syncKnownPrimeFrames() }
        // A lease that lapsed while suspended (PiP, background) is released at once on return.
        if primePlaybackStalled, !primeStallLease.isActive(at: .now) { setPrimeStall(false) }
        // Foregrounding must mirror SwiftUI's player state. This only toggles page styling;
        // it does not navigate, replace the media element, or disturb playback state.
        backgroundGeneration += 1
        // PlatformScreen checks the pin after PiP has had time to return inline.
        if !miniPlayerMode { setMiniPlayerMode(false) }
        exitPictureInPicture()
    }

    private func pictureInPictureDidStop(request: String) {
        pictureInPictureCloseTask?.cancel()
        pictureInPictureCloseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled, let self, !self.hasShutdown,
                  self.pictureInPictureRequest == nil else { return }
            _ = try? await self.webView.callAsyncJavaScript("""
            const owner = window.__quietFeedPiP;
            if (!owner || owner.id !== requestID) return;
            const video = owner.video.deref();
            owner.detach();
            if (!shouldPause || !owner.closed || owner.invalidated || !video?.isConnected ||
                owner.url !== location.href || owner.source !== video.currentSrc || video.paused ||
                video.ended || video.error || owner.mini !== window.__quietFeedMiniVideo ||
                owner.mini?.invalidated || video.closest('[hidden],[inert],[aria-hidden="true"],.ad-showing,.ad-interrupting,[data-preview="true"],[data-testid="preview"]') ||
                document.pictureInPictureElement || document.fullscreenElement || document.webkitFullscreenElement ||
                Array.from(document.querySelectorAll('video')).some(v => v.webkitDisplayingFullscreen ||
                  ['fullscreen','picture-in-picture'].includes(v.webkitPresentationMode))) return;
            video.pause();
            """, arguments: ["requestID": request, "shouldPause": !self.isApplicationActive],
                 in: nil, contentWorld: .page)
        }
    }


    /// Run only at the user's request. The isolated main-frame script returns a fixed
    /// set of booleans; labels are classified locally without returning page text,
    /// reading field values or invoking provider actions.
    func checkCurrentPage() async -> PlatformPageCheck {
        guard !hasShutdown, activeTab == nil, !Task.isCancelled else { return .unavailable }
        guard let url = webView.url, WatchLaterLinkValidator.validate(url, platforms: [platform]) != nil else {
            return .restricted
        }
        guard !webView.isLoading else { return .loading }
        let generation = authCheckGeneration
        let value = try? await webView.callAsyncJavaScript(Self.pageCheckScript,
            arguments: ["musicVideo": platform.id == "youtube_music"], in: nil, contentWorld: .defaultClient)
        guard !Task.isCancelled, !hasShutdown, activeTab == nil, webView.url == url,
              !webView.isLoading, generation == authCheckGeneration else { return .changed }
        guard let flags = value as? [String: Bool] else { return .unavailable }
        return PlatformPageCheck.evaluate(flags, platformID: platform.id)
    }

    static let pageCheckScript = pageNavigationSource + "\n" + BundledScript.source("PageCheck")

    /// Read-only copy of the recent diagnostics for the Platform Health view. Doesn't create a WebView.
    var diagnosticsSnapshot: PlaybackDiagnostics { diagnostics }

    /// Keeps the newest health-relevant event across launches. Only a fixed outcome name and time are written.
    private func persistNewestHealthEvent(previous: PlaybackDiagnostics) {
        guard diagnostics.recordCount != previous.recordCount, let newest = diagnostics.entries.last else { return }
        PlatformHealthLedger().append(newest, platformID: platform.id)
    }

    func playbackDiagnosticsSummary() -> String {
        diagnostics.summary()
    }

    private var playsInBackground: Bool {
        PlatformPlaybackCapabilities.forPlatform(platform.id).backgroundAudio.isAvailable
    }

    /// Called as the app starts leaving the foreground, before iOS pauses anything: remembers
    /// which media the person actually has playing, so a paused song stays paused.
    func notePlaybackBeforeBackground() {
        guard !hasShutdown else { return }
        guard playsInBackground, activeTab == nil else { return }
        let twitch = platform.id == "twitch"
        if twitch {
            guard let url = webView.url,
                  let link = WatchLaterLinkValidator.validate(url, platforms: [platform]),
                  link.hasStableContentID || Self.isLiveChannel(platformID: platform.id, url: url) else { return }
        }
        webView.evaluateJavaScript("""
        (function () {
          // One capture listener per document: a resource reload retires only
          // its own background snapshot, even if the source URL is reused.
          const key = Symbol.for('quietfeed.backgroundReloadGuard');
          if (!document[key]) {
            document[key] = true;
            for (const name of ['loadstart','emptied']) document.addEventListener(name, event => {
              if (event.target instanceof HTMLMediaElement) delete event.target.__quietfeedWasPlaying;
            }, true);
          }
          document.querySelectorAll('video, audio').forEach(function (media) {
            delete media.__quietfeedWasPlaying;
            var mini = window.__quietFeedMiniVideo;
            if (mini && (mini.invalidated || mini.element?.deref?.() !== media || mini.source !== media.currentSrc ||
                mini.url !== location.href)) return;
            var twitchStream = \(twitch ? "true" : "false");
            if (twitchStream) {
              if (media.tagName !== 'VIDEO' || media.loop || media.readyState < 2 || !media.videoWidth ||
                  media.closest('[hidden],[inert],[aria-hidden="true"],[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting')) return;
              var rect = media.getBoundingClientRect(), style = getComputedStyle(media);
              if (media.webkitPresentationMode !== 'picture-in-picture' && document.pictureInPictureElement !== media &&
                  (rect.width <= 0 || rect.height <= 0 || rect.bottom <= 0 || rect.top >= innerHeight ||
                   rect.left >= innerWidth || rect.right <= 0 || style.visibility !== 'visible' || style.opacity === '0')) return;
            }
            media.__quietfeedWasPlaying = !media.paused && !media.ended && !media.muted &&
              media.volume > 0 && !media.error && media.currentSrc
                ? {source: media.currentSrc, url: location.href, generation: \(backgroundGeneration), mini, twitchStream} : null;
          });
        })();
        """)
    }

    /// Called once the app is in the background: keeps going only what was playing a moment ago.
    /// The audio session is activated only then, because a playback session interrupts other
    /// apps' audio, and leaving QuietFeed with a paused video shouldn't stop someone's music.
    func continuePlaybackInBackground() {
        guard !hasShutdown else { return }
        guard playsInBackground, !isApplicationActive, activeTab == nil,
              !systemAudioInterruptionActive else { return }
        guard let backgroundPageURL = webView.url else { return }
        let generation = backgroundGeneration
        // Twitch and music sites outside YouTube own their transport. Keep their existing audio
        // session available only if they are still playing on background entry.
        let mayResume = platform.id == "youtube" || platform.id == "youtube_music"
        let source = """
        (function () {
          var candidates = [];
          document.querySelectorAll('video, audio').forEach(function (media) {
            var previous = media.__quietfeedWasPlaying;
            if (!previous || previous.generation !== \(generation)) return;
            delete media.__quietfeedWasPlaying;
            if (previous.mini !== window.__quietFeedMiniVideo || previous.mini?.invalidated) return;
            if (previous.twitchStream && (media.loop ||
                media.closest('[hidden],[inert],[aria-hidden="true"],[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting'))) return;
            if (!media.isConnected || media.ownerDocument !== document ||
                media.closest('[hidden],[inert],[aria-hidden="true"],[data-preview="true"],[data-testid="preview"],.ad-showing,.ad-interrupting')) return;
            if (previous.url !== location.href || previous.source !== media.currentSrc || media.ended || media.error ||
                media.muted || media.volume <= 0) return;
            candidates.push({media: media, previous: previous});
          });
          // Never resume competing media owners together. A hidden retained player can
          // otherwise restart beside the visible page when the app backgrounds.
          if (candidates.length !== 1) return 0;
          var candidate = candidates[0], media = candidate.media;
          if (media.paused) {
            if (!\(mayResume ? "true" : "false")) return 0;
            media.play().catch(function () {});
          }
          return 1;
        })();
        """
        webView.evaluateJavaScript(source) { [weak self] result, _ in
            guard let self, !self.hasShutdown, !self.isApplicationActive, self.activeTab == nil,
                  self.backgroundGeneration == generation, !self.systemAudioInterruptionActive,
                  self.webView.url == backgroundPageURL,
                  let resumed = result as? Int, resumed > 0 else { return }
            #if canImport(AVFAudio) && !os(macOS)
            AVAudioSession.sharedInstance().activate { _, _ in }
            #endif
            if mayResume {
                self.webView.setAllMediaPlaybackSuspended(false, completionHandler: nil)
            }
        }
    }

    /// Called when a switch changes on the Filters screen. Applies to the open page at once.
    func updateRules(_ rules: [FilterRule]) {
        navGuard = NavigationGuard(platform: platform, rules: rules)
        if platform.id == "amazon_prime" {
            primeMainRulesPending = true
            syncKnownPrimeFrames()
        }
        diagnostics.enabledFilterNames = rules.map(\.title)
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        installScripts(rules, into: controller)
        guard !primeUnfilteredComparison else { return }
        if platform.id != "amazon_prime" {
            webView.evaluateJavaScript("window.__stillfeed && window.__stillfeed.update(\(Self.json(rules)));")
        }
        if SiteBarSlot.forPlatform(platform.id) != nil {
            let enabled = anchorEnabled(rules)
            webView.evaluateJavaScript("window.__quietfeedNavAnchor && window.__quietfeedNavAnchor.setEnabled(\(enabled));")
            if !enabled { siteNavAnchor = .missing }
        }
        if platform.id == "facebook" {
            webView.evaluateJavaScript("window.__quietfeedFacebook?.configure(\(facebookChromeConfiguration))")
        }
        if platform.id == "tiktok" {
            webView.evaluateJavaScript("window.__quietfeedTikTokPromotion?.configure(\(tiktokPromotionConfiguration))")
        }
        isSingleItem = navGuard.isSingleItem(url: webView.url)
    }

    private static func facebookChromeOptions(_ rules: [FilterRule]) -> String {
        let hidePromotion = rules.contains { $0.key == "stay_in_quietfeed" }
        return "true, \(hidePromotion)"
    }

    /// Facebook's app-style chrome script (`Scripts/FacebookChrome.js`), preceded by its options: the
    /// destinations it may recognize, whether QuietFeed's header replaces Facebook's, and the footer and
    /// Stay in QuietFeed settings.
    private static func facebookChromeSource(_ rules: [FilterRule], replacesHeader: Bool) -> String {
        struct Options: Encodable {
            let destinations: [PlatformTabs.FacebookDestination]
            let replaceHeader: Bool
            let footer: Bool
            let promotion: Bool
        }
        let options = Options(destinations: PlatformTabs.facebookDestinations, replaceHeader: replacesHeader,
                              footer: true, promotion: rules.contains { $0.key == "stay_in_quietfeed" })
        guard let data = try? JSONEncoder().encode(options),
              let json = String(data: data, encoding: .utf8) else { return "" }
        return "window.__quietfeedFacebookOptions = \(json);\n" + facebookChromeScript
    }
    static let facebookChromeScript = "(function () {\n" + pageNavigationSource + "\n"
        + BundledScript.source("FacebookChrome") + "\n})();"

    /// Facebook's and Instagram's "Get the full experience" / "Open the app" pop-ups (they also appear over Reels).
    /// Only a dialog that is about the app is touched. Its own Close / Not now control is pressed first so the site
    /// closes the pop-up itself and swiping stays unlocked; a sheet with no dismiss control (Facebook's reel
    /// "Log in" sheet) or one that ignores the press is hidden instead (QF-SOCIAL-058).
    /// Reports whether the page under the status bar is light: the first opaque background found from the
    /// element at the top centre upwards. Checked on scroll and navigation at most twice a second; only a
    /// change is posted, and nothing about the page's content.
    private static let pageToneSource = BundledScript.source("PageTone")

    private static let appExperiencePromptSource = BundledScript.source("AppExperiencePrompt")
    /// Facebook Reels: one playing reel, comment-sheet position, provider-confirmed double-tap Like, state reports.
    static let facebookReelsSource = BundledScript.source("FacebookReels")
    static let dailymotionPlayerSource = BundledScript.source("DailymotionPlayer")

    private static func tiktokPromotionSource(_ rules: [FilterRule]) -> String {
        let enabled = rules.contains { $0.key == "stay_in_quietfeed" }
        return #"""
        (function () {
          if (location.protocol !== 'https:' || !['tiktok.com', 'www.tiktok.com'].includes(location.hostname)) return;
          const marker = 'data-quietfeed-tiktok-promotion';
          let enabled = false;
          let pending = false;
          const style = document.createElement('style');
          style.textContent = `[${marker}] { display: none !important; }`;
          document.head.appendChild(style);

          const pressed = new WeakMap();

          function text(node) {
            return (node?.getAttribute?.('aria-label') || node?.textContent || '').replace(/\s+/g, ' ').trim();
          }

          // TikTok's controls react to pointer/mouse events; a bare click() is ignored.
          function press(node, valid) {
            const init = { bubbles: true, cancelable: true, view: window };
            for (const type of ['pointerdown', 'mousedown', 'pointerup', 'mouseup']) {
              const Event = type.startsWith('pointer') && window.PointerEvent ? PointerEvent : MouseEvent;
              node.dispatchEvent(new Event(type, init));
              if (!valid()) return false;
            }
            node.click();
            return true;
          }

          // The pop-up's whole layer: its fixed-position wrapper also holds the backdrop and, on some sites, the X.
          // Never a wrapper that holds the video itself.
          const protectedContent = 'video,audio,form,input,textarea,select,[contenteditable]:not([contenteditable="false"]),[role="textbox"]';
          const dialogs = 'dialog,[role="dialog"],[aria-modal="true"]';
          const interrupted = new WeakSet();
          function isPromotion(dialog) {
            if (!dialog.isConnected || !dialog.matches('[role="dialog"],[aria-modal="true"]') ||
                dialog.closest(protectedContent + ',[hidden],[inert],[aria-hidden="true"]') ||
                dialog.querySelector(protectedContent) || dialog.querySelector(dialogs)) return false;
            const label = (dialog.getAttribute('aria-label') || '').trim();
            if (/^(comments?|replies|sign in|log in|login|sign up)\b/i.test(label)) return false;
            return enabled && /get the full app experience/i.test(text(dialog)) && /open tiktok|not now/i.test(dialog.textContent || '');
          }
          function canDismiss(control) {
            return control.matches('button,[role="button"]') && !control.form &&
              !control.closest('form,a[href],[disabled],[aria-disabled="true"],[hidden],[inert],[aria-hidden="true"]') &&
              control.getClientRects().length && /^(close|dismiss|not now|no thanks|maybe later)$/i.test(text(control));
          }
          // A provider can reuse the same node for an account action during pointerdown.
          function dismissPrompt(dialog, root, control) {
            pressed.set(dialog, Date.now());
            if (!press(control, () => isPromotion(dialog) && layer(dialog) === root &&
                root.contains(control) && canDismiss(control))) interrupted.add(dialog);
            else setTimeout(schedule, 1600);
          }
          function layer(dialog) {
            let root = dialog;
            for (let node = dialog.parentElement; node && node !== document.body; node = node.parentElement) {
              if (getComputedStyle(node).position === 'fixed') root = node;
            }
            // A fixed page shell may also contain another dialog, an editor or the player.
            if (root === dialog || root.matches(dialogs) || root.querySelector(protectedContent) ||
                [...root.querySelectorAll(dialogs)].some(node => node !== dialog)) return dialog;
            return root;
          }

          function sync() {
            pending = false;
            let promotion;
            if (enabled) {
              for (const dialog of document.querySelectorAll('[role="dialog"], [aria-modal="true"]')) {
                if (interrupted.has(dialog) || !isPromotion(dialog)) continue;
                const root = layer(dialog);
                if (!root.hasAttribute(marker) && !dialog.getClientRects().length) continue;
                // TikTok's own dismiss control: its X is labelled "Not now" for assistive tech and may sit beside the card.
                const close = [...root.querySelectorAll('button, [role="button"]')].find(canDismiss);
                // Pressing lets TikTok close the pop-up itself and unlock scrolling. Hiding it with CSS is the fallback
                // when no dismiss control exists or the press is ignored for 1.5s.
                const at = pressed.get(dialog);
                if (close && at === undefined && !root.hasAttribute(marker)) { dismissPrompt(dialog, root, close); }
                else if (close && Date.now() - at < 1500) setTimeout(schedule, 1600);
                else promotion = root;
                break;
              }
            }
            for (const node of document.querySelectorAll(`[${marker}]`)) {
              if (node !== promotion) node.removeAttribute(marker);
            }
            if (promotion) promotion.setAttribute(marker, '');
          }

          function schedule() {
            if (pending) return;
            pending = true;
            requestAnimationFrame(sync);
          }

          window.__quietfeedTikTokPromotion = {
            configure(value) { enabled = value; schedule(); },
            refresh: schedule
          };
          new MutationObserver(schedule).observe(document.documentElement, {
            childList: true, subtree: true, characterData: true, attributes: true,
            attributeFilter: ['role', 'aria-label', 'aria-modal', 'aria-hidden', 'hidden', 'inert', 'contenteditable', 'class', 'style']
          });
          window.addEventListener('pageshow', schedule);
          window.__quietfeedTikTokPromotion.configure(\#(enabled));
        })();
        """#
    }

    // Launch-scoped diagnostic only. Existing navigation/account security remains in force.
    private var primeRequestedAdMode: String {
        Self.primeIsolationEnabled(platformID: platform.id, arguments: ProcessInfo.processInfo.arguments, flag: "-QFPrimeExperimentalAcceleration") ? "accelerate" : "standard"
    }

    private var primeUnfilteredComparison: Bool {
        Self.primeIsolationEnabled(platformID: platform.id, arguments: ProcessInfo.processInfo.arguments, flag: "-QFPrimeUnfiltered")
    }

    nonisolated static func primeIsolationEnabled(platformID: String, arguments: [String], flag: String) -> Bool {
        #if DEBUG
        return platformID == "amazon_prime" && arguments.contains(flag)
        #else
        return false
        #endif
    }

    /// Replaces Reddit's duplicate website top bar only after its hamburger and Search are both found.
    /// The controls stay in the document and the hamburger is pressed in place, preserving Reddit's drawer.
    // Keep the shared helpers local to the injected script.
    private static let redditUnifiedHeaderSource = "(() => {\n" + closedDialogSource + "\n"
        + BundledScript.source("RedditUnifiedHeader") + "\n})();"

    /// Moves Instagram's account chevron, Create and Activity controls into QuietFeed's capsule.
    /// The website bar is hidden only after every replacement control is found in one compact top row.
    private static let instagramUnifiedHeaderSource = BundledScript.source("InstagramUnifiedHeader")

    private func installScripts(_ rules: [FilterRule], into controller: WKUserContentController) {
        if primeUnfilteredComparison {
            print("[QF-PRIME-CONFIG] comparison=unfiltered scripts=none")
            return
        }
        if !Self.isRunningOnMac {
            controller.addUserScript(WKUserScript(
                source: BundledScript.source("FullscreenPresentation"), injectionTime: .atDocumentStart,
                forMainFrameOnly: true, in: Self.presentationWorld))
        }
        // Diagnostics are on only in DEBUG builds, so release builds never post [QF-AD] lines.
        // Diagnostics switch before boot, so the first check (which can click at once) is logged too.
        let source = Self.engineSource
            + "\nwindow.__stillfeed && window.__stillfeed.setAdDiagnostics(\(Self.adDiagnosticsEnabled));"
            + "\nwindow.__stillfeed && window.__stillfeed.setPrimeAdMode('\(primeRequestedAdMode)');"
            + "\nwindow.__stillfeed && window.__stillfeed.boot(\(Self.json(rules)));"
        // Most rules only need the main document. Child-frame injection is reserved for the
        // playback rule because some streaming players host their media controls in a frame.
        let mainFrameOnly = platform.id != "amazon_prime" && !rules.contains { $0.action == FilterRule.Action.skipAds || $0.action == FilterRule.Action.skipAdButton }
        controller.addUserScript(WKUserScript(
            source: source,
            injectionTime: .atDocumentStart,
            forMainFrameOnly: mainFrameOnly
        ))
        controller.addUserScript(WKUserScript(
            source: Self.pageToneSource,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        ))
        // Visual only. Limit the stylesheet to the provider's main document.
        if let host = platform.baseUrl.host {
            let options = Self.jsonLiteral(["host": host.lowercased(), "id": platform.id])
            let roundedContent = BundledScript.source("RoundedContent")
            controller.addUserScript(WKUserScript(
                source: "(function(options) {\n" + roundedContent + "\n})(\(options));",
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            ))
        }
        // Unified-header bridges (QF-SOCIAL-045/049/055). Installed with every page, not only after a filter change.
        if platform.id == "reddit" {
            controller.addUserScript(WKUserScript(
                source: Self.redditUnifiedHeaderSource,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            ))
        }
        if platform.id == "instagram" {
            controller.addUserScript(WKUserScript(
                source: Self.instagramUnifiedHeaderSource,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            ))
        }
        if platform.id == "facebook" {
            facebookChromeConfiguration = Self.facebookChromeOptions(rules)
            controller.addUserScript(WKUserScript(
                source: Self.facebookChromeSource(rules, replacesHeader: facebookHeaderReplaced),
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            ))
        }
        if platform.id == "facebook" {
            // Reels playback coordinator (QF-FB-REELS-001): inert outside /reel and /reels pages.
            controller.addUserScript(WKUserScript(
                source: Self.facebookReelsSource,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            ))
        }
        if ["facebook", "instagram"].contains(platform.id), rules.contains(where: { $0.key == "stay_in_quietfeed" }) {
            controller.addUserScript(WKUserScript(
                source: Self.appExperiencePromptSource,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            ))
        }
        if platform.id == "tiktok" {
            tiktokPromotionConfiguration = rules.contains { $0.key == "stay_in_quietfeed" } ? "true" : "false"
            controller.addUserScript(WKUserScript(
                source: Self.tiktokPromotionSource(rules),
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            ))
        }
        // Debug A/B comparison: omit only the native metadata/progress bridge.
        // Keep the filter engine and its supported Skip discovery unchanged.
        var installPlaybackBridge = true
        #if DEBUG
        if platform.id == "amazon_prime" {
            installPlaybackBridge = !Self.primeIsolationEnabled(platformID: platform.id, arguments: ProcessInfo.processInfo.arguments, flag: "-QFPrimeNoPlaybackBridge")
            print("[QF-PRIME-CONFIG] playbackBridge=\(installPlaybackBridge)")
        }
        #endif
        if installPlaybackBridge {
            controller.addUserScript(WKUserScript(
                source: Self.playbackStatusSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if installPlaybackBridge, platform.id == "dailymotion" {
            // Dailymotion's media sits in a cross-origin player frame; its documented SDK in the main frame
            // reports content progress (never ad time) through the same playbackStatus message.
            controller.addUserScript(WKUserScript(
                source: Self.dailymotionPlayerSource,
                injectionTime: .atDocumentEnd,
                forMainFrameOnly: true
            ))
        }
        // Mac keeps video inside its own window instead of a separate WebKit presentation.
        // iPhone YouTube does the same: its native fullscreen is AVKit's player, whose
        // swipe-to-dismiss moved the whole player while scrubbing (seen on device, 2026-12-26)
        // and can't be turned off with public API. iPad and every other provider keep WebKit's
        // native controller.
        if Self.isRunningOnMac && Self.videoPlatformIDs.contains(platform.id) {
            controller.addUserScript(WKUserScript(
                source: Self.inWindowFullscreenSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        } else if Self.keepsVideoFullscreenInWindow(platformID: platform.id) {
            controller.addUserScript(WKUserScript(
                source: "window.__qfInWindowVideo = true;\n" + Self.inWindowFullscreenSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if let slot = SiteBarSlot.forPlatform(platform.id) {
            controller.addUserScript(WKUserScript(
                source: Self.navAnchorSource(slot, enabled: anchorEnabled(rules)),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if platform.id == "youtube" || platform.id == "youtube_music" {
            controller.addUserScript(WKUserScript(
                source: Self.keepVisibleSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if platform.id == "youtube" || platform.id == "youtube_music" {
            // Reduce Transparency and Increase Contrast are read when the page's scripts are installed.
            #if canImport(UIKit)
            let reduceTransparency = UIAccessibility.isReduceTransparencyEnabled
            let increaseContrast = UIAccessibility.isDarkerSystemColorsEnabled
            #else
            let reduceTransparency = false
            let increaseContrast = false
            #endif
            controller.addUserScript(WKUserScript(
                source: Self.obsidianTokensSource(reduceTransparency: reduceTransparency, increaseContrast: increaseContrast),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if platform.id == "youtube" {
            controller.addUserScript(WKUserScript(
                source: Self.youtubePresentationSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
            controller.addUserScript(WKUserScript(
                source: Self.youTubeStyleSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if platform.id == "youtube_music" {
            controller.addUserScript(WKUserScript(
                source: Self.youTubeMusicStyleSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if let buttons = TrackButtons.forPlatform(platform.id) {
            controller.addUserScript(WKUserScript(
                source: Self.trackControlsSource(buttons),
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
        }
        if platform.id == "youtube_music" {
            controller.addUserScript(WKUserScript(
                source: Self.releaseHiddenModalSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
            #if DEBUG
            controller.addUserScript(WKUserScript(
                source: Self.tapDiagnosticsSource,
                injectionTime: .atDocumentStart,
                forMainFrameOnly: true
            ))
            #endif
        }
    }

    #if DEBUG
    /// Temporary: logs what each tap lands on, pop-ups that appear, and media events, to find
    /// why taps on YouTube Music songs don't play on a real iPhone.
    private static let tapDiagnosticsSource = BundledScript.source("TapDiagnostics")
    #endif


    /// The lock screen and Control Center build their buttons from the page's media session:
    /// seek handlers give ±10 second buttons, track handlers give next and previous song.
    /// For music services this drops the seek handlers and makes sure there are track handlers,
    /// using the site's own if it registers them, or pressing its Next/Previous buttons if not.
    /// It also gives QuietFeed's mini player the same actions (`window.__quietfeedTrack`), since
    /// the site's player bar may leave Next out on a narrow screen and Spotify's audio isn't on
    /// the page for QuietFeed to reach directly.
    private static func trackControlsSource(_ buttons: TrackButtons) -> String {
        """
        (function () {
          var buttons = {
            nexttrack: \(jsonLiteral(buttons.next)),
            previoustrack: \(jsonLiteral(buttons.previous)),
            playpause: \(jsonLiteral(buttons.playPause))
          };
          var pageHandlers = {};
          function press(selectors) {
            for (var i = 0; i < selectors.length; i++) {
              var matches = Array.from(document.querySelectorAll(selectors[i])).filter(function (button) {
                return button.isConnected && !button.disabled &&
                  !button.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"]') &&
                  button.getClientRects().length > 0 &&
                  getComputedStyle(button).visibility === 'visible';
              });
              if (matches.length === 1) { matches[0].click(); return true; }
              if (matches.length > 1) return false;
            }
            return false;
          }
          function playing() {
            var media = document.querySelectorAll('video, audio');
            for (var i = 0; i < media.length; i++) if (!media[i].paused) return media[i];
            return null;
          }
          // The site's own handler first (it knows its queue), else its button.
          window.__quietfeedTrack = function (action) {
            if (action === 'playpause') {
              if (press(buttons.playpause)) return;
              var media = playing();
              var handler = pageHandlers[media ? 'pause' : 'play'];
              if (handler) { handler({ action: media ? 'pause' : 'play' }); return; }
              if (media) { media.pause(); return; }
              var first = document.querySelector('video, audio');
              if (first) first.play().catch(function () {});
              return;
            }
            if (pageHandlers[action]) { pageHandlers[action]({ action: action }); return; }
            press(buttons[action] || []);
          };

          var session = navigator.mediaSession;
          if (!session || typeof session.setActionHandler !== 'function') return;
          var original = session.setActionHandler.bind(session);
          function set(action, handler) {
            try { original(action, handler); } catch (e) { /* action not supported here */ }
          }

          session.setActionHandler = function (action, handler) {
            if (action === 'seekforward' || action === 'seekbackward') return set(action, null);
            pageHandlers[action] = handler || null;
            return set(action, handler);
          };

          function useTrackControls() {
            set('seekforward', null);
            set('seekbackward', null);
            ['nexttrack', 'previoustrack'].forEach(function (action) {
              if (!pageHandlers[action]) set(action, function () { press(buttons[action]); });
            });
          }

          // Media "play" events don't bubble, so listen in the capture phase. Each new song reapplies it.
          document.addEventListener('play', useTrackControls, true);
          useTrackControls();
        })();
        """
    }

    /// While a pop-up is open, YouTube Music makes the rest of the page `inert`, which ignores
    /// every tap (scrolling still works, as it's native). If a filter hides that pop-up, nothing
    /// is left to close it and the page stays dead. This lifts `inert` once no pop-up is visible.
    private static let releaseHiddenModalSource = BundledScript.source("ReleaseHiddenModal")

    private static func hidesHeader(_ rules: [FilterRule]) -> Bool {
        rules.contains { $0.key == "hide_header" }
    }

    /// The anchor runs only with the header filter on.
    private func anchorEnabled(_ rules: [FilterRule]) -> Bool {
        Self.hidesHeader(rules)
    }

    /// YouTube Music's top bar has no free space when signed out (search sits mid-bar), so
    /// QuietFeed's Back and Close take the place of the site's logo, which only links to Home
    /// (as the bottom Home tab does). The logo is hidden but keeps a slot wide enough for the two
    /// buttons, and the page reports where that slot is, so the buttons line up with the site's
    /// icons and leave with the bar when it scrolls away. "missing" means the bar isn't there
    /// (yet, or the site changed), and QuietFeed falls back to its own strip of controls.
    /// Every platform's own top bar shows its logo, which only links to the site's home. QuietFeed's
    /// Back and Close take that place: the logo is hidden but keeps a slot wide enough for the two
    /// buttons, and the page reports where the slot is, so the buttons line up with the site's
    /// icons and leave with the bar when it scrolls away. "missing" means no logo was found at the
    /// top of the page (yet, or the site changed), and QuietFeed falls back to its own strip.
    private static func navAnchorSource(_ slot: SiteBarSlot, enabled: Bool) -> String {
        """
        (function () {
          if (window.__quietfeedNavAnchor) return;
          var STYLE_ID = 'quietfeed-nav-anchor';
          var MARK = 'data-quietfeed-slot';
          var LOGOS = \(jsonLiteral(slot.logo));
          var BAR = \(jsonLiteral(slot.bar ?? ""));
          var SLOT = \(Int(SiteNavAnchor.slotWidth));
          var enabled = \(enabled);
          var last = null, frame = null, followUntil = 0;

          function setStyle() {
            var style = document.getElementById(STYLE_ID);
            if (!enabled) {
              if (style) style.remove();
              document.querySelectorAll('[' + MARK + ']').forEach(function (el) { el.removeAttribute(MARK); });
              return;
            }
            if (style || !document.documentElement) return;
            style = document.createElement('style');
            style.id = STYLE_ID;
            // YouTube Music's 1px divider sits below the screen edge, so it isn't slid away with
            // the bar; the app has none, so it's simply removed.
            style.textContent = '[' + MARK + ']{visibility:hidden!important;min-width:' + SLOT + 'px!important;flex-shrink:0!important;}' +
              '#nav-bar-divider{display:none!important;}';
            (document.head || document.documentElement).appendChild(style);
          }
          function post(message) {
            var key = JSON.stringify(message);
            if (key === last) return;
            last = key;
            window.webkit.messageHandlers.stillfeed.postMessage(message);
          }
          // A logo only counts when it's drawn and sits inside a short bar at the top of the page,
          // so an invisible match or a logo in a footer never takes the controls away.
          function slotFor(logo) {
            var bar = findBar(logo);
            if (!bar) return null;
            var box = bar.getBoundingClientRect();
            var slot = logo.getBoundingClientRect();
            if (box.height === 0 || box.height > 140 || box.top > 120) return null;
            if (slot.width === 0 || slot.height === 0) return null;
            if (slot.top < box.top - 2 || slot.bottom > box.bottom + 2) return null;
            // Something drawn over the bar (Spotify's full-screen player, a sheet) has its own
            // controls there; the buttons would cover them. The hidden logo itself can't be hit,
            // so what's normally under its middle is the bar. Off screen counts as not covered.
            var x = slot.left + slot.width / 2, y = slot.top + slot.height / 2;
            if (y >= 0 && y < window.innerHeight) {
              var hit = document.elementFromPoint(x, y);
              if (hit && !bar.contains(hit) && !hit.contains(bar)) return null;
            }
            return { logo: logo, slot: slot, box: box };
          }
          // The marked logo while it still counts, else the first match that does, in the
          // selectors' priority order. The logo is the link around a logo image, if there is one.
          function findSlot() {
            var marked = document.querySelector('[' + MARK + ']');
            if (marked) {
              var kept = slotFor(marked);
              if (kept) return kept;
              // A bar that scrolls with the page (Netflix's) has simply gone up out of view.
              if (marked.isConnected && marked.getBoundingClientRect().bottom <= 0) return { offscreen: true };
              marked.removeAttribute(MARK);
            }
            for (var i = 0; i < LOGOS.length; i++) {
              var matches = [];
              try { matches = document.querySelectorAll(LOGOS[i]); } catch (e) { /* unsupported selector */ }
              for (var j = 0; j < matches.length; j++) {
                var logo = matches[j].closest('a,button') || matches[j];
                var found = slotFor(logo);
                if (found) {
                  logo.setAttribute(MARK, '');
                  // Measure again: keeping the slot wide can move the logo.
                  return slotFor(logo) || found;
                }
              }
            }
            return null;
          }
          // The site's configured bar, else the pinned (fixed or sticky) bar the logo sits in,
          // else the widest short row around it.
          function findBar(logo) {
            if (BAR) return logo.closest(BAR);
            var row = null;
            for (var el = logo.parentElement; el && el !== document.body; el = el.parentElement) {
              var position = getComputedStyle(el).position;
              if (position === 'fixed' || position === 'sticky') return el;
              var box = el.getBoundingClientRect();
              if (box.height > 120) break;
              if (box.width >= window.innerWidth * 0.6) row = el;
            }
            return row;
          }
          function report() {
            frame = null;
            setStyle();
            if (!enabled) return;
            var found = findSlot();
            if (!found) {
              post({ type: 'navAnchor', state: 'missing' });
            } else {
              var slot = found.slot, box = found.box;
              // Off screen only once the bar has moved up and mostly out of view.
              if (found.offscreen || (box.top < 0 && box.bottom < box.height / 2)) {
                post({ type: 'navAnchor', state: 'offscreen' });
              } else {
                // Centre on the logo's drawn image, where the person sees the logo. A link can
                // be taller than its image (Netflix's includes screen-reader text below it).
                var image = found.logo.matches('svg,img') ? found.logo : found.logo.querySelector('svg,img');
                var art = image && image.getBoundingClientRect();
                var middle = art && art.height > 0 ? art.top + art.height / 2 : box.top + box.height / 2;
                post({ type: 'navAnchor', state: 'visible',
                       x: Math.round(slot.left), y: Math.round(middle - box.height / 2),
                       width: Math.round(slot.width), height: Math.round(box.height) });
              }
            }
            if (Date.now() < followUntil) schedule();
          }
          function schedule() { if (frame === null) frame = requestAnimationFrame(report); }
          // Follow the bar frame by frame while it slides (FilterEngine moves it over 0.25s).
          function follow() { followUntil = Date.now() + 400; schedule(); }
          window.addEventListener('scroll', follow, true);
          window.addEventListener('resize', schedule);
          document.addEventListener('transitionrun', follow, true);
          document.addEventListener('transitionend', schedule, true);
          // A slow check catches pages the site builds or swaps without scrolling.
          setInterval(schedule, 500);
          // QuietFeed forgets the slot whenever a page commits, including one restored from the
          // back-forward cache, where this script keeps running. Send it again then, even if
          // it hasn't moved, or the app would wait for a change that never comes.
          function resend() { last = null; schedule(); }
          window.addEventListener('pageshow', resend);
          window.addEventListener('popstate', resend);
          window.__quietfeedNavAnchor = {
            setEnabled: function (value) { enabled = !!value; last = null; setStyle(); schedule(); },
            resend: resend
          };
          schedule();
        })();
        """
    }

    /// A string or list of strings as a JavaScript literal.
    private static func jsonLiteral(_ value: some Encodable) -> String {
        (try? JSONEncoder().encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "null"
    }

    /// YouTube pauses its player when the page reports that it's hidden, which is what iOS
    /// tells it when QuietFeed goes to the background. This keeps the page reporting "visible"
    /// so music carries on (with the audio background mode in Info.plist). Only the visibility
    /// signal is touched; focus, blur and unload behave as normal.
    private static let keepVisibleSource = BundledScript.source("KeepVisible")

    /// WebKit's native element full screen detaches the web view into a separate macOS
    /// presentation. Keep YouTube's player inside QuietFeed's existing window instead.
    private static let inWindowFullscreenSource = BundledScript.source("InWindowFullscreen")

    /// Sanitised [QF-AD] logging: on only in DEBUG builds.
    static let adDiagnosticsEnabled: Bool = {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }()

    private static func json(_ rules: [FilterRule]) -> String {
        guard let data = try? JSONEncoder.rules.encode(rules), let text = String(data: data, encoding: .utf8) else { return "[]" }
        return text
    }

    private func progressChanged(_ value: Double) {
        if case .loading = state { state = .loading(progress: value) }
    }

    private func urlChanged(_ url: URL?) {
        isSingleItem = navGuard.isSingleItem(url: url)
        // A new page starts with the bar showing, so there's never a page without controls.
        isImmersive = false
    }

    /// Hides the bar after scrolling ~30pt down the page, and shows it after ~40pt back up or
    /// near the top, as Safari does. Distance is added up over the whole scroll in one direction
    /// (offset updates arrive every frame, a few points at a time). Only the person's own
    /// scrolling counts: when the bar hides the page gets taller and its offset can shift,
    /// and reacting to that would make the bar flicker.
    private func scrolled(to y: CGFloat) {
        #if canImport(UIKit)
        let scrollView = webView.scrollView
        guard !isVideoFullscreen else { lastScrollY = y; scrollRun = 0; return }
        let delta = y - lastScrollY
        lastScrollY = y
        guard scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating else {
            scrollRun = 0
            return
        }
        markScrollActive()
        // Keep adding while the direction holds; start over when it reverses.
        scrollRun = (delta >= 0) == (scrollRun >= 0) ? scrollRun + delta : delta

        let immersive: Bool
        if y < 40 {
            immersive = false
        } else if scrollRun > 30 {
            immersive = true
        } else if scrollRun < -40 {
            immersive = false
        } else {
            return
        }
        if immersive != isImmersive { isImmersive = immersive }
        #endif
    }

    /// Keeps `isScrollActive` true while offsets keep arriving and clears it once the page settles.
    private func markScrollActive() {
        lastScrollActivityAt = ProcessInfo.processInfo.systemUptime
        if !isScrollActive { isScrollActive = true }
        // Offset KVO fires every display frame. Keep one monitor alive for the gesture instead of
        // cancelling and allocating a new Swift task on every frame.
        guard scrollSettleTask == nil else { return }
        scrollSettleTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled, let self else { return }
                let idleFor = ProcessInfo.processInfo.systemUptime - self.lastScrollActivityAt
                guard idleFor >= 0.5 else { continue }
                #if canImport(UIKit)
                let scrollView = self.webView.scrollView
                // Still held or gliding without an offset update: wait without spawning another task.
                if scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating {
                    continue
                }
                #endif
                self.isScrollActive = false
                self.scrollSettleTask = nil
                return
            }
        }
    }

    /// Largest count one filter pass can report. Any frame on the page can post to the
    /// message handler, so a page can't inflate the weekly totals past this.
    private static let maxHiddenPerMessage = 500

    fileprivate func handleMessage(_ message: WKScriptMessage) {
        guard !hasShutdown else { return }
        if message.name == "qfPresentation" {
            guard message.webView === webView, message.frameInfo.isMainFrame,
                  message.frameInfo.securityOrigin.protocol == "https",
                  navGuard.isTrustedMessageOrigin(host: message.frameInfo.securityOrigin.host, isMainFrame: true)
            else { return }
            refreshFullscreen()
            return
        }
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        let host = message.frameInfo.securityOrigin.host
        // Narrow exception: only Prime ad UI state, never other bridge capabilities.
        if ["primeFrameReady", "primeFrameGone", "primeFrameDiagnostic"].contains(type) {
            guard message.webView === webView,
                  !message.frameInfo.isMainFrame,
                  message.frameInfo.securityOrigin.protocol == "https",
                  navGuard.isTrustedPrimeFrameOrigin(host: host),
                  let topHost = webView.url?.host,
                  navGuard.isTrustedMessageOrigin(host: topHost, isMainFrame: true) else { return }
            if type == "primeFrameDiagnostic" {
                #if DEBUG
                let allowed = ["ad-start", "ad-end", "conceal-start", "strict-stop", "strict-resume", "skip-unconfirmed", "handling-end", "mute-reverted", "deadlock-suspect", "deadlock-cleared", "playing", "pause", "waiting", "stalled", "ended", "error", "acceleration-requested", "acceleration-rejected", "acceleration-reverted", "acceleration-restored", "acceleration-restore-failed", "capability-quarantined", "ad-segment"]
                if let event = body["event"] as? String, allowed.contains(event) {
                    print("[QF-PRIME-ADS] frame=child event=\(event)")
                }
                // DEBUG evidence probe: already tokenised by the page; printed only if it is plain, short
                // and made of the probe's own alphabet, so page text can never reach the log.
                if let event = body["event"] as? String, ["label-probe", "probe-summary", "probe-media", "probe-player"].contains(event),
                   let detail = body["detail"] as? String, detail.count <= 400,
                   detail.range(of: #"^[A-Za-z0-9_#:.<>=\[\]\- |·•/()]*$"#, options: .regularExpression) != nil {
                    print("[QF-PRIME-ADS] frame=child \(detail)")
                }
                #endif
                return
            }
            guard let raw = body["frameID"] as? String, raw.count == 36,
                  let id = UUID(uuidString: raw) else { return }
            if type == "primeFrameGone" {
                primeKnownFrames.removeValue(forKey: id)
                return
            }
            if type == "primeFrameReady" {
                guard primeKnownFrames[id] == nil, primeKnownFrames.count < 16 else { return }
                primeKnownFrames[id] = message.frameInfo
                syncPrimeFrame(message.frameInfo, id: id)
                return
            }
            return
        }
        guard navGuard.isTrustedMessageOrigin(host: host, isMainFrame: message.frameInfo.isMainFrame) else {
            return
        }
        switch type {
        case "facebookNavigation":
            guard platform.id == "facebook", message.webView === webView, message.frameInfo.isMainFrame,
                  ["facebook.com", "m.facebook.com", "www.facebook.com"].contains(host),
                  let ids = body["ids"] as? [String], ids.count <= PlatformTabs.facebookDestinations.count else { return }
            let available = Set(PlatformTabs.facebookDestinations.map(\.id))
            let recognized = Set(ids).intersection(available)
            if facebookNavigationIDs != recognized { facebookNavigationIDs = recognized }
            let badges = Self.facebookBadges(body["badges"], recognized: recognized)
            if facebookBadges != badges { facebookBadges = badges }
        case "facebookReels":
            guard platform.id == "facebook", message.webView === webView, message.frameInfo.isMainFrame,
                  ["facebook.com", "m.facebook.com", "www.facebook.com"].contains(host),
                  let report = FacebookReels.report(from: body) else { return }
            switch report {
            case .status(let status): if facebookReels != status { facebookReels = status }
            case .left: facebookReels = nil
            case .liked: facebookReelsLikes &+= 1
            case .tapped: facebookReelsTaps &+= 1
            }
        case "pageTone":
            guard message.webView === webView, message.frameInfo.isMainFrame,
                  let light = body["light"] as? Bool else { return }
            if pageTopIsLight != light { pageTopIsLight = light }
        case "instagramNavigation":
            guard platform.id == "instagram", message.webView === webView, message.frameInfo.isMainFrame,
                  ["instagram.com", "www.instagram.com"].contains(host),
                  let ids = body["ids"] as? [String], ids.count <= PlatformTabs.instagramDestinations.count else { return }
            let recognized = Set(ids).intersection(PlatformTabs.instagramDestinations.map(\.id))
            if instagramNavigationIDs != recognized { instagramNavigationIDs = recognized }
            let header = Set((body["header"] as? [String] ?? []).prefix(3))
                .intersection([ProviderHeaderControl.accountMenu, .create, .activity].map(\.rawValue))
            if instagramHeaderIDs != header { instagramHeaderIDs = header }
            let onProfile = body["onProfile"] as? Bool ?? false
            if instagramOnProfile != onProfile { instagramOnProfile = onProfile }
            // Kept across pages without Instagram's tab bar; replaced only by a new valid picture.
            if let avatar = Self.instagramAvatarURL(body["avatar"] as? String), avatar != instagramAvatarURL {
                instagramAvatarURL = avatar
            }
        case "facebookComposer":
            guard platform.id == "facebook", message.webView === webView, message.frameInfo.isMainFrame,
                  ["facebook.com", "m.facebook.com", "www.facebook.com"].contains(host),
                  let available = body["available"] as? Bool else { return }
            let composer = available
                ? FacebookComposer(avatar: Self.facebookAvatarURL(body["avatar"] as? String),
                                   hasPhotos: body["photos"] as? Bool ?? false)
                : nil
            if facebookComposer != composer { facebookComposer = composer }
            // Kept across pages without the composer; replaced only by a new valid picture.
            if let avatar = composer?.avatar, avatar != facebookAvatarURL { facebookAvatarURL = avatar }
        case "hidden":
            guard let count = body["count"] as? NSNumber else { return }
            let bounded = min(max(count.intValue, 0), Self.maxHiddenPerMessage)
            insights.recordHidden(bounded)
            if message.frameInfo.isMainFrame { insights.recordAd(.hidden, platformID: platform.id, count: bounded) }
        case "adMetric":
            guard message.frameInfo.isMainFrame,
                  platform.id != "youtube", platform.id != "youtube_music",
                  let raw = body["event"] as? String,
                  let metric = ProviderAdMetric(rawValue: raw), metric != .hidden else { return }
            insights.recordAd(metric, platformID: platform.id)
        case "adNotice":
            guard message.frameInfo.isMainFrame else { return }
            let active = (body["active"] as? Bool) ?? false
            if active != adNoticeActive { adNoticeActive = active }
        case "primeSettingsRefresh":
            guard message.webView === webView, message.frameInfo.isMainFrame,
                  platform.id == "amazon_prime", message.frameInfo.securityOrigin.protocol == "https" else { return }
            primeMainRulesPending = true
            syncKnownPrimeFrames()
        case "primeStall":
            guard message.frameInfo.isMainFrame, platform.id == "amazon_prime" else { return }
            let active = (body["active"] as? Bool) ?? false
            setPrimeStall(active)
        case "pageScroll":
            guard !isVideoFullscreen else { return }
            // An inner feed scroller's direction (FilterEngine.js reportInnerScroll); the web view's own
            // scroll view covers document scrolling. Main frame only; a boolean, nothing else.
            guard message.frameInfo.isMainFrame, let immersive = body["immersive"] as? Bool else { return }
            if immersive != isImmersive { isImmersive = immersive }
        case "videoFullscreen":
            guard Self.isRunningOnMac, message.frameInfo.isMainFrame else { return }
            let active = (body["active"] as? Bool) ?? false
            if active != isVideoFullscreen { isVideoFullscreen = active }
        case "fullscreenTap":
            guard message.webView === webView, message.frameInfo.isMainFrame, isVideoFullscreen else { return }
            videoFullscreenTaps &+= 1
        case "fullscreenVideoSize":
            guard message.webView === webView, message.frameInfo.isMainFrame, isVideoFullscreen,
                  let width = body["width"] as? Double, let height = body["height"] as? Double,
                  width.isFinite, height.isFinite, (0...16384).contains(width), (0...16384).contains(height) else { return }
            let size: CGSize? = width > 0 && height > 0 ? CGSize(width: width, height: height) : nil
            if fullscreenVideoSize != size { fullscreenVideoSize = size }
        case "fullscreenSeekJump":
            guard message.webView === webView, message.frameInfo.isMainFrame, isVideoFullscreen,
                  let from = body["from"] as? Double, let to = body["to"] as? Double,
                  from.isFinite, to.isFinite, (0...604800).contains(from), (0...604800).contains(to),
                  abs(to - from) > 60 else { return }
            fullscreenSeekJump = (from, (fullscreenSeekJump?.sequence ?? 0) &+ 1)
        case "fullscreenControls":
            guard message.webView === webView, message.frameInfo.isMainFrame, isVideoFullscreen,
                  let visible = body["visible"] as? Bool else { return }
            if videoFullscreenControls != visible { videoFullscreenControls = visible }
            #if DEBUG
            print("[QF-ROTATION] provider controls visible=\(visible)")
            #endif
        case "navAnchor":
            guard SiteBarSlot.forPlatform(platform.id) != nil else { return }
            let anchor = SiteNavAnchor(message: body)
            if anchor != siteNavAnchor { siteNavAnchor = anchor }
        case "airPlayVideoStatus":
            guard message.webView === webView, message.frameInfo.isMainFrame else { return }
            airPlayVideoAvailable = isAirPlayVideoPage && (body["available"] as? Bool == true)
            airPlayVideoRouted = airPlayVideoAvailable && (body["routed"] as? Bool == true)
        case "queueCancelled":
            // A delayed notice from the previous video cannot cancel a newer countdown.
            guard platform.id == "youtube", message.webView === webView, message.frameInfo.isMainFrame,
                  let token = body["token"] as? String, queueCompletion == token else { return }
            queueCompletion = nil
        case "playbackStatus":
            guard message.webView === webView, message.frameInfo.isMainFrame,
                  let status = body["status"] as? String else { return }
            if platform.id == "youtube" {
                if !systemAudioInterruptionActive, !presentation.seeking, status == "paused",
                   let token = body["queueCompletion"] as? String,
                   UUID(uuidString: token) != nil {
                    queueCompletion = token
                } else {
                    queueCompletion = nil
                }
            }
            airPlayVideoAvailable = isAirPlayVideoPage && status != "error" &&
                (body["airPlayVideoAvailable"] as? Bool == true)
            airPlayVideoRouted = airPlayVideoAvailable && (body["airPlayVideoRouted"] as? Bool == true)
            if let position = body["position"] as? NSNumber, position.doubleValue.isFinite {
                playbackPosition = max(0, position.doubleValue)
            }
            playbackWasPlaying = !((body["paused"] as? Bool) ?? true)
            if let request = queueNavigation, request.committed {
                if !request.window.isOpen() || webView.url != request.page || status == "error" {
                    cancelQueueFullscreen()
                } else if status == "playing", playbackWasPlaying,
                          body["queueFullscreenReady"] as? Bool == true {
                    // The first timeupdate or pre-roll must not spend the one fullscreen attempt.
                    queuedFullscreenPage = request.page
                } else if status == "playing", playbackWasPlaying, queuedFullscreenPage == nil,
                          body["queuePreRoll"] as? Bool == true, isApplicationActive,
                          !systemAudioInterruptionActive, !isPictureInPictureActive, !isVideoFullscreen {
                    queueNavigation?.window.observePreRoll()
                }
            }
            let durationValue = (body["duration"] as? NSNumber)?.doubleValue
            let duration = durationValue.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
            if let url = webView.url, let position = playbackPosition {
                // The page sends metadata only when it changes, so the last album stays until a new one arrives.
                if let metadataBody = body["metadata"] as? [String: Any] {
                    nowPlayingAlbum = Self.albumName(from: metadataBody)
                }
                playbackProgressHandler?(url, position, playbackWasPlaying, mediaMetadata(from: body["metadata"], currentURL: url),
                                         nowPlayingAlbum)
            }
            let phase: PlaybackPhase
            switch status {
            case "buffering":
                phase = .buffering
                diagnostics.record(.buffering)
                if state == .loaded { state = .buffering }
            case "playing":
                phase = .playing
                diagnostics.record(.playbackResumed)
                if state == .buffering || state == .playbackError { state = .loaded }
            case "paused":
                phase = .paused
                diagnostics.record(.playbackPaused)
                if state == .buffering { state = .loaded }
            case "error":
                phase = .failed
                diagnostics.record(.playbackFailed)
                if let code = (body["errorCode"] as? NSNumber)?.intValue,
                   let detail = PlaybackDiagnosticOutcome.mediaError(code: code) {
                    diagnostics.record(detail)
                }
                state = state.reportingMediaFailure
            default:
                phase = playbackWasPlaying ? .playing : .paused
            }
            playbackStateHandler?(phase, playbackPosition ?? 0, duration)
        case "pictureInPictureStatus":
            guard PlatformPlaybackCapabilities.forPlatform(platform.id).pictureInPicture.isAvailable,
                  message.frameInfo.isMainFrame else { return }
            guard let request = body["requestID"] as? String, request == pictureInPictureRequest,
                  let active = body["active"] as? Bool else { return }
            isPictureInPictureActive = active
            if !active {
                pictureInPictureRequest = nil
                pictureInPictureDidStop(request: request)
            }
        #if DEBUG
        case "debug":
            print("[QF-TAP]", body["message"] as? String ?? "")
        #endif
        default:
            return
        }
    }

    /// The album from the page's metadata, trimmed and length-limited. Empty or missing is nil.
    /// It is passed to the now-playing state only and never saved with the media record.
    static func albumName(from value: Any?) -> String? {
        guard let values = value as? [String: Any],
              let album = (values["album"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              !album.isEmpty else { return nil }
        return String(album.prefix(180))
    }

    private func mediaMetadata(from value: Any?, currentURL: URL) -> MediaMetadata? {
        guard let values = value as? [String: Any],
              let pageURLString = values["url"] as? String,
              let pageURL = URL(string: pageURLString),
              let currentLink = WatchLaterLinkValidator.validate(currentURL, platforms: [platform]),
              let pageLink = WatchLaterLinkValidator.validate(pageURL, platforms: [platform]),
              currentLink.canonicalKey == pageLink.canonicalKey else { return nil }

        let rawTitle = SavedVideoTitle.pageTitle(values["title"] as? String, platformName: platform.name)
        let rawCreator = (values["creator"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let candidateThumbnailURL = (values["thumbnail"] as? String).flatMap(URL.init(string:))
        let thumbnailURL = candidateThumbnailURL?.scheme?.lowercased() == "https" ? candidateThumbnailURL : nil
        let duration = (values["duration"] as? NSNumber)?.doubleValue
        let validDuration = duration.flatMap { $0.isFinite && $0 > 0 ? $0 : nil }
        let mediaType = MediaType(rawValue: values["mediaType"] as? String ?? "") ?? .unknown
        let hasDetails = thumbnailURL != nil || rawCreator?.isEmpty == false || validDuration != nil
        return MediaMetadata(
            canonicalKey: pageLink.canonicalKey,
            title: rawTitle,
            thumbnailURL: thumbnailURL,
            creatorName: rawCreator.flatMap { $0.isEmpty ? nil : String($0.prefix(180)) },
            creatorArtworkURL: nil,
            duration: validDuration,
            mediaType: mediaType,
            status: hasDetails ? .available : .partial
        )
    }

    private func fail(_ error: Error) {
        guard !hasShutdown else { return }
        cancelLoadWatchdog()
        #if canImport(UIKit)
        refreshControl?.endRefreshing()
        #endif
        let nsError = error as NSError
        endLoadInterval("failed")
        switch LoadFailurePolicy.outcome(domain: nsError.domain, code: nsError.code,
                                         attempt: failedAttempts, pathOnline: pathOnline) {
        case .ignore:
            return
        case .offline:
            diagnostics.isOnline = false
            diagnostics.record(.offline)
            state = .offline
        case .retry(let delay):
            failedAttempts += 1
            retryTask?.cancel()
            diagnostics.record(.retryScheduled)
            let generation = recoveryGeneration.current
            retryTask = Task { [weak self] in
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled, let self, !self.hasShutdown,
                      self.recoveryGeneration.isCurrent(generation), case .loading = self.state else { return }
                guard self.pathOnline != false else {
                    self.diagnostics.record(.offline)
                    self.state = .offline
                    return
                }
                self.reload()
            }
        case .fail:
            // Sign-in failures get provider-specific guidance; any other failure keeps the generic text.
            let failingURL = nsError.userInfo[NSURLErrorFailingURLErrorKey] as? URL
            if LoadFailurePolicy.source(failingURL: failingURL, platform: platform) == .signIn {
                diagnostics.record(.signInFailed)
                state = .error("\(platform.name)'s sign-in page didn't finish loading. Try again, or use Open in Safari to sign in.")
            } else {
                state = .error("Check your connection and try again.")
            }
        }
    }

    /// Reloads a page that couldn't load because the device was offline, once it's back online.
    func connectivityChanged(isOnline: Bool) {
        guard !hasShutdown else { return }
        pathOnline = isOnline
        diagnostics.isOnline = isOnline
        guard isOnline, state == .offline else { return }
        failedAttempts = 0
        reload()
    }
}

extension WebModel: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard !hasShutdown else { return .cancel }
        guard let url = navigationAction.request.url else { return .cancel }
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        let decision = navGuard.decide(url: url, isMainFrame: isMainFrame)
        if isMainFrame, navigationAction.navigationType == .linkActivated, decision != .cancel {
            lastLinkTap = .now
        }
        switch decision {
        case .allow:
            return .allow
        case .redirect(let destination):
            webView.load(URLRequest(url: destination))
            return .cancel
        case .authentication(let destination):
            // The platform's sign-in handing off to its identity provider stays in QuietFeed: in this
            // page, or in a sign-in tab when the person chose that method for this platform.
            if isMainFrame, LoginMethod.preferred(for: platform.id) == .newTab,
               openTab(destination, kind: .authentication) {
                return .cancel
            }
            AuthLog.redirect(platform.id, url: destination, decision: "in-page")
            return .allow
        case .external(let outside):
            // Only leave the app for a link the person tapped. A page's own script or a timed
            // redirect could otherwise bounce them out (to the App Store, say) without asking.
            // A few seconds of grace covers link shims like l.instagram.com, which redirect
            // to the real site after the tap.
            guard let tap = lastLinkTap, Date.now.timeIntervalSince(tap) < Self.externalLinkGrace else {
                return .cancel
            }
            lastLinkTap = nil
            openExternally(outside)
            return .cancel
        case .cancel:
            return .cancel
        }
    }

    /// A new document replaces the page's scripts, including any in-window full screen, so
    /// the app's bar and Close button must come back rather than stay hidden for good.
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        guard !hasShutdown else { return }
        clearAirPlayVideoStatus()
        resetFullscreen()
        if let request = queueNavigation, request.navigation === navigation, request.page == webView.url {
            queueNavigation?.committed = true
        } else {
            cancelQueueFullscreen()
        }
        refreshFullscreen()
        resetPictureInPicture()
        // A new document has no ad in progress; never leave a cover or stop from the previous page.
        clearPrimeFrameState()
        if adNoticeActive { adNoticeActive = false }
        siteNavAnchor = .missing
        revealTopBelowHeader()
        if platform.id == "instagram" { instagramNavigationIDs = []; instagramHeaderIDs = nil; instagramOnProfile = false }
        if platform.id == "facebook" {
            facebookNavigationIDs = []
            facebookComposer = nil
            webView.evaluateJavaScript("""
            window.__quietfeedFacebook?.configure(\(facebookChromeConfiguration));
            window.__quietfeedFacebook?.setHeaderReplaced(\(facebookHeaderReplaced));
            window.__quietfeedFacebook?.refresh();
            """)
        }
        // A page restored from the back-forward cache keeps its scripts; ask it to report again.
        webView.evaluateJavaScript("window.__quietfeedNavAnchor && window.__quietfeedNavAnchor.resend();")
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        if navigationResponse.isForMainFrame, searchNavigation != nil,
           let response = navigationResponse.response as? HTTPURLResponse {
            successfulSearchResponse = (200..<300).contains(response.statusCode) && response.url == retryDestination
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        queueCompletion = nil
        if queueNavigation?.navigation !== navigation { cancelQueueFullscreen() }
        // A link tap or back/forward navigation can bypass load(_:) during backoff.
        recoveryGeneration.invalidate()
        retryTask?.cancel()
        retryTask = nil
        cancelWebsiteSearch()
        if requestedNavigation !== navigation {
            cancelProviderSuggestions(restorePage: false)
            retryDestination = nil
            searchNavigation = nil
            successfulSearchResponse = false
        }
        guard !hasShutdown else { return }
        clearAirPlayVideoStatus()
        state = .loading(progress: webView.estimatedProgress)
        // A new page, account, or session starts unknown until its own check reports.
        cancelAuthCheck()
        setPrimeStall(false)
        authStatus = .unknown
        nowPlayingAlbum = nil
        armLoadWatchdog()
        loadStartedAt = .now
        diagnostics.record(.loadStarted)
        endLoadInterval("superseded")
        loadInterval = Self.signposter.beginInterval("Page load", id: Self.signposter.makeSignpostID(), "\(self.platform.id, privacy: .public)")
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard !hasShutdown else { return }
        if let searchNavigation, searchNavigation === navigation, successfulSearchResponse,
           let account = dataStoreID, PlatformSearchHistory(accountID: account).enabled(for: platform.id),
           let url = webView.url, url == retryDestination,
           let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value,
           PlatformSearchRoute.url(for: platform.id, query: query) == url {
            PlatformSearchHistory(accountID: account).record(query, platformID: platform.id)
        }
        if requestedNavigation === navigation {
            requestedNavigation = nil
            searchNavigation = nil
            retryDestination = nil
        }
        revealTopBelowHeader()
        cancelLoadWatchdog()
        state = .loaded
        endLoadInterval("finished")
        failedAttempts = 0
        retryTask?.cancel()
        retryTask = nil
        if let loadStartedAt {
            diagnostics.record(.loadFinished, elapsed: loadStartedAt.duration(to: .now))
            self.loadStartedAt = nil
        } else {
            diagnostics.record(.loadFinished)
        }
        if primeUnfilteredComparison { restorePlaybackAfterLoad = false }
        if restorePlaybackAfterLoad {
            restorePlaybackAfterLoad = false
            // A deliberate seek to the start differs from an absent restore point.
            let requested = initialResume
            initialResume = nil
            let position = requested?.position ?? playbackPosition.flatMap { $0.isFinite && $0 >= 0 ? $0 : nil } ?? -1
            let shouldPlay = (requested?.play ?? playbackWasPlaying) && !systemAudioInterruptionActive
            if platform.id == "youtube", let requested, let startURL, startURL.path == "/watch" {
                restoreYouTubeWatch(startURL, position: requested.position, shouldPlay: shouldPlay)
            } else {
                webView.evaluateJavaScript("""
                (function () {
                  var attempts = 0;
                  function restore() {
                    var media = document.querySelector('video, audio');
                    if (!media || media.readyState < 1) {
                      if (++attempts < 20) setTimeout(restore, 250);
                      return;
                    }
                    if (\(position) > 0 || (\(position) === 0 && Number.isFinite(media.duration) && media.duration > 0)) {
                      try { media.currentTime = \(position); } catch (e) {}
                    }
                    if (\(shouldPlay)) media.play().catch(function () {}); else media.pause();
                  }
                  restore();
                })();
                """)
            }
        }
        checkProviderAuthStatus(webView)
        #if canImport(UIKit)
        refreshControl?.endRefreshing()
        #endif
    }

    private func restoreYouTubeWatch(_ requested: URL, position: Double, shouldPlay: Bool) {
        guard let link = WatchLaterLinkValidator.validate(requested, platforms: [platform]),
              link.hasStableContentID, let page = webView.url,
              WatchLaterLinkValidator.validate(page, platforms: [platform])?.canonicalKey == link.canonicalKey
        else { return }
        let generation = audioRecoveryGeneration
        let navigation = recoveryGeneration.current
        Task { @MainActor [weak self] in
            for attempt in 0..<20 {
                if attempt > 0 {
                    do { try await Task.sleep(for: .milliseconds(250)) } catch { return }
                }
                guard let self, !self.hasShutdown, !self.isParkedForAudioRecovery, self.activeTab == nil,
                      self.isApplicationActive, !self.systemAudioInterruptionActive,
                      self.audioRecoveryGeneration == generation, self.recoveryGeneration.isCurrent(navigation),
                      self.webView.url == page else { return }
                let result = try? await self.webView.callAsyncJavaScript(BundledScript.source("YouTubeResume"),
                    arguments: ["expectedPage": page.absoluteString, "position": position, "shouldPlay": shouldPlay],
                    in: nil, contentWorld: .defaultClient)
                guard result as? String == "waiting" else { return }
            }
        }
    }

    /// One delayed, read-only check per finished main-frame load. Single-page apps often draw their
    /// header after `didFinish`, so the check waits briefly once. It never polls.
    private func cancelAuthCheck() {
        authCheckGeneration += 1
        authCheckTask?.cancel()
        authCheckTask = nil
    }

    /// Internal (not private) only so lifecycle tests can schedule a check without a live page load.
    func checkProviderAuthStatus(_ webView: WKWebView) {
        cancelAuthCheck()
        guard let script = ProviderAuthProbe.script(for: platform.id) else { return }
        let generation = authCheckGeneration
        authCheckTask = Task { @MainActor [weak self, weak webView] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled, let self, let webView, self.authCheckGeneration == generation,
                  ProviderAuthProbe.allowsHost(webView.url?.host, platformID: self.platform.id) else { return }
            let result = try? await webView.evaluateJavaScript(script)
            guard !Task.isCancelled, self.authCheckGeneration == generation else { return }
            self.authCheckTask = nil
            self.authStatus = ProviderAuthProbe.status(fromScriptResult: result as? String)
            #if DEBUG
            // Status word only; no page content, account data, or cookies.
            print("AUTH-STATUS \(self.platform.id) \(self.authStatus.rawValue)")
            #endif
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        fail(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard !hasShutdown else { return }
        clearPrimeFrameState()
        cancelAuthCheck()
        setPrimeStall(false)
        // The page that reported the notice is gone; never keep its UI.
        if adNoticeActive { adNoticeActive = false }
        cancelLoadWatchdog()
        clearAirPlayVideoStatus()
        resetFullscreen()
        resetPictureInPicture()
        diagnostics.record(.processTerminated)
        // Reload after a crash, but not forever: a page that keeps taking its process down
        // (out of memory, say) would otherwise reload, crash and drain the battery in a loop.
        let now = Date.now
        processTerminations = processTerminations.filter { now.timeIntervalSince($0) < Self.crashWindow } + [now]
        if processTerminations.count > Self.maxCrashReloads {
            state = .error("This page keeps stopping. Reload to try again.")
            return
        }
        restorePlaybackAfterLoad = true
        reload()
    }
}

extension WebModel {
    /// Hands a page outside the platform to Safari or the app that owns it.
    private func openExternally(_ url: URL) {
        #if canImport(UIKit)
        UIApplication.shared.open(url)
        #elseif canImport(AppKit)
        NSWorkspace.shared.open(url)
        #endif
    }
}

extension WebModel: WKUIDelegate {
    /// A new window the page asks for (`target="_blank"`, `window.open`, a sign-in pop-up) opens as an
    /// in-app tab over the page, keeping the opener relationship the page relies on (QF-AUTH-BROWSER-001).
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        makePopup(configuration: configuration, navigationAction: navigationAction, parentID: nil)
    }
}

// MARK: - Extra tabs (QF-AUTH-BROWSER-001)

extension WebModel: BrowserTabOwner {
    /// Opens a page of this platform, or its sign-in, in a new in-app tab. The tab uses this page's
    /// account-specific website data store, and no QuietFeed script runs in it. False when the tab
    /// limit is reached or the address isn't one this platform may open.
    @discardableResult
    func openTab(_ url: URL, kind: BrowserTabKind) -> Bool {
        guard !hasShutdown else { return false }
        switch navGuard.decide(url: url, isMainFrame: true) {
        case .allow, .authentication, .redirect: break
        case .external, .cancel:
            AuthLog.tab(platform.id, event: "refused-destination", kind: kind, count: tabs.count)
            return false
        }
        let config = WKWebViewConfiguration()
        // The same account's persistent store: a sign-in here is this page's sign-in. Never a new store.
        config.websiteDataStore = webView.configuration.websiteDataStore
        #if !os(macOS)
        config.allowsInlineMediaPlayback = true
        #endif
        let view = WKWebView(frame: .zero, configuration: config)
        guard let tab = addTab(view, kind: kind, parentID: nil) else { return false }
        if kind == .authentication {
            AuthLog.auth(platform.id, method: LoginMethod.newTab.rawValue, url: url)
            authStatus = .authenticating
        }
        tab.load(url)
        return true
    }

    func selectTab(_ id: UUID?) {
        cancelWebsiteSearch()
        clearAirPlayVideoStatus()
        activeTabID = id.flatMap { id in tabs.contains { $0.id == id } ? id : nil }
        AuthLog.tab(platform.id, event: id == nil ? "show-page" : "switch", kind: activeTab?.kind ?? .page, count: tabs.count)
    }

    /// Closes the tab and any tab it opened. Website data stays: closing is never signing out.
    func closeTab(_ id: UUID) {
        guard let closing = tabs.first(where: { $0.id == id }) else { return }
        let removed = tabList.remove(id)
        for tab in tabs where removed.contains(tab.id) { tab.tearDown() }
        tabs.removeAll { removed.contains($0.id) }
        if let active = activeTabID, removed.contains(active) {
            activeTabID = closing.parentID.flatMap { parent in tabs.contains { $0.id == parent } ? parent : nil }
        }
        AuthLog.tab(platform.id, event: "close", kind: closing.kind, count: tabs.count)
        if closing.kind != .page { finishSignInCheck(reloadIfNeeded: false) }
    }

    func closeAllTabs(recheck: Bool = true) {
        guard !tabs.isEmpty else { return }
        let hadSignIn = tabs.contains { $0.kind != .page }
        tabList.removeAll()
        tabs.forEach { $0.tearDown() }
        tabs.removeAll()
        activeTabID = nil
        AuthLog.tab(platform.id, event: "close-all", kind: .page, count: 0)
        if recheck && hadSignIn { finishSignInCheck(reloadIfNeeded: false) }
    }

    private func closeBackgroundTabs() {
        for tab in tabs where tab.id != activeTabID && tab.kind == .page { closeTab(tab.id) }
    }

    private func addTab(_ view: WKWebView, kind: BrowserTabKind, parentID: UUID?) -> BrowserTab? {
        let tab = BrowserTab(kind: kind, parentID: parentID, platformID: platform.id, webView: view, owner: self)
        guard tabList.add(tab.id, parent: parentID, kind: kind) else {
            tab.tearDown()
            AuthLog.tab(platform.id, event: "limit", kind: kind, count: tabs.count)
            return nil
        }
        tabs.append(tab)
        cancelWebsiteSearch()
        activeTabID = tab.id
        AuthLog.tab(platform.id, event: "open", kind: kind, count: tabs.count)
        return tab
    }

    /// A pop-up keeps WebKit's related configuration (same data store and process, and `window.opener`),
    /// so a provider's pop-up sign-in can hand its result back to the page that opened it. Only the
    /// script controller is replaced, with an empty one: no QuietFeed script runs in the pop-up.
    private func makePopup(configuration: WKWebViewConfiguration, navigationAction: WKNavigationAction,
                           parentID: UUID?) -> WKWebView? {
        guard !hasShutdown else { return nil }
        if let parentID, !tabs.contains(where: { $0.id == parentID }) { return nil }
        let url = navigationAction.request.url
        if let url, url.absoluteString != "about:blank", !url.absoluteString.isEmpty {
            switch navGuard.decide(url: url, isMainFrame: true) {
            case .allow, .authentication, .redirect:
                break
            case .external(let outside):
                // Scripted pop-ups must not be able to move the person into another app.
                if navigationAction.navigationType == .linkActivated {
                    AuthLog.popup(platform.id, url: outside, decision: "external")
                    openExternally(outside)
                } else {
                    AuthLog.popup(platform.id, url: outside, decision: "blocked")
                }
                return nil
            case .cancel:
                AuthLog.popup(platform.id, url: url, decision: "cancel")
                return nil
            }
        }
        guard !tabList.isFull else {
            AuthLog.popup(platform.id, url: url, decision: "limit")
            return nil
        }
        configuration.userContentController = WKUserContentController()
        let view = WKWebView(frame: .zero, configuration: configuration)
        guard addTab(view, kind: .popup, parentID: parentID) != nil else { return nil }
        AuthLog.popup(platform.id, url: url, decision: "tab")
        if let url, AuthenticationRoutes.isSignInPage(url, platformID: platform.id) { authStatus = .authenticating }
        // WebKit loads the pop-up's request itself into the returned view.
        return view
    }

    func tabDecision(for url: URL) -> NavigationGuard.Decision {
        navGuard.decide(url: url, isMainFrame: true)
    }

    func tabRequestsPopup(_ tab: BrowserTab, configuration: WKWebViewConfiguration,
                          navigationAction: WKNavigationAction) -> WKWebView? {
        makePopup(configuration: configuration, navigationAction: navigationAction, parentID: tab.id)
    }

    /// A sign-in tab that has left the sign-in pages for the platform's own page is done with: it closes,
    /// and the page rechecks its own status. Arriving there is not taken as proof of sign-in.
    func tabDidFinishLoad(_ tab: BrowserTab) {
        guard !hasShutdown, tabs.contains(where: { $0.id == tab.id }),
              tab.kind == .authentication, tab.reachedPlatform else { return }
        AuthLog.result(platform.id, kind: tab.kind, outcome: "returned-to-platform")
        let removed = tabList.remove(tab.id)
        for closing in tabs where removed.contains(closing.id) { closing.tearDown() }
        tabs.removeAll { removed.contains($0.id) }
        if let active = activeTabID, removed.contains(active) { activeTabID = nil }
        finishSignInCheck(reloadIfNeeded: true)
    }

    func tabDidClose(_ tab: BrowserTab) {
        guard !hasShutdown, tabs.contains(where: { $0.id == tab.id }) else { return }
        AuthLog.result(platform.id, kind: tab.kind, outcome: "window-closed")
        closeTab(tab.id)
    }

    func openOutsideApp(_ url: URL) {
        openExternally(url)
    }

    /// After a sign-in tab or pop-up ends. A pop-up hands its result to the page itself, so the page is
    /// only checked. A separate sign-in tab can't tell the page, so the page reloads to read the new
    /// session, unless something is playing; then it is only checked and keeps its playback.
    private func finishSignInCheck(reloadIfNeeded: Bool) {
        guard !hasShutdown else { return }
        if authStatus == .authenticating { authStatus = .unknown }
        if reloadIfNeeded && !playbackWasPlaying {
            AuthLog.result(platform.id, kind: .authentication, outcome: "reload-page")
            reload()
        } else {
            checkProviderAuthStatus(webView)
        }
    }
}

/// WKUserContentController keeps a strong reference to its handler; this breaks the cycle.
@MainActor
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WebModel?

    init(target: WebModel) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.handleMessage(message)
    }
}

/// A music site's own Next, Previous and Play/Pause buttons, pressed when the site hasn't given
/// the lock screen its own track actions. Several selectors each, in priority order.
struct TrackButtons {
    let next: [String]
    let previous: [String]
    let playPause: [String]

    static func forPlatform(_ id: String) -> TrackButtons? {
        switch id {
        case "youtube_music":
            return TrackButtons(
                next: [".next-button", "button[aria-label=\"Next\"]", "button[aria-label=\"Next song\"]"],
                previous: [".previous-button", "button[aria-label=\"Previous\"]", "button[aria-label=\"Previous song\"]"],
                playPause: ["#play-pause-button", "ytmusic-player-bar .play-pause-button"])
        case "spotify":
            return TrackButtons(
                next: ["[data-testid=\"control-button-skip-forward\"]", "button[aria-label=\"Next\"]"],
                previous: ["[data-testid=\"control-button-skip-back\"]", "button[aria-label=\"Previous\"]"],
                playPause: ["[data-testid=\"control-button-playpause\"]",
                            "[data-testid=\"now-playing-bar\"] button[aria-label=\"Play\"]",
                            "[data-testid=\"now-playing-bar\"] button[aria-label=\"Pause\"]"])
        default:
            return nil
        }
    }
}

/// How to find each site's logo in its top bar, the place QuietFeed's Back and Close take.
/// Several selectors per site, so a small redesign still matches one of them.
struct SiteBarSlot {
    /// Selectors for the logo (or the logo's image; the link around it is used), tried in order,
    /// so a broad last resort only counts when the precise ones miss.
    let logo: [String]
    /// The bar the logo sits in, when the site names it; otherwise the logo's pinned ancestor.
    var bar: String? = nil
    static func forPlatform(_ id: String) -> SiteBarSlot? {
        switch id {
        // YouTube and YouTube Music have no slot: their top bars are hidden under the capsule (QF-UNIFIED-HEADER-010).
        case "instagram":
            // Signed out, the wordmark sits mid-page rather than in a bar, so this falls back.
            return SiteBarSlot(logo: ["svg[aria-label=\"Instagram\"]", "a[href=\"/\"] i[aria-label=\"Instagram\"]"])
        case "netflix":
            // The logo is an unlabelled image beside screen-reader text, inside the header's home link.
            return SiteBarSlot(logo: ["[data-uia*=\"logo\" i]", "a.logo", "a[aria-label=\"Netflix\"]",
                                      "header a[href=\"/\"]", "[role=\"banner\"] a[href=\"/\"]",
                                      "header a[href^=\"/\"]:has(svg)", "[role=\"banner\"] a[href^=\"/\"]:has(svg)",
                                      "header svg"])
        case "amazon_prime":
            // The logo is the navigation bar's link named "Home", named by its image rather than
            // a label, so it's also found by where it links.
            return SiteBarSlot(logo: ["[role=\"banner\"] a[aria-label=\"Home\"]", "header a[aria-label=\"Home\"]",
                                      "nav a[aria-label=\"Home\"]", "a[data-testid*=\"logo\" i]",
                                      "[role=\"banner\"] nav a[href*=\"storefront\"]:has(svg, img)",
                                      "header nav a[href*=\"storefront\"]:has(svg, img)",
                                      "[role=\"banner\"] a[href*=\"nb_logo\"]", "header a[href*=\"nb_logo\"]",
                                      "[role=\"banner\"] nav > a:has(svg, img)", "header nav > a:has(svg, img)",
                                      "a[aria-label=\"Prime Video\"]"])
        case "spotify":
            return SiteBarSlot(logo: ["a[aria-label=\"Spotify\"]", "svg[aria-label=\"Spotify\"]"])
        default:
            return nil
        }
    }
}

/// Where a site's own top bar has room for QuietFeed's controls, as reported by the page.
enum SiteNavAnchor: Equatable {
    /// The bar isn't on the page; QuietFeed shows its own controls instead.
    case missing
    /// The bar has scrolled out of view, so the controls go with it.
    case offscreen
    /// The slot's position in the web view, in points: the logo's x-range, the bar's height.
    case visible(CGRect)

    /// Room the page keeps free for Back and Close, two 44pt tap targets.
    static let slotWidth: CGFloat = 88

    init(message body: [String: Any]) {
        switch body["state"] as? String {
        case "offscreen":
            self = .offscreen
        case "visible":
            let value = { (key: String) in CGFloat((body[key] as? NSNumber)?.doubleValue ?? 0) }
            let rect = CGRect(x: value("x"), y: value("y"), width: value("width"), height: value("height"))
            // Ignore anything that couldn't be a top bar, so a page can't place the controls oddly.
            let plausible = rect.height > 0 && rect.height < 200 && rect.minX >= 0 && rect.minX < 4000
                && rect.minY > -200 && rect.minY < 200
            self = plausible ? .visible(rect) : .missing
        default:
            self = .missing
        }
    }
}

/// V6.09: native UI owned by a page report that must be renewed. Without a renewal before
/// `duration` elapses the UI is released. Uses the monotonic clock only.
struct PrimeUILease: Equatable {
    static let duration: Duration = .seconds(12)
    private(set) var expiresAt: ContinuousClock.Instant?

    mutating func renew(at now: ContinuousClock.Instant) { expiresAt = now.advanced(by: Self.duration) }
    mutating func clear() { expiresAt = nil }
    func isActive(at now: ContinuousClock.Instant) -> Bool { expiresAt.map { now < $0 } ?? false }
}
