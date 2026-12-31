import Foundation
import SwiftUI
import Testing
#if canImport(UIKit)
import UIKit
#endif
@testable import QuietFeed

@MainActor
@Suite struct PlatformCapabilitiesTests {
    private let platforms = BundledRuleProvider.loadNow().platforms

    @Test func websiteSearchDoesNotEnableUnverifiedRoutes() {
        for platform in platforms {
            let features = PlatformCapabilities(platform: platform, filterCount: 0).features
            #expect(features.first { $0.title == "Website search" }?.availability == .dependsOnSite)
            let verified = ["youtube", "youtube_music", "amazon_prime", "reddit"].contains(platform.id)
            #expect(PlatformSearchRoute.supports(platform.id) == verified)
        }
    }

    @Test func offlineDownloadsAreNeverClaimed() {
        for platform in platforms {
            let features = PlatformCapabilities(platform: platform, filterCount: 1).features
            #expect(features.first { $0.title == "Offline downloads" }?.availability == .unavailable)
        }
    }

    @Test func videoFeaturesFollowTheWebViewConfiguration() throws {
        let youtube = try #require(platforms.first { $0.id == "youtube" })
        let instagram = try #require(platforms.first { $0.id == "instagram" })
        let fullScreen = { (p: Platform) in
            PlatformCapabilities(platform: p, filterCount: 0).features.first { $0.title == "Full-screen video" }?.availability
        }
        #expect(fullScreen(youtube) == .available)
        #expect(fullScreen(instagram) == .unavailable)
    }

    @Test func pictureInPictureIsClaimedOnlyWhereQuietFeedStartsIt() {
        #if !os(macOS)
        for platform in platforms {
            let availability = PlatformCapabilities(platform: platform, filterCount: 0)
                .features.first { $0.title == "Picture in Picture" }?.availability
            let expected: PlatformCapabilities.Availability = ["youtube", "youtube_music", "twitch", "tubi", "pluto_tv", "dailymotion"].contains(platform.id) ? .dependsOnSite : .unavailable
            #expect(availability == expected, "Unexpected Picture in Picture claim for \(platform.id)")
        }
        #endif
    }

    @Test func landscapeWatchLayoutAppliesOnlyToYouTubeWatchPages() throws {
        let watch = try #require(URL(string: "https://m.youtube.com/watch?v=abc"))
        let mix = try #require(URL(string: "https://m.youtube.com/watch?v=abc&list=RDabc"))
        #expect(PlatformTabs.isYouTubeWatchPage(platformID: "youtube", url: watch))
        #expect(PlatformTabs.isYouTubeWatchPage(platformID: "youtube", url: mix))
        #expect(!PlatformTabs.isYouTubeWatchPage(platformID: "youtube", url: URL(string: "https://m.youtube.com/")))
        #expect(!PlatformTabs.isYouTubeWatchPage(platformID: "youtube", url: URL(string: "https://m.youtube.com/shorts/abc")))
        #expect(!PlatformTabs.isYouTubeWatchPage(platformID: "youtube_music", url: watch))

        // iPhone landscape, 48 pt header: the player fits the 354 pt below it; a playlist also clears its bar.
        let phone = CGSize(width: 874, height: 402)
        #expect(abs(PlatformTabs.youTubeLandscapeWatchWidth(available: phone, headerHeight: 48, url: watch) - 354 * 16 / 9) < 0.01)
        #expect(abs(PlatformTabs.youTubeLandscapeWatchWidth(available: phone, headerHeight: 48, url: mix) - 330 * 16 / 9) < 0.01)
        #expect(PlatformTabs.isYouTubePlaylist(url: mix))
        #expect(!PlatformTabs.isYouTubePlaylist(url: watch))
        #expect(!PlatformTabs.isYouTubePlaylist(url: URL(string: "https://m.youtube.com/watch?v=abc&list=")))
        // Never wider than the window.
        let narrow = CGSize(width: 500, height: 402)
        #expect(PlatformTabs.youTubeLandscapeWatchWidth(available: narrow, headerHeight: 48, url: watch) == 500)
    }
}

@Suite struct PlatformHealthReportTests {
    private let youtube = Platform(
        id: "youtube", name: "YouTube", baseUrl: URL(string: "https://m.youtube.com/")!,
        allowedHosts: ["youtube.com", "accounts.google.com"], symbol: "play.rectangle", tagline: nil, isPro: false
    )
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func report(
        _ diagnostics: PlaybackDiagnostics?, filterCount: Int = 5, enabled: Int = 0
    ) -> PlatformHealthReport {
        PlatformHealthReport.make(
            capabilities: PlatformCapabilities(platform: youtube, filterCount: filterCount).features,
            filterCount: filterCount,
            enabledFilterCount: enabled,
            isOnline: diagnostics?.isOnline,
            entries: diagnostics?.entries ?? []
        )
    }

    private func value(_ id: String, in report: PlatformHealthReport) -> String? {
        report.rows.first { $0.id == id }?.value
    }

    @Test func pageCheckRejectsIncompleteAndUnexpectedFlags() {
        let keys = ["search", "launcher", "video", "playing", "videoPaused", "videoNotReady", "videoEnded", "videoError", "pip", "audio", "style", "banner", "shelf"]
        var flags = Dictionary(uniqueKeysWithValues: keys.map { ($0, false) })
        #expect(PlatformPageCheck.evaluate([:], platformID: "youtube") == .unavailable)
        #expect(PlatformPageCheck.evaluate(["restricted": true], platformID: "youtube") == .restricted)
        #expect(PlatformPageCheck.evaluate(["obstructed": true], platformID: "youtube") == .obstructed)
        flags["video"] = true
        flags["playing"] = true
        flags["pip"] = true
        if case .snapshot(let rows) = PlatformPageCheck.evaluate(flags, platformID: "netflix") {
            #expect(!rows.contains { $0.id == "pip" || $0.id == "audio" })
            #expect(rows.contains { $0.id == "video" && $0.value == "Playing" })
        } else {
            Issue.record("Expected a page snapshot")
        }
        flags["unknown"] = true
        #expect(PlatformPageCheck.evaluate(flags, platformID: "youtube") == .unavailable)
    }

    @Test func pageCheckDistinguishesObservedVideoStatesAndRejectsContradictions() {
        let keys = ["search", "launcher", "video", "playing", "videoPaused", "videoNotReady", "videoEnded", "videoError", "pip", "audio", "style", "banner", "shelf"]
        let empty = Dictionary(uniqueKeysWithValues: keys.map { ($0, false) })
        let cases = [("playing", "Playing"), ("videoPaused", "Paused"),
                     ("videoNotReady", "Not ready"), ("videoEnded", "Ended"),
                     ("videoError", "Media error detected")]
        func observedValue(_ flags: [String: Bool]) -> String? {
            guard case .snapshot(let rows) = PlatformPageCheck.evaluate(flags, platformID: "youtube") else { return nil }
            return rows.first { $0.id == "video" }?.value
        }
        #expect(observedValue(empty) == "None detected")
        for (key, label) in cases {
            var flags = empty
            flags["video"] = true
            flags[key] = true
            #expect(observedValue(flags) == label)
        }
        var contradictory = empty
        contradictory["video"] = true
        #expect(PlatformPageCheck.evaluate(contradictory, platformID: "youtube") == .unavailable)
        contradictory["videoPaused"] = true
        contradictory["videoError"] = true
        #expect(PlatformPageCheck.evaluate(contradictory, platformID: "youtube") == .unavailable)
        contradictory["videoError"] = false
        contradictory["pip"] = true
        #expect(PlatformPageCheck.evaluate(contradictory, platformID: "youtube") == .unavailable)
        contradictory["pip"] = false
        contradictory["video"] = false
        #expect(PlatformPageCheck.evaluate(contradictory, platformID: "youtube") == .unavailable)
    }

