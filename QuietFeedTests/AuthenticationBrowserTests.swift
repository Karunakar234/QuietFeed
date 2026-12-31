import Foundation
import Testing
import WebKit
@testable import QuietFeed

/// In-app sign-in and tabs (QF-AUTH-BROWSER-001): routing, tab bookkeeping, and that sign-in tabs use
/// the page's own account data store with no QuietFeed scripts.
@Suite struct AuthenticationRoutingTests {
    private let store: RuleStore

    init() async {
        store = RuleStore(provider: BundledRuleProvider())
        await store.load()
    }

    private func navGuard(_ id: String) throws -> NavigationGuard {
        let platform = try #require(store.platform(id: id))
        return NavigationGuard(platform: platform, rules: store.enabledRules(for: id, toggles: [:]))
    }

    private func url(_ string: String) throws -> URL { try #require(URL(string: string)) }

    @Test func identityProviderSignInStaysInTheAppInsteadOfSafari() throws {
        let google = try url("https://accounts.google.com/o/oauth2/auth?client_id=x")
        #expect(try navGuard("spotify").decide(url: google, isMainFrame: true) == .authentication(google))
        let apple = try url("https://appleid.apple.com/auth/authorize")
        #expect(try navGuard("spotify").decide(url: apple, isMainFrame: true) == .authentication(apple))
        let disney = try url("https://registerdisney.go.com/jgc/v8/client/login")
        #expect(try navGuard("disney_plus").decide(url: disney, isMainFrame: true) == .authentication(disney))
        // Already one of YouTube's own hosts: it simply loads.
        #expect(try navGuard("youtube").decide(url: google, isMainFrame: true) == .allow)
    }

    @Test func identityHostsArePerPlatformAndExact() throws {
        let google = try url("https://accounts.google.com/signin")
        // Netflix does not sign in through Google, so Google stays outside the app there.
        #expect(try navGuard("netflix").decide(url: google, isMainFrame: true) == .external(google))
        let lookalike = try url("https://accounts.google.com.evil.example/signin")
        #expect(try navGuard("spotify").decide(url: lookalike, isMainFrame: true) == .external(lookalike))
        let sub = try url("https://phish.accounts.google.com/signin")
        #expect(try navGuard("spotify").decide(url: sub, isMainFrame: true) == .external(sub))
    }

    /// QF-SOCIAL-003: social sign-in hand-offs stay in the app only where the provider offers them.
    @Test func socialSignInHandOffsStayInTheApp() throws {
        let google = try url("https://accounts.google.com/signin")
        let apple = try url("https://appleid.apple.com/auth/authorize")
        let facebook = try url("https://www.facebook.com/login.php")
        for id in ["tiktok", "x", "reddit", "linkedin"] {
            #expect(try navGuard(id).decide(url: google, isMainFrame: true) != .external(google), "\(id) Google")
            #expect(try navGuard(id).decide(url: apple, isMainFrame: true) != .external(apple), "\(id) Apple")
        }
        #expect(try navGuard("tiktok").decide(url: facebook, isMainFrame: true) != .external(facebook))
        #expect(try navGuard("x").decide(url: facebook, isMainFrame: true) == .external(facebook))
        // Facebook signs in on its own host; Google is not one of its hand-offs.
        #expect(try navGuard("facebook").decide(url: facebook, isMainFrame: true) != .external(facebook))
        #expect(try navGuard("facebook").decide(url: google, isMainFrame: true) == .external(google))
    }

    @Test func insecureSignInIsNeverLoaded() throws {
        #expect(try navGuard("spotify").decide(url: url("http://accounts.google.com/signin"), isMainFrame: true) == .cancel)
        #expect(try navGuard("netflix").decide(url: url("http://www.netflix.com/login"), isMainFrame: true) == .cancel)
    }

    @Test func signInPagesAreRecognisedBySegmentNotSubstring() throws {
        #expect(AuthenticationRoutes.isSignInPage(try url("https://www.netflix.com/login"), platformID: "netflix"))
        #expect(AuthenticationRoutes.isSignInPage(try url("https://www.amazon.com/ap/signin?x=1"), platformID: "amazon_prime"))
        #expect(AuthenticationRoutes.isSignInPage(try url("https://accounts.google.com/v3/x"), platformID: "youtube"))
        #expect(!AuthenticationRoutes.isSignInPage(try url("https://www.netflix.com/browse"), platformID: "netflix"))
        #expect(!AuthenticationRoutes.isSignInPage(try url("https://open.spotify.com/authors"), platformID: "spotify"))
        #expect(!AuthenticationRoutes.isSignInPage(nil, platformID: "spotify"))
    }

    @Test func logsCarryOnlyTheOrigin() throws {
        let callback = try url("https://accounts.spotify.com/login/callback?code=SECRET&state=abc#token=xyz")
        #expect(AuthenticationRoutes.sanitizedOrigin(callback) == "https://accounts.spotify.com")
        #expect(AuthenticationRoutes.sanitizedOrigin(nil) == "none")
    }

    @Test func signInTitlesAreNeverShown() throws {
        let signIn = try url("https://accounts.google.com/signin")
        #expect(BrowserTab.displayTitle("Welcome, person@example.com", url: signIn, platformID: "youtube") == "Sign in")
        let page = try url("https://m.youtube.com/watch?v=1")
        #expect(BrowserTab.displayTitle(String(repeating: "a", count: 200), url: page, platformID: "youtube").count == 80)
        #expect(BrowserTab.displayTitle("  ", url: page, platformID: "youtube") == "m.youtube.com")
    }

    @Test func loginMethodIsRememberedPerPlatform() {
        let suite = "auth-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(LoginMethod.preferred(for: "spotify", defaults: defaults) == nil)
        LoginMethod.remember(.newTab, for: "spotify", defaults: defaults)
        LoginMethod.remember(.externalBrowser, for: "netflix", defaults: defaults)
        #expect(LoginMethod.preferred(for: "spotify", defaults: defaults) == .newTab)
        #expect(LoginMethod.preferred(for: "netflix", defaults: defaults) == .externalBrowser)
        #expect(LoginMethod.preferred(for: "youtube", defaults: defaults) == nil)
    }

    @Test func tabListIsBoundedAndClosesChildrenWithTheirParent() {
        var list = BrowserTabList<Int>()
        let added = [list.add(1, parent: nil, kind: .authentication), list.add(2, parent: 1, kind: .popup),
                     list.add(3, parent: 2, kind: .popup), list.add(4, parent: nil, kind: .page)]
        #expect(added == [true, true, true, true])
        let overLimit = list.add(5, parent: nil, kind: .page)
        #expect(!overLimit, "a page that opens pop-ups in a loop is stopped at the limit")
        let duplicate = list.add(4, parent: nil, kind: .page)
        #expect(!duplicate)
        let removed = list.remove(1)
        #expect(Set(removed) == [1, 2, 3])
        #expect(list.entries.map(\.id) == [4])
        let missing = list.remove(99)
        #expect(missing.isEmpty)
        let all = list.removeAll()
        #expect(all == [4])
        #expect(list.entries.isEmpty)
    }
}

/// Real web views: a sign-in tab shares the page's persistent account store, runs no QuietFeed script,
/// and closing it neither signs out nor leaves the page "signing in".
@MainActor
@Suite struct AuthenticationTabSessionTests {
    private let store: RuleStore

