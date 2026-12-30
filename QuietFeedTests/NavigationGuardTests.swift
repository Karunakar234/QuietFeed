import Foundation
import Testing
@testable import QuietFeed

/// The native half of the navigation rules: what a page load may do, per platform.
@Suite struct NavigationGuardTests {
    private let store: RuleStore

    init() async {
        store = RuleStore(provider: BundledRuleProvider())
        await store.load()
    }

    @MainActor
    @Test func platformSwitcherKeepsOrderAndMatchesProviderNamesAndAliases() {
        let all = store.platforms
        #expect(!all.isEmpty)
        #expect(PlatformSwitcherSheet.matches(all, query: "   ").map(\.id) == all.map(\.id))
        for item in all {
            #expect(PlatformSwitcherSheet.matches(all, query: item.name).contains { $0.id == item.id })
        }
        #expect(PlatformSwitcherSheet.matches(all, query: "  MuSiC   youtube ").map(\.id) == ["youtube_music"])
        #expect(PlatformSwitcherSheet.matches(all, query: "amazon prime").map(\.id) == ["amazon_prime"])
        #expect(PlatformSwitcherSheet.matches(all, query: "no such service").isEmpty)
    }

    private func navGuard(_ platformID: String, toggles: [String: Bool] = [:]) throws -> NavigationGuard {
        let platform = try #require(store.platform(id: platformID))
        return NavigationGuard(platform: platform, rules: store.enabledRules(for: platformID, toggles: toggles))
    }

    private func url(_ string: String) throws -> URL {
        try #require(URL(string: string))
    }

    @Test func platformPagesLoadInTheApp() throws {
        let youtube = try navGuard("youtube")
        #expect(youtube.decide(url: try url("https://m.youtube.com/watch?v=abc"), isMainFrame: true) == .allow)
        #expect(youtube.decide(url: try url("https://accounts.google.com/signin"), isMainFrame: true) == .allow)
    }

    @Test func otherSitesOpenOutsideTheApp() throws {
        let instagram = try navGuard("instagram")
        let outside = try url("https://example.com/article")
        #expect(instagram.decide(url: outside, isMainFrame: true) == .external(outside))
    }

    @Test func subframesFromOtherHostsAreAllowed() throws {
        let youtube = try navGuard("youtube")
        #expect(youtube.decide(url: try url("https://www.gstatic.com/frame"), isMainFrame: false) == .allow)
    }

    @Test(arguments: ["music://open", "itms-apps://apps.apple.com/app/id1", "javascript:alert(1)", "file:///etc/hosts"])
    func appSchemesAndLocalFilesAreCancelled(_ link: String) throws {
        let music = try navGuard("youtube_music")
        #expect(music.decide(url: try url(link), isMainFrame: true) == .cancel)
    }

    @Test(arguments: [
        "http://m.youtube.com/watch?v=abc",
        "data:text/html,<script>alert(1)</script>",
        "blob:https://m.youtube.com/id"
    ])
    func insecureOrSyntheticTopLevelDocumentsAreCancelled(_ link: String) throws {
        let youtube = try navGuard("youtube")
        #expect(youtube.decide(url: try url(link), isMainFrame: true) == .cancel)
    }

    @Test func safeEmbeddedDocumentsRemainAvailableToThePlatform() throws {
        let youtube = try navGuard("youtube")
        #expect(youtube.decide(url: try url("about:blank"), isMainFrame: false) == .allow)
        #expect(youtube.decide(url: try url("blob:https://m.youtube.com/id"), isMainFrame: false) == .allow)
    }

    @Test func onlyAllowedTopLevelOriginsMaySendNativeMessages() throws {
        let youtube = try navGuard("youtube")
        #expect(youtube.isTrustedMessageOrigin(host: "m.youtube.com", isMainFrame: true))
        #expect(!youtube.isTrustedMessageOrigin(host: "evil.example", isMainFrame: true))
        #expect(!youtube.isTrustedMessageOrigin(host: "m.youtube.com", isMainFrame: false))
    }

    @Test func shortsStayInFeedWhenFilterIsOff() throws {
        let youtube = try navGuard("youtube", toggles: ["hide_shorts": false])
        for path in ["/shorts", "/shorts/abc_123"] {
            #expect(youtube.decide(url: try url("https://m.youtube.com" + path), isMainFrame: true) == .allow)
        }
    }