    @Test func recoveryGuidanceClearsAfterPlaybackOrNavigation() {
        func hint(_ outcomes: [PlaybackDiagnosticOutcome], online: Bool = true) -> String? {
            PlatformHealthReport.recoveryHint(online: online, entries: outcomes.map {
                PlaybackDiagnosticEntry(outcome: $0, elapsedMilliseconds: nil, recordedAt: start)
            })
        }
        #expect(hint([.playbackFailed, .mediaErrorNetwork])?.contains("connection") == true)
        #expect(hint([.mediaErrorDecode])?.contains("decode") == true)
        #expect(hint([.mediaErrorUnsupported])?.contains("Safari") == true)
        #expect(hint([.playbackFailed, .playbackResumed]) == nil)
        #expect(hint([.signInFailed, .loadStarted]) == nil)
        #expect(hint([.processTerminated, .loadFinished]) == nil)
        #expect(hint([.loadFinished], online: false)?.contains("Reconnect") == true)
    }

    @Test func noPageOpenedReportsUnknownConnectionAndNoEvents() {
        let report = report(nil)
        #expect(value("connection", in: report) == "Unknown until a page opens")
        #expect(value("lastSuccess", in: report) == "None in recent events")
        #expect(value("errors", in: report) == "None in recent events")
    }

    @Test func countsErrorsAndRetriesButNotNormalEvents() {
        var diagnostics = PlaybackDiagnostics(platformName: "YouTube", isOnline: true, enabledFilterNames: [])
        diagnostics.record(.loadStarted, at: start)
        diagnostics.record(.retryScheduled, at: start)
        diagnostics.record(.retryScheduled, at: start)
        diagnostics.record(.playbackFailed, at: start)
        diagnostics.record(.loadFinished, at: start)
        let report = report(diagnostics)
        #expect(value("retries", in: report) == "2 in recent events")
        #expect(value("errors", in: report) == "1 in recent events")
        #expect(value("connection", in: report) == "Online")
    }

    @Test func lastSuccessUsesTheLatestSuccessfulEvent() throws {
        var diagnostics = PlaybackDiagnostics(platformName: "YouTube", isOnline: true, enabledFilterNames: [])
        diagnostics.record(.loadFinished, at: start)
        diagnostics.record(.playbackResumed, at: start.addingTimeInterval(60))
        let value = try #require(value("lastSuccess", in: report(diagnostics)))
        #expect(value.hasPrefix("Playback resumed at "))
    }

    @Test func signInFailureIsReportedOnlyWhenObserved() {
        var diagnostics = PlaybackDiagnostics(platformName: "YouTube", isOnline: true, enabledFilterNames: [])
        #expect(value("signIn", in: report(diagnostics)) == "No failure in recent events")
        diagnostics.record(.signInFailed, at: start)
        #expect(value("signIn", in: report(diagnostics))?.hasPrefix("Failed at ") == true)
    }

    @Test func capabilityTiersAreSeparatedAndSwitchesCounted() {
        let report = report(nil, filterCount: 5, enabled: 3)
        #expect(value("filters", in: report) == "3 of 5 on")
        #expect(value("implemented", in: report)?.contains("Full-screen video") == true)
        #expect(value("siteDependent", in: report)?.contains("Picture in Picture") == true)
        #expect(value("implemented", in: report)?.contains("Picture in Picture") == false)
    }

    @Test func reportNeverCarriesURLsOrTitles() {
        var diagnostics = PlaybackDiagnostics(platformName: "YouTube", isOnline: true, enabledFilterNames: ["Hide Shorts"])
        diagnostics.record(.loadFinished, at: start)
        let text = report(diagnostics).rows.map { "\($0.title) \($0.value)" }.joined(separator: "\n")
        #expect(!text.contains("http"))
        #expect(!text.contains("youtube.com"))
    }
}

@Suite struct PlatformHealthLedgerTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func persistsOnlyHealthOutcomesAndRoundTripsThem() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let ledger = PlatformHealthLedger(defaults: defaults)
        ledger.append(PlaybackDiagnosticEntry(outcome: .loadFinished, elapsedMilliseconds: 900, recordedAt: start), platformID: "youtube", launchID: "old")
        ledger.append(PlaybackDiagnosticEntry(outcome: .buffering, elapsedMilliseconds: nil, recordedAt: start), platformID: "youtube", launchID: "old")
        let restored = ledger.previousLaunchEntries(for: "youtube", currentLaunch: "new")
        #expect(restored.map(\.outcome) == [.loadFinished])
        #expect(restored.first?.recordedAt == start)
        #expect(restored.first?.elapsedMilliseconds == nil)
    }

    @Test func keepsOnlyTheNewestTwelveEventsPerPlatform() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let ledger = PlatformHealthLedger(defaults: defaults)
        for index in 0..<20 {
            ledger.append(PlaybackDiagnosticEntry(outcome: .retryScheduled, elapsedMilliseconds: nil,
                                                  recordedAt: start.addingTimeInterval(Double(index))), platformID: "spotify", launchID: "old")
        }
        let events = ledger.events(for: "spotify")
        #expect(events.count == PlatformHealthLedger.retention)
        #expect(events.last?.recordedAt == start.addingTimeInterval(19))
    }

    @Test func platformsAreKeptSeparately() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let ledger = PlatformHealthLedger(defaults: defaults)
        ledger.append(PlaybackDiagnosticEntry(outcome: .signInFailed, elapsedMilliseconds: nil, recordedAt: start), platformID: "hulu", launchID: "old")
        #expect(ledger.events(for: "hulu").count == 1)
        #expect(ledger.events(for: "netflix").isEmpty)
    }

    @Test func currentLaunchEventsAreNotReportedAsEarlier() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let ledger = PlatformHealthLedger(defaults: defaults)
        ledger.append(PlaybackDiagnosticEntry(outcome: .loadFinished, elapsedMilliseconds: nil, recordedAt: start), platformID: "youtube", launchID: "now")
        #expect(ledger.previousLaunchEntries(for: "youtube", currentLaunch: "now").isEmpty)
    }

    @Test func unrecognizedStoredOutcomesAreDropped() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let stored = [PersistedHealthEvent(outcome: "not an outcome", recordedAt: start, launchID: "old"),
                      PersistedHealthEvent(outcome: "load finished", recordedAt: start, launchID: "old")]
        defaults.set(try JSONEncoder().encode(stored), forKey: "platformHealth.youtube")
        let entries = PlatformHealthLedger(defaults: defaults).previousLaunchEntries(for: "youtube", currentLaunch: "new")
        #expect(entries.map(\.outcome) == [.loadFinished])
    }

    @Test func storedValuesContainNoURLsOrTitles() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let ledger = PlatformHealthLedger(defaults: defaults)
        ledger.append(PlaybackDiagnosticEntry(outcome: .signInFailed, elapsedMilliseconds: nil, recordedAt: start), platformID: "youtube", launchID: "old")
        let raw = try #require(defaults.data(forKey: "platformHealth.youtube"))
        let text = String(decoding: raw, as: UTF8.self)
        #expect(!text.contains("http"))
        #expect(!text.contains("accounts.google"))
    }

    @Test func earlierLaunchesFillGapsAndAreLabelled() throws {
        let earlier = [PlaybackDiagnosticEntry(outcome: .loadFinished, elapsedMilliseconds: nil, recordedAt: start)]
        let report = PlatformHealthReport.make(
            capabilities: PlatformCapabilities(platform: Platform(
                id: "youtube", name: "YouTube", baseUrl: URL(string: "https://m.youtube.com/")!,
                allowedHosts: ["youtube.com"], symbol: "play.rectangle", tagline: nil, isPro: false
            ), filterCount: 1).features,
            filterCount: 1, enabledFilterCount: 1, isOnline: nil, entries: [], previousLaunch: earlier
        )
        let success = try #require(report.rows.first { $0.id == "lastSuccess" }?.value)
        #expect(success.hasPrefix("Page loaded at "))
        #expect(success.hasSuffix(" in an earlier launch"))
    }
}