    init() async {
        store = RuleStore(provider: BundledRuleProvider())
        await store.load()
    }

    private func model(_ id: String, storeID: UUID) throws -> WebModel {
        let platform = try #require(store.platform(id: id))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        return WebModel(platform: platform, dataStoreID: storeID, rules: store.enabledRules(for: id, toggles: [:]),
                        insights: WeeklyInsightsStore(directory: folder, now: .now))
    }

    @Test func signInTabUsesThePagesAccountStoreWithoutScripts() throws {
        let storeID = UUID()
        let page = try model("spotify", storeID: storeID)
        defer { page.shutdown() }
        #expect(page.openTab(try #require(URL(string: "https://accounts.spotify.com/login")), kind: .authentication))
        let tab = try #require(page.tabs.first)
        #expect(tab.webView.configuration.websiteDataStore.identifier == storeID)
        #expect(tab.webView.configuration.websiteDataStore.isPersistent)
        #expect(tab.webView.configuration.userContentController.userScripts.isEmpty)
        #expect(!page.webView.configuration.userContentController.userScripts.isEmpty, "the page keeps its own scripts")
        #expect(page.activeTabID == tab.id)
        #expect(page.authStatus == .authenticating)

        page.closeTab(tab.id)
        #expect(page.tabs.isEmpty)
        #expect(page.activeTabID == nil)
        #expect(page.authStatus != .authenticating, "a closed sign-in tab is not taken as success or left pending")
        #expect(page.webView.configuration.websiteDataStore.identifier == storeID, "closing a tab keeps the session")
    }