    @Test func shortsBecomeTheNormalWatchPage() throws {
        let youtube = try navGuard("youtube")
        let decision = youtube.decide(url: try url("https://m.youtube.com/shorts/abc_123"), isMainFrame: true)
        #expect(decision == .redirect(try url("https://m.youtube.com/watch?v=abc_123")))
    }

    @Test func instagramReelsOpenByDefaultAndHideOnlyWhenRequested() throws {
        let instagram = try navGuard("instagram")
        #expect(instagram.decide(url: try url("https://www.instagram.com/reels/"), isMainFrame: true) == .allow)
        let hidden = try navGuard("instagram", toggles: ["hide_reels": true])
        #expect(hidden.decide(url: try url("https://www.instagram.com/reels/"), isMainFrame: true) == .redirect(try url("https://www.instagram.com/")))
    }

    /// Facebook behaves like its app: Reels, Watch and videos open normally; only ads are handled (QF-SOCIAL-007).
    @Test func facebookReelsAndWatchOpenLikeTheApp() throws {
        let facebook = try navGuard("facebook")
        for open in ["https://m.facebook.com/reels/", "https://m.facebook.com/watch/", "https://m.facebook.com/watch/?v=123",
                     "https://m.facebook.com/reel/123456", "https://m.facebook.com/"] {
            #expect(facebook.decide(url: try url(open), isMainFrame: true) == .allow, "\(open)")
        }
        #expect(!facebook.isSingleItem(url: try url("https://m.facebook.com/reel/123456")))
        // TikTok's One video at a time is opt-in (QF-SOCIAL-008): shared videos swipe like the app by default.
        let video = try url("https://www.tiktok.com/@someone/video/7312345678901234567")
        #expect(!(try navGuard("tiktok")).isSingleItem(url: video))
        #expect(try navGuard("tiktok", toggles: ["lock_single_video": true]).isSingleItem(url: video))
    }

    /// Short share hosts resolve inside QuietFeed; outbound link shims still hand off (QF-SOCIAL-008).
    @Test func socialShareLinksStayInTheAppAndOutboundLinksHandOff() throws {
        let facebook = try navGuard("facebook")
        for shared in ["https://fb.watch/abc123/", "https://fb.me/xyz", "https://www.facebook.com/share/p/AbC123/",
                       "https://m.facebook.com/story.php?story_fbid=1&id=2", "https://www.facebook.com/photo/?fbid=3"] {
            #expect(facebook.decide(url: try url(shared), isMainFrame: true) == .allow, "\(shared)")
        }
        let outside = try url("https://example.com/article")
        #expect(facebook.decide(url: outside, isMainFrame: true) == .external(outside))
        let reddit = try navGuard("reddit")
        #expect(reddit.decide(url: try url("https://redd.it/abc12"), isMainFrame: true) == .allow)
        #expect(reddit.decide(url: try url("https://www.reddit.com/r/swift/comments/abc12/title/def34/"), isMainFrame: true) == .allow)
    }

    @Test func sharedLinksReuseTheParkedPageOnlyForSocialProviders() {
        #expect(PlatformScreen.reusesParkedPageForLink(platformID: "facebook", hasResumePosition: false))
        #expect(PlatformScreen.reusesParkedPageForLink(platformID: "tiktok", hasResumePosition: false))
        #expect(!PlatformScreen.reusesParkedPageForLink(platformID: "facebook", hasResumePosition: true))
        #expect(!PlatformScreen.reusesParkedPageForLink(platformID: "youtube", hasResumePosition: false))
        #expect(!PlatformScreen.reusesParkedPageForLink(platformID: "youtube_music", hasResumePosition: false))
    }

    @Test func instagramReelsSwipeByDefaultAndSingleItemIsOptIn() throws {
        let instagram = try navGuard("instagram")
        #expect(!instagram.isSingleItem(url: try url("https://www.instagram.com/reel/AbC-12/")))
        #expect(!instagram.isSingleItem(url: try url("https://www.instagram.com/")))
        let focused = try navGuard("instagram", toggles: ["lock_single_reel": true])
        #expect(focused.isSingleItem(url: try url("https://www.instagram.com/reel/AbC-12/")))
    }