@Suite struct PlatformSwitcherTests {
    @Test func countWordingMatchesRegisteredPlatforms() {
        #expect(PlatformSwitcherSheet.countTitle(1) == "1 Platform")
        #expect(PlatformSwitcherSheet.countTitle(11) == "11 Platforms")
    }

    @Test func switcherListsEveryRegisteredPlatformInRegistryOrder() {
        let platforms = BundledRuleProvider.loadNow().platforms
        let sheet = PlatformSwitcherSheet(platforms: platforms, currentID: "youtube") { _ in }
        #expect(sheet.platforms.map(\.id) == platforms.map(\.id))
        #expect(Set(sheet.platforms.map(\.id)).count == platforms.count)
        #expect(sheet.platforms.contains { $0.id == "youtube" })
    }
}

@Suite struct PlatformOverflowRulesTests {
    private let unverified: [PlatformOverflowRules.Item] = [
        .manageAccount, .playbackSettings, .qualitySettings, .openOfficialApp
    ]

    @Test func actionsWithoutAVerifiedRouteAreNeverOffered() {
        for platform in ["youtube", "youtube_music", "spotify", "netflix"] {
            for item in unverified {
                #expect(!PlatformOverflowRules.isOffered(item, platformID: platform), "\(item) must stay hidden on \(platform)")
            }
        }
    }

    @Test func languageAndRegionIsOfferedOnlyWhereTheSettingsRouteIsVerified() {
        #expect(PlatformOverflowRules.isOffered(.languageRegion, platformID: "youtube_music"))
        #expect(!PlatformOverflowRules.isOffered(.languageRegion, platformID: "youtube"))
    }

    @Test func providerSettingsIsOfferedOnlyWhereTheMenuRouteIsVerified() {
        #expect(PlatformOverflowRules.isOffered(.providerSettings, platformID: "youtube_music"))
        #expect(!PlatformOverflowRules.isOffered(.providerSettings, platformID: "youtube"))
        #expect(!PlatformOverflowRules.isOffered(.providerSettings, platformID: "spotify"))
    }

    @Test func verifiedActionsAreOfferedAndMinimizeFollowsTheMiniPlayerRule() {
        #expect(PlatformOverflowRules.isOffered(.switchAccount, platformID: "youtube"))
        #expect(PlatformOverflowRules.isOffered(.refresh, platformID: "youtube_music"))
        #expect(PlatformOverflowRules.isOffered(.closePlatform, platformID: "youtube_music"))
        #expect(PlatformOverflowRules.isOffered(.minimize, platformID: "youtube"))
        #expect(PlatformOverflowRules.isOffered(.minimize, platformID: "youtube_music"))
    }

    @Test func quietFeedActionsAndPageActionsAreKeptApart() {
        #expect(PlatformOverflowRules.section(.switchAccount) == .quietFeed)
        #expect(PlatformOverflowRules.section(.filters) == .quietFeed)
        #expect(PlatformOverflowRules.section(.closePlatform) == .quietFeed)
        #expect(PlatformOverflowRules.section(.refresh) == .provider)
        #expect(PlatformOverflowRules.section(.providerSettings) == .provider)
        for item in PlatformOverflowRules.Item.allCases {
            _ = PlatformOverflowRules.section(item)
        }
    }
}

@Suite struct SkipAdButtonRuleTests {
    private let platform = Platform(
        id: "fixture", name: "Fixture", baseUrl: URL(string: "https://fixture.example/")!,
        allowedHosts: ["fixture.example"], symbol: "play.rectangle", tagline: nil, isPro: false
    )

    private func rule(selectors: [String]?, adSelectors: [String]?) -> FilterRule {
        FilterRule(platformId: "fixture", key: "skip_ad_button", title: "Skip ads", detail: nil,
                   action: FilterRule.Action.skipAdButton, selectors: selectors, urlPatterns: nil,
                   textMatches: nil, redirectTo: nil, isPro: false, defaultOn: true, adSelectors: adSelectors)
    }

    @Test func acceptsAButtonRuleWithSkipSelectorsAndAnAdIndicator() {
        let set = RuleSet(version: 1, platforms: [platform],
                          rules: [rule(selectors: ["[data-fx=skip]"], adSelectors: ["[data-fx=ad]"])])
        #expect(set.validationIssues.isEmpty)
    }

    @Test func rejectsAButtonRuleThatIsMissingItsSkipControlOrIndicator() {
        let missingSkip = RuleSet(version: 1, platforms: [platform],
                                  rules: [rule(selectors: nil, adSelectors: ["[data-fx=ad]"])])
        #expect(missingSkip.validationIssues.contains("fixture/skip_ad_button: skip button requires selectors"))
        let missingAd = RuleSet(version: 1, platforms: [platform],
                                rules: [rule(selectors: ["[data-fx=skip]"], adSelectors: [])])
        #expect(missingAd.validationIssues.contains("fixture/skip_ad_button: skip button requires ad selectors"))
    }

    /// The engine reads ad fields from the rules the app encodes, so they must survive decode and encode.
    @Test func youTubeAdFieldsReachTheEngine() async throws {
        let store = RuleStore(provider: BundledRuleProvider())
        await store.load()
        let youTube = try #require(store.ruleSet?.rules.first { $0.platformId == "youtube" && $0.action == FilterRule.Action.skipAdButton })
        let json = String(decoding: try JSONEncoder.rules.encode(youTube), as: UTF8.self)
        #expect(json.contains("\"ad_response_keys\""))
        #expect(json.contains("adPlacements"))
        #expect(json.contains("\"ad_hide_selectors\""))
        #expect(json.contains("\"ad_selectors\""))
    }
}

@Suite struct PlatformHeaderMenuRulesTests {
    @Test func musicAndVideoOfferTheirOwnMiniPlayers() {
        #expect(PlatformHeaderMenuRules.offersShrinkToMiniPlayer("youtube_music"))
        #expect(PlatformHeaderMenuRules.offersShrinkToMiniPlayer("youtube"))
        #expect(PlatformHeaderMenuRules.offersShrinkToMiniPlayer("netflix"))
    }
}

@Suite struct PlatformStartPageTests {
    private let youtube = Platform(
        id: "youtube", name: "YouTube", baseUrl: URL(string: "https://m.youtube.com/")!,
        allowedHosts: ["youtube.com"], symbol: "play.rectangle", tagline: nil, isPro: false
    )

    @Test func youtubeLaunchPreferenceMapsToSupportedPages() {
        let setting = PlatformSetting(platformID: "youtube")
        #expect(setting.preferredStartURL(for: youtube) == nil)
        setting.startPage = .search
        #expect(setting.preferredStartURL(for: youtube)?.path == "/results")
        setting.startPage = .subscriptions
        #expect(setting.preferredStartURL(for: youtube)?.path == "/feed/subscriptions")
    }

    @Test func unsupportedPlatformsAlwaysUseTheirHomePage() {
        let spotify = Platform(
            id: "spotify", name: "Spotify", baseUrl: URL(string: "https://open.spotify.com/")!,
            allowedHosts: ["spotify.com"], symbol: "music.note", tagline: nil, isPro: false
        )
        let setting = PlatformSetting(platformID: "spotify")
        setting.startPage = .subscriptions
        #expect(setting.preferredStartURL(for: spotify) == nil)
    }
}