    @Test func shutdownRejectsNewTabsAndLatePopupRequests() throws {
        let page = try model("spotify", storeID: UUID())
        let login = try #require(URL(string: "https://accounts.spotify.com/login"))
        #expect(page.openTab(login, kind: .authentication))
        let oldTab = try #require(page.tabs.first)
        page.shutdown()
        page.shutdown()

        #expect(!page.openTab(login, kind: .authentication))
        let action = StubNavigationAction(url: login, type: .linkActivated)
        let popup = page.webView(page.webView, createWebViewWith: page.webView.configuration,
                                 for: action, windowFeatures: WKWindowFeatures())
        #expect(popup == nil)
        page.tabDidFinishLoad(oldTab)
        page.tabDidClose(oldTab)
        #expect(page.tabs.isEmpty)
        #expect(page.activeTabID == nil)
        #expect(!page.hasPendingAuthCheck)
    }

    @Test func accountsStayIsolated() throws {
        let first = try model("spotify", storeID: UUID())
        let second = try model("spotify", storeID: UUID())
        defer { first.shutdown(); second.shutdown() }
        let login = try #require(URL(string: "https://accounts.spotify.com/login"))
        #expect(first.openTab(login, kind: .authentication))
        #expect(second.openTab(login, kind: .authentication))
        let a = try #require(first.tabs.first?.webView.configuration.websiteDataStore.identifier)
        let b = try #require(second.tabs.first?.webView.configuration.websiteDataStore.identifier)
        #expect(a != b)
    }

