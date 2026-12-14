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
    private(set) var facebookNavigationIDs: Set<String> = []
    /// Instagram bottom tabs found in the page (ids only, never routes or names).
    private(set) var instagramNavigationIDs: Set<String> = []
    /// Instagram top-row controls found in the page (`ProviderHeaderControl` raw values). Nil until the page reports.
    private(set) var instagramHeaderIDs: Set<String>?
    /// True while the page is the person's own profile (decided in the page; the path is never sent).
    private(set) var instagramOnProfile = false
    /// Whether the page behind the status bar is light (Facebook's white feed). QuietFeed is dark-only, so the
    /// clock is white; a light page gets a soft scrim behind it. Only this single tone is reported.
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

    /// Only an HTTPS image on Facebook's CDN is accepted as the avatar.
    nonisolated static func facebookAvatarURL(_ raw: String?) -> URL? {
        guard let raw, raw.count <= 4096, let url = URL(string: raw), url.scheme == "https",
              let host = url.host?.lowercased(),
              host == "fbcdn.net" || host.hasSuffix(".fbcdn.net") else { return nil }
        return url
    }

    /// Presses Facebook's own composer ("What's on your mind?") or its Photo control.
    func pressFacebookComposer(photos: Bool) {
        guard platform.id == "facebook", !hasShutdown else { return }
        webView.evaluateJavaScript("window.__quietfeedFacebook?.compose(\(photos))")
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

    /// Explicit handoff only. The site renders its own suggestions. Never read them,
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

    static let websiteSearchScript = #"""
    const initialURL = location.href;
    let searchDestination = null;
    window.__quietFeedSearchRequest = requestID;
    const allowedPage = () => window.__quietFeedSearchRequest === requestID &&
      (location.href === initialURL || location.href === searchDestination) && location.origin === 'https://' + expectedHost &&
      !/(?:^|\/)(?:login|log-in|sign-in|signin|auth|oauth|password|checkout|payment|register|signup|sign-up)(?:\/|$)/i.test(location.pathname);
    if (!allowedPage()) return false;
    const visible = el => {
      if (el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled]')) return false;
      const rect = el.getBoundingClientRect(), style = getComputedStyle(el);
      return rect.width > 0 && rect.height > 0 && style.visibility === 'visible' &&
        style.display !== 'none' && Number(style.opacity) > 0;
    };
    window.__quietFeedEndSearch?.();
    const style=document.createElement('style');
    const music=expectedHost==='music.youtube.com', youtube=expectedHost==='m.youtube.com';
    const spotify=expectedHost==='open.spotify.com';
    let opened=false;
    let field;
    function cleanup() {
      style.remove();
      document.removeEventListener('focusout', blur, true);
      window.removeEventListener('pagehide', cleanup);
      if (window.__quietFeedEndSearch===cleanup) delete window.__quietFeedEndSearch;
    }
    function blur(event) {
      if (event.target===field) setTimeout(()=>{ if(document.activeElement!==field) cleanup(); },250);
    }
    try {
      if (music || youtube) {
        // Restore the provider's own search surface below the floating capsule.
        const header=music ? 'ytmusic-nav-bar' : 'ytm-mobile-topbar-renderer';
        style.textContent='html body '+header+' { display:flex !important; position:fixed !important; top:calc(env(safe-area-inset-top) + 60px) !important; left:0 !important; width:100% !important; z-index:2147483640 !important; }';
        document.head.appendChild(style);
        window.__quietFeedEndSearch=cleanup;
        window.addEventListener('pagehide',cleanup);
      }
      const findField = () => Array.from(document.querySelectorAll(
        spotify ? 'input[data-testid="search-input"],input[role="searchbox"],input[type="search"]' :
        'input[data-testid="search-input"],input[data-uia="search-box-input"],input[name="search"],input[aria-label^="Search " i],input[placeholder^="Search " i],ytmusic-search-box input,ytm-searchbox input,input.searchbox-input,input[type="search"],input[role="searchbox"],[role="search"] input,input[name="search_query"],input[aria-label="Search" i],input[placeholder="Search" i]'
      )).find(el => visible(el) && !el.disabled && !el.readOnly &&
        ['text','search'].includes(el.type) && !el.closest('form:has(input[type="password"]),dialog:has(input[type="password"]),[role="dialog"]:has(input[type="password"])') &&
        !el.form?.querySelector('input[type="password"]') && !/username|password|one-time-code|cc-/i.test(el.autocomplete));
      field=findField();
      if (!field) {
        const selector='button[aria-label="Search" i],button[aria-label="Open search" i],button[title="Search" i]' +
          ',button[data-uia="search-box-launcher"],button[data-testid="search-button"],a[href="/search"],a[href="/search/"],a[href="/explore/search/"]' + (music ? ',ytmusic-search-box #search-icon' : '');
        const trigger=Array.from(document.querySelectorAll(selector))
          .find(el=>visible(el) && !el.disabled && !el.closest('form,dialog,[role="dialog"]') && !el.form);
        if (!trigger) return false;
        if (trigger.tagName==='A') {
          if (trigger.origin!==location.origin || trigger.hasAttribute('download') ||
              (trigger.target && trigger.target!=='_self')) return false;
          searchDestination=trigger.href;
        }
        trigger.click();
        for (let i=0; i<12 && !field; i++) {
          await new Promise(resolve=>setTimeout(resolve,80));
          if (!allowedPage()) return false;
          field=findField();
        }
      }
      if (!field || !allowedPage()) return false;
      field.focus();
      if (document.activeElement!==field || !allowedPage() || field!==findField()) return false;
      if (music || youtube) document.addEventListener('focusout',blur,true);
      if (query) {
        Object.getOwnPropertyDescriptor(HTMLInputElement.prototype,'value').set.call(field,query);
        field.dispatchEvent(new Event('input',{bubbles:true}));
      }
      opened=true;
    } finally { if (!opened) cleanup(); }
    return true;
    """#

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

    static let siteShortcutScript = #"""
    if (location.origin !== 'https://' + expectedHost ||
        /\/(login|log-in|sign-in|signin|auth|password|checkout|payment|register|signup)(\/|$)/i.test(location.pathname) ||
        document.querySelector('dialog[open],[aria-modal="true"]:not([aria-hidden="true"])')) return [];
    const previous=window.__quietFeedShortcuts;
    if (selection && (previous?.id!==requestID || previous.url!==location.href)) return [];
    const definitions = social ? [
      ['Messages', ['messages','messaging','inbox','direct messages','chat']],
      ['Notifications', ['notifications','alerts','activity']],
      ['Saved', ['saved','saved posts','saved items','bookmarks']],
      ['Following', ['following','subscriptions']]
    ] : [
      ['Continue Watching', ['continue watching','resume watching','keep watching']],
      ['Watchlist', ['my list','watchlist','my watchlist','my stuff','my queue']],
      ['Skip Intro', ['skip intro','skip opening']],
      ['Skip Recap', ['skip recap']],
      ['Next Episode', ['next episode','play next episode']],
      ['Episodes', ['episodes','episodes & more','seasons and episodes','episodes and more']],
      ['Audio & Subtitles', ['audio & subtitles','audio and subtitles','subtitles and audio','subtitles & audio','audio & captions','subtitles','closed captions']],
      ['Live TV', ['live tv','live channels','tv guide','channel guide']]
    ];
    const targets = new Map();
    for (const el of document.querySelectorAll('a[href],button,[role="tab"],[role="link"],h1,h2,h3,[role="heading"]')) {
      if (el.closest('form,article,[role="article"],dialog,[role="dialog"],[hidden],[inert],[aria-hidden="true"],[disabled],[aria-disabled="true"]') || el.form) continue;
      const heading=el.matches('h1,h2,h3,[role="heading"]');
      const label=(el.getAttribute('aria-label') || el.title || el.textContent || '').trim().replace(/\s+/g,' ').toLowerCase();
      const item=definitions.find(([,aliases])=>aliases.includes(label));
      if (!item || targets.has(item[0])) continue;
      const playback=['Skip Intro','Skip Recap','Next Episode','Audio & Subtitles'].includes(item[0]);
      if (playback && (heading || !el.closest('[data-uia="player"],[data-testid="player"],[data-testid="video-player"],[role="toolbar"],.watch-video,.video-player,.atvwebplayersdk-player-container'))) continue;
      if (!heading) {
        if (el.matches('a')) {
          if (!el.getAttribute("href") || el.origin!==location.origin || el.target && el.target!=='_self' || el.hasAttribute('download')) continue;
        } else if (item[0]==='Following' && !el.matches('[role="tab"]')) continue;
        else if (!playback && !el.matches('[role="tab"]') &&
                   !el.closest('header,nav,[role="navigation"],[role="toolbar"]') &&
                   !el.hasAttribute('aria-haspopup') && !el.hasAttribute('aria-expanded')) continue;
        if (el.hasAttribute('aria-pressed') || el.matches('[role="switch"],[role="checkbox"]')) continue;
      }
      const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
      if (!rect.width || !rect.height || style.visibility!=='visible' || style.display==='none' || style.opacity==='0') continue;
      targets.set(item[0],{el,heading});
    }
    if (!selection) {
      window.__quietFeedShortcuts={id:requestID,url:location.href,items:new Map(
        Array.from(targets, ([key,{el}])=>[key,{ref:new WeakRef(el),href:el.href}]))};
      return Array.from(targets.keys());
    }
    delete window.__quietFeedShortcuts;
    const original=previous.items.get(selection);
    const target=targets.get(selection);
    if (!target || original?.ref.deref()!==target.el || original.href!==target.el.href) return [];
    if (target.heading) target.el.scrollIntoView({block:'center',behavior:'instant'});
    else target.el.click();
    return [selection];
    """#

    /// Opens Facebook's own search (its control or search page) from QuietFeed's Facebook header.
    func openFacebookSearch() {
        guard platform.id == "facebook", !hasShutdown else { return }
        webView.evaluateJavaScript("window.__quietfeedFacebook?.search()")
    }
    @ObservationIgnored private var tiktokPromotionConfiguration = "false"

    func pressFacebookDestination(_ id: String) {
        guard !hasShutdown,
              let destination = PlatformTabs.facebookDestinations.first(where: { $0.id == id }) else { return }
        if facebookNavigationIDs.contains(id) {
            // Facebook's own link: keeps its in-page routing and Back history.
            webView.evaluateJavaScript("window.__quietfeedFacebook?.press('\(id)')")
        } else if let url = PlatformTabs.facebookURL(for: destination, currentURL: currentURL) {
            // No matching link on this page: open the destination in place, same session and history.
            open(url)
        }
    }
    /// Where YouTube Music's own top bar keeps the slot QuietFeed's controls sit in.
    private(set) var siteNavAnchor: SiteNavAnchor = .missing
    private(set) var isVideoFullscreen = false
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
    @ObservationIgnored private var primeKnownFrames: [UUID: WKFrameInfo] = [:]
    @ObservationIgnored private var primeSettingsRevision = 0

    private func syncPrimeFrame(_ frame: WKFrameInfo, id: UUID) {
        let revision = primeSettingsRevision
        Task { @MainActor [weak self] in
            guard let self, self.primeSettingsRevision == revision,
                  self.primeKnownFrames[id] != nil else { return }
            let mode = self.primeRequestedAdMode
            let enabled = self.navGuard.rules.contains { $0.action == FilterRule.Action.skipAds }
            do {
                _ = try await self.webView.callAsyncJavaScript(
                    "window.__stillfeed && window.__stillfeed.syncPrimeSettings(mode, enabled, revision);",
                    arguments: ["mode": mode, "enabled": enabled, "revision": revision],
                    in: frame, contentWorld: .page)
            } catch {
                if self.primeSettingsRevision == revision {
                    self.primeKnownFrames.removeValue(forKey: id)
                }
            }
        }
    }

    private func syncKnownPrimeFrames() {
        primeSettingsRevision += 1
        for (id, frame) in primeKnownFrames { syncPrimeFrame(frame, id: id) }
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
    @ObservationIgnored private var wasPlayingBeforeAudioInterruption = false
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
    static let youTubeStyleVersion = 9
    static let youTubeStyleSource = """
    (function () {
        var VERSION = '\(youTubeStyleVersion)';
        var STYLE_ID = 'qf-youtube-style';
        var CSS = [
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
            '.ytChipShapeChip.ytChipShapeActive { background: var(--qf-cyan) !important; color: var(--qf-bg) !important; border-color: var(--qf-cyan) !important; box-shadow: 0 0 12px var(--qf-glow); }',
            'ytm-chip-cloud-chip-renderer .chip-container { background: var(--qf-chip) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-border) !important; border-radius: var(--qf-radius-pill) !important; }',
            'ytm-chip-cloud-chip-renderer .chip-container[aria-selected="true"], ytm-chip-cloud-chip-renderer[aria-selected="true"] .chip-container { background: var(--qf-cyan) !important; color: var(--qf-bg) !important; border-color: var(--qf-cyan) !important; }',
            'ytm-rich-item-renderer { margin: 0 12px 18px !important; max-width: calc(100% - 24px) !important; }',
            'ytm-rich-item-renderer yt-lockup-view-model, ytm-rich-item-renderer .ytLockupViewModelHost, ytm-rich-item-renderer yt-thumbnail-view-model { max-width: 100% !important; }',
            'ytm-rich-item-renderer yt-thumbnail-view-model, ytm-rich-item-renderer .ytLockupViewModelContentImage { border-radius: var(--qf-radius) !important; overflow: hidden; border: 1px solid var(--qf-border); box-shadow: 0 6px 16px var(--qf-shadow); }',
            'ytm-rich-item-renderer img, ytm-thumbnail-cover img { border-radius: 14px; }',
            // Search results and related videos use the older media-item card (captured on the simulator).
            'ytm-media-item { margin: 0 12px 18px !important; max-width: calc(100% - 24px) !important; }',
            'ytm-media-item .media-item-thumbnail-container { border-radius: var(--qf-radius) !important; overflow: hidden; border: 1px solid var(--qf-border); box-shadow: 0 6px 16px var(--qf-shadow); }',
            'yt-thumbnail-badge-view-model [class*="BadgeShape"] { background: rgba(5, 8, 15, 0.78) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: 8px !important; }',
            '.ytLockupMetadataViewModelTitle { color: var(--qf-text) !important; }',
            'ytm-searchbox input, input.searchbox-input { background: var(--qf-panel) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline) !important; border-radius: var(--qf-radius-pill) !important; caret-color: var(--qf-cyan); }',
            'ytm-comments-entry-point-header-renderer, ytm-slim-video-description-renderer, ytm-structured-description-content-renderer { background: var(--qf-surface) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }',
            // ytm-bottom-sheet-renderer also wraps each card's ⋮ button and bottom-sheet-container is only a wrapper,
            // so the open sheet is styled through its layout container (captured on the simulator).
            'ytm-menu-popup-renderer, ytm-engagement-panel { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); }',
            '.ytSpecBottomSheetLayoutContainer { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-border) !important; border-radius: var(--qf-radius-large) !important; }',
            'ytm-menu-popup-renderer { border-radius: var(--qf-radius) !important; }',
            'ytm-notification-action-renderer { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }',
            '.ytp-play-progress, .ytp-swatch-background-color, .ytProgressBarLineProgressBarPlayed { background: var(--qf-cyan) !important; }',
            '.ytp-scrubber-button, .ytProgressBarPlayheadProgressBarPlayheadDot { background: var(--qf-cyan) !important; }',
            '.ytp-load-progress, .ytProgressBarLineProgressBarLoaded { background: rgba(167, 178, 192, 0.45) !important; }',
            '.ytp-popup { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }'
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
            var edge = Math.round(player.getBoundingClientRect().bottom);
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
    static let youTubeMusicStyleVersion = 9
    static let youTubeMusicStyleSource = """
    (function () {
        var VERSION = '\(youTubeMusicStyleVersion)';
        var STYLE_ID = 'qf-youtube-music-style';
        var CSS = [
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
            'ytmusic-chip-cloud-chip-renderer[is-selected] .gradient-box, ytmusic-chip-cloud-chip-renderer.iron-selected .gradient-box { background: var(--qf-cyan) !important; border-color: var(--qf-cyan) !important; box-shadow: 0 0 12px var(--qf-glow); }',
            'ytmusic-chip-cloud-chip-renderer[is-selected] a, ytmusic-chip-cloud-chip-renderer.iron-selected a, ytmusic-chip-cloud-chip-renderer[is-selected] yt-formatted-string, ytmusic-chip-cloud-chip-renderer.iron-selected yt-formatted-string { color: var(--qf-bg) !important; }',
            'ytmusic-two-row-item-renderer img { border-radius: 14px; }',
            'ytmusic-two-row-item-renderer ytmusic-thumbnail-renderer { border-radius: 14px; border: 1px solid var(--qf-border); box-shadow: 0 6px 16px var(--qf-shadow); }',
            'ytmusic-carousel ytmusic-responsive-list-item-renderer, ytmusic-shelf-renderer ytmusic-responsive-list-item-renderer, ytmusic-item-section-renderer ytmusic-responsive-list-item-renderer { background: var(--qf-surface) !important; border: 1px solid var(--qf-border); border-radius: var(--qf-radius) !important; }',
            // Search result rows sit in a vertical list with its own 16pt leading padding (captured); a matching
            // trailing margin and a gap make them even cards.
            'ytmusic-item-section-renderer ytmusic-responsive-list-item-renderer { margin: 0 16px 8px 0 !important; max-width: calc(100% - 16px) !important; }',
            'ytmusic-carousel-shelf-renderer #previous-items-button, ytmusic-carousel-shelf-renderer #next-items-button { background: var(--qf-chip) !important; border: 1px solid var(--qf-border); border-radius: var(--qf-radius-pill) !important; color: var(--qf-text) !important; }',
            'ytmusic-responsive-list-item-renderer img { border-radius: 8px; }',
            'ytmusic-responsive-list-item-renderer:active, ytmusic-two-row-item-renderer:active { background-color: var(--qf-pressed); }',
            // Explore tiles (captured). The edge is an inset shadow, so a genre tile's coloured border stays.
            'ytmusic-navigation-button-renderer button { background: var(--qf-surface) !important; box-shadow: inset 0 0 0 1px var(--qf-border); border-radius: var(--qf-radius) !important; }',
            'ytmusic-guide-renderer { background: var(--qf-raised) !important; }',

            'ytmusic-guide-entry-renderer[active] { background: var(--qf-selected-fill) !important; }',
            'ytmusic-menu-popup-renderer, ytmusic-multi-page-menu-renderer, tp-yt-paper-listbox { background: var(--qf-sheet) !important; color: var(--qf-text) !important; border: 1px solid var(--qf-hairline); border-radius: var(--qf-radius) !important; }',
            'ytmusic-player-bar { background: var(--qf-bar) !important; border-top: 1px solid var(--qf-border); box-shadow: 0 -6px 18px var(--qf-shadow); color: var(--qf-text); }',
            'ytmusic-player-bar:not([player-page-open]) { left: 12px !important; right: 12px !important; width: auto !important; bottom: 8px !important; border: 1px solid var(--qf-border) !important; border-radius: 20px !important; overflow: hidden; }',
            'ytmusic-player-bar #progress-bar, ytmusic-player-page #progress-bar { --paper-slider-active-color: var(--qf-cyan) !important; --paper-slider-knob-color: var(--qf-cyan) !important; --paper-progress-active-color: var(--qf-cyan) !important; --paper-slider-container-color: rgba(167, 178, 192, 0.25) !important; }',
            '#progress-bar #primaryProgress, #progress-bar .slider-knob-inner { background-color: var(--qf-cyan) !important; border-color: var(--qf-cyan) !important; }',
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
        self.insights = insights
        self.navGuard = NavigationGuard(platform: platform, rules: rules)
        self.diagnostics = PlaybackDiagnostics(
            platformName: platform.name,
            isOnline: true,
            enabledFilterNames: rules.map(\.title)
        )
        super.init()

        let config = WKWebViewConfiguration()
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: dataStoreID)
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
                    self.currentURL = value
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
        observations = obs
        #if canImport(UIKit)
        let center = NotificationCenter.default
        notificationObservers.append(center.addObserver(
            forName: AVAudioSession.didBecomeInactiveNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.hasShutdown else { return }
                self.wasPlayingBeforeAudioInterruption = self.playbackWasPlaying
                self.diagnostics.record(.audioInterrupted)
                self.logPrimeLifecycle("audio-interrupted")
                if self.wasPlayingBeforeAudioInterruption {
                    self.playbackStateHandler?(.interrupted, self.playbackPosition ?? 0, nil)
                }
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

    /// A coherent desktop Safari identity for native Mac, Catalyst, and iPad apps running on Mac.
    private static let macSafariUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 " +
        "(KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    /// Keep official Skip as the default; allow an explicit DEBUG comparison.
    func configurePrimeSkipOnly() {
        guard platform.id == "amazon_prime", !primeUnfilteredComparison else { return }
        webView.evaluateJavaScript("window.__stillfeed && window.__stillfeed.setPrimeAdMode('\(primeRequestedAdMode)');")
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

    func retryPage() {
        failedAttempts = 0
        retryTask?.cancel()
        reload()
    }

    private func load(_ url: URL) {
        cancelWebsiteSearch()
        retryDestination = url
        searchNavigation = nil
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
        logPrimeLifecycle("shutdown")
        cancelAuthCheck()
        primePlaybackStalled = false
        endLoadInterval("shutdown")
        clearPrimeFrameState()
        closeAllTabs(recheck: false)
        isVideoFullscreen = false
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
        guard !hasShutdown else { return }
        diagnostics.record(.audioInterruptionEnded)
        logPrimeLifecycle("audio-interruption-ended")
        guard wasPlayingBeforeAudioInterruption else { return }
        guard let context = notification.userInfo?[AVAudioSession.resumptionContextKey] as? AVAudioSession.ResumptionContext,
              context.recommendation == .shouldResume else {
            wasPlayingBeforeAudioInterruption = false
            playbackStateHandler?(.paused, playbackPosition ?? 0, nil)
            return
        }
        wasPlayingBeforeAudioInterruption = false
        // Prime and Twitch own interruption recovery. The first document media
        // element may be a preview rather than the active player (or live in a child frame).
        guard platform.id != "amazon_prime", platform.id != "twitch" else {
            logPrimeLifecycle("audio-recovery-provider-owned")
            return
        }
        webView.evaluateJavaScript("document.querySelector('video, audio')?.play().catch(function () {});")
        playbackStateHandler?(.playing, playbackPosition ?? 0, nil)
    }
    #endif

    /// A deliberate pause must invalidate both pending resume paths. WebKit's
    /// pause covers embedded players without needing access to their frames.
    func pauseForListeningBreak() {
        guard !hasShutdown else { return }
        backgroundGeneration += 1
        wasPlayingBeforeAudioInterruption = false
        playbackWasPlaying = false
        webView.pauseAllMediaPlayback(completionHandler: nil)
        for tab in tabs { tab.webView.pauseAllMediaPlayback(completionHandler: nil) }
    }

    /// Closing keeps the page for an instant reopen: playback stops as it would on close, but
    /// the page stays loaded in the background.
    func park() {
        guard !hasShutdown else { return }
        cancelWebsiteSearch()
        if platform.id == "youtube" || platform.id == "youtube_music" {
            webView.evaluateJavaScript("window.__quietFeedEndSearch?.()")
        }
        exitPictureInPicture()
        logPrimeLifecycle("park")
        backgroundGeneration += 1
        isVideoFullscreen = false
        webView.evaluateJavaScript("""
        document.querySelectorAll('video, audio').forEach(function (media) { media.pause(); });
        """)
        webView.setAllMediaPlaybackSuspended(true, completionHandler: nil)
    }

    /// Reopening a parked page lets it play again; nothing starts by itself.
    func unpark() {
        guard !hasShutdown else { return }
        logPrimeLifecycle("unpark")
        isApplicationActive = true
        backgroundGeneration += 1
        resetPictureInPicture()
        webView.setAllMediaPlaybackSuspended(false, completionHandler: nil)
    }

    func goBack() {
        if webView.canGoBack { webView.goBack() } else { loadHome() }
    }

    func goForward() {
        guard webView.canGoForward else { return }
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
    static let youtubePresentationSource = #"""
    (() => {
      if (location.origin !== 'https://m.youtube.com' || window.__qfPresentationInstalled) return;
      window.__qfPresentationInstalled=true;
      let nativeVideo=null, previous=false;
      const report=()=>{
        if (nativeVideo && !nativeVideo.isConnected) nativeVideo=null;
        const active=!!(nativeVideo || document.fullscreenElement || document.webkitFullscreenElement);
        if (active===previous) return;
        previous=active;
        window.webkit.messageHandlers.stillfeed.postMessage({type:'videoFullscreen',active});
      };
      document.addEventListener('webkitbeginfullscreen',e=>{
        if(e.target.tagName==='VIDEO') { nativeVideo=e.target; report(); }
      },true);
      document.addEventListener('webkitendfullscreen',e=>{
        if(nativeVideo===e.target) { nativeVideo=null; report(); }
      },true);
      for(const event of ['fullscreenchange','webkitfullscreenchange']) document.addEventListener(event,report,true);
      document.addEventListener('emptied',e=>{
        if(nativeVideo===e.target && !e.target.webkitDisplayingFullscreen) { nativeVideo=null; report(); }
      },true);
      window.addEventListener('pageshow',report);
    })();
    """#

    static let playerActionScript = #"""
    const hosts = { youtube:'m.youtube.com', youtube_music:'music.youtube.com', spotify:'open.spotify.com',
                    amazon_music:'music.amazon.com', pandora:'www.pandora.com' };
    if (!Object.hasOwn(hosts,service) || location.origin !== 'https://' + hosts[service] ||
        /\/(login|signin|sign-in|auth|oauth|password|checkout|payment|register|signup)(\/|$)/i.test(location.pathname) ||
        document.querySelector('dialog[open],[aria-modal="true"]:not([aria-hidden="true"])')) return null;
    const visible = el => {
      if (!el || el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled]')) return false;
      const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
      return rect.width>0 && rect.height>0 && style.visibility==='visible' && style.display!=='none' && style.opacity!=='0';
    };
    const find = (selector, root=document) => Array.from(root.querySelectorAll(selector)).find(visible);
    const press = button => {
      if (!visible(button) || button.closest('form') || button.form) return null;
      if (button.matches('a') && (button.origin!==location.origin || button.hasAttribute('download') ||
          (button.target && button.target!=='_self'))) return null;
      if (button.getAttribute('aria-selected')!=='true' && button.getAttribute('aria-expanded')!=='true') button.click();
      return 'ok';
    };
    const spotify = service==='spotify';
    if (service==='amazon_music' || service==='pandora') {
      const destinations=service==='pandora' ? {
        library:'a[href="/collection"],a[href="/collection/"],nav button[aria-label="My Collection" i]',
        stations:'a[href="/collection/stations"],nav button[aria-label="Stations" i],[role="tab"][aria-label="Stations" i]'
      } : {
        library:'a[href="/library"],a[href="/my/library"],nav button[aria-label="Library" i]',
        playlists:'a[href="/library/playlists"],a[href="/my/playlists"],nav button[aria-label="Playlists" i]',
        queue:'#transport #queueButton,#transport [aria-label="Play Queue" i],music-player [aria-label="Queue" i]'
      };
      if (Object.hasOwn(destinations,action)) return press(find(destinations[action]));
      if (!['inspect','toggle','previous','next'].includes(action)) return null;
    }
    if (action==='queue') {
      if (spotify) return press(find('button[data-testid="control-button-queue"],button[aria-label="Queue" i]'));
      if (service==='youtube') return press(find('button[aria-label="Show queue" i],button[aria-label="Show playlist" i],button[aria-label="Queue" i]'));
      return press(find('button[aria-label="Up next" i],button[aria-label="Queue" i]') ||
        Array.from(document.querySelectorAll('ytmusic-player-page [role="tab"],ytmusic-player-page tp-yt-paper-tab'))
          .find(el=>visible(el) && /^up next$/i.test(el.textContent.trim())));
    }
    if (action==='lyrics' && service==='youtube_music') {
      return press(find('button[aria-label="Lyrics" i]') ||
        Array.from(document.querySelectorAll('ytmusic-player-page [role="tab"],ytmusic-player-page tp-yt-paper-tab'))
          .find(el=>visible(el) && /^lyrics$/i.test(el.textContent.trim())));
    }
    if (spotify && action==='library') return press(find('a[href="/collection"],a[href="/collection/playlists"],button[aria-label="Your Library" i]'));
    if (spotify && action==='playlists') return press(find('a[href="/collection/playlists"],button[aria-label="Playlists" i]') ||
      Array.from(document.querySelectorAll('[data-testid="your-library"] button,nav button'))
        .find(el=>visible(el) && /^playlists$/i.test(el.textContent.trim())));
    if (service==='youtube') {
      if (action!=='speed' || ![0.5,0.75,1,1.25,1.5,1.75,2].includes(value)) return null;
      const player=document.querySelector('#movie_player, .html5-video-player');
      if (!player || player.matches('.ad-showing,.ad-interrupting')) return null;
      const video=find('video.html5-main-video',player) || find('video',player);
      if (!video || video.readyState<2 || video.ended || video.error || !Number.isFinite(video.duration)) return null;
      try { video.playbackRate=value; return video.playbackRate===value ? 'ok' : null; } catch { return null; }
    }
    // Only read controls inside a provider player. A catalog card may also have a Play button.
    const players = {
      spotify: {
        root:'[data-testid="now-playing-bar"],footer[aria-label="Now playing" i]',
        toggle:'[data-testid="control-button-playpause"]',
        previous:'[data-testid="control-button-skip-back"]', next:'[data-testid="control-button-skip-forward"]',
        title:'[data-testid="context-item-info-title"]', artist:'[data-testid="context-item-info-subtitles"]',
        position:'[data-testid="playback-position"]', duration:'[data-testid="playback-duration"]'
      },
      youtube_music: {
        root:'ytmusic-player-bar', toggle:'#play-pause-button,button.play-pause-button',
        previous:'.previous-button,button[aria-label="Previous song" i]', next:'.next-button,button[aria-label="Next song" i]',
        title:'.title', artist:'.byline'
      },
      pandora: {
        root:'.Tuner,[data-qa="tuner"],[data-testid="player-bar"],.PlayerBar',
        toggle:'button[data-qa="play_button"],button[data-qa="pause_button"],button.PlayButton,button.PauseButton,button[aria-label="Play" i],button[aria-label="Pause" i]',
        previous:'button[data-qa="previous_button"],button[aria-label="Previous track" i]',
        next:'button[data-qa="skip_button"],button.SkipButton,button[aria-label="Skip" i],button[aria-label="Next track" i]',
        title:'[data-qa="playing_track_title"],.Tuner__Audio__TrackDetail__title,.Tuner__Audio__TrackDetail__titleLink',
        artist:'[data-qa="playing_artist_name"],.Tuner__Audio__TrackDetail__artist,.Tuner__Audio__TrackDetail__artistLink',
        position:'[data-qa="elapsed_time"],.VolumeDurationControl__Duration__current',
        duration:'[data-qa="total_time"],.VolumeDurationControl__Duration__total'
      },
      amazon_music: {
        root:'#transport, music-player, music-transport, [data-testid="player-bar"]',
        toggle:'#playPauseButton,button[aria-label="Play" i],button[aria-label="Pause" i],music-button[icon-name="play"],music-button[icon-name="pause"]',
        previous:'#previousButton,button[aria-label="Previous" i],music-button[icon-name="previous"]',
        next:'#nextButton,button[aria-label="Next" i],music-button[icon-name="next"]',
        title:'#nowPlayingTitle,[data-testid="track-title"],[slot="title"]',
        artist:'#nowPlayingSubtitle,[data-testid="track-artist"],[slot="subtitle"]',
        position:'#currentTime,[data-testid="elapsed-time"]', duration:'#totalTime,[data-testid="duration"]'
      }
    };
    const spec=players[service];
    if (!spec) return null;
    // Some providers render transport controls inside an open custom element.
    const bar=Array.from(document.querySelectorAll(spec.root)).find(root=>
      !root.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled],form') &&
      (find(spec.toggle,root) || (root.shadowRoot && find(spec.toggle,root.shadowRoot))));
    if (!bar) return null;
    const control=sel=>find(sel,bar) || (bar.shadowRoot && find(sel,bar.shadowRoot));
    const detail=sel=>bar.querySelector(sel) || bar.shadowRoot?.querySelector(sel);
    const toggle=control(spec.toggle);
    const previous=control(spec.previous), next=control(spec.next);
    const metadata=navigator.mediaSession?.metadata;
    const text=sel=>detail(sel)?.textContent?.trim() || '';
    const title=(text(spec.title) || metadata?.title || '').slice(0,200);
    const artist=(text(spec.artist) || metadata?.artist || '').slice(0,200);
    if (!title) return null;
    const artwork=(detail('img')?.src || metadata?.artwork?.[0]?.src || '').slice(0,2000);
    const media=service==='youtube_music' ? document.querySelector('#movie_player video.html5-main-video,ytmusic-player video') : null;
    const clock=sel=>{
      const str=text(sel);
      return /^\d{1,3}(:[0-5]\d){1,2}$/.test(str) ? str.split(':').reduce((s,n)=>60*s+Number(n),0) : 0;
    };
    const position=spec.position ? clock(spec.position) : media?.currentTime;
    const duration=spec.duration ? clock(spec.duration) : media?.duration;
    const seekable=!!(media && !media.ended && !media.error && !media.closest('.ad-showing,.ad-interrupting') &&
      Number.isFinite(duration) && duration>0 && media.seekable?.length);
    const transportLabel=toggle.getAttribute('aria-label') || toggle.getAttribute('icon-name') ||
      toggle.getAttribute('data-qa') || toggle.title || (toggle.matches('.PauseButton') ? 'Pause' : '');
    const playing=media ? !media.paused : /pause/i.test(transportLabel) ? true :
      /^play(?:$|[ _])/i.test(transportLabel) ? false : navigator.mediaSession?.playbackState==='playing';
    const identity=JSON.stringify([service,title,artist,detail('a[href]')?.pathname || '',duration || 0,playing]);
    if (action==='inspect') return JSON.stringify({title,artist,artwork,token:identity,
      playing,
      position:Number.isFinite(position)?Math.max(0,position):0,duration:Number.isFinite(duration)?Math.max(0,duration):0,
      seekable,previous:!!previous,next:!!next});
    if (!token || token!==identity) return null;
    if (action==='toggle') return press(toggle);
    if (action==='previous') return press(previous);
    if (action==='next') return press(next);
    if (action==='seek' && seekable && Number.isFinite(value) && value>=0 && value<=duration) {
      for (let i=0;i<media.seekable.length;i++) {
        if (value>=media.seekable.start(i) && value<=media.seekable.end(i)) {
          media.currentTime=value;
          return 'ok';
        }
      }
    }
    return null;
    """#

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
    func checkMiniVideo(toggle: Bool = false) async -> Bool {
        guard !hasShutdown, !Task.isCancelled, activeTab == nil, !isVideoFullscreen,
              !isPictureInPictureActive, let url = webView.url else { return false }
        let result = try? await webView.callAsyncJavaScript(Self.miniVideoStatusScript,
            arguments: ["toggle": toggle], in: nil, contentWorld: .page)
        return !Task.isCancelled && !hasShutdown && webView.url == url && result as? Bool == true
    }

    static let miniVideoStatusScript = #"""
    const state = window.__quietFeedMiniVideo;
    const video = state?.element?.deref?.();
    if (!video || !video.isConnected || location.href !== state.url || video.currentSrc !== state.source ||
        !document.documentElement.classList.contains('quietfeed-mini-player') ||
        !video.matches('video.quietfeed-mini-player-video') || video.ended || video.error ||
        video.closest('[hidden],[inert],[aria-hidden="true"]') ||
        document.querySelector('dialog[open], [aria-modal="true"]:not([aria-hidden="true"])')) return false;
    const rect=video.getBoundingClientRect(), style=getComputedStyle(video);
    if (rect.width<=0 || rect.height<=0 || style.visibility!=='visible' || style.opacity==='0') return false;
    if (toggle) {
      if (video.paused) {
        try { await video.play(); } catch { return false; }
      } else video.pause();
    }
    return true;
    """#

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
          var selectedVideo = null;
          if (\(enabled ? "true" : "false")) {
            var streaming = \(streaming ? "true" : "false");
            if (document.fullscreenElement || document.pictureInPictureElement ||
                document.querySelector('dialog[open], [aria-modal="true"]:not([aria-hidden="true"])')) return false;
            var videos = Array.from(document.querySelectorAll('video'));
            // Rank just the visible portion. A muted preview below the fold must
            // not replace the movie the viewer is watching.
            var best = -1;
            videos.forEach(function (video) {
              if (video.ended || video.error || video.readyState < 2 || !video.videoWidth ||
                  video.closest('[hidden],[inert],[aria-hidden="true"]')) return;
              var style = getComputedStyle(video);
              if (style.visibility !== 'visible' || Number(style.opacity) === 0) return;
              var b = video.getBoundingClientRect();
              var w = Math.min(innerWidth, b.right) - Math.max(0, b.left);
              var h = Math.min(innerHeight, b.bottom) - Math.max(0, b.top);
              if (w <= 0 || h <= 0) return;
              if (streaming && (video.loop || video.webkitDisplayingFullscreen ||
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
          if (\(enabled ? "true" : "false")) {
            window.__quietFeedMiniVideo = {element: new WeakRef(selectedVideo), url: location.href, source: selectedVideo.currentSrc};
            selectedVideo.classList.add('quietfeed-mini-player-video');
            for (var element = selectedVideo.parentElement; element && element !== document.body; element = element.parentElement) {
              element.classList.add('quietfeed-mini-player-path');
            }
          } else {
            delete window.__quietFeedMiniVideo;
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
        guard let values = value as? [String: Any],
              let pageURLString = values["url"] as? String,
              let pageURL = URL(string: pageURLString),
              let pageLink = WatchLaterLinkValidator.validate(pageURL, platforms: platforms),
              pageLink.canonicalKey == currentLink.canonicalKey else { return nil }
        let platformName = platforms.first(where: { $0.id == pageLink.platformID })?.name ?? platform.name
        let title = SavedVideoTitle.pageTitle(values["title"] as? String, platformName: platformName)
            ?? SavedVideoTitle.fallback(platformName: platformName)
        return (pageLink, title)
    }

    func setPlaybackProgressHandler(_ handler: @escaping (URL, Double, Bool, MediaMetadata?, String?) -> Void) {
        playbackProgressHandler = handler
    }

    func setPlaybackStateHandler(_ handler: @escaping (PlaybackPhase, Double, Double?) -> Void) {
        playbackStateHandler = handler
    }

    /// Reports only coarse media state and playback time. It deliberately sends no URL, title,
    /// account, or media metadata to the native app.
    private static let playbackStatusSource = """
    (function () {
      if (window.__quietfeedPlaybackStatus) return;
      window.__quietfeedPlaybackStatus = true;
      var lastTime = 0;
      var lastMetadataSignature = '';
      function metadata(media) {
        // YouTube Music keeps its document title as "YouTube Music" while a track plays, so the
        // track comes from the page's Media Session there. Other sites keep the page metadata.
        var session = location.hostname === 'music.youtube.com' && navigator.mediaSession && navigator.mediaSession.metadata;
        var art = session && session.artwork && session.artwork.length ? session.artwork[session.artwork.length - 1].src : '';
        var title = (session && session.title) || document.querySelector('meta[property="og:title"]')?.content || document.title || '';
        var thumbnail = art || document.querySelector('meta[property="og:image"]')?.content || '';
        var creator = (session && session.artist) || document.querySelector('meta[name="author"]')?.content || '';
        // Album is shown only in the transient now-playing state; the page's metadata never carries it.
        var album = session && typeof session.album === 'string' ? session.album.trim().slice(0, 180) : '';
        var duration = media && isFinite(media.duration) && media.duration > 0 ? media.duration : 0;
        var type = media && media.tagName === 'AUDIO' ? 'audio' : 'video';
        var signature = [location.href, title, thumbnail, creator, album, Math.round(duration), type].join('|');
        if (signature === lastMetadataSignature) return null;
        lastMetadataSignature = signature;
        return { url: location.href, title: title, thumbnail: thumbnail,
          creator: creator, album: album, duration: duration, mediaType: type };
      }
      function send(status, media) {
        try {
          var pageMetadata = metadata(media);
          window.webkit.messageHandlers.stillfeed.postMessage({
            type: 'playbackStatus', status: status,
            position: media && isFinite(media.currentTime) ? media.currentTime : 0,
            duration: media && isFinite(media.duration) && media.duration > 0 ? media.duration : 0,
            paused: media ? media.paused : true,
            // Standard MediaError code (1-4) only; never the message, which can carry URLs.
            errorCode: status === 'error' && media && media.error ? media.error.code : 0,
            metadata: pageMetadata
          });
        } catch (e) {}
      }
      document.addEventListener('waiting', function (e) { send('buffering', e.target); }, true);
      document.addEventListener('stalled', function (e) { send('buffering', e.target); }, true);
      document.addEventListener('playing', function (e) { send('playing', e.target); }, true);
      document.addEventListener('pause', function (e) { send('paused', e.target); }, true);
      document.addEventListener('error', function (e) {
        if (e.target && /^(VIDEO|AUDIO)$/.test(e.target.tagName || '')) send('error', e.target);
      }, true);
      document.addEventListener('timeupdate', function (e) {
        var now = Date.now();
        if (now - lastTime >= 5000) { lastTime = now; send(e.target.paused ? 'paused' : 'playing', e.target); }
      }, true);
    })();
    """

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
          if (!video) return;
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
            if (document.pictureInPictureEnabled === false || document.pictureInPictureElement || document.fullscreenElement ||
                document.querySelector('dialog[open],[aria-modal="true"]:not([aria-hidden="true"])')) return false;
            if (music && location.origin !== 'https://music.youtube.com') return false;
            const selector = music ? '#movie_player video.html5-main-video,ytmusic-player video' : 'video';
            let video = null, best = -1;
            for (const candidate of document.querySelectorAll(selector)) {
              if (candidate.paused || candidate.ended || candidate.error || candidate.readyState < 2 ||
                  !candidate.videoWidth || candidate.webkitDisplayingFullscreen ||
                  candidate.closest('[hidden],[inert],[aria-hidden="true"],.ad-showing,.ad-interrupting,[data-preview="true"]')) continue;
              const rect = candidate.getBoundingClientRect(), style = getComputedStyle(candidate);
              const width = Math.min(innerWidth, rect.right) - Math.max(0, rect.left);
              const height = Math.min(innerHeight, rect.bottom) - Math.max(0, rect.top);
              if (width <= 0 || height <= 0 || style.visibility !== 'visible' || Number(style.opacity) === 0) continue;
              const score = width * height + (candidate.muted || candidate.volume <= 0 ? 0 : innerWidth * innerHeight);
              if (score > best) { video = candidate; best = score; }
            }
            if (!video || video.disablePictureInPicture || video.hasAttribute('disablepictureinpicture') ||
                video.webkitPresentationMode === 'picture-in-picture') return false;
            window.__quietFeedPiP?.detach();
            const source = video.currentSrc, url = location.href;
            const events = ['enterpictureinpicture','leavepictureinpicture','webkitpresentationmodechanged'];
            const active = () => video.webkitPresentationMode === 'picture-in-picture' ||
              document.pictureInPictureElement === video;
            const detach = () => {
              events.forEach(name=>video.removeEventListener(name, report));
              if (window.__quietFeedPiP === owner) delete window.__quietFeedPiP;
            };
            const owner = {id: requestID, video: new WeakRef(video), detach};
            const report = () => {
              if (window.__quietFeedPiP !== owner) return;
              const showing = active();
              if (!showing) {
                detach();
                window.__quietFeedPiP = {id:requestID, video:new WeakRef(video), source, url,
                  detach() { if (window.__quietFeedPiP===this) delete window.__quietFeedPiP; }};
              }
              window.webkit?.messageHandlers?.stillfeed?.postMessage({
                type:'pictureInPictureStatus', active:showing, requestID
              });
            };
            window.__quietFeedPiP = owner;
            events.forEach(name=>video.addEventListener(name, report));
            try {
              if (video.webkitSupportsPresentationMode?.('picture-in-picture') && video.webkitSetPresentationMode) {
                video.webkitSetPresentationMode('picture-in-picture');
                for (let i=0; i<20 && !active() && window.__quietFeedPiP===owner; i++) {
                  await new Promise(resolve=>setTimeout(resolve,50));
                }
              } else if (document.pictureInPictureEnabled !== false && video.requestPictureInPicture) {
                await video.requestPictureInPicture();
              }
              if (window.__quietFeedPiP===owner && active()) return true;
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
        notePlaybackBeforeBackground()
    }

    func applicationBecameActive(miniPlayerMode: Bool, onMissingVideo: (() -> Void)? = nil) {
        guard !hasShutdown else { return }
        logPrimeLifecycle("app-active")
        isApplicationActive = true
        // Foregrounding must mirror SwiftUI's player state. This only toggles page styling;
        // it does not navigate, replace the media element, or disturb playback state.
        backgroundGeneration += 1
        if miniPlayerMode {
            Task { @MainActor [weak self] in
                guard let self else { return }
                let valid = await self.checkMiniVideo()
                if !valid && self.isApplicationActive { onMissingVideo?() }
            }
        } else {
            setMiniPlayerMode(false)
        }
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
            if (!shouldPause || !video?.isConnected || owner.url !== location.href ||
                owner.source !== video.currentSrc || video.paused || video.ended ||
                video.webkitPresentationMode === 'picture-in-picture' || document.pictureInPictureElement) return;
            video.pause();
            """, arguments: ["requestID": request, "shouldPause": !self.isApplicationActive],
                 in: nil, contentWorld: .page)
        }
    }


    /// Run only at the user's request. The isolated main-frame script returns a fixed
    /// set of booleans and never invokes provider actions or reads text or field values.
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

    static let pageCheckScript = #"""
    if (location.protocol !== 'https:' ||
        /\/(login|log-in|signin|sign-in|signup|sign-up|auth|oauth|authorize|password|checkout|payment|register|callback|account|accounts|billing|purchase|wallet|security|reset-password)(\/|$)/i.test(location.pathname) ||
        document.querySelector('input[type="password"],input[autocomplete="one-time-code"],input[autocomplete^="cc-"]')) {
      return {restricted:true};
    }
    const visible = el => {
      if (!el || el.closest('[hidden],[inert],[aria-hidden="true"],[aria-disabled="true"],[disabled]')) return false;
      const rect=el.getBoundingClientRect(), style=getComputedStyle(el);
      return rect.width>0 && rect.height>0 && rect.bottom>0 && rect.right>0 &&
        rect.top<innerHeight && rect.left<innerWidth && style.visibility==='visible' && style.opacity!=='0';
    };
    const any = selector => Array.from(document.querySelectorAll(selector)).some(visible);
    if (any('dialog[open],[aria-modal="true"]')) return {obstructed:true};
    const search=Array.from(document.querySelectorAll('input[type="search"],input[role="searchbox"],input[name="search_query"],input[placeholder="Search" i],input[aria-label="Search" i],[role="search"] input'))
      .some(el => visible(el) && !el.readOnly && ['text','search'].includes(el.type));
    const videos=Array.from(document.querySelectorAll(musicVideo ?
        '#movie_player video.html5-main-video,ytmusic-player video' : 'video'))
      .filter(v=>visible(v) && !v.closest('[data-preview="true"],.ad-showing,.ad-interrupting'));
    const playing=videos.filter(v=>!v.paused && !v.ended && !v.error && v.readyState>=2 && v.videoWidth>0);
    const pip=playing.some(v=>!v.disablePictureInPicture && !v.hasAttribute('disablepictureinpicture') &&
      document.pictureInPictureEnabled!==false && (typeof v.requestPictureInPicture==='function' ||
        (typeof v.webkitSetPresentationMode==='function' && v.webkitSupportsPresentationMode?.('picture-in-picture'))));
    return {
      search, launcher:any('button[aria-label="Search" i],button[aria-label="Open search" i],button[data-uia="search-box-launcher"],a[href="/search"],a[href="/search/"]'),
      video:videos.length>0, playing:playing.length>0, pip,
      audio:Array.from(document.querySelectorAll('audio,video')).some(m=>!m.paused && !m.ended && !m.error && !m.muted && m.volume>0 && m.readyState>=2),
      style:!!document.querySelector('style#stillfeed-style'),
      banner:!!document.querySelector('[data-stillfeed-hidden="block_ad_banners"]'),
      shelf:!!document.querySelector('[data-stillfeed-hidden="hide_recommendation_rows"]')
    };
    """#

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
        document.querySelectorAll('video, audio').forEach(function (media) {
          if (\(twitch ? "true" : "false")) {
            delete media.__quietfeedWasPlaying;
            if (media.tagName !== 'VIDEO' || media.loop || media.readyState < 2 || !media.videoWidth ||
                media.closest('[hidden],[inert],[aria-hidden="true"],[data-preview="true"],.ad-showing')) return;
            var rect = media.getBoundingClientRect(), style = getComputedStyle(media);
            if (media.webkitPresentationMode !== 'picture-in-picture' && document.pictureInPictureElement !== media &&
                (rect.width <= 0 || rect.height <= 0 || rect.bottom <= 0 || rect.top >= innerHeight ||
                 rect.left >= innerWidth || rect.right <= 0 || style.visibility !== 'visible' || style.opacity === '0')) return;
          }
          media.__quietfeedWasPlaying = !media.paused && !media.ended && !media.muted &&
            media.volume > 0 && !media.error && media.currentSrc
              ? {source: media.currentSrc, url: location.href, generation: \(backgroundGeneration)} : null;
        });
        """)
    }

    /// Called once the app is in the background: keeps going only what was playing a moment ago.
    /// The audio session is activated only then, because a playback session interrupts other
    /// apps' audio, and leaving QuietFeed with a paused video shouldn't stop someone's music.
    func continuePlaybackInBackground() {
        guard !hasShutdown else { return }
        guard playsInBackground, !isApplicationActive, activeTab == nil else { return }
        let generation = backgroundGeneration
        // Twitch and music sites outside YouTube own their transport. Keep their existing audio
        // session available only if they are still playing on background entry.
        let mayResume = platform.id == "youtube" || platform.id == "youtube_music"
        let source = """
        (function () {
          var resumed = 0;
          document.querySelectorAll('video, audio').forEach(function (media) {
            var previous = media.__quietfeedWasPlaying;
            if (!previous || previous.generation !== \(generation)) return;
            delete media.__quietfeedWasPlaying;
            if (previous.url !== location.href || previous.source !== media.currentSrc || media.ended || media.error ||
                media.muted || media.volume <= 0) return;
            if (media.paused) {
              if (!\(mayResume ? "true" : "false")) return;
              media.play().catch(function () {});
            }
            resumed++;
          });
          return resumed;
        })();
        """
        webView.evaluateJavaScript(source) { [weak self] result, _ in
            guard let self, !self.hasShutdown, !self.isApplicationActive, self.activeTab == nil,
                  self.backgroundGeneration == generation,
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
            syncKnownPrimeFrames()
        }
        diagnostics.enabledFilterNames = rules.map(\.title)
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        installScripts(rules, into: controller)
        guard !primeUnfilteredComparison else { return }
        webView.evaluateJavaScript("window.__stillfeed && window.__stillfeed.update(\(Self.json(rules)));")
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

    private static func facebookChromeSource(_ rules: [FilterRule], replacesHeader: Bool) -> String {
        guard let data = try? JSONEncoder().encode(PlatformTabs.facebookDestinations),
              let destinations = String(data: data, encoding: .utf8) else { return "" }
        return #"""
        (function () {
          const hosts = ['facebook.com', 'm.facebook.com', 'www.facebook.com'];
          if (location.protocol !== 'https:' || !hosts.includes(location.hostname)) return;
          const destinations = \#(destinations);
          const navMarker = 'data-quietfeed-facebook-navigation';
          const promoMarker = 'data-quietfeed-facebook-promotion';
          const headerMarker = 'data-quietfeed-facebook-header';
          const tabsMarker = 'data-quietfeed-facebook-tabs';
          const composerMarker = 'data-quietfeed-facebook-composer';
          const destinationControls = 'a[href], button, [role="button"], [role="tab"]';
          let footerEnabled = false;
          let hidePromotion = false;
          let replaceHeader = \#(replacesHeader);
          let searching = false;
          let header;
          let searchControl;
          let tabs;
          let composer;
          let composerControl;
          let photoControl;
          let lastComposerReport;
          let row;
          let links = new Map();
          let pending = false;
          let lastReport;
          const style = document.createElement('style');
          style.textContent = `[${navMarker}], [${promoMarker}], [${headerMarker}], [${tabsMarker}], [${composerMarker}] { display: none !important; }`;
          document.head.appendChild(style);

          function isVisible(node) {
            return node.getClientRects().length > 0 && getComputedStyle(node).visibility === 'visible';
          }

          // Controls inside a row QuietFeed hid itself still count, so the row is not lost and re-shown.
          function isShown(node) {
            return !!node.closest(`[${navMarker}], [${tabsMarker}]`) || isVisible(node);
          }

          function destinationCount(node) {
            const ids = new Set();
            for (const control of node.querySelectorAll(destinationControls)) {
              const id = isShown(control) && destinationID(control);
              if (id) ids.add(id);
            }
            return ids.size;
          }

          // Facebook's tab strip under its top bar (Home, Video, Friends, ...): QuietFeed's footer
          // replaces it. Found by position: a compact full-width strip at the top of the page that
          // holds at least three recognized destinations.
          function syncTabs() {
            if (!tabs?.isConnected || destinationCount(tabs) < 3) {
              tabs?.removeAttribute(tabsMarker);
              tabs = undefined;
              for (const control of document.querySelectorAll(destinationControls)) {
                if (control.closest('article, [role="article"], [role="dialog"]')) continue;
                if (!isVisible(control) || !destinationID(control)) continue;
                if (control.getBoundingClientRect().top + scrollY > 260) continue;
                let strip;
                for (let depth = 0, candidate = control.parentElement; depth < 8 && candidate; depth++, candidate = candidate.parentElement) {
                  if (candidate === document.body || candidate === document.documentElement) break;
                  const rect = candidate.getBoundingClientRect();
                  if (rect.height > 90) break;
                  if (rect.width >= innerWidth * 0.9 && destinationCount(candidate) >= 3) strip = candidate;
                }
                if (!strip) continue;
                tabs = strip;
                break;
              }
            }
            const hide = tabs && replaceHeader;
            if (hide && !tabs.hasAttribute(tabsMarker)) tabs.setAttribute(tabsMarker, '');
            if (!hide) tabs?.removeAttribute(tabsMarker);
          }

          function controlLabel(control) {
            return (control.getAttribute('aria-label') || control.getAttribute('title') || control.textContent || '')
              .replace(/\s+/g, ' ').trim();
          }

          // Facebook's "What's on your mind?" row (avatar, composer, Photo) moves into QuietFeed's header.
          // Found by its composer label near the top of the page; only the avatar's CDN address and
          // whether a Photo control exists are reported.
          function syncComposer() {
            if (!composer?.isConnected || !composerControl?.isConnected) {
              composer?.removeAttribute(composerMarker);
              composer = composerControl = photoControl = undefined;
              for (const control of document.querySelectorAll('a[href], button, [role="button"], [role="textbox"], [tabindex]')) {
                if (control.closest('article, [role="article"], [role="dialog"]')) continue;
                if (!isVisible(control) || !/^what['’]?s on your mind/i.test(controlLabel(control))) continue;
                if (control.getBoundingClientRect().top + scrollY > 400) continue;
                let row;
                for (let depth = 0, candidate = control.parentElement; depth < 8 && candidate; depth++, candidate = candidate.parentElement) {
                  if (candidate === document.body || candidate === document.documentElement) break;
                  const rect = candidate.getBoundingClientRect();
                  if (rect.height > 110) break;
                  if (rect.width >= innerWidth * 0.9) row = candidate;
                }
                if (!row) continue;
                composer = row;
                composerControl = control;
                photoControl = [...row.querySelectorAll('a[href], button, [role="button"], label')]
                  .find(node => node !== control && /photo/i.test(controlLabel(node)));
                break;
              }
            }
            const hide = composer && replaceHeader;
            if (hide && !composer.hasAttribute(composerMarker)) composer.setAttribute(composerMarker, '');
            if (!hide) composer?.removeAttribute(composerMarker);

            let avatar = '';
            const image = composer?.querySelector('img, image');
            const source = image?.currentSrc || image?.src || image?.getAttribute('href') || image?.getAttribute('xlink:href') || '';
            const parsed = URL.parse(source);
            if (parsed?.protocol === 'https:' && /(^|\.)fbcdn\.net$/i.test(parsed.hostname)) avatar = parsed.href;
            const report = composer ? { available: true, avatar, photos: !!photoControl } : { available: false };
            const key = JSON.stringify(report);
            if (key !== lastComposerReport) {
              lastComposerReport = key;
              window.webkit.messageHandlers.stillfeed.postMessage({ type: 'facebookComposer', ...report });
            }
          }

          function isSearchControl(control) {
            const label = (control.getAttribute('aria-label') || control.getAttribute('title') || '').trim();
            if (/^search\b/i.test(label)) return true;
            if (!(control instanceof HTMLAnchorElement)) return false;
            const path = URL.parse(control.href)?.pathname || '';
            return /^\/search\/?$/.test(path);
          }

          // Facebook's own top bar (logo, create, search, Messenger) is replaced by QuietFeed's header.
          // It is the outermost compact, full-width strip near the top that holds Facebook's Search.
          function syncHeader() {
            if (!header?.isConnected || !searchControl?.isConnected) {
              header?.removeAttribute(headerMarker);
              header = undefined;
              searchControl = undefined;
              for (const control of document.querySelectorAll('a[href], button, [role="button"]')) {
                if (control.closest('article, [role="article"], [role="dialog"], main, [role="main"]')) continue;
                if (!isVisible(control) || !isSearchControl(control)) continue;
                if (control.getBoundingClientRect().top > 160) continue;
                let strip;
                for (let depth = 0, candidate = control.parentElement; depth < 10 && candidate; depth++, candidate = candidate.parentElement) {
                  if (candidate === document.body || candidate === document.documentElement) break;
                  if (candidate.matches('main, [role="main"], article, [role="article"]')) break;
                  const rect = candidate.getBoundingClientRect();
                  if (rect.height > 72) break;
                  if (rect.width >= innerWidth * 0.9 && rect.top < 120) strip = candidate;
                }
                if (!strip) continue;
                header = strip;
                searchControl = control;
                break;
              }
            }
            // Keep Facebook's bar visible while a field inside it (its search box) is in use.
            const focused = header?.contains(document.activeElement);
            const hide = header && replaceHeader && !focused && !searching;
            if (hide && !header.hasAttribute(headerMarker)) header.setAttribute(headerMarker, '');
            if (!hide) header?.removeAttribute(headerMarker);
          }

          function destinationID(control) {
            if (control instanceof HTMLAnchorElement) {
              const url = URL.parse(control.href);
              if (url && url.protocol === 'https:' && hosts.includes(url.hostname) &&
                  (!control.target || control.target === '_self') && !control.hasAttribute('download')) {
                const path = '/' + url.pathname.split('/').filter(Boolean).join('/');
                if (!(path === '/watch' && url.searchParams.has('v'))) {
                  const route = destinations.find(destination => destination.paths.some(prefix =>
                    path === prefix || (prefix !== '/' && path.startsWith(prefix + '/'))
                  ))?.id;
                  if (route) return route;
                }
              }
            }
            const label = (control.getAttribute('aria-label') || control.getAttribute('title') || control.textContent || '')
              .replace(/\s+/g, ' ').trim();
            if (/^home\b/i.test(label)) return 'home';
            if (/^(watch|video|reels?)\b/i.test(label)) return 'watch';
            if (/^friends?\b/i.test(label)) return 'friends';
            if (/^groups?\b/i.test(label)) return 'groups';
            if (/^(messenger|messages?)\b/i.test(label)) return 'messages';
            if (/^(notifications?|alerts?)\b/i.test(label)) return 'notifications';
            if (/^marketplace\b/i.test(label)) return 'marketplace';
            if (/^menu\b/i.test(label)) return 'menu';
          }

          function findLinks(candidate) {
            const found = new Map();
            // Notification badges and menu buttons can sit inside the same navigation row. They
            // are not destinations themselves, so inspect only recognized provider anchors.
            for (const control of candidate.querySelectorAll(destinationControls)) {
              if (!isShown(control)) continue;
              const id = destinationID(control);
              if (!id || found.has(id)) continue;
              found.set(id, control);
            }
            if (found.has('home') && found.size >= 4 && found.size <= 8) return found;
          }

          function navigationCandidates() {
            const candidates = new Set(document.querySelectorAll('nav, [role="navigation"], [role="tablist"]'));
            if (row?.isConnected) candidates.add(row);
            if (tabs?.isConnected) candidates.add(tabs);
            // Facebook sometimes renders its primary strip as plain divs. Walk up from recognized
            // visible links and consider only compact ancestors outside feed content and dialogs.
            for (const control of document.querySelectorAll(destinationControls)) {
              if (!isVisible(control) || !destinationID(control)) continue;
              for (let depth = 0, candidate = control.parentElement; depth < 8 && candidate; depth++, candidate = candidate.parentElement) {
                if (candidate === document.body || candidate === document.documentElement) break;
                if (candidate.matches('article, [role="article"], [role="dialog"], main, [role="main"]')) break;
                const rect = candidate.getBoundingClientRect();
                if (rect.width > 0 && rect.height >= 40 && rect.height <= 160) candidates.add(candidate);
              }
            }
            return candidates;
          }

          function syncPromotion() {
            const promotions = new Set();
            if (hidePromotion) {
              for (const control of document.querySelectorAll('a[href], button, [role="button"]')) {
                if (control.closest('article, [role="article"], [role="dialog"], form')) continue;
                const label = (control.getAttribute('aria-label') || control.textContent).trim();
                if (!/^open app$/i.test(label)) continue;

                let banner;
                for (let depth = 0, candidate = control; depth < 8 && candidate; depth++, candidate = candidate.parentElement) {
                  const position = getComputedStyle(candidate).position;
                  if (!['fixed', 'sticky'].includes(position)) continue;
                  const actions = [...candidate.querySelectorAll('a[href], button, [role="button"]')];
                  if (actions.every(action => action === control || action.contains(control) || control.contains(action))) {
                    banner = candidate;
                  }
                  break;
                }
                if (banner) {
                  promotions.add(banner);
                  continue;
                }

                // Facebook can render the promotion as a plain button or wrap it with extra actions.
                // Hiding the exact-label control is the safe fallback when the whole banner is ambiguous.
                promotions.add(control);
              }
            }
            // Facebook may reuse these elements as its routes and prompts change.
            for (const node of document.querySelectorAll(`[${promoMarker}]`)) {
              if (!promotions.has(node)) node.removeAttribute(promoMarker);
            }
            for (const node of promotions) {
              if (!node.hasAttribute(promoMarker)) node.setAttribute(promoMarker, '');
            }
          }

          function sync() {
            pending = false;
            syncPromotion();
            syncHeader();
            syncTabs();
            syncComposer();
            let nextRow;
            let nextLinks;
            const focus = document.activeElement;
            const editing = focus?.isContentEditable || focus?.matches('input, textarea, select');
            const blocked = [...document.querySelectorAll('[role="dialog"], [aria-modal="true"]')].some(isVisible);
            if (footerEnabled && !editing && !blocked && !document.fullscreenElement && !document.webkitFullscreenElement) {
              for (const candidate of navigationCandidates()) {
                // The positional tab strip may sit inside Facebook's main region; it is still navigation.
                if (candidate !== tabs && candidate.closest('article, [role="article"], [role="dialog"], main, [role="main"]')) continue;
                if (candidate !== row && candidate !== tabs && !isVisible(candidate)) continue;
                const found = findLinks(candidate);
                if (!found) continue;
                nextRow = candidate;
                nextLinks = found;
                break;
              }
            }
            if (row !== nextRow) row?.removeAttribute(navMarker);
            row = nextRow;
            links = nextLinks || new Map();
            if (row && !row.hasAttribute(navMarker)) row.setAttribute(navMarker, '');
            const ids = [...links.keys()].sort();
            const report = ids.join(',');
            if (report !== lastReport) {
              lastReport = report;
              window.webkit.messageHandlers.stillfeed.postMessage({type: 'facebookNavigation', ids});
            }
          }

          function schedule() {
            if (pending) return;
            pending = true;
            requestAnimationFrame(sync);
          }

          window.__quietfeedFacebook = {
            configure(footer, promotion) {
              footerEnabled = footer;
              hidePromotion = promotion;
              schedule();
            },
            refresh() {
              lastReport = undefined;
              lastComposerReport = undefined;
              searching = false;
              schedule();
            },
            setHeaderReplaced(value) {
              replaceHeader = value;
              schedule();
            },
            press(id) {
              const link = links.get(id);
              if (link?.isConnected && destinationID(link) === id) link.click();
              else schedule();
            },
            // QuietFeed's composer row presses Facebook's own composer or Photo control.
            compose(photos) {
              const control = photos ? photoControl : composerControl;
              if (control?.isConnected) control.click();
              else schedule();
            },
            // QuietFeed's Search: Facebook's own search page or control, never a constructed query.
            search() {
              if (searchControl?.isConnected && searchControl instanceof HTMLAnchorElement) {
                location.assign(searchControl.href);
              } else if (searchControl?.isConnected) {
                // A button opens Facebook's in-bar search field, so show the bar while it is in use.
                searching = true;
                header?.removeAttribute(headerMarker);
                searchControl.click();
              } else {
                location.assign('/search/');
              }
            }
          };
          document.addEventListener('focusout', event => {
            if (searching && !(header && header.contains(event.relatedTarget))) {
              setTimeout(() => {
                if (!header?.contains(document.activeElement)) { searching = false; schedule(); }
              }, 300);
            }
          });
          new MutationObserver(schedule).observe(document.documentElement, {
            childList: true, subtree: true, characterData: true, attributes: true,
            attributeFilter: ['href', 'role', 'aria-label', 'aria-hidden', 'hidden', 'class', 'style']
          });
          for (const event of ['focusin', 'focusout', 'fullscreenchange', 'webkitfullscreenchange']) {
            document.addEventListener(event, schedule);
          }
          window.addEventListener('pageshow', window.__quietfeedFacebook.refresh);
          window.addEventListener('resize', schedule);
          window.__quietfeedFacebook.configure(\#(facebookChromeOptions(rules)));
        })();
        """#
    }

    /// Facebook's and Instagram's "Get the full experience" / "Open the app" pop-ups (they also appear over Reels).
    /// Only a dialog that is about the app is touched. Its own Close / Not now control is pressed first so the site
    /// closes the pop-up itself and swiping stays unlocked; a sheet with no dismiss control (Facebook's reel
    /// "Log in" sheet) or one that ignores the press is hidden instead (QF-SOCIAL-058).
    /// Reports whether the page under the status bar is light: the first opaque background found from the
    /// element at the top centre upwards. Checked on scroll and navigation at most twice a second; only a
    /// change is posted, and nothing about the page's content.
    private static let pageToneSource = #"""
    (function () {
      if (location.protocol !== 'https:' || window.__quietfeedPageTone) return;
      window.__quietfeedPageTone = true;
      let last, pending = false, lastRun = 0;
      function background(node) {
        for (; node && node.nodeType === 1; node = node.parentElement) {
          const match = /rgba?\(([^)]+)\)/.exec(getComputedStyle(node).backgroundColor || '');
          if (!match) continue;
          const [r, g, b, a = 1] = match[1].split(',').map(Number);
          if (a > 0.5) return [r, g, b];
        }
        return null;
      }
      function check() {
        pending = false;
        lastRun = Date.now();
        const rgb = background(document.elementFromPoint(innerWidth / 2, 4)) || background(document.body)
          || background(document.documentElement);
        // No background of its own means the browser's canvas shows: white unless the page opts into dark.
        const light = rgb ? (0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]) / 255 > 0.6
          : !/dark/.test(getComputedStyle(document.documentElement).colorScheme || '');
        if (light === last) return;
        last = light;
        window.webkit.messageHandlers.stillfeed.postMessage({ type: 'pageTone', light });
      }
      function schedule() {
        if (pending) return;
        pending = true;
        setTimeout(check, Math.max(0, 500 - (Date.now() - lastRun)));
      }
      addEventListener('scroll', schedule, { passive: true, capture: true });
      addEventListener('popstate', schedule);
      addEventListener('pageshow', schedule);
      setInterval(schedule, 2000);
      schedule();
    })();
    """#

    private static let appExperiencePromptSource = #"""
    (function () {
      if (location.protocol !== 'https:' || !/(^|\.)(facebook|instagram)\.com$/i.test(location.hostname)) return;
      const about = /get the full (app )?experience|open (the )?(facebook|instagram)( app)?|use the app|get the app/i;
      const dismiss = /^(close|not now|no thanks|maybe later|dismiss)$/i;
      const marker = 'data-quietfeed-app-prompt';
      const style = document.createElement('style');
      style.textContent = `[${marker}] { display: none !important; }`;
      (document.head || document.documentElement).appendChild(style);
      const pressed = new WeakMap();
      let pending = false;
      function name(node) {
        return (node.getAttribute('aria-label') || node.textContent || '').replace(/\s+/g, ' ').trim();
      }
      // React sites listen for pointer/mouse events, not only click.
      function press(node) {
        const init = { bubbles: true, cancelable: true, view: window };
        for (const type of ['pointerdown', 'mousedown', 'pointerup', 'mouseup']) {
          const Event = type.startsWith('pointer') && window.PointerEvent ? PointerEvent : MouseEvent;
          node.dispatchEvent(new Event(type, init));
        }
        node.click();
      }
      // The pop-up's whole layer: its fixed-position wrapper also holds the backdrop and, on some sites, the X.
      // Never a wrapper that holds the video itself.
      function layer(dialog) {
        let root = dialog;
        for (let node = dialog.parentElement; node && node !== document.body; node = node.parentElement) {
          if (getComputedStyle(node).position === 'fixed') root = node;
        }
        return root.querySelector('video') ? dialog : root;
      }
      const reelStyle = document.createElement('style');
      const reelFrame = 'data-quietfeed-reel-frame';
      const reelPage = 'data-quietfeed-reel-page';
      reelStyle.textContent = `html[${reelPage}], html[${reelPage}] body, html[${reelPage}] body > div {
        background: #000 !important; }`;
      (document.head || document.documentElement).appendChild(reelStyle);
      let lastReelSync = 0;
      let resizeRequests = 0;
      function clearReelMarks() {
        resizeRequests = 0;
        for (const node of document.querySelectorAll(`[${reelFrame}]`)) node.style.removeProperty('transform');
        for (const node of document.querySelectorAll(`[${reelFrame}]`)) node.removeAttribute(reelFrame);
        document.documentElement.removeAttribute(reelPage);
      }
      // Facebook's reel viewer is a fixed box sized once (698 pt with 648 pt reels on a 874 pt screen: the
      // screen minus QuietFeed's header and footer, which were showing on the feed). Forcing its height broke
      // Facebook's swiping, so Facebook is asked to measure again with a resize event, which it handles
      // itself. Until it fills the screen (or if it never does) the box is centred on a black page.
      function fillFacebookReels() {
        document.documentElement.setAttribute(reelPage, '');
        const video = [...document.querySelectorAll('video')].find(v => v.getBoundingClientRect().height > 0);
        if (!video) return;
        let list;
        for (let node = video; node && node !== document.body; node = node.parentElement) {
          if (/y/.test(getComputedStyle(node).scrollSnapType)) { list = node; break; }
        }
        const frame = list && list.parentElement;
        if (!frame || frame === document.body) return;
        for (const node of document.querySelectorAll(`[${reelFrame}]`)) {
          if (node !== frame) { node.style.removeProperty('transform'); node.removeAttribute(reelFrame); }
        }
        frame.setAttribute(reelFrame, '');
        const height = frame.offsetHeight;
        if (height > 0 && height < innerHeight - 1 && resizeRequests < 6) {
          resizeRequests += 1;
          window.dispatchEvent(new Event('resize'));
        }
        const offset = height > 0 && height < innerHeight ? Math.round((innerHeight - height) / 2) : 0;
        const value = `translateY(${offset}px)`;
        if (frame.style.getPropertyValue('transform') !== value) frame.style.setProperty('transform', value, 'important');
      }
      function syncReelPage() {
        if (!/^\/reels?(\/|$)/.test(location.pathname)) { clearReelMarks(); return; }
        const now = Date.now();
        if (now - lastReelSync < 300) { setTimeout(schedule, 320); return; }
        lastReelSync = now;
        if (/(^|\.)facebook\.com$/i.test(location.hostname)) fillFacebookReels();
      }
      function sync() {
        pending = false;
        syncReelPage();
        const now = Date.now();
        for (const dialog of document.querySelectorAll('[role="dialog"], [aria-modal="true"]')) {
          if (dialog.closest(`[${marker}]`) || !dialog.getClientRects().length) continue;
          const text = ((dialog.getAttribute('aria-label') || '') + ' ' + (dialog.textContent || '')).slice(0, 600);
          if (!about.test(text)) continue;
          const root = layer(dialog);
          const control = [...root.querySelectorAll('button, [role="button"], a[role="button"]')]
            .find(c => dismiss.test(name(c)));
          const at = pressed.get(dialog);
          if (control && at === undefined) { pressed.set(dialog, now); press(control); setTimeout(schedule, 1600); continue; }
          if (control && now - at < 1500) { setTimeout(schedule, 1600); continue; }
          root.setAttribute(marker, '');
        }
      }
      function schedule() {
        if (pending) return;
        pending = true;
        requestAnimationFrame(sync);
      }
      new MutationObserver(schedule).observe(document.documentElement, { childList: true, subtree: true });
      schedule();
    })();
    """#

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
          function press(node) {
            const init = { bubbles: true, cancelable: true, view: window };
            for (const type of ['pointerdown', 'mousedown', 'pointerup', 'mouseup']) {
              const Event = type.startsWith('pointer') && window.PointerEvent ? PointerEvent : MouseEvent;
              node.dispatchEvent(new Event(type, init));
            }
            node.click();
          }

          // The pop-up's whole layer: its fixed-position wrapper also holds the backdrop and, on some sites, the X.
          // Never a wrapper that holds the video itself.
          function layer(dialog) {
            let root = dialog;
            for (let node = dialog.parentElement; node && node !== document.body; node = node.parentElement) {
              if (getComputedStyle(node).position === 'fixed') root = node;
            }
            return root.querySelector('video') ? dialog : root;
          }

          function sync() {
            pending = false;
            let promotion;
            if (enabled) {
              for (const dialog of document.querySelectorAll('[role="dialog"], [aria-modal="true"]')) {
                if (!/get the full app experience/i.test(text(dialog)) || !/open tiktok|not now/i.test(dialog.textContent || '')) continue;
                const root = layer(dialog);
                if (!root.hasAttribute(marker) && !dialog.getClientRects().length) continue;
                // TikTok's own dismiss control: its X is labelled "Not now" for assistive tech and may sit beside the card.
                const close = [...root.querySelectorAll('button, [role="button"]')].find(control => {
                  if (/^(close|dismiss|not now|no thanks|maybe later)$/i.test(text(control))) return true;
                  const rect = control.getBoundingClientRect();
                  return !text(control) && rect.width > 0 && rect.height > 0 && rect.width <= 72 && rect.height <= 72;
                });
                // Pressing lets TikTok close the pop-up itself and unlock scrolling. Hiding it with CSS is the fallback
                // when no dismiss control exists or the press is ignored for 1.5s.
                const at = pressed.get(dialog);
                if (close && at === undefined && !root.hasAttribute(marker)) { pressed.set(dialog, Date.now()); press(close); setTimeout(schedule, 1600); }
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
            attributeFilter: ['role', 'aria-label', 'aria-modal', 'hidden', 'class', 'style']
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
    private static let redditUnifiedHeaderSource = #"""
    (function () {
      if (!/(^|\.)reddit\.com$/i.test(location.hostname)) return;
      const marker = 'data-quietfeed-reddit-header';
      const style = document.createElement('style');
      style.textContent = `[${marker}] { display: none !important; }`;
      document.head.appendChild(style);
      let header;
      let menu;
      let search;
      let pending = false;

      function label(node) {
        return (node?.getAttribute('aria-label') || node?.getAttribute('title') || node?.textContent || '')
          .replace(/\s+/g, ' ').trim();
      }
      function visible(node) {
        return !!node && node.getClientRects().length > 0 && getComputedStyle(node).visibility === 'visible';
      }
      function sync() {
        pending = false;
        if (header?.isConnected && menu?.isConnected && search?.isConnected) return;
        header?.removeAttribute(marker);
        header = menu = search = undefined;
        const bars = document.querySelectorAll('shreddit-header, reddit-header-large, header');
        for (const bar of bars) {
          if (!visible(bar) || bar.getBoundingClientRect().top > 180) continue;
          const controls = [...bar.querySelectorAll('a[href], button, [role="button"], input, [role="searchbox"], [slot]')];
          const foundMenu = controls.find(node =>
            /^(open )?(navigation )?menu$/i.test(label(node)) ||
            /hamburger/i.test(node.getAttribute('slot') || '')
          );
          const foundSearch = controls.find(node =>
            /^search\b/i.test(label(node)) || node.matches('input[type="search"], [role="searchbox"], a[href^="/search"]')
          );
          if (!foundMenu || !foundSearch) continue;
          header = bar;
          menu = foundMenu;
          search = foundSearch;
          header.setAttribute(marker, '');
          return;
        }
      }
      function schedule() {
        if (pending) return;
        pending = true;
        requestAnimationFrame(sync);
      }
      window.__quietfeedRedditHeader = {
        press(kind) {
          sync();
          const control = kind === 'menu' ? menu : search;
          if (!control) return false;
          if (typeof control.click === 'function') control.click();
          else control.focus?.();
          return true;
        }
      };
      new MutationObserver(schedule).observe(document.documentElement, { childList: true, subtree: true, attributes: true,
        attributeFilter: ['aria-label', 'title', 'slot', 'href'] });
      sync();
    })();
    """#

    /// Moves Instagram's account chevron, Create and Activity controls into QuietFeed's capsule.
    /// The website bar is hidden only after every replacement control is found in one compact top row.
    private static let instagramUnifiedHeaderSource = #"""
    (function () {
      if (!/(^|\.)instagram\.com$/i.test(location.hostname)) return;
      const headerMarker = 'data-quietfeed-instagram-header';
      const navMarker = 'data-quietfeed-instagram-nav';
      const style = document.createElement('style');
      // The top row collapses and turns invisible rather than display:none: Instagram anchors its create menu
      // to its +, which needs a real position, so the menu opens just below QuietFeed's header.
      // On Reels, Instagram sizes each reel to leave room for its own tab bar, and QuietFeed's footer is
      // hidden there, so the tab bar stays (as in the app) instead of leaving a gap showing the next reel.
      style.textContent = `html:not([data-quietfeed-reels]) [${navMarker}] { display: none !important; }
        [${headerMarker}] { visibility: hidden !important; height: 0 !important; min-height: 0 !important;
          max-height: 0 !important; padding: 0 !important; border: 0 !important; overflow: visible !important; }
        [${headerMarker}] [role="dialog"], [${headerMarker}] [role="menu"], [${headerMarker}] [role="listbox"] {
          visibility: visible !important; }`;
      document.head.appendChild(style);
      function markReels() {
        document.documentElement.toggleAttribute('data-quietfeed-reels', /^\/reels?(\/|$)/.test(location.pathname));
      }
      markReels();
      setInterval(markReels, 400);
      let header, nav;
      let controls = {};
      let links = {};
      let reported = null;
      // The person's own profile path, kept only in this page so Profile works where Instagram
      // draws no tab bar (Messages, Notifications). Never sent to the app.
      let profilePath = null;
      let revealTimer;
      let revealed = false;
      let avatar = null;
      let pending = false;
      let lastScan = 0;

      // Every accessible name on the control and inside it (Instagram puts the chevron's
      // "Down chevron icon" next to the "Instagram" logo label, so the first label is not enough).
      // Read here only to recognise the control; never sent to the app.
      function labels(node) {
        if (!node) return [];
        const nodes = [node, ...node.querySelectorAll('[aria-label], [title], title, img[alt]')];
        const found = nodes.map(n => n.tagName === 'title' ? n.textContent
          : (n.getAttribute('aria-label') || n.getAttribute('title') || n.getAttribute('alt') || ''));
        found.push(node.textContent || '');
        return found.map(v => (v || '').replace(/\s+/g, ' ').trim()).filter(Boolean);
      }
      function matches(node, pattern) { return labels(node).some(v => pattern.test(v)); }
      // A full touch-like press for controls that ignore a plain click (Instagram's +).
      function tap(node) {
        const target = node.querySelector('svg') || node;
        const init = { bubbles: true, cancelable: true, composed: true, view: window, button: 0, buttons: 1,
          pointerId: 1, pointerType: 'touch', isPrimary: true };
        for (const [Type, name] of [[window.PointerEvent || MouseEvent, 'pointerdown'], [MouseEvent, 'mousedown'],
                                    [window.PointerEvent || MouseEvent, 'pointerup'], [MouseEvent, 'mouseup']]) {
          try { target.dispatchEvent(new Type(name, init)); } catch (e) {}
        }
        node.click();
      }
      // A control in a row QuietFeed hid still counts as present, so the row is not re-shown.
      function inHeader(node) { return !!node.closest(`[${headerMarker}]`); }
      function inNav(node) { return !!node.closest(`[${navMarker}]`); }
      function insideHidden(node) { return inHeader(node) || inNav(node); }
      function visible(node) {
        return insideHidden(node)
          || (node.getClientRects().length > 0 && getComputedStyle(node).visibility === 'visible');
      }
      function fresh(row, nodes) {
        return row?.isConnected && nodes.length > 0 && nodes.every(n => n?.isConnected && row.contains(n));
      }
      // The outermost compact row holding every control, so a fixed bar's own box goes too (no empty strip).
      function commonRow(values, fits) {
        let row;
        for (let candidate = values[0]?.parentElement, depth = 0;
             candidate && depth < 12; candidate = candidate.parentElement, depth++) {
          if (candidate === document.body || candidate === document.documentElement) break;
          if (!values.every(v => candidate.contains(v))) continue;
          if (candidate.hasAttribute(headerMarker) || candidate.hasAttribute(navMarker)) return candidate;
          const rect = candidate.getBoundingClientRect();
          if (rect.height > 0 && rect.height <= 100 && rect.width >= innerWidth * 0.7 && fits(rect)) row = candidate;
          else if (row) break;
        }
        return row;
      }
      // Instagram's bottom tab links, by route. Profile is the one-segment link labelled as a profile.
      function navKind(link) {
        const href = (link.getAttribute('href') || '').split(/[?#]/)[0];
        if (href === '/') return 'home';
        if (/^\/explore\/?$/.test(href)) return 'explore';
        if (/^\/reels\/?$/.test(href)) return 'reels';
        if (/^\/direct\/inbox\/?$/.test(href)) return 'direct';
        if (/^\/[A-Za-z0-9._]+\/?$/.test(href) && matches(link, /profile/i)) return 'profile';
      }
      function syncHeader(candidates) {
        header?.removeAttribute(headerMarker);
        header = undefined;
        controls = {};
        const top = candidates.filter(c => !inNav(c) && (inHeader(c) || c.getBoundingClientRect().top < 180
          && c.getBoundingClientRect().height <= 80));
        controls.accountMenu = top.find(c => matches(c, /chevron|switch accounts?|account menu|select account/i));
        controls.create = top.find(c => matches(c, /^(new post|create|create new post|new)$/i));
        controls.activity = top.find(c => matches(c, /^(notifications?|activity|activity feed)$/i));
        // The account chevron exists only with several accounts; Create and Activity are always there.
        if (!controls.accountMenu) delete controls.accountMenu;
        if (!controls.create || !controls.activity) { controls = {}; return; }
        header = commonRow(Object.values(controls), rect => rect.top < 180);
        if (header) header.setAttribute(headerMarker, ''); else controls = {};
      }
      function syncNav(candidates) {
        nav?.removeAttribute(navMarker);
        nav = undefined;
        links = {};
        const bottom = candidates.filter(link => link.tagName === 'A' && !inHeader(link)
          && (inNav(link) || link.getBoundingClientRect().top >= innerHeight - 140));
        // Fixed routes first; they locate the tab bar.
        for (const link of bottom) {
          const kind = navKind(link);
          if (kind && kind !== 'profile' && !links[kind]) links[kind] = link;
        }
        // Hidden only when Home and at least two other tabs are found in one bottom row.
        if (links.home && Object.keys(links).length >= 3) {
          nav = commonRow(Object.values(links), rect => rect.bottom >= innerHeight - 8);
        }
        if (!nav) { links = {}; return; }
        // Profile only from inside that bar: feed suggestions near the bottom also link to profiles.
        links.profile = bottom.find(link => nav.contains(link) && navKind(link) === 'profile');
        if (links.profile) {
          profilePath = links.profile.getAttribute('href').split(/[?#]/)[0].replace(/\/?$/, '/');
          const img = links.profile.querySelector('img[src^="https://"]');
          if (img) avatar = img.getAttribute('src');
        }
        else delete links.profile;
        nav.setAttribute(navMarker, '');
      }
      function report() {
        const ids = Object.keys(links);
        if (profilePath && !ids.includes('profile')) ids.push('profile');
        ids.sort();
        const onProfile = !!profilePath && (location.pathname.replace(/\/?$/, '/') === profilePath);
        const headerIDs = Object.keys(controls).sort();
        const key = ids.join(',') + '|' + headerIDs.join(',') + '|' + onProfile + '|' + avatar;
        if (key === reported) return;
        reported = key;
        try {
          window.webkit.messageHandlers.stillfeed.postMessage({ type: 'instagramNavigation', ids, header: headerIDs, onProfile, avatar });
        } catch (e) {}
      }
      // Instagram sometimes draws a second copy of a row (on scroll or after navigating) while the hidden
      // one stays connected. Once a row is replaced, any visible copy of its controls is hidden too.
      function shown(node) {
        if (insideHidden(node) || !node.getClientRects().length) return false;
        const rect = node.getBoundingClientRect();
        return rect.height > 0 && rect.bottom > 0 && rect.top < innerHeight;
      }
      function hideStrays() {
        if (header && !revealed) {
          for (const icon of document.querySelectorAll('svg[aria-label="New post"], svg[aria-label="Create"], svg[aria-label="Notifications"]')) {
            if (!shown(icon) || icon.getBoundingClientRect().top >= 180) continue;
            commonRow([icon], rect => rect.top < 180)?.setAttribute(headerMarker, '');
          }
        }
        if (nav) {
          for (const link of document.querySelectorAll('a[href="/"], a[href="/explore/"], a[href="/direct/inbox/"], a[href="/reels/"]')) {
            if (!shown(link) || link.getBoundingClientRect().top < innerHeight - 140) continue;
            commonRow([link], rect => rect.bottom >= innerHeight - 8)?.setAttribute(navMarker, '');
          }
        }
      }
      function sync() {
        pending = false;
        const headerOK = fresh(header, Object.values(controls));
        const navOK = fresh(nav, Object.values(links));
        if (!(headerOK && navOK)) {
          // One query for both rows, and only when one of them changed.
          lastScan = Date.now();
          const candidates = [...document.querySelectorAll('a[href], button, [role="button"]')].filter(visible);
          if (!headerOK) syncHeader(candidates);
          if (!navOK) syncNav(candidates);
        }
        hideStrays();
        report();
      }
      // Coalesced to one pass per frame, and at most one full scan every 250 ms while a row is missing.
      function schedule() {
        if (pending) return;
        pending = true;
        const wait = 250 - (Date.now() - lastScan);
        if (wait > 0) setTimeout(() => requestAnimationFrame(sync), wait); else requestAnimationFrame(sync);
      }
      window.__quietfeedInstagramHeader = {
        press(kind) {
          sync();
          const control = controls[kind] || links[kind];
          if (!control) {
            if (kind === 'profile' && profilePath) { location.assign(profilePath); return true; }
            return false;
          }
          // Instagram's + opens its Post / Reel / Story menu on touch and pointer events, not a plain click.
          // The menu renders outside the hidden row, just below QuietFeed's header; choosing an option there is
          // a real tap, so Instagram's photo picker may open. If no menu appears, Instagram's own row is shown
          // for a few seconds so the next tap reaches its + directly.
          if (kind === 'create' && header) {
            const before = document.querySelectorAll('[role="dialog"], [role="menu"]').length;
            tap(control);
            setTimeout(() => {
              const menus = [...document.querySelectorAll('[role="dialog"], [role="menu"]')]
                .filter(d => d.getBoundingClientRect().height > 0);
              if (menus.length > 0 && document.querySelectorAll('[role="dialog"], [role="menu"]').length >= before) return;
              header.removeAttribute(headerMarker);
              revealed = true;
              clearTimeout(revealTimer);
              revealTimer = setTimeout(() => {
                revealed = false;
                if (header?.isConnected) header.setAttribute(headerMarker, '');
                schedule();
              }, 8000);
            }, 450);
            return true;
          }
          control.click();
          return true;
        }
      };
      // Copies of replaced rows are hidden on the next frame (cheap: a handful of icons), so they never
      // flash while the throttled full scan waits.
      let strayPending = false;
      function scheduleStrays() {
        if (strayPending) return;
        strayPending = true;
        requestAnimationFrame(() => { strayPending = false; hideStrays(); });
      }
      new MutationObserver(() => { scheduleStrays(); schedule(); }).observe(document.documentElement, { childList: true, subtree: true, attributes: true,
        attributeFilter: ['aria-label', 'title', 'href'] });
      addEventListener('resize', schedule, { passive: true });
      sync();
    })();
    """#

    private func installScripts(_ rules: [FilterRule], into controller: WKUserContentController) {
        if primeUnfilteredComparison {
            print("[QF-PRIME-CONFIG] comparison=unfiltered scripts=none")
            return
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
        // iPhone and iPad must keep WebKit's native video full-screen controller. The
        // in-window override exists only for Mac, where the app intentionally keeps video
        // inside its own window instead of opening a separate WebKit presentation.
        if Self.isRunningOnMac && Self.videoPlatformIDs.contains(platform.id) {
            controller.addUserScript(WKUserScript(
                source: Self.inWindowFullscreenSource,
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
    private static let tapDiagnosticsSource = """
    (function () {
      function log(msg) {
        try { window.webkit.messageHandlers.stillfeed.postMessage({ type: 'debug', message: String(msg).slice(0, 600) }); } catch (e) {}
      }
      function describe(el) {
        var parts = [];
        for (var i = 0; el && i < 6; i++, el = el.parentElement) {
          var cs = getComputedStyle(el);
          parts.push(el.tagName.toLowerCase() + (el.id ? '#' + el.id : '') +
            (el.className && typeof el.className === 'string' ? '.' + el.className.trim().split(/\\s+/).slice(0, 2).join('.') : '') +
            (el.hasAttribute('data-stillfeed-hidden') ? '[QF-HIDDEN]' : '') +
            (cs.position === 'fixed' ? '[fixed]' : '') + (cs.pointerEvents === 'none' ? '[pe:none]' : ''));
        }
        return parts.join(' < ');
      }
      ['touchstart', 'click'].forEach(function (type) {
        document.addEventListener(type, function (e) {
          var t = e.touches && e.touches[0];
          var x = t ? t.clientX : e.clientX, y = t ? t.clientY : e.clientY;
          log(type + ' @' + Math.round(x) + ',' + Math.round(y) + ' target=' + describe(e.target) +
              ' | atPoint=' + describe(document.elementFromPoint(x, y)) + ' defaultPrevented=' + e.defaultPrevented +
              ' | modal: dialog[open]=' + document.querySelectorAll('dialog[open]').length +
              ' inert=' + Array.prototype.map.call(document.querySelectorAll('[inert]'), function (n) { return n.tagName.toLowerCase(); }).join(',') +
              ' qfHidden=' + Array.prototype.map.call(document.querySelectorAll('[data-stillfeed-hidden]'), function (n) { return n.tagName.toLowerCase(); }).join(',') +
              ' bodyPE=' + (document.body ? getComputedStyle(document.body).pointerEvents : '?'));
        }, true);
      });
      ['play', 'playing', 'pause', 'error', 'stalled'].forEach(function (type) {
        document.addEventListener(type, function (e) {
          var m = e.target;
          log('media ' + type + ' src=' + String(m.currentSrc || '').slice(0, 60) + ' err=' + (m.error ? m.error.code + ' ' + m.error.message : ''));
        }, true);
      });
      window.addEventListener('error', function (e) { log('js error ' + e.message); });
      window.addEventListener('unhandledrejection', function (e) { log('rejection ' + (e.reason && e.reason.message || e.reason)); });
      new MutationObserver(function (records) {
        records.forEach(function (r) {
          r.addedNodes.forEach(function (n) {
            if (n.nodeType !== 1) return;
            var tag = n.tagName.toLowerCase();
            if (/dialog|popup|sheet|backdrop|overlay|upsell|promo|toast/.test(tag) || n.getAttribute('role') === 'dialog') {
              log('added ' + tag + ' text="' + (n.textContent || '').trim().replace(/\\s+/g, ' ').slice(0, 160) + '"');
            }
          });
        });
      }).observe(document.documentElement, { childList: true, subtree: true });
      log('diagnostics ready ' + navigator.userAgent);
    })();
    """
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
              var button = document.querySelector(selectors[i]);
              if (button && !button.disabled) { button.click(); return true; }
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
    private static let releaseHiddenModalSource = """
    (function () {
      var timer = null;
      function anyVisiblePopup() {
        var popups = document.querySelectorAll('tp-yt-paper-dialog, tp-yt-iron-dropdown, ytmusic-popup-container [role="dialog"], dialog[open]');
        for (var i = 0; i < popups.length; i++) {
          var box = popups[i].getBoundingClientRect();
          if (box.width > 0 && box.height > 0 && getComputedStyle(popups[i]).visibility !== 'hidden') return true;
        }
        return false;
      }
      function check() {
        timer = null;
        var blocked = document.querySelectorAll('ytmusic-app-layout[inert], ytmusic-player-bar[inert], ytmusic-app [inert]');
        if (!blocked.length || anyVisiblePopup()) return;
        for (var i = 0; i < blocked.length; i++) blocked[i].removeAttribute('inert');
      }
      // Wait a moment so a pop-up that's still opening counts as visible.
      function schedule() { if (timer === null) timer = setTimeout(check, 400); }
      new MutationObserver(schedule).observe(document.documentElement, {
        subtree: true, childList: true, attributes: true, attributeFilter: ['inert', 'style', 'hidden']
      });
      document.addEventListener('touchstart', check, true);
    })();
    """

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
    private static let keepVisibleSource = """
    (function () {
      var props = { hidden: false, webkitHidden: false, visibilityState: 'visible', webkitVisibilityState: 'visible' };
      Object.keys(props).forEach(function (name) {
        try {
          Object.defineProperty(document, name, { configurable: true, get: function () { return props[name]; } });
        } catch (e) { /* leave the browser's own value */ }
      });
      ['visibilitychange', 'webkitvisibilitychange'].forEach(function (type) {
        window.addEventListener(type, function (event) { event.stopImmediatePropagation(); }, true);
      });
    })();
    """

    /// WebKit's native element full screen detaches the web view into a separate macOS
    /// presentation. Keep YouTube's player inside QuietFeed's existing window instead.
    private static let inWindowFullscreenSource = """
    (function () {
      var activeElement = null;
      var savedStyle = null;

      function ensureStyle() {
        if (document.getElementById('quietfeed-fullscreen-style')) return;
        var fullscreenStyle = document.createElement('style');
        fullscreenStyle.id = 'quietfeed-fullscreen-style';
        fullscreenStyle.textContent = `
          html.quietfeed-fullscreen, html.quietfeed-fullscreen body {
            background: #000 !important;
            overflow: hidden !important;
          }
          .quietfeed-in-window-fullscreen,
          .quietfeed-in-window-fullscreen video {
            background: #000 !important;
          }
          .quietfeed-in-window-fullscreen video {
            object-fit: contain !important;
          }
        `;
        (document.head || document.documentElement).appendChild(fullscreenStyle);
      }

      function notify() {
        document.dispatchEvent(new Event('fullscreenchange'));
        document.dispatchEvent(new Event('webkitfullscreenchange'));
        try {
          window.webkit.messageHandlers.stillfeed.postMessage({ type: 'videoFullscreen', active: !!activeElement });
        } catch (error) { /* The native bridge may not be ready during teardown. */ }
      }

      function enter(element) {
        if (!element || activeElement === element) return Promise.resolve();
        if (activeElement) exit();
        ensureStyle();
        activeElement = element;
        savedStyle = element.getAttribute('style');
        document.documentElement.classList.add('quietfeed-fullscreen');
        element.classList.add('quietfeed-in-window-fullscreen');
        Object.assign(element.style, {
          position: 'fixed', inset: '0', width: '100vw', height: '100vh',
          maxWidth: 'none', maxHeight: 'none', margin: '0', zIndex: '2147483647',
          background: '#000', boxShadow: '0 0 0 100vmax #000'
        });
        document.documentElement.style.background = '#000';
        document.body.style.background = '#000';
        document.body.style.overflow = 'hidden';
        notify();
        return Promise.resolve();
      }

      function exit() {
        if (!activeElement) return Promise.resolve();
        activeElement.classList.remove('quietfeed-in-window-fullscreen');
        if (savedStyle === null) activeElement.removeAttribute('style');
        else activeElement.setAttribute('style', savedStyle);
        activeElement = null;
        savedStyle = null;
        document.documentElement.classList.remove('quietfeed-fullscreen');
        document.body.style.overflow = '';
        notify();
        return Promise.resolve();
      }

      try {
        Object.defineProperty(Document.prototype, 'fullscreenEnabled', { configurable: true, get: function () { return true; } });
        Object.defineProperty(Document.prototype, 'webkitFullscreenEnabled', { configurable: true, get: function () { return true; } });
        Object.defineProperty(Document.prototype, 'fullscreenElement', { configurable: true, get: function () { return activeElement; } });
        Object.defineProperty(Document.prototype, 'webkitFullscreenElement', { configurable: true, get: function () { return activeElement; } });
        Object.defineProperty(Element.prototype, 'requestFullscreen', { configurable: true, value: function () { return enter(this); } });
        Object.defineProperty(Element.prototype, 'webkitRequestFullscreen', { configurable: true, value: function () { return enter(this); } });
        Object.defineProperty(Document.prototype, 'exitFullscreen', { configurable: true, value: exit });
        Object.defineProperty(Document.prototype, 'webkitExitFullscreen', { configurable: true, value: exit });
      } catch (error) { /* Keep WebKit's implementation if a property cannot be replaced. */ }

      document.addEventListener('keydown', function (event) {
        if (event.key === 'Escape' && activeElement) {
          event.preventDefault();
          exit();
        }
      }, true);
    })();
    """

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
                let allowed = ["ad-start", "ad-end", "conceal-start", "strict-stop", "strict-resume", "skip-unconfirmed", "handling-end", "mute-reverted", "deadlock-suspect", "deadlock-cleared", "playing", "pause", "waiting", "stalled", "ended", "error", "acceleration-requested", "acceleration-rejected", "acceleration-reverted", "acceleration-restored", "acceleration-restore-failed"]
                if let event = body["event"] as? String, allowed.contains(event) {
                    print("[QF-PRIME-ADS] frame=child event=\(event)")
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
                guard primeKnownFrames[id] != nil || primeKnownFrames.count < 16 else { return }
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
        case "primeStall":
            guard message.frameInfo.isMainFrame, platform.id == "amazon_prime" else { return }
            let active = (body["active"] as? Bool) ?? false
            if active != primePlaybackStalled { primePlaybackStalled = active }
        case "pageScroll":
            // An inner feed scroller's direction (FilterEngine.js reportInnerScroll); the web view's own
            // scroll view covers document scrolling. Main frame only; a boolean, nothing else.
            guard message.frameInfo.isMainFrame, let immersive = body["immersive"] as? Bool else { return }
            if immersive != isImmersive { isImmersive = immersive }
        case "videoFullscreen":
            guard message.frameInfo.isMainFrame else { return }
            let active = (body["active"] as? Bool) ?? false
            if active != isVideoFullscreen { isVideoFullscreen = active }
        case "navAnchor":
            guard SiteBarSlot.forPlatform(platform.id) != nil else { return }
            let anchor = SiteNavAnchor(message: body)
            if anchor != siteNavAnchor { siteNavAnchor = anchor }
        case "playbackStatus":
            guard message.frameInfo.isMainFrame, let status = body["status"] as? String else { return }
            if let position = body["position"] as? NSNumber, position.doubleValue.isFinite {
                playbackPosition = max(0, position.doubleValue)
            }
            playbackWasPlaying = !((body["paused"] as? Bool) ?? true)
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
                state = .playbackError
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
        switch LoadFailurePolicy.outcome(domain: nsError.domain, code: nsError.code, attempt: failedAttempts) {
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
                guard !Task.isCancelled, let self, self.recoveryGeneration.isCurrent(generation) else { return }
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
        isVideoFullscreen = false
        resetPictureInPicture()
        // A new document has no ad in progress; never leave a cover or stop from the previous page.
        clearPrimeFrameState()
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
        cancelWebsiteSearch()
        if requestedNavigation !== navigation {
            retryDestination = nil
            searchNavigation = nil
        }
        guard !hasShutdown else { return }
        state = .loading(progress: webView.estimatedProgress)
        // A new page, account, or session starts unknown until its own check reports.
        cancelAuthCheck()
        primePlaybackStalled = false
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
           let account = dataStoreID, let url = webView.url, url == retryDestination,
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
            let position = playbackPosition ?? 0
            let shouldPlay = playbackWasPlaying
            webView.evaluateJavaScript("""
            (function () {
              var attempts = 0;
              function restore() {
                var media = document.querySelector('video, audio');
                if (!media || media.readyState < 1) {
                  if (++attempts < 20) setTimeout(restore, 250);
                  return;
                }
                if (Number.isFinite(\(position)) && \(position) > 0) {
                  try { media.currentTime = \(position); } catch (e) {}
                }
                if (\(shouldPlay)) media.play().catch(function () {}); else media.pause();
              }
              restore();
            })();
            """)
        }
        checkProviderAuthStatus(webView)
        #if canImport(UIKit)
        refreshControl?.endRefreshing()
        #endif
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
        primePlaybackStalled = false
        cancelLoadWatchdog()
        isVideoFullscreen = false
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