/// QF-PLATFORM-SKIN-002: the provider skin's tokens come from the same palette as the SwiftUI theme
/// (the light Sapphire palette since 59f4814).
@Suite struct ObsidianGlassWebTokenTests {
    @Test func tokensUseThePaletteValues() {
        let css = ObsidianGlassWeb.tokenCSS(reduceTransparency: false, increaseContrast: false)
        #expect(css.hasPrefix(":root{"))
        #expect(css.contains("--qf-bg: rgb(239, 243, 255);"))
        #expect(css.contains("--qf-cyan: rgb(24, 69, 217);"))
        #expect(css.contains("--qf-text: rgb(23, 20, 76);"))
        #expect(css.contains("--qf-hairline: rgba(23, 20, 76, 0.18);"))
        #expect(css.contains("--qf-radius: 16px;"))
        #expect(!css.contains("backdrop-filter"), "glass is a light gradient, never a blur")
    }

    @Test func reduceTransparencyMakesSurfacesOpaque() {
        let css = ObsidianGlassWeb.tokenCSS(reduceTransparency: true, increaseContrast: false)
        #expect(css.contains("--qf-bar: linear-gradient(180deg, rgba(237, 242, 255, 1.0), rgba(249, 250, 255, 1.0));"))
        #expect(css.contains("--qf-surface: rgb(255, 255, 255);"))
    }

    @Test func increaseContrastStrengthensTheHairline() {
        let css = ObsidianGlassWeb.tokenCSS(reduceTransparency: false, increaseContrast: true)
        #expect(css.contains("--qf-hairline: rgba(23, 20, 76, 0.6);"))
    }

    @Test func swiftUIColoursMatchThePalette() {
        #expect(ObsidianGlassPalette.background == .init(red: 239, green: 243, blue: 255))
        #expect(ObsidianGlassPalette.cyan == .init(red: 24, green: 69, blue: 217))
        #if canImport(UIKit)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(ObsidianGlass.cyan).getRed(&r, green: &g, blue: &b, alpha: &a)
        #expect(abs(r * 255 - 24) < 0.5 && abs(g * 255 - 69) < 0.5 && abs(b * 255 - 217) < 0.5)
        #endif
    }
}

/// QF-OBSIDIAN-SKIN-003: QuietFeed's bottom navigation for YouTube and YouTube Music.
@Suite struct PlatformTabsTests {
    @Test func eachPlatformHasItsThreeProviderDestinations() {
        #expect(PlatformTabs.tabs(for: "youtube").map(\.id) == ["home", "subscriptions", "library"])
        #expect(PlatformTabs.tabs(for: "youtube_music").map(\.id) == ["home", "explore", "library"])
        #expect(PlatformTabs.tabs(for: "spotify").isEmpty, "other platforms keep their own navigation")
        for tab in PlatformTabs.tabs(for: "youtube") + PlatformTabs.tabs(for: "youtube_music") {
            #expect(tab.url.scheme == "https")
        }
    }

    @Test func activeTabFollowsThePage() {
        func active(_ platform: String, _ url: String) -> String? {
            PlatformTabs.activeTabID(for: platform, url: URL(string: url))
        }
        #expect(active("youtube", "https://m.youtube.com/") == "home")
        #expect(active("youtube", "https://m.youtube.com/feed/subscriptions") == "subscriptions")
        #expect(active("youtube", "https://m.youtube.com/feed/you") == "library")
        #expect(active("youtube", "https://m.youtube.com/watch?v=abc") == nil, "a video is in no tab")
        #expect(active("youtube_music", "https://music.youtube.com/explore") == "explore")
        #expect(active("youtube_music", "https://music.youtube.com/library/playlists") == "library")
        #expect(PlatformTabs.activeTabID(for: "youtube", url: nil) == nil)
    }

    /// Owner choice (2026-12-27): apps without verified tabs get QuietFeed's own footer actions.
    @Test func appsWithoutProviderTabsGetQuietFeedFooterActions() {
        #expect(PlatformTabs.FooterAction.allCases.map(\.id) == ["home", "search", "save", "filters"])
        #expect(Set(PlatformTabs.FooterAction.allCases.map(\.title)).count == 4)
        let base = URL(string: "https://www.reddit.com/")!
        #expect(PlatformTabs.isStartPage(URL(string: "https://www.reddit.com"), base: base))
        #expect(PlatformTabs.isStartPage(URL(string: "https://WWW.reddit.com/?feed=home"), base: base))
        #expect(!PlatformTabs.isStartPage(URL(string: "https://www.reddit.com/r/popular/"), base: base))
        #expect(!PlatformTabs.isStartPage(URL(string: "https://old.reddit.com/"), base: base))
        #expect(!PlatformTabs.isStartPage(nil, base: base))
        let feed = URL(string: "https://www.linkedin.com/feed/")!
        #expect(PlatformTabs.isStartPage(URL(string: "https://www.linkedin.com/feed"), base: feed))
    }

    /// QF-SOCIAL-010: other providers' tabs are candidates until checked signed in, so no unverified bar ships.
    @Test func candidateFootersStayHiddenUntilVerified() {
        for id in ["facebook", "x", "reddit", "threads", "linkedin"] {
            #expect(PlatformTabs.tabs(for: id).isEmpty, "\(id) shows no unverified footer")
            let candidates = PlatformTabs.tabs(for: id, includeCandidates: true)
            #expect(!candidates.isEmpty && candidates.allSatisfy { !$0.isVerified && $0.url.scheme == "https" })
            #expect(PlatformTabs.navigatesInPlace(id))
        }
        #expect(PlatformTabs.tabs(for: "facebook", includeCandidates: true).map(\.id) == ["home", "watch", "notifications", "menu"])
        #expect(PlatformTabs.tabs(for: "tiktok", includeCandidates: true).isEmpty, "TikTok keeps its own bottom bar")
        #expect(PlatformTabs.tabs(for: "instagram", includeCandidates: true).isEmpty, "Instagram layout unchanged")
        #expect(!PlatformTabs.navigatesInPlace("youtube") && !PlatformTabs.navigatesInPlace("youtube_music"))
        func active(_ url: String) -> String? {
            PlatformTabs.activeTabID(for: "facebook", url: URL(string: url), includeCandidates: true)
        }
        #expect(active("https://m.facebook.com/") == "home")
        #expect(active("https://m.facebook.com/watch/?v=1") == "watch")
        #expect(active("https://m.facebook.com/reel/123") == "watch")
        #expect(active("https://m.facebook.com/notifications/") == "notifications")
        #expect(active("https://m.facebook.com/story.php?story_fbid=1") == nil)
        #expect(PlatformTabs.activeTabID(for: "facebook", url: URL(string: "https://m.facebook.com/")) == nil)
    }

    @Test func mediaFailuresPreserveNavigationAndFilterStates() {
        for state in [WebState.loading(progress: 0.5), .offline, .error("offline"), .filtersUpdating, .filterProblem] {
            #expect(state.reportingMediaFailure == state)
        }
        #expect(WebState.loaded.reportingMediaFailure == .playbackError)
        #expect(WebState.buffering.reportingMediaFailure == .playbackError)
    }

    @MainActor @Test func searchDetailsStayWithinTheSpaceBelowThePinnedToolbar() {
        #expect(PlatformScreen.suggestionHeight(available: 110, header: 56) == 0)
        #expect(PlatformScreen.suggestionHeight(available: 200, header: 56) == 76)
        #expect(PlatformScreen.suggestionHeight(available: 850, header: 110) == 300)
    }