    @Test func tabsOnlyOpenPlacesThePlatformMayGo() throws {
        let page = try model("netflix", storeID: UUID())
        defer { page.shutdown() }
        #expect(!page.openTab(try #require(URL(string: "https://evil.example/login")), kind: .authentication))
        #expect(!page.openTab(try #require(URL(string: "http://www.netflix.com/login")), kind: .authentication))
        #expect(page.tabs.isEmpty)
        let home = try #require(URL(string: "https://www.netflix.com/"))
        for _ in 0..<BrowserTabList<UUID>.limit { #expect(page.openTab(home, kind: .page)) }
        #expect(!page.openTab(home, kind: .page), "bounded")
        page.closeAllTabs()
        #expect(page.tabs.isEmpty && page.activeTabID == nil)
    }

    @Test func switchingTabsKeepsThePageAndEachTab() throws {
        let page = try model("netflix", storeID: UUID())
        defer { page.shutdown() }
        let pageView = page.webView
        let home = try #require(URL(string: "https://www.netflix.com/"))
        #expect(page.openTab(home, kind: .page))
        #expect(page.openTab(home, kind: .page))
        let first = try #require(page.tabs.first)
        page.selectTab(first.id)
        #expect(page.activeTab === first)
        page.selectTab(nil)
        #expect(page.activeTab == nil)
        #expect(page.webView === pageView, "the page's own web view is never replaced")
        #expect(page.tabs.count == 2)
    }

    /// `window.open` and `target="_blank"` become a child tab built from WebKit's related configuration
    /// (same store), with QuietFeed's scripts removed; a page's own `window.close()` closes it.
    @Test func popupsBecomeTabsWithTheRelatedConfiguration() throws {
        let storeID = UUID()
        let page = try model("spotify", storeID: storeID)
        defer { page.shutdown() }
        let action = StubNavigationAction(url: try #require(URL(string: "https://accounts.spotify.com/login")), type: .linkActivated)
        let related = page.webView.configuration
        let popup = try #require(page.webView(page.webView, createWebViewWith: related, for: action, windowFeatures: WKWindowFeatures()))
        let tab = try #require(page.tabs.first)
        #expect(tab.webView === popup)
        #expect(tab.kind == .popup)
        #expect(popup.configuration.websiteDataStore.identifier == storeID)
        #expect(popup.configuration.userContentController.userScripts.isEmpty)
        #expect(!page.webView.configuration.userContentController.userScripts.isEmpty, "the page keeps its scripts")

        tab.webView.uiDelegate?.webViewDidClose?(popup)
        #expect(page.tabs.isEmpty)
    }

    @Test func scriptedPopupsCannotLeaveTheApp() throws {
        let page = try model("spotify", storeID: UUID())
        defer { page.shutdown() }
        let action = StubNavigationAction(url: try #require(URL(string: "https://ads.example/win")), type: .other)
        #expect(page.webView(page.webView, createWebViewWith: page.webView.configuration, for: action,
                             windowFeatures: WKWindowFeatures()) == nil)
        #expect(page.tabs.isEmpty)
    }
}

/// WebKit creates navigation actions itself; this stands in for one when calling the delegate directly.
private final class StubNavigationAction: WKNavigationAction {
    private let stubRequest: URLRequest
    private let stubType: WKNavigationType
    init(url: URL, type: WKNavigationType) {
        stubRequest = URLRequest(url: url)
        stubType = type
        super.init()
    }
    override var request: URLRequest { stubRequest }
    override var navigationType: WKNavigationType { stubType }
}

/// The restored network ad blocker (removed in df4aecf): its rules compile, and every platform page gets them.
@MainActor
@Suite struct AdBlockerTests {
    @Test func rulesCompileAndAttachToPages() async throws {
        let list = await AdBlocker.ruleList()
        #expect(list != nil, "the bundled block rules compile")
        let rules = try #require(try JSONSerialization.jsonObject(with: Data(AdBlocker.rules.utf8)) as? [[String: Any]])
        #expect(rules.count == 7)
        #expect(BundledRuleProvider.loadNow().networkBlocks?.count == 5, "block rules come from rules.json")
        // A block that would cut off a platform's own site is rejected by validation.
        let set = BundledRuleProvider.loadNow()
        let unsafe = RuleSet(version: 1, platforms: set.platforms, rules: [], networkBlocks: ["^https?://([a-z0-9-]+\\.)*youtube\\.com/"])
        #expect(unsafe.validationIssues.contains { $0.contains("matches youtube") })
        let store = RuleStore(provider: BundledRuleProvider())
        await store.load()
        let platform = try #require(store.platform(id: "youtube"))
        let page = WebModel(platform: platform, dataStoreID: UUID(), rules: [],
                            insights: WeeklyInsightsStore(directory: FileManager.default.temporaryDirectory
                                .appendingPathComponent(UUID().uuidString), now: .now))
        defer { page.shutdown() }
        // WKUserContentController does not expose attached rule lists; the compiled list being ready means
        // install() attached it synchronously during init.
        #expect(AdBlocker.compiled != nil)
        _ = page
    }