    @Test(arguments: ["https://www.amazon.co.uk/ap/signin", "https://www.amazon.de/ap/signin", "https://www.amazon.in/ap/signin"])
    func primeVideoRegionalSignInStaysInTheApp(_ link: String) throws {
        let prime = try navGuard("amazon_prime")
        #expect(prime.decide(url: try url(link), isMainFrame: true) == .allow)
    }

    @Test func lookalikeHostsAreNotTreatedAsThePlatform() throws {
        let youtube = try navGuard("youtube")
        let lookalike = try url("https://notyoutube.com/watch")
        #expect(youtube.decide(url: lookalike, isMainFrame: true) == .external(lookalike))
    }
}

/// The Filters screen's switches and the rules they turn on.
@Suite struct RuleStoreTests {
    @Test func bundledRulesLoad() async {
        let store = RuleStore(provider: BundledRuleProvider())
        await store.load()
        #expect(store.isLoaded)
        #expect(store.platform(id: "youtube_music") != nil)
    }

    @Test func switchesFollowDefaultsUntilChanged() async {
        let store = RuleStore(provider: BundledRuleProvider())
        await store.load()
        let defaults = Set(store.enabledRules(for: "youtube", toggles: [:]).map(\.key))
        #expect(defaults.contains("hide_header"))
        #expect(!defaults.contains("hide_footer"))

        let changed = Set(store.enabledRules(for: "youtube", toggles: ["hide_header": false, "hide_footer": true]).map(\.key))
        #expect(!changed.contains("hide_header"))
        #expect(changed.contains("hide_footer"))
    }

    @Test func oneSwitchPerKey() async {
        let store = RuleStore(provider: BundledRuleProvider())
        await store.load()
        for platform in store.platforms {
            let keys = store.toggles(for: platform.id).map(\.key)
            #expect(keys.count == Set(keys).count, "\(platform.id) has duplicate switches")
        }
    }

    @Test func bundledRulesPassReleaseValidation() async {
        let store = RuleStore(provider: BundledRuleProvider())
        await store.load()
        #expect(store.ruleSet?.validationIssues == [])
    }

    @Test func restoreDefaultsOnlyChangesRequestedPlatform() async {
        let store = RuleStore(provider: BundledRuleProvider())
        await store.load()
        let youtube = PlatformSetting(platformID: "youtube", ruleToggles: ["hide_header": false])
        let music = PlatformSetting(platformID: "youtube_music", ruleToggles: ["hide_header": false])
        store.restoreDefaults(for: youtube)
        #expect(youtube.ruleToggles.isEmpty)
        #expect(music.ruleToggles == ["hide_header": false])
    }

    @Test func filterPresetsOnlyChangeExistingCapabilities() {
        let toggles = [
            RuleToggle(key: "hide_shorts", title: "Hide Shorts", detail: nil, isPro: false, defaultOn: true),
            RuleToggle(key: "comments", title: "Comments", detail: nil, isPro: false, defaultOn: false)
        ]
        #expect(FilterPresetLogic.values(for: .minimal, toggles: toggles) == ["hide_shorts": true, "comments": false])
        #expect(FilterPresetLogic.values(for: .balanced, toggles: toggles) == ["hide_shorts": true, "comments": false])
        #expect(FilterPresetLogic.values(for: .distractionFree, toggles: toggles) == ["hide_shorts": true, "comments": true])
        #expect(FilterPresetLogic.values(for: .minimal, toggles: toggles)["unsupported"] == nil)
    }

    /// YouTube Music's "open the app" pop-up must be dismissed, never hidden: a hidden modal
    /// leaves the page inert and every tap on a song is ignored.
    @Test func youtubeMusicPopUpsAreNotHiddenWithCSS() async {
        let store = RuleStore(provider: BundledRuleProvider())
        await store.load()
        let modalSelectors = ["tp-yt-paper-dialog", "ytmusic-mealbar-promo-renderer", "[role=\"dialog\"]"]
        for rule in store.rules(for: "youtube_music") where rule.action == FilterRule.Action.hide {
            for selector in rule.selectors ?? [] {
                #expect(!modalSelectors.contains(selector), "\(rule.key) hides \(selector)")
            }
        }
    }
}