    @Test func reelsAndTikTokAreFullHeightVideoPages() {
        let page = { (id: String, url: String) in PlatformTabs.isVideoPage(platformID: id, url: URL(string: url)) }
        #expect(page("tiktok", "https://www.tiktok.com/foryou"))
        #expect(page("tiktok", "https://www.tiktok.com/@someone/video/123"))
        #expect(page("facebook", "https://m.facebook.com/reel/123/"))
        #expect(page("instagram", "https://www.instagram.com/reels/abc/"))
        #expect(page("instagram", "https://www.instagram.com/reel/abc/"))
        // Feeds and other pages keep the scrolling layout with the footer.
        #expect(!page("facebook", "https://m.facebook.com/"))
        #expect(!page("facebook", "https://m.facebook.com/watch/"))
        #expect(page("facebook", "https://m.facebook.com/watch/?v=123"))
        #expect(page("facebook", "https://m.facebook.com/someone/videos/123/"))
        #expect(!page("instagram", "https://www.instagram.com/"))
        #expect(!page("youtube", "https://m.youtube.com/shorts/abc"))
        #expect(!page("tiktok", "https://tiktok.example.com/"))
        #expect(!page("tiktok", "http://www.tiktok.com/"))
    }

    @Test func videoPlayersHoldStillWhileSwiping() {
        let still = { (id: String, url: String) in PlatformTabs.holdsVideoStill(platformID: id, url: URL(string: url)) }
        // Watch keeps ordinary scrolling. Shorts use the full-height feed layout.
        #expect(!still("youtube", "https://m.youtube.com/watch?v=abc"))
        #expect(still("youtube", "https://m.youtube.com/shorts/abc"))
        #expect(still("youtube", "https://www.youtube.com/shorts/abc_123-/?feature=share"))
        #expect(still("youtube", "https://m.youtube.com/shorts"))
        #expect(!still("youtube", "https://m.youtube.com/shorts/abc/comments"))
        #expect(!still("youtube", "https://m.youtube.com.example.org/shorts/abc"))
        #expect(!still("youtube_music", "https://music.youtube.com/shorts/abc"))
        #expect(PlatformTabs.usesClassicYouTubeChrome("youtube"))
        #expect(PlatformTabs.usesClassicYouTubeChrome("youtube_music"))
        #expect(!PlatformTabs.usesClassicYouTubeChrome("facebook"))
        #expect(still("instagram", "https://www.instagram.com/reels/abc/"))
        #expect(still("tiktok", "https://www.tiktok.com/foryou"))
        #expect(!still("youtube", "https://m.youtube.com/"))
        #expect(!still("youtube", "https://m.youtube.com/results?search_query=a"))
        #expect(!still("youtube", "https://youtube.example.com/watch?v=abc"))
        #expect(!still("facebook", "https://m.facebook.com/"))
    }

    @Test func youTubeVideoPanelsNeverSlideSideways() {
        let locked = { (id: String, url: String) in PlatformTabs.locksSidewaysPanning(platformID: id, url: URL(string: url)) }
        #expect(locked("youtube", "https://m.youtube.com/watch?v=abc"))
        #expect(locked("youtube", "https://m.youtube.com/shorts/abc"))
        #expect(locked("instagram", "https://www.instagram.com/reels/abc/"))
        #expect(!locked("youtube", "https://m.youtube.com/"))
        #expect(!locked("youtube", "https://m.youtube.com/results?search_query=a"))
        #expect(!locked("youtube", "https://youtube.example.com/watch?v=abc"))
        #expect(!locked("youtube", "http://m.youtube.com/watch?v=abc"))
        #expect(!locked("youtube_music", "https://music.youtube.com/watch?v=abc"))
    }

    @Test func everyVideoProviderUsesFullScreenOnlyAfterMediaIsDetected() {
        #expect(PlatformTabs.isVideoProvider("netflix"))
        #expect(PlatformTabs.isVideoProvider("amazon_prime"))
        #expect(PlatformTabs.isVideoProvider("instagram"))
        #expect(PlatformTabs.isVideoProvider("facebook"))
        #expect(PlatformTabs.isVideoProvider("tiktok"))
        #expect(!PlatformTabs.isVideoProvider("spotify"))
        #expect(!PlatformTabs.isVideoProvider("amazon_music"))

        var snapshot = PlaybackSnapshot(platformID: "netflix", phase: .loading)
        #expect(!PlatformTabs.hasActiveVideo(platformID: "netflix", snapshot: snapshot))
        snapshot.phase = .playing
        #expect(PlatformTabs.hasActiveVideo(platformID: "netflix", snapshot: snapshot))
        snapshot.phase = .paused
        #expect(PlatformTabs.hasActiveVideo(platformID: "netflix", snapshot: snapshot))
        #expect(!PlatformTabs.hasActiveVideo(platformID: "youtube", snapshot: snapshot), "another provider's playback cannot change this screen")

        snapshot = PlaybackSnapshot(platformID: "spotify", phase: .playing)
        #expect(!PlatformTabs.hasActiveVideo(platformID: "spotify", snapshot: snapshot))
        // Social feeds autoplay inline video; only their reel addresses are full-screen (QF-SOCIAL-075).
        // YouTube Music never becomes a full-screen player either; its bars stay while music plays.
        for id in ["facebook", "instagram", "tiktok", "youtube", "youtube_music"] {
            #expect(!PlatformTabs.hasActiveVideo(platformID: id, snapshot: PlaybackSnapshot(platformID: id, phase: .playing)))
        }
    }

    @Test @MainActor func instagramFooterMirrorsTheAppTabBar() {
        #expect(PlatformTabs.instagramDestinations.map(\.id) == ["home", "explore", "reels", "direct", "profile"])
        let url = { (id: String) in
            PlatformTabs.instagramDestinations.first { $0.id == id }.flatMap(PlatformTabs.instagramURL(for:))?.absoluteString
        }
        #expect(url("home") == "https://www.instagram.com/")
        #expect(url("explore") == "https://www.instagram.com/explore/")
        #expect(url("direct") == "https://www.instagram.com/direct/inbox/")
        // Profile is the person's own username: only Instagram's link reaches it, never a stored route.
        #expect(url("profile") == nil)
        let active = { PlatformTabs.activeInstagramDestinationID(for: URL(string: $0)) }
        #expect(active("https://www.instagram.com/") == "home")
        #expect(active("https://www.instagram.com/explore/search/") == "explore")
        #expect(active("https://www.instagram.com/reels/abc/") == "reels")
        #expect(active("https://www.instagram.com/direct/t/123/") == "direct")
        #expect(active("https://www.instagram.com/some.person/") == nil)
        #expect(active("https://instagram.example.com/") == nil)
    }