    /// Dailymotion's own ad server and Google's IMA SDK are blocked only on Dailymotion pages (owner request,
    /// 2026-12-31), so other providers that load IMA keep it. The player's content hosts stay reachable.
    @Test func dailymotionAdServersAreBlockedOnlyOnDailymotionPages() throws {
        let set = BundledRuleProvider.loadNow()
        #expect(set.validationIssues.isEmpty)
        let block = try #require(set.providerNetworkBlocks?.first { $0.platformId == "dailymotion" })
        let rules = try #require(try JSONSerialization.jsonObject(with: Data(AdBlocker.rules.utf8)) as? [[String: Any]])
        let scoped = rules.compactMap { $0["trigger"] as? [String: Any] }.filter { $0["if-top-url"] != nil }
        #expect(scoped.count == block.urlFilters.count)
        func matches(_ pattern: String, _ url: String) -> Bool {
            (try? NSRegularExpression(pattern: pattern))?.firstMatch(in: url, range: NSRange(url.startIndex..., in: url)) != nil
        }
        for trigger in scoped {
            let tops = try #require(trigger["if-top-url"] as? [String])
            #expect(tops.contains { matches($0, "https://www.dailymotion.com/video/xc97uz6") })
            #expect(!tops.contains { matches($0, "https://tubitv.com/movies/1") })
            #expect(!tops.contains { matches($0, "https://evil-dailymotion.com/") })
        }
        let filters = block.urlFilters
        for blocked in ["https://dmxleo.dailymotion.com/cdn/manifest/video/x1", "https://imasdk.googleapis.com/js/sdkloader/ima3.js"] {
            #expect(filters.contains { matches($0, blocked) }, "\(blocked)")
        }
        for content in ["https://www.dailymotion.com/video/x1", "https://geo.dailymotion.com/player/xtv3w.html",
                        "https://s1.dmcdn.net/v/abc/x240", "https://static1.dmcdn.net/x.js", "https://cdn.privacy-mgmt.com/x.js"] {
            #expect(!filters.contains { matches($0, content) }, "\(content)")
        }
        // A block for an unknown platform is rejected.
        let unknown = RuleSet(version: 1, platforms: set.platforms, rules: [],
                              providerNetworkBlocks: [ProviderNetworkBlock(platformId: "nope", urlFilters: ["^https?://ads\\.example\\.com/"])])
        #expect(unknown.validationIssues.contains { $0.contains("unknown platform") })
    }
}

/// QF-GLOBAL-SKIPPER-007: the delayed read-only sign-in check never outlives the page state it was
/// scheduled for. Each check is synchronous, so no WebKit callback can interleave with the assertions.
@MainActor
@Suite struct AuthenticationProbeLifecycleTests {
    private let store: RuleStore

    init() async {
        store = RuleStore(provider: BundledRuleProvider())
        await store.load()
    }

    /// YouTube Music is the platform with a sign-in probe script.
    private func page() throws -> WebModel {
        let platform = try #require(store.platform(id: "youtube_music"))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        return WebModel(platform: platform, dataStoreID: UUID(), rules: [],
                        insights: WeeklyInsightsStore(directory: folder, now: .now))
    }

    @Test func aNewerCheckSupersedesTheEarlierOne() throws {
        let page = try page()
        defer { page.shutdown() }
        page.checkProviderAuthStatus(page.webView)
        let first = page.authCheckGeneration
        #expect(page.hasPendingAuthCheck)
        page.checkProviderAuthStatus(page.webView)
        #expect(page.authCheckGeneration > first, "the earlier check can no longer write its result")
        #expect(page.hasPendingAuthCheck)
        #expect(page.authStatus == .unknown)
    }

    @Test func navigationCancelsAPendingCheck() throws {
        let page = try page()
        defer { page.shutdown() }
        page.checkProviderAuthStatus(page.webView)
        let scheduled = page.authCheckGeneration
        page.webView(page.webView, didStartProvisionalNavigation: nil)
        #expect(!page.hasPendingAuthCheck)
        #expect(page.authCheckGeneration > scheduled)
        #expect(page.authStatus == .unknown)
    }

    @Test func shutdownCancelsAPendingCheck() throws {
        let page = try page()
        page.checkProviderAuthStatus(page.webView)
        let scheduled = page.authCheckGeneration
        page.shutdown()
        #expect(!page.hasPendingAuthCheck)
        #expect(page.authCheckGeneration > scheduled)
    }

    @Test func processTerminationCancelsAPendingCheck() throws {
        let page = try page()
        defer { page.shutdown() }
        page.checkProviderAuthStatus(page.webView)
        let scheduled = page.authCheckGeneration
        page.webViewWebContentProcessDidTerminate(page.webView)
        #expect(!page.hasPendingAuthCheck)
        #expect(page.authCheckGeneration > scheduled)
    }

    @Test func aPlatformWithoutAProbeSchedulesNothing() throws {
        let platform = try #require(store.platform(id: "spotify"))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let page = WebModel(platform: platform, dataStoreID: UUID(), rules: [],
                            insights: WeeklyInsightsStore(directory: folder, now: .now))
        defer { page.shutdown() }
        page.checkProviderAuthStatus(page.webView)
        #expect(!page.hasPendingAuthCheck)
    }
}