    @Test func facebookLiveNavigationMatchesTheAppStyleDestinations() {
        #expect(PlatformTabs.facebookDestinations.map(\.id) == [
            "home", "reels", "watch", "friends", "groups", "marketplace", "notifications", "messages", "profile",
            "saved", "pages", "events", "settings", "menu"
        ])
        // The reference design's tab labels (Notifications keeps its short label when pinned).
        let label = { id in PlatformTabs.facebookDestinations.first { $0.id == id }?.footerTitle }
        #expect([label("home"), label("reels"), label("friends"), label("groups"), label("notifications")]
                == ["Home", "Reels", "Friends", "Groups", "Alerts"])
        // The header's profile photo is accepted only from Facebook's HTTPS image CDN.
        #expect(WebModel.facebookAvatarURL("https://scontent.xx.fbcdn.net/v/p.jpg") != nil)
        #expect(WebModel.facebookAvatarURL("http://scontent.xx.fbcdn.net/v/p.jpg") == nil)
        #expect(WebModel.facebookAvatarURL("https://fbcdn.net.example.com/p.jpg") == nil)
        #expect(WebModel.facebookAvatarURL("https://example.com/p.jpg") == nil)
        #expect(WebModel.facebookAvatarURL(nil) == nil)
        let active = { PlatformTabs.activeFacebookDestinationID(for: URL(string: $0)) }
        #expect(active("https://m.facebook.com/") == "home")
        #expect(active("https://m.facebook.com/friends/requests/") == "friends")
        #expect(active("https://m.facebook.com/groups/feed/") == "groups")
        #expect(active("https://m.facebook.com/messages/t/123") == "messages")
        #expect(active("https://m.facebook.com/reel/123/") == "reels")
        #expect(active("https://m.facebook.com/watch/") == "watch")
        #expect(active("https://m.facebook.com/marketplace/item/1/") == "marketplace")
        #expect(active("https://m.facebook.com/me/") == "profile")
        #expect(active("https://m.facebook.com/profile.php?id=1") == "profile")
        // Facebook reports a broken link for "/me/"; the profile opens at its page file, without a slash.
        let profile = PlatformTabs.facebookDestinations.first { $0.id == "profile" }
        #expect(profile.flatMap { PlatformTabs.facebookURL(for: $0, currentURL: nil) }?.absoluteString
                == "https://m.facebook.com/profile.php")
        #expect(active("https://m.facebook.com/menu/") == "menu", "/menu is Menu, not the /me profile prefix")
        #expect(active("https://example.com/") == nil)
        #expect(active("http://m.facebook.com/") == nil)
    }

    /// Facebook's footer: up to four pinned tabs, followed by More.
    @Test func facebookFooterTabsAreConfigurableAndValidated() {
        #expect(PlatformTabs.facebookFooterIDs(stored: nil) == ["home", "reels", "friends", "groups"])
        // A saved choice, including the previous default, is kept as it is.
        #expect(PlatformTabs.facebookFooterIDs(stored: "home,reels,friends,notifications") == ["home", "reels", "friends", "notifications"])
        #expect(PlatformTabs.facebookFooterIDs(stored: "") == PlatformTabs.facebookDefaultFooterIDs)
        #expect(PlatformTabs.facebookFooterIDs(stored: "groups,home") == ["groups", "home"])
        // Unknown, duplicate, Messages (Messenger app handoff), Video (Facebook's website sends it to Reels) and
        // Menu (always last) are dropped.
        #expect(PlatformTabs.facebookFooterIDs(stored: "home,bogus,home,messages,menu,watch,groups") == ["home", "groups"])
        #expect(PlatformTabs.facebookFooterIDs(stored: "home,reels,friends,groups,marketplace,notifications").count == 4)
        #expect(PlatformTabs.facebookFooterIDs(stored: "settings,saved") == ["saved"], "Settings stays in More")
        // More lists every destination exactly once, Messenger and Settings included.
        #expect(Set(PlatformTabs.facebookMoreOrder) == Set(PlatformTabs.facebookPinnableIDs + ["messages", "settings"]))
        // Groups shows Feed, Your groups and Discover chips; other pages have none.
        #expect(PlatformTabs.facebookGroupsFilters(for: "groups")?.map(\.title) == ["Feed", "Your groups", "Discover"])
        #expect(PlatformTabs.facebookGroupsFilters(for: "friends") == nil)
        #expect(PlatformTabs.facebookGroupsFilters(for: "home") == nil)
        #expect(PlatformTabs.facebookGroupsFilters(for: nil) == nil)
        let chip = { PlatformTabs.facebookGroupsFilterID(for: URL(string: $0)) }
        #expect(chip("https://m.facebook.com/groups/") == "feed")
        #expect(chip("https://m.facebook.com/groups/feed/?ref=bookmarks") == "feed")
        #expect(chip("https://www.facebook.com/groups/joins/") == "joins")
        #expect(chip("https://m.facebook.com/groups/discover/") == "discover")
        #expect(chip("https://m.facebook.com/groups/9/posts/12/") == nil, "An individual group selects no chip")
        #expect(chip("https://example.com/groups/feed/") == nil)
        #expect(PlatformTabs.facebookGroupsFilterURL("joins", currentURL: URL(string: "https://www.facebook.com/groups/"))?.absoluteString
                == "https://www.facebook.com/groups/joins/")
        #expect(PlatformTabs.facebookGroupsFilterURL("discover", currentURL: URL(string: "https://example.com/"))?.host == "m.facebook.com")
        #expect(PlatformTabs.facebookGroupsFilterURL("bogus", currentURL: nil) == nil)
        #expect(PlatformTabs.facebookFooterIDs(stored: "bogus") == PlatformTabs.facebookDefaultFooterIDs)
        // Every pinnable tab and the default open a real destination route.
        for id in PlatformTabs.facebookPinnableIDs {
            let destination = PlatformTabs.facebookDestinations.first { $0.id == id }
            #expect(destination.flatMap { PlatformTabs.facebookURL(for: $0, currentURL: nil) }?.host == "m.facebook.com", "\(id)")
        }
    }

    @Test func facebookFooterHighlightsTheParentOfNestedPages() {
        for (path, expected) in [("/watch/?v=7", "reels"), ("/reel/7/", "reels"),
                                 ("/groups/7/posts/9/", "groups"), ("/marketplace/item/7/", "marketplace"),
                                 ("/friends/requests/", "friends")] {
            let id = PlatformTabs.activeFacebookDestinationID(for: URL(string: "https://m.facebook.com" + path))
            #expect(PlatformTabs.facebookFooterSelection(for: id) == expected)
        }
        #expect(PlatformTabs.facebookFooterSelection(for: nil) == nil)
    }

    @Test func facebookPinningPreservesOrderAndRefusesInvalidEdits() {
        let full = "home,reels,friends,notifications"
        #expect(PlatformTabs.facebookPin("saved", replacing: "friends", stored: "") == "home,reels,saved,groups")
        #expect(PlatformTabs.facebookPin("saved", stored: full) == full)
        #expect(PlatformTabs.facebookPin("saved", replacing: "groups", stored: full) == full)
        #expect(PlatformTabs.facebookPin("home", replacing: "friends", stored: full) == full)
        for id in ["messages", "menu", "settings", "watch", "unknown"] {
            #expect(PlatformTabs.facebookPin(id, replacing: "friends", stored: full) == full)
        }
        #expect(PlatformTabs.facebookUnpin("friends", stored: full) == "home,reels,notifications")
        #expect(PlatformTabs.facebookUnpin("home", stored: "home") == "home")
        #expect(PlatformTabs.facebookPin("profile", stored: "groups,home") == "groups,home,profile")
        #expect(PlatformTabs.facebookPin("saved", stored: "home,home,unknown") == "home,saved")
    }

    @Test func facebookEachAvailableTabCanReplaceAnyDefaultSlot() {
        let initial = PlatformTabs.facebookDefaultFooterIDs
        for candidate in PlatformTabs.facebookPinnableIDs where !initial.contains(candidate) {
            for (index, original) in initial.enumerated() {
                let result = PlatformTabs.facebookPin(candidate, replacing: original, stored: "")
                var expected = initial
                expected[index] = candidate
                #expect(PlatformTabs.facebookFooterIDs(stored: result) == expected)
                #expect(PlatformTabs.facebookPin(original, replacing: candidate, stored: result) == initial.joined(separator: ","))
            }
        }
    }

    @Test func facebookReelSnapshotRejectsInvalidValues() {
        let ok = FacebookReels.Snapshot(["time": 100.5, "duration": 218, "paused": false, "muted": true])
        #expect(ok?.progress ?? 0 > 0.46 && ok?.progress ?? 0 < 0.47)
        #expect(ok?.offersSkip == true)
        #expect(FacebookReels.Snapshot(["time": 3, "duration": 12, "paused": true, "muted": false])?.offersSkip == false,
                "short reels get only play/pause")
        #expect(FacebookReels.Snapshot(["time": -1, "duration": 10, "paused": true, "muted": true]) == nil)
        #expect(FacebookReels.Snapshot(["time": 1, "duration": Double.infinity, "paused": true, "muted": true]) == nil)
        #expect(FacebookReels.Snapshot(["time": 1, "duration": 10, "paused": "no", "muted": true]) == nil)
        #expect(FacebookReels.Snapshot(nil) == nil)
        #expect(FacebookReels.Snapshot(["time": 0, "duration": 0, "paused": true, "muted": true])?.progress == 0)
        #expect(FacebookReels.Snapshot.clock(100.9) == "1:40")
        #expect(FacebookReels.Snapshot.clock(3725) == "1:02:05")
    }

    @Test func facebookHeaderTitlesAndBadgesFollowThePage() {
        let title = { PlatformTabs.facebookHeaderTitle(for: URL(string: $0)) }
        #expect(title("https://m.facebook.com/") == nil, "Home shows Facebook's name instead")
        #expect(title("https://m.facebook.com/friends/") == "Friends")
        #expect(title("https://m.facebook.com/marketplace/") == "Marketplace")
        #expect(title("https://m.facebook.com/search/top/?q=x") == "Search")
        #expect(title("https://m.facebook.com/some.page/") == nil)
        #expect(title("https://example.com/friends/") == nil)
        #expect(PlatformTabs.facebookBadgeText(0) == nil)
        #expect(PlatformTabs.facebookBadgeText(7) == "7")
        #expect(PlatformTabs.facebookBadgeText(250) == "99+")
        // Only whole positive counts for recognized, badge-capable tabs; Home's "new posts" is never a badge.
        let badges = WebModel.facebookBadges(
            ["notifications": 5, "home": 1800, "friends": 2.5, "groups": -1, "marketplace": "3", "messages": 4000],
            recognized: ["notifications", "home", "friends", "groups", "marketplace"]
        )
        #expect(badges == ["notifications": 5])
        #expect(WebModel.facebookBadges(nil, recognized: ["notifications"]).isEmpty)
    }

    /// QF-SOCIAL-010: the shared capsule is the default; immersive is an opt-in on social providers only.
    @Test func capsuleIsTheDefaultAndImmersiveIsOptIn() {
        for id in ["facebook", "instagram", "x", "reddit", "threads", "tiktok", "linkedin"] {
            #expect(!PlatformScreen.usesImmersiveLayout(platformID: id, prefersImmersive: false), "\(id) capsule by default")
            #expect(PlatformScreen.usesImmersiveLayout(platformID: id, prefersImmersive: true), "\(id) immersive when chosen")
        }
        for id in ["youtube", "youtube_music", "netflix", "spotify"] {
            #expect(!PlatformScreen.usesImmersiveLayout(platformID: id, prefersImmersive: true), "\(id) always capsule")
        }
        #expect(PlatformScreen.immersiveDefaultsKey("facebook") != PlatformScreen.immersiveDefaultsKey("tiktok"))
    }

    @Test func facebookDefaultsToAppStyleWhileStoredLayoutChoicesWin() {
        #expect(PlatformScreen.immersivePreference(platformID: "facebook", storedValue: nil))
        #expect(PlatformScreen.immersivePreference(platformID: "instagram", storedValue: nil))
        #expect(!PlatformScreen.immersivePreference(platformID: "tiktok", storedValue: nil))
        #expect(!PlatformScreen.immersivePreference(platformID: "facebook", storedValue: false))
        #expect(!PlatformScreen.immersivePreference(platformID: "instagram", storedValue: false))
        #expect(PlatformScreen.immersivePreference(platformID: "tiktok", storedValue: true))
    }

    /// YouTube's signed-out pill is hidden by the skin only because this route keeps sign-in reachable.
    @Test func youTubeSignInRouteIsTheProvidersOwnPage() {
        #expect(ProviderSignInRoute.url(for: "youtube")?.absoluteString == "https://m.youtube.com/signin")
        #expect(ProviderSignInRoute.url(for: "youtube_music") == nil, "YouTube Music keeps its own Sign in control")
    }

    @Test func youTubeHeadersUseTheSharedCapsuleLogoOnlyWithoutTheLocalAvatar() {
        // QF-UNIFIED-HEADER-010: Back | symbol | Search | page actions | profile | Close. YouTube matches
        // YouTube Music (QF-SOCIAL-035): its account control is the capsule's profile button.
        let youtube = PlatformHeaderStyle.forPlatform("youtube")
        #expect(youtube.logoOnly && !youtube.showsLocalAvatar && youtube.showsSearch && youtube.showsProviderProfile)
        #expect(youtube.providerMenus.isEmpty)
        let music = PlatformHeaderStyle.forPlatform("youtube_music")
        #expect(music.logoOnly && !music.showsLocalAvatar && music.showsSearch && music.showsProviderProfile)
        #expect(music.providerMenus == [.menu, .moreMenu])
        // Their top bars are hidden, so no logo slot is anchored there.
        #expect(SiteBarSlot.forPlatform("youtube") == nil)
        #expect(SiteBarSlot.forPlatform("youtube_music") == nil)
    }

    /// QF-GLOBAL-SKIN-004: every other platform, and any added later, gets the logo-only capsule with no
    /// local avatar or status. Spotify uses an in-page search field.
    @Test func everyPlatformInheritsTheLogoOnlyCapsule() {
        let ids = BundledRuleProvider.loadNow().platforms.map(\.id) + ["a_platform_added_later"]
        for id in ids {
            let style = PlatformHeaderStyle.forPlatform(id)
            #expect(style.logoOnly, "\(id) shows only its symbol")
            #expect(!style.showsLocalAvatar, "\(id) has no M avatar or status dot")
            #expect(style.showsSearch == (id == "spotify" || PlatformSearchRoute.supports(id)), "\(id) search entry")
        }
        #expect(PlatformHeaderStyle.forPlatform("amazon_prime").showsSearch)
        #expect(PlatformHeaderStyle.forPlatform("reddit").showsSearch)
        #expect(PlatformHeaderStyle.forPlatform("reddit").inlineControls == [.menu])
        #expect(!PlatformHeaderStyle.forPlatform("instagram").showsSearch)
        #expect(PlatformHeaderStyle.forPlatform("instagram").providerMenus.isEmpty)
        #expect(PlatformHeaderStyle.forPlatform("instagram").inlineControls == [.accountMenu, .create, .activity])
    }

    /// Sapphire: every provider, including ones added later, gets the same integrated header treatment.
    /// All keep the provider's name as a wordmark and never show the local account avatar.
    @Test func sapphireHeaderTreatmentsAreIntegrated() {
        for id in ["youtube", "youtube_music", "netflix", "amazon_prime", "disney_plus", "facebook", "instagram", "spotify", "hulu", "hbo_max", "paramount_plus", "peacock", "tubi", "a_platform_added_later"] {
            let style = PlatformHeaderStyle.forPlatform(id)
            #expect(style.treatment == .integrated, "\(id) is integrated")
            #expect(style.showsWordmark && style.logoOnly && !style.showsLocalAvatar)
        }
        // Treatment does not change which verified controls a provider gets.
        #expect(PlatformHeaderStyle.forPlatform("instagram").inlineControls == [.accountMenu, .create, .activity])
        #expect(PlatformHeaderStyle.forPlatform("youtube").showsProviderProfile)
    }

    @Test func providerMenuLabelsCarryNoProviderData() {
        #expect(ProviderHeaderControl.menu.menuItem(platformName: "YouTube").title == "YouTube Menu")
        #expect(ProviderHeaderControl.menu.menuItem(platformName: "YouTube Music").title == "YouTube Music Menu")
        #expect(ProviderHeaderControl.profile.menuItem(platformName: "YouTube Music").title == "YouTube Music Account")
        #expect(ProviderHeaderControl.search.menuItem(platformName: "Reddit").title == "Search Reddit")
    }

    /// The web border token follows the shared palette's accent (Sapphire blue since 59f4814).
    @Test func borderTokenIsTheGlassSurfaceEdge() {
        #expect(ObsidianGlassWeb.tokenCSS(reduceTransparency: false, increaseContrast: false).contains("--qf-border: rgba(24, 69, 217, 0.22);"))
        #expect(ObsidianGlassWeb.tokenCSS(reduceTransparency: false, increaseContrast: true).contains("--qf-border: rgba(24, 69, 217, 0.45);"))
    }
}

/// QF-SOCIAL-005: the edge-to-edge Back/Close pill snaps to the nearest corner and each site remembers it.
@Suite struct EdgeControlsPlacementTests {
    private let bounds = CGSize(width: 402, height: 812)

    @Test func defaultsToTopLeadingAndRoundTripsEveryCorner() {
        #expect(EdgeControlsPlacement.Corner(rawValue: nil) == .init(isTop: true, isLeading: true))
        #expect(EdgeControlsPlacement.Corner(rawValue: "garbage") == .init(isTop: true, isLeading: true))
        for top in [true, false] {
            for leading in [true, false] {
                let corner = EdgeControlsPlacement.Corner(isTop: top, isLeading: leading)
                #expect(EdgeControlsPlacement.Corner(rawValue: corner.rawValue) == corner)
            }
        }
        #expect(EdgeControlsPlacement.defaultsKey("tiktok") != EdgeControlsPlacement.defaultsKey("facebook"))
    }

    @Test func dragLandsOnTheNearestCornerAndStaysOnScreen() {
        let bottomTrailing = EdgeControlsPlacement.nearest(to: CGPoint(x: 380, y: 700), in: bounds)
        #expect(bottomTrailing == .init(isTop: false, isLeading: false))
        for corner in [EdgeControlsPlacement.Corner(isTop: true, isLeading: true), bottomTrailing] {
            let center = EdgeControlsPlacement.center(corner, in: bounds)
            let half = EdgeControlsPlacement.size
            #expect(center.x - half.width / 2 >= 0 && center.x + half.width / 2 <= bounds.width)
            #expect(center.y - half.height / 2 >= 0)
            // A bottom pill stays above the site's own tab bar.
            #expect(center.y + half.height / 2 <= bounds.height - EdgeControlsPlacement.bottomClearance)
        }
    }

    @Test func rtlMapsSemanticLeadingToThePhysicalTrailingEdge() {
        let rtlLeading = EdgeControlsPlacement.center(
            .init(isTop: true, isLeading: true), in: bounds, rightToLeft: true
        )
        #expect(rtlLeading.x > bounds.width / 2)
        let snapped = EdgeControlsPlacement.nearest(
            to: CGPoint(x: 20, y: 100), in: bounds, rightToLeft: true
        )
        #expect(snapped == .init(isTop: true, isLeading: false))
    }

    @Test func nextCornerCyclesClockwiseThroughAllFour() {
        var corner = EdgeControlsPlacement.Corner()
        var seen: [String] = []
        for _ in 0..<4 { seen.append(corner.rawValue); corner = corner.next }
        #expect(seen == ["top-leading", "top-trailing", "bottom-trailing", "bottom-leading"])
        #expect(corner == EdgeControlsPlacement.Corner())
    }
}

/// Home and the Platforms sheet group apps by category.
@Suite struct PlatformCategoryTests {
    @Test func everyBundledPlatformHasARealCategory() {
        for platform in BundledRuleProvider.loadNow().platforms {
            #expect(platform.category != .more, "\(platform.id) needs a category")
        }
        #expect(PlatformCategory.of("future_service") == .more)
    }

    @Test func groupingKeepsOrderWithinCategoriesAndDropsEmptyOnes() {
        let ids = ["spotify", "tiktok", "netflix", "instagram", "youtube_music"]
        let groups = PlatformCategory.grouped(ids) { $0 }
        #expect(groups.map(\.category) == [.social, .streaming, .music])
        #expect(groups[0].items == ["tiktok", "instagram"])
        #expect(groups[2].items == ["spotify", "youtube_music"])
    }
}

/// Facebook Reels bridge (QF-FB-REELS-001): only state words are accepted from the page coordinator.
@Suite struct FacebookReelsTests {
    @Test func backFromReelsSkipsPerReelHistoryToTheScreenBeforeReels() {
        let urls = ["https://m.facebook.com/", "https://m.facebook.com/groups/1/", "https://m.facebook.com/reel/1/",
                    "https://m.facebook.com/reel/2/", "https://m.facebook.com/reels/"].compactMap(URL.init(string:))
        #expect(FacebookReels.exitIndex(in: urls) == 1, "the Groups page the reel was opened from")
        let onlyReels = ["https://m.facebook.com/reel/1/", "https://m.facebook.com/reel/2/"].compactMap(URL.init(string:))
        #expect(FacebookReels.exitIndex(in: onlyReels) == nil, "a reel opened directly falls back to Facebook Home")
        let foreign = ["https://example.com/", "http://m.facebook.com/", "https://m.facebook.com/reel/3/"]
            .compactMap(URL.init(string:))
        #expect(FacebookReels.exitIndex(in: foreign) == nil, "never leaves Facebook or its secure pages")
        #expect(FacebookReels.exitIndex(in: []) == nil)
    }

    @Test func reelAddressesAreRecognisedOnFacebookOnly() {
        let reel = { FacebookReels.isReelPage(URL(string: $0)) }
        #expect(reel("https://m.facebook.com/reel/123/"))
        #expect(reel("https://www.facebook.com/reels/"))
        #expect(reel("https://facebook.com/reel"))
        #expect(!reel("https://m.facebook.com/"))
        #expect(!reel("https://m.facebook.com/watch/?v=1"))
        #expect(!reel("https://m.facebook.com/someone/videos/1/"), "single videos keep the Back-only player")
        #expect(!reel("http://m.facebook.com/reel/1/"))
        #expect(!reel("https://www.instagram.com/reel/1/"))
        #expect(!reel("https://facebook.com.example.org/reel/1/"))
        #expect(!FacebookReels.isReelPage(nil))
    }

    @Test func statusReportsAreValidated() {
        #expect(FacebookReels.report(from: ["type": "facebookReels", "active": true, "state": "playing", "muted": true])
                == .status(.init(state: .playing, muted: true)))
        #expect(FacebookReels.report(from: ["type": "facebookReels", "active": true, "state": "stalled"])
                == .status(.init(state: .stalled, muted: false)))
        #expect(FacebookReels.report(from: ["type": "facebookReels", "active": false]) == .left)
        #expect(FacebookReels.report(from: ["type": "facebookReels", "active": true, "event": "liked"]) == .liked)
        #expect(FacebookReels.report(from: ["type": "facebookReels", "active": true, "event": "tapped"]) == .tapped)
    }

    @Test func unknownOrContentCarryingReportsAreRejected() {
        #expect(FacebookReels.report(from: ["type": "facebookReels", "active": true, "state": "dancing"]) == nil)
        #expect(FacebookReels.report(from: ["type": "facebookReels", "active": true, "event": "unliked"]) == nil)
        #expect(FacebookReels.report(from: ["type": "facebookReels", "state": "playing"]) == nil, "active is required")
        #expect(FacebookReels.report(from: ["type": "pageTone", "active": true, "state": "playing"]) == nil)
        #expect(FacebookReels.report(from: ["type": "facebookReels", "active": true, "state": "playing",
                                            "url": "https://m.facebook.com/reel/1/"]) == nil, "no links or content")
        #expect(FacebookReels.report(from: ["type": "facebookReels", "active": true, "state": "playing",
                                            "caption": "x"]) == nil)
    }

    @Test func onlyProblemStatesShowANotice() {
        let attention = FacebookReels.PlaybackState.allCasesForTests.filter { FacebookReels.Status(state: $0, muted: false).needsAttention }
        #expect(Set(attention) == [.stalled, .error, .offline])
    }
}

private extension FacebookReels.PlaybackState {
    static let allCasesForTests: [Self] = [.idle, .playing, .paused, .buffering, .stalled, .error, .offline]
}
