import Foundation
import SwiftUI
import Testing
#if canImport(UIKit)
import UIKit
#endif
@testable import QuietFeed

private func makeDefaults() -> (UserDefaults, String) {
    let suiteName = "QuietFeedTests.Reliability.\(UUID().uuidString)"
    return (UserDefaults(suiteName: suiteName)!, suiteName)
}

@Suite struct LoadFailurePolicyTests {
    @Test func cancelledLoadsAreIgnored() {
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: NSURLErrorCancelled, attempt: 0) == .ignore)
        #expect(LoadFailurePolicy.outcome(domain: "WebKitErrorDomain", code: 102, attempt: 0) == .ignore)
    }

    @Test(arguments: [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed])
    func noConnectionIsOffline(code: Int) {
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: code, attempt: 0) == .offline)
    }

    @Test func transientErrorsRetryWithBackoffThenFail() {
        let code = NSURLErrorTimedOut
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: code, attempt: 0) == .retry(after: .seconds(2)))
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: code, attempt: 1) == .retry(after: .seconds(6)))
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: code, attempt: 2) == .fail)
    }

    @Test func otherErrorsFailStraightAway() {
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: NSURLErrorBadServerResponse, attempt: 0) == .fail)
        #expect(LoadFailurePolicy.outcome(domain: "WebKitErrorDomain", code: 101, attempt: 0) == .fail)
    }
}

@Suite struct PlaybackRecoveryDiagnosticsTests {
    @Test func invalidatingRecoveryCancelsCapturedWork() {
        var generation = RecoveryGeneration()
        let scheduled = generation.current
        #expect(generation.isCurrent(scheduled))
        generation.invalidate()
        #expect(!generation.isCurrent(scheduled))
    }

    @Test func diagnosticsAreBoundedAndExcludeSensitiveBrowsingData() {
        var diagnostics = PlaybackDiagnostics(
            platformName: "YouTube",
            isOnline: false,
            enabledFilterNames: ["Hide Shorts", "Hide Shorts", "Skip distractions"]
        )
        for _ in 0..<20 { diagnostics.record(.retryScheduled) }
        diagnostics.record(.loadFinished, elapsed: .milliseconds(240))
        let summary = diagnostics.summary(operatingSystem: .init(majorVersion: 27, minorVersion: 2, patchVersion: 0))
        #expect(summary.contains("Platform: YouTube"))
        #expect(summary.contains("Connection: offline"))
        #expect(summary.contains("240 ms"))
        #expect(summary.components(separatedBy: "Hide Shorts").count == 2)
        #expect(diagnostics.entries.count == 12)
        #expect(!summary.contains("https://"))
        #expect(!summary.contains("watch?v="))
        #expect(!summary.localizedCaseInsensitiveContains("video title:"))
        #expect(!summary.localizedCaseInsensitiveContains("account details:"))
    }
}

@MainActor
@Suite struct PlayerSessionRecoveryTests {
    private func platform(_ id: String) -> Platform {
        Platform(id: id, name: id, baseUrl: URL(string: "https://\(id).example")!, allowedHosts: ["\(id).example"],
                 symbol: "play", tagline: nil, isPro: false)
    }

    @Test func switchingAccountsClearsSearchAndSleepTimer() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)
        let url = try #require(PlatformSearchRoute.url(for: "youtube", query: "music"))
        session.open(platform("youtube"), at: url, isSearch: true)
        session.startSleepTimer(minutes: 10)
        #expect(session.sleepDeadline != nil)
        session.setVideoFullscreen(true)
        session.setPictureInPicture(true)
        session.setVideoFullscreen(false)
        #expect(session.playbackSnapshot.presentation == .pictureInPicture)
        session.accountDidChange(platformID: "youtube")
        #expect(session.startURL == nil)
        #expect(!session.isSearchLaunch)
        #expect(session.sleepDeadline == nil)
    }

    @Test func anOpenPlatformIsOfferedAfterARelaunch() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        PlayerSession(defaults: defaults).open(platform("youtube"))
        // A new session stands in for the next launch.
        #expect(PlayerSession(defaults: defaults).recoveryPlatformID == "youtube")
    }

    @Test func closingOrDismissingClearsTheOffer() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let session = PlayerSession(defaults: defaults)
        session.open(platform("spotify"))
        session.close()
        #expect(PlayerSession(defaults: defaults).recoveryPlatformID == nil)

        PlayerSession(defaults: defaults).open(platform("spotify"))
        let relaunched = PlayerSession(defaults: defaults)
        relaunched.discardRecovery()
        #expect(relaunched.recoveryPlatformID == nil)
        #expect(PlayerSession(defaults: defaults).recoveryPlatformID == nil)
    }

    @Test func anOldOfferExpires() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("netflix", forKey: "recoverablePlatformID")
        defaults.set(Date.now.addingTimeInterval(-2 * 24 * 60 * 60), forKey: "recoverablePlatformSavedAt")
        #expect(PlayerSession(defaults: defaults).recoveryPlatformID == nil)
    }

    @Test func cleanupBlocksOnlyRequestedPlatformUntilFinished() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)
        session.beginCleanup(platformIDs: ["youtube"])
        session.open(platform("youtube"))
        #expect(session.platform == nil)
        session.open(platform("spotify"))
        #expect(session.platform?.id == "spotify")
        session.endCleanup(platformIDs: ["youtube"])
        session.open(platform("youtube"))
        #expect(session.platform?.id == "youtube")
    }

    @Test func closingRequestsFocusForTheVisibleHomeLauncher() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)

        session.open(platform("youtube"), returnFocusToPlatformID: "youtube")
        session.close()

        #expect(session.focusReturnPlatformID == "youtube")
        #expect(session.focusReturnRequest == 1)
    }

    @Test func nonHomeLaunchDoesNotRequestAStaleFocusReturn() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)

        session.open(platform("youtube"), returnFocusToPlatformID: "youtube")
        session.open(platform("spotify"))
        session.close()

        #expect(session.focusReturnRequest == 0)
    }

    @Test func tappingMiniPlayerExpandsWithoutChangingTheVideoRoute() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)
        let video = URL(string: "https://youtube.example/watch?v=one")!

        session.open(platform("youtube"), at: video)
        #expect(session.minimize(ifVideoEligible: true))
        session.expand()

        #expect(!session.isMinimized)
        #expect(session.startURL == video)
        #expect(session.platform?.id == "youtube")
    }

    @Test func reopeningTheSamePlatformExpandsTheExistingVideo() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)
        let youtube = platform("youtube")
        let video = URL(string: "https://youtube.example/watch?v=keep")!

        session.open(youtube, at: video)
        session.minimize(ifVideoEligible: true)
        session.open(youtube)

        #expect(!session.isMinimized)
        #expect(session.startURL == video)
        #expect(session.platform?.id == "youtube")
    }

    @Test func minimizingWithoutEligibleVideoKeepsTheFullPageOpen() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)
        session.open(platform("youtube"))

        #expect(!session.minimize(ifVideoEligible: false))
        #expect(!session.isMinimized)
        #expect(session.platform?.id == "youtube")
    }

    @Test func foregroundPresentationTracksMiniPlayerState() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)
        session.open(platform("youtube"))
        #expect(session.webViewPresentation == .fullPage)

        session.minimize(ifVideoEligible: true)
        #expect(session.webViewPresentation == .miniPlayer)

        session.expand()
        #expect(session.webViewPresentation == .fullPage)
    }
}

@Suite struct AccountSelectionTests {
    @Test func selectingAnAccountDeactivatesOnlySiblingsOnTheSamePlatform() {
        let youtubeMain = Account(platformID: "youtube", label: "Main")
        let youtubeWork = Account(platformID: "youtube", label: "Work", isActive: false)
        let music = Account(platformID: "youtube_music", label: "Music")

        AccountSelection.select(youtubeWork, in: [youtubeMain, youtubeWork, music])

        #expect(!youtubeMain.isActive)
        #expect(youtubeWork.isActive)
        #expect(music.isActive)
    }

    @Test func legacyMainAccountKeepsItsIdentifierAndBecomesActive() {
        let identifier = UUID()
        let existingMain = Account(id: identifier, platformID: "youtube", label: "Main", isActive: false)

        let selected = AccountSelection.ensureActiveAccount(for: "youtube", in: [existingMain])

        #expect(selected?.id == identifier)
        #expect(existingMain.isActive)
    }

    @Test func accountChangeRebuildsAnOpenPlatformWithoutChangingItsRoute() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let session = PlayerSession(defaults: defaults)
        let youtube = Platform(id: "youtube", name: "YouTube", baseUrl: URL(string: "https://youtube.example")!,
                               allowedHosts: ["youtube.example"], symbol: "play", tagline: nil, isPro: false)
        session.open(youtube)
        let originalIdentity = session.openID

        session.accountDidChange(platformID: "youtube")

        #expect(session.platform?.id == "youtube")
        #expect(session.openID != originalIdentity)
        #expect(!session.isMinimized)
    }

    @Test func failedAccountCleanupRemainsAvailableForRetry() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let ledger = CleanupRetryLedger(defaults: defaults)
        let failedAccount = UUID()
        let otherAccount = UUID()

        ledger.add([failedAccount])
        #expect(ledger.pending == [failedAccount])
        ledger.resolve([otherAccount])
        #expect(ledger.pending == [failedAccount])
        ledger.resolve([failedAccount])
        #expect(ledger.pending.isEmpty)
    }
}

@Suite struct CleanupRetryLedgerTests {
    @Test func partialCleanupSurvivesRelaunchAndCanBeCleared() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = UUID()
        let second = UUID()
        CleanupRetryLedger(defaults: defaults).record([first, second])
        #expect(CleanupRetryLedger(defaults: defaults).pending == [first, second])
        CleanupRetryLedger(defaults: defaults).record([second])
        #expect(CleanupRetryLedger(defaults: defaults).pending == [second])
        CleanupRetryLedger(defaults: defaults).add([first])
        #expect(CleanupRetryLedger(defaults: defaults).pending == [first, second])
        CleanupRetryLedger(defaults: defaults).resolve([first])
        #expect(CleanupRetryLedger(defaults: defaults).pending == [second])
        CleanupRetryLedger(defaults: defaults).record([UUID]())
        #expect(CleanupRetryLedger(defaults: defaults).pending.isEmpty)
    }
}

@MainActor
@Suite struct AppLockTests {
    /// An authenticator that answers with `results` in order and counts its calls.
    private final class FakeAuth {
        var results: [Result<Void, AppLock.AuthError>]
        var calls = 0
        init(_ results: [Result<Void, AppLock.AuthError>]) { self.results = results }
        func callAsFunction(_ reason: String) async -> Result<Void, AppLock.AuthError> {
            calls += 1
            return results.isEmpty ? .failure(.failed) : results.removeFirst()
        }
    }

    @Test func offByDefaultAndNeverLocks() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let lock = AppLock(defaults: defaults) { _ in .success(()) }
        lock.lock()
        #expect(!lock.isEnabled)
        #expect(!lock.isLocked)
    }

    @Test func enablingNeedsASuccessfulUnlock() async {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let auth = FakeAuth([.failure(.unavailable), .success(())])
        let lock = AppLock(defaults: defaults) { await auth($0) }
        #expect(await lock.setEnabled(true) == false)
        #expect(!lock.isEnabled)
        #expect(lock.lastError == .unavailable)

        #expect(await lock.setEnabled(true))
        #expect(lock.isEnabled)
        #expect(!lock.isLocked)
        // The next launch starts locked.
        #expect(AppLock(defaults: defaults) { _ in .success(()) }.isLocked)
    }

    @Test func backgroundLocksAndCancellingDoesNotRepromptInALoop() async {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let auth = FakeAuth([.success(()), .failure(.cancelled), .success(())])
        let lock = AppLock(defaults: defaults) { await auth($0) }
        await lock.setEnabled(true)
        lock.lock()
        #expect(lock.isLocked)

        await lock.promptIfNeeded()   // cancelled
        await lock.promptIfNeeded()   // the prompt's own inactive/active bounce: no second prompt
        #expect(lock.isLocked)
        #expect(auth.calls == 2)

        await lock.unlock()           // the Unlock button
        #expect(!lock.isLocked)
    }

    @Test func resetTurnsTheLockOff() async {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let lock = AppLock(defaults: defaults) { _ in .success(()) }
        await lock.setEnabled(true)
        lock.reset()
        #expect(!lock.isEnabled)
        #expect(!AppLock(defaults: defaults) { _ in .success(()) }.isLocked)
    }
}

@MainActor
@Suite struct LocalSearchTests {
    private let platforms = BundledRuleProvider.loadNow().platforms
    private let store = RuleStore(provider: BundledRuleProvider(), preloaded: BundledRuleProvider.loadNow())

    @Test func findsFiltersByTitleAndPlatformName() throws {
        let youtube = try #require(platforms.first { $0.id == "youtube" })
        let firstToggle = try #require(store.toggles(for: "youtube").first)

        let byTitle = LocalSearch.filters(matching: firstToggle.title, platforms: platforms, toggles: store.toggles(for:))
        #expect(byTitle.contains { $0.platformID == "youtube" && $0.toggle.key == firstToggle.key })

        let byPlatform = LocalSearch.filters(matching: youtube.name, platforms: [youtube], toggles: store.toggles(for:))
        #expect(byPlatform.count == store.toggles(for: "youtube").count)
    }

    @Test func blankQueriesMatchNothing() {
        #expect(LocalSearch.filters(matching: "  ", platforms: platforms, toggles: store.toggles(for:)).isEmpty)
        #expect(LocalSearch.tracks(matching: "", in: [OfflineTrack(id: UUID(), title: "Song", fileName: "a.m4a", importedAt: .now)]).isEmpty)
    }

    @Test func tracksMatchCaseAndDiacriticInsensitively() {
        let track = OfflineTrack(id: UUID(), title: "Café Morning", fileName: "a.m4a", importedAt: .now)
        #expect(LocalSearch.tracks(matching: "cafe", in: [track]) == [track])
        #expect(LocalSearch.tracks(matching: "evening", in: [track]).isEmpty)
    }

    @Test func mediaFiltersPreferReportedTypesAndHandleOlderRecords() {
        let music = LocalSearch.Scope.music
        let videos = LocalSearch.Scope.videos
        #expect(music.includes(.audio, platformID: "youtube"))
        #expect(!music.includes(.video, platformID: "youtube_music"))
        #expect(music.includes(.unknown, platformID: "youtube_music"))
        #expect(videos.includes(.video, platformID: "youtube_music"))
        #expect(!videos.includes(.unknown, platformID: "youtube_music"))
        #expect(videos.includes(.unknown, platformID: "youtube"))
        #expect(!videos.includes(.unknown, platformID: "reddit"))
    }

    @Test func savedSearchPreservesAllMatchesAndIndexesTagsAndCollections() throws {
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=sample"))
        let items = (0..<12).map { index in
            WatchLaterItem(canonicalKey: "key-\(index)", platformID: "youtube", url: url, title: "Music \(index)")
        }
        items[10].tags = ["Café"]
        let collection = SavedCollection(name: "Café Mix", sortOrder: 0)
        let membership = SavedCollectionMembership(collectionID: collection.id, itemKey: items[0].canonicalKey)
        let stale = SavedCollectionMembership(collectionID: UUID(), itemKey: items[2].canonicalKey)
        func matches(_ query: String) -> [String] {
            LocalSearch.savedVideos(matching: query, items: items, platforms: platforms, collections: [collection],
                                    memberships: [membership, stale]).map(\.canonicalKey)
        }
        #expect(matches("music") == items.map(\.canonicalKey))
        #expect(matches("cafe") == ["key-10", "key-0"])
    }

    @Test func platformAliasesFindTheExpectedProvider() throws {
        let youtube = try #require(platforms.first { $0.id == "youtube" })
        let music = try #require(platforms.first { $0.id == "youtube_music" })

        #expect(LocalSearch.platforms(matching: "yt", in: platforms).first == youtube)
        #expect(LocalSearch.platforms(matching: "yt music", in: platforms).first == music)
    }

    @Test func exactSavedTitleRanksBeforePartialMatches() throws {
        let youtube = try #require(platforms.first { $0.id == "youtube" })
        let exact = WatchLaterItem(canonicalKey: "exact", platformID: youtube.id,
                                   url: try #require(URL(string: "https://m.youtube.com/watch?v=exact")),
                                   title: "Morning Focus")
        let partial = WatchLaterItem(canonicalKey: "partial", platformID: youtube.id,
                                     url: try #require(URL(string: "https://m.youtube.com/watch?v=partial")),
                                     title: "A Morning Focus Playlist")

        let results = LocalSearch.savedVideos(matching: "Morning Focus", items: [partial, exact],
                                              platforms: platforms, collections: [], memberships: [])
        #expect(results.first === exact)
    }

    @Test func localMediaSearchMatchesCreatorsAndHistoryButNeverURLs() throws {
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=private-key"))
        let saved = WatchLaterItem(canonicalKey: "saved", platformID: "youtube", url: url, title: "Sunrise")
        saved.creatorName = "Café Studio"
        let played = PlaybackHistoryItem(canonicalKey: "played", platformID: "youtube", url: url,
                                         title: "Morning mix", position: 60, wasPlaying: false, accountID: nil)
        played.creatorName = saved.creatorName
        let results = LocalSearch.savedVideos(matching: "cafe", items: [saved], platforms: platforms,
                                              collections: [], memberships: [])
        #expect(results.first === saved)
        for term in ["cafe", "MORNING", "YouTube"] {
            let matches = LocalSearch.playback(matching: term, in: [played], platforms: platforms)
            #expect(matches.first === played)
        }
        #expect(LocalSearch.playback(matching: "private-key", in: [played], platforms: platforms).isEmpty)
        #expect(LocalSearch.playback(matching: " ", in: [played], platforms: platforms).isEmpty)
    }

    @Test func experimentalSearchIsExplicitAndRespectsEnabledPlatforms() {
        let baseline = LocalSearch.searchDestinations(for: "music", in: platforms)
        let expanded = LocalSearch.searchDestinations(for: "music", in: platforms, experimental: true)
        let additional = Set(expanded.map(\.id)).subtracting(baseline.map(\.id))
        #expect(additional == Set(PlatformSearchRoute.candidatePlatformIDs))
        #expect(additional.count == 11)
        let restricted = platforms.filter { $0.id == "tubi" }
        #expect(LocalSearch.searchDestinations(for: "..", in: restricted, experimental: true).isEmpty)
        #expect(LocalSearch.searchDestinations(for: "news", in: restricted, experimental: true).count == 1)
    }

    @Test func homeSearchOnlyOffersEnabledReleaseDestinations() throws {
        let enabled = platforms.filter { $0.id != "youtube_music" }
        let destinations = LocalSearch.searchDestinations(for: "quiet & travel", in: enabled)
        #expect(Set(destinations.map(\.id)) == Set(["youtube", "reddit", "amazon_prime"]))
        #expect(LocalSearch.searchDestinations(for: "   ", in: platforms).isEmpty)
        #expect(LocalSearch.searchDestinations(for: String(repeating: "a", count: 201), in: platforms).isEmpty)
        #expect(LocalSearch.searchDestinations(for: "music", in: platforms).contains { $0.id == "youtube_music" })
        for platform in destinations {
            let url = try #require(PlatformSearchRoute.url(for: platform.id, query: "quiet & travel"))
            #expect(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "quiet & travel")
        }
    }
}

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
            let expected: PlatformCapabilities.Availability = ["youtube", "youtube_music", "twitch", "tubi", "pluto_tv"].contains(platform.id) ? .dependsOnSite : .unavailable
            #expect(availability == expected, "Unexpected Picture in Picture claim for \(platform.id)")
        }
        #endif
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
        let keys = ["search", "launcher", "video", "playing", "pip", "audio", "style", "banner", "shelf"]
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
        let (defaults, suite) = makeDefaults()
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
        let (defaults, suite) = makeDefaults()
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
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let ledger = PlatformHealthLedger(defaults: defaults)
        ledger.append(PlaybackDiagnosticEntry(outcome: .signInFailed, elapsedMilliseconds: nil, recordedAt: start), platformID: "hulu", launchID: "old")
        #expect(ledger.events(for: "hulu").count == 1)
        #expect(ledger.events(for: "netflix").isEmpty)
    }

    @Test func currentLaunchEventsAreNotReportedAsEarlier() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let ledger = PlatformHealthLedger(defaults: defaults)
        ledger.append(PlaybackDiagnosticEntry(outcome: .loadFinished, elapsedMilliseconds: nil, recordedAt: start), platformID: "youtube", launchID: "now")
        #expect(ledger.previousLaunchEntries(for: "youtube", currentLaunch: "now").isEmpty)
    }

    @Test func unrecognizedStoredOutcomesAreDropped() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let stored = [PersistedHealthEvent(outcome: "not an outcome", recordedAt: start, launchID: "old"),
                      PersistedHealthEvent(outcome: "load finished", recordedAt: start, launchID: "old")]
        defaults.set(try JSONEncoder().encode(stored), forKey: "platformHealth.youtube")
        let entries = PlatformHealthLedger(defaults: defaults).previousLaunchEntries(for: "youtube", currentLaunch: "new")
        #expect(entries.map(\.outcome) == [.loadFinished])
    }

    @Test func storedValuesContainNoURLsOrTitles() throws {
        let (defaults, suite) = makeDefaults()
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

@Suite struct PlatformSearchRouteTests {
    @Test func verifiedPlatformsBuildTheirSearchPages() {
        #expect(PlatformSearchRoute.url(for: "amazon_prime", query: "quiet feed")?.absoluteString
            == "https://www.primevideo.com/search/?phrase=quiet%20feed")
        #expect(PlatformSearchRoute.url(for: "youtube", query: "quiet feed")?.absoluteString
            == "https://m.youtube.com/results?search_query=quiet%20feed")
        #expect(PlatformSearchRoute.url(for: "youtube_music", query: "quiet feed")?.absoluteString
            == "https://music.youtube.com/search?q=quiet%20feed")
    }

    @Test func queryCannotEscapeTheSearchPage() throws {
        let url = try #require(PlatformSearchRoute.url(for: "amazon_prime", query: "a/b?c#d"))
        #expect(url.fragment == nil)
        #expect(url.host == "www.primevideo.com")
        #expect(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first?.value == "a/b?c#d")
    }

    @Test func uncheckedPlatformsOfferNoSearch() {
        for id in ["spotify", "netflix", "hbo_max", "disney_plus", "hulu", "paramount_plus", "peacock", "instagram"] {
            #expect(PlatformSearchRoute.url(for: id, query: "quietfeed") == nil, "\(id) should not offer search")
            #expect(!PlatformSearchRoute.supports(id))
        }
        #expect(PlatformSearchRoute.supports("amazon_prime"))
        #expect(PlatformSearchRoute.supports("youtube"))
    }

    @Test func emptyAndOverlongQueriesAreRejected() {
        #expect(PlatformSearchRoute.url(for: "amazon_prime", query: "   ") == nil)
        #expect(PlatformSearchRoute.url(for: "amazon_prime", query: String(repeating: "a", count: 201)) == nil)
        #expect(PlatformSearchRoute.url(for: "amazon_prime", query: "  padded  ")?.absoluteString
            == "https://www.primevideo.com/search/?phrase=padded")
    }
}

/// QF-SEARCH-001: candidate routes exist for unverified providers but never change the default answer.
@Suite struct CandidateSearchRouteTests {
    @Test func candidatesNeverLeakIntoTheVerifiedRoutes() {
        for id in PlatformSearchRoute.candidatePlatformIDs {
            #expect(PlatformSearchRoute.url(for: id, query: "quietfeed") == nil, "\(id) stays unverified by default")
            #expect(!PlatformSearchRoute.supports(id))
            #expect(!PlatformSearchRoute.supports(id, includeCandidates: false))
            #expect(PlatformSearchRoute.supports(id, includeCandidates: true), "\(id) has a candidate route")
            #expect(PlatformHeaderStyle.forPlatform(id).showsSearch == false, "\(id) keeps website search in Page Actions")
        }
        #expect(!PlatformSearchRoute.candidatesEnabledAtLaunch, "tests never launch with -QFCandidateSearch")
    }

    @Test func candidateRoutesStayOnTheProviderHost() throws {
        let hosts: [String: String] = [
            "facebook": "m.facebook.com", "x": "x.com", "threads": "www.threads.com",
            "tiktok": "www.tiktok.com", "linkedin": "www.linkedin.com", "twitch": "www.twitch.tv",
            "netflix": "www.netflix.com", "apple_tv": "tv.apple.com", "tubi": "tubitv.com",
            "crunchyroll": "www.crunchyroll.com", "amazon_music": "music.amazon.com"
        ]
        #expect(Set(hosts.keys) == Set(PlatformSearchRoute.candidatePlatformIDs))
        for (id, host) in hosts {
            let url = try #require(PlatformSearchRoute.candidateURL(for: id, query: "a/b?c#d"))
            #expect(url.scheme == "https" && url.host == host, "\(id)")
            #expect(url.fragment == nil, "\(id) query cannot add a fragment")
        }
        #expect(PlatformSearchRoute.candidateURL(for: "tubi", query: "a/b?c#d")?.absoluteString
            == "https://tubitv.com/search/a%2Fb%3Fc%23d")
        #expect(PlatformSearchRoute.candidateURL(for: "threads", query: " quiet feed ")?.absoluteString
            == "https://www.threads.com/search?q=quiet%20feed")
        #expect(PlatformSearchRoute.candidateURL(for: "x", query: "quiet")?.absoluteString
            == "https://x.com/search?q=quiet&src=typed_query")
    }

    @Test func verifiedRoutesWinAndExcludedProvidersStayOff() {
        #expect(PlatformSearchRoute.url(for: "youtube", query: "q", includeCandidates: true)
            == PlatformSearchRoute.url(for: "youtube", query: "q"))
        for id in ["spotify", "hbo_max", "disney_plus", "peacock", "hulu", "paramount_plus", "instagram"] {
            #expect(!PlatformSearchRoute.supports(id, includeCandidates: true), "\(id) has no candidate")
        }
        #expect(PlatformSearchRoute.candidateURL(for: "threads", query: "   ") == nil)
        #expect(PlatformSearchRoute.candidateURL(for: "threads", query: String(repeating: "a", count: 201)) == nil)
        #expect(PlatformSearchRoute.candidateURL(for: "reddit", query: "q") == nil, "Reddit is verified, not a candidate")
    }

    @Test func candidateSearchesAreNotStoredInHistory() {
        #expect(!PlatformSearchHistory.isStorable("quietfeed", platformID: "threads"))
    }
}

@Suite struct PlatformSearchHistoryTests {
    @Test func accountsAndPlatformPrivacyAreIndependent() {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let legacy = PlatformSearchHistory(defaults: defaults)
        let first = PlatformSearchHistory(defaults: defaults, accountID: UUID())
        let second = PlatformSearchHistory(defaults: defaults, accountID: UUID())
        legacy.record("old", platformID: "youtube")
        first.record("one", platformID: "youtube")
        #expect(second.entries(for: "youtube").isEmpty)
        second.record("two", platformID: "youtube")
        first.clear(platformIDs: ["youtube"])
        #expect(second.entries(for: "youtube").map(\.query) == ["two"])
        defaults.set(false, forKey: PlatformSearchHistory.preferenceKey("youtube"))
        #expect(second.entries(for: "youtube").isEmpty)
        second.record("hidden", platformID: "youtube")
        second.record("other", platformID: "reddit")
        defaults.set(true, forKey: PlatformSearchHistory.preferenceKey("youtube"))
        #expect(second.entries(for: "youtube").map(\.query) == ["two"])
        legacy.clear(platformIDs: ["youtube"])
        #expect(second.entries(for: "youtube").isEmpty)
        #expect(legacy.entries(for: "youtube").isEmpty)
        #expect(second.entries(for: "reddit").count == 1)
    }

    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func suggestionsRankPrefixesAndRemoveOnlyOneProviderEntry() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        for query in ["Café walk", "Cafe music", "Quiet cafe", "Unrelated"] {
            history.record(query, platformID: "youtube", at: start)
        }
        history.record("Cafe music", platformID: "reddit", at: start)
        let recent = history.entries(for: "youtube")
        let matches = PlatformSearchHistory.suggestions(for: " CAFE ", in: recent)
        #expect(matches.map(\.query) == ["Cafe music", "Café walk", "Quiet cafe"])
        #expect(PlatformSearchHistory.suggestions(for: " ", in: recent) == recent)
        #expect(PlatformSearchHistory.suggestions(for: "unknown", in: recent).isEmpty)
        let first = try #require(matches.first)
        history.remove(first, platformID: "youtube")
        #expect(history.entries(for: "youtube").map(\.query) == ["Unrelated", "Quiet cafe", "Café walk"])
        #expect(history.entries(for: "reddit") == [first])
        history.remove(first, platformID: "reddit")
        #expect(history.entries(for: "reddit").isEmpty)
    }

    @Test func turningOffHistoryHidesOldEntriesAndRejectsNewWrites() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        history.record("old", platformID: "youtube")
        defaults.set(false, forKey: PlatformSearchHistory.enabledKey)
        #expect(history.entries(for: "youtube").isEmpty)
        history.record("private", platformID: "youtube")
        defaults.set(true, forKey: PlatformSearchHistory.enabledKey)
        #expect(history.entries(for: "youtube").map(\.query) == ["old"])
        defaults.set(false, forKey: PlatformSearchHistory.enabledKey)
        history.clear(platformIDs: ["youtube"])
        defaults.set(true, forKey: PlatformSearchHistory.enabledKey)
        #expect(history.entries(for: "youtube").isEmpty)
    }

    @Test func recordsNewestFirstAndMovesRepeatsToTheFront() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        history.record("first", platformID: "youtube", at: start)
        history.record("second", platformID: "youtube", at: start.addingTimeInterval(1))
        history.record("FIRST", platformID: "youtube", at: start.addingTimeInterval(2))
        let queries = history.entries(for: "youtube").map(\.query)
        #expect(queries == ["FIRST", "second"])
        #expect(history.entries(for: "youtube").first?.searchedAt == start.addingTimeInterval(2))
    }

    @Test func keepsOnlyTheMostRecentRetentionCount() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        for index in 0..<(PlatformSearchHistory.retention + 5) {
            history.record("query \(index)", platformID: "amazon_prime", at: start.addingTimeInterval(Double(index)))
        }
        let entries = history.entries(for: "amazon_prime")
        #expect(entries.count == PlatformSearchHistory.retention)
        #expect(entries.first?.query == "query \(PlatformSearchHistory.retention + 4)")
    }

    @Test func rejectsDisabledPlatformsEmptyQueriesAndURLs() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        history.record("quietfeed", platformID: "spotify")
        history.record("   ", platformID: "youtube")
        history.record("https://example.com/private", platformID: "youtube")
        #expect(history.entries(for: "spotify").isEmpty)
        #expect(history.entries(for: "youtube").isEmpty)
        #expect(defaults.data(forKey: "platformSearchHistory.spotify") == nil)
    }

    @Test func platformsAreKeptSeparatelyAndClearingIsScoped() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let history = PlatformSearchHistory(defaults: defaults)
        history.record("alpha", platformID: "youtube")
        history.record("beta", platformID: "amazon_prime")
        history.clear(platformIDs: ["youtube"])
        #expect(history.entries(for: "youtube").isEmpty)
        #expect(history.entries(for: "amazon_prime").map(\.query) == ["beta"])
        history.clear(platformIDs: ["amazon_prime"])
        #expect(history.entries(for: "amazon_prime").isEmpty)
    }

    @Test func invalidStoredValuesAreDroppedOnRead() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let stored = [
            PlatformSearchHistoryEntry(query: "   ", searchedAt: start),
            PlatformSearchHistoryEntry(query: "https://example.com", searchedAt: start),
            PlatformSearchHistoryEntry(query: "kept", searchedAt: start)
        ]
        defaults.set(try JSONEncoder().encode(stored), forKey: "platformSearchHistory.youtube")
        #expect(PlatformSearchHistory(defaults: defaults).entries(for: "youtube").map(\.query) == ["kept"])
    }
}

@Suite struct YouTubeMusicNowPlayingTests {
    private let music = Platform(
        id: "youtube_music", name: "YouTube Music", baseUrl: URL(string: "https://music.youtube.com/")!,
        allowedHosts: ["music.youtube.com"], symbol: "music.note", tagline: nil, isPro: false
    )

    private func info(platform: String = "youtube_music") -> NowPlayingInfo {
        NowPlayingInfo(platformID: platform, title: "Quiet", creator: nil, thumbnailURL: nil, duration: nil)
    }

    @Test func albumIsTrimmedAndAbsentWhenEmptyOrMissing() {
        #expect(WebModel.albumName(from: ["album": "  Comfort in Sound  "]) == "Comfort in Sound")
        #expect(WebModel.albumName(from: ["album": "   "]) == nil)
        #expect(WebModel.albumName(from: ["title": "Quiet"]) == nil)
        #expect(WebModel.albumName(from: nil) == nil)
        #expect(WebModel.albumName(from: ["album": String(repeating: "a", count: 400)])?.count == 180)
    }

    @Test func nowPlayingAlbumDefaultsToNoAlbum() {
        #expect(info().album == nil)
    }

    @Test func timesAreFormattedWithoutNegativeOrHourRollover() {
        #expect(NowPlayingFormat.time(0) == "0:00")
        #expect(NowPlayingFormat.time(65.9) == "1:05")
        #expect(NowPlayingFormat.time(3600) == "60:00")
        #expect(NowPlayingFormat.time(-4) == "0:00")
    }

    @Test func playingAndBufferingShowPause() {
        for (phase, playing) in [(PlaybackPhase.playing, true), (.buffering, true), (.paused, false), (.idle, false)] {
            let snapshot = PlaybackSnapshot(phase: phase)
            #expect(NowPlayingFormat.isPlaying(snapshot) == playing, "\(phase)")
        }
    }

    @Test func previousIsOfferedOnlyWhereThePageDefinesIt() {
        #expect(!(TrackButtons.forPlatform("youtube_music")?.previous.isEmpty ?? true))
        #expect(TrackButtons.forPlatform("netflix") == nil)
    }

    @Test func nowPlayingIsEphemeralAndScopedToItsPlatform() {
        let defaults = UserDefaults(suiteName: "QuietFeedTests.NowPlaying.\(UUID().uuidString)")!
        let session = PlayerSession(defaults: defaults)
        session.open(music)
        session.receiveNowPlaying(info(platform: "spotify"))
        #expect(session.nowPlaying == nil, "another platform's metadata must not appear")
        session.receiveNowPlaying(info())
        #expect(session.nowPlaying?.title == "Quiet")
        session.close()
        #expect(session.nowPlaying == nil, "closing the page clears what it was playing")
    }

    @Test func openingAnotherPlatformClearsTheTrack() {
        let defaults = UserDefaults(suiteName: "QuietFeedTests.NowPlaying.\(UUID().uuidString)")!
        let session = PlayerSession(defaults: defaults)
        session.open(music)
        session.receiveNowPlaying(info())
        let youtube = Platform(
            id: "youtube", name: "YouTube", baseUrl: URL(string: "https://m.youtube.com/")!,
            allowedHosts: ["youtube.com"], symbol: "play.rectangle", tagline: nil, isPro: false
        )
        session.open(youtube)
        #expect(session.nowPlaying == nil)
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

@Suite struct MusicLibraryCountsTests {
    @Test func countsOnlyItemsOfTheRequestedPlatform() {
        let ids = ["youtube_music", "youtube", "youtube_music", "netflix"]
        #expect(MusicLibraryCounts.count(platformIDs: ids, in: "youtube_music") == 2)
        #expect(MusicLibraryCounts.count(platformIDs: ids, in: "spotify") == 0)
    }

    @Test func zeroCountRowsAreHiddenAndOrderIsFixed() {
        let rows = MusicLibraryCounts.rows(recentlyPlayed: 0, watchLater: 3, imported: 1)
        #expect(rows.map(\.title) == ["Watch Later", "Imported Audio"])
        #expect(rows.map(\.count) == [3, 1])
        #expect(MusicLibraryCounts.rows(recentlyPlayed: 0, watchLater: 0, imported: 0).isEmpty)
    }
}

@Suite struct AccountScreenRulesTests {
    @Test func signInIsOfferedOnlyWhenThePageCallsForIt() {
        #expect(AccountScreenRules.offersSignIn(.signedOut))
        #expect(AccountScreenRules.offersSignIn(.authenticationRequired))
        #expect(!AccountScreenRules.offersSignIn(.signedIn))
        // A saved account with no observed state must not offer or imply a signed-in session.
        #expect(!AccountScreenRules.offersSignIn(.unknown))
    }
}

@Suite struct PlatformHeaderMenuRulesTests {
    @Test func musicAndVideoOfferTheirOwnMiniPlayers() {
        #expect(PlatformHeaderMenuRules.offersShrinkToMiniPlayer("youtube_music"))
        #expect(PlatformHeaderMenuRules.offersShrinkToMiniPlayer("youtube"))
        #expect(PlatformHeaderMenuRules.offersShrinkToMiniPlayer("netflix"))
    }
}

@Suite struct ProviderAuthStatusTests {
    @Test func headerLabelsAreShortDistinctAndNeverClaimSignedInWhenUnknown() {
        let labels = [ProviderAuthStatus.signedIn, .signedOut, .authenticationRequired, .unknown].map(\.headerLabel)
        #expect(Set(labels).count == 4)
        #expect(ProviderAuthStatus.unknown.headerLabel == "Status unknown")
        #expect(labels.allSatisfy { $0.count <= 20 })
    }

    @Test func resolvesOnlyUnambiguousReadings() {
        #expect(ProviderAuthProbe.resolve(signedIn: 0, signedOut: 0, authenticationRequired: 0) == .unknown)
        #expect(ProviderAuthProbe.resolve(signedIn: 1, signedOut: 0, authenticationRequired: 0) == .signedIn)
        #expect(ProviderAuthProbe.resolve(signedIn: 0, signedOut: 1, authenticationRequired: 0) == .signedOut)
        #expect(ProviderAuthProbe.resolve(signedIn: 0, signedOut: 0, authenticationRequired: 1) == .authenticationRequired)
        // Conflicting markers never pick a side.
        #expect(ProviderAuthProbe.resolve(signedIn: 1, signedOut: 1, authenticationRequired: 0) == .unknown)
        #expect(ProviderAuthProbe.resolve(signedIn: 0, signedOut: 1, authenticationRequired: 1) == .unknown)
        #expect(ProviderAuthProbe.resolve(signedIn: 1, signedOut: 0, authenticationRequired: 1) == .unknown)
    }

    @Test func parsesOnlyWellFormedCounts() {
        #expect(ProviderAuthProbe.status(fromScriptResult: "1,0,0") == .signedIn)
        #expect(ProviderAuthProbe.status(fromScriptResult: "0,1,0") == .signedOut)
        #expect(ProviderAuthProbe.status(fromScriptResult: "0,0,1") == .authenticationRequired)
        #expect(ProviderAuthProbe.status(fromScriptResult: "0,0,0") == .unknown)
        #expect(ProviderAuthProbe.status(fromScriptResult: "unknown") == .unknown)
        #expect(ProviderAuthProbe.status(fromScriptResult: "1,0") == .unknown)
        #expect(ProviderAuthProbe.status(fromScriptResult: "a,b,c") == .unknown)
        #expect(ProviderAuthProbe.status(fromScriptResult: nil) == .unknown)
    }

    @Test func onlyPlatformsWithVerifiedIndicatorsGetAScript() {
        for platform in BundledRuleProvider.loadNow().platforms where platform.id != "youtube_music" {
            #expect(ProviderAuthProbe.script(for: platform.id) == nil, "\(platform.id) has no verified indicator")
        }
        #expect(ProviderAuthProbe.script(for: "youtube_music") != nil)
    }

    @Test func scriptIsReadOnlyAndRunsOnlyInTheTopFrameOfTheProviderHost() {
        let script = ProviderAuthProbe.script(for: "youtube_music") ?? ""
        for forbidden in ["innerText", "textContent", "innerHTML", "outerHTML", "value", "cookie",
                          "Storage", "getAttribute", "fetch(", "XMLHttpRequest", "postMessage"] {
            #expect(!script.contains(forbidden), "script must not reference \(forbidden)")
        }
        #expect(script.contains("window.top !== window"))
        #expect(script.contains("\"music.youtube.com\""))
    }

    @Test func indicatorsAreStructuralSelectorsWithoutTextMatching() {
        for platform in BundledRuleProvider.loadNow().platforms {
            guard let indicators = ProviderAuthProbe.indicators(for: platform.id) else { continue }
            for selector in indicators.signedIn + indicators.signedOut + indicators.authenticationRequired {
                #expect(!selector.contains(":contains("), "\(platform.id) selector must not match text")
                #expect(!selector.contains("value"), "\(platform.id) selector must not read values")
            }
        }
    }

    @Test func hostRuleRejectsOtherHostsAndLookalikes() {
        #expect(ProviderAuthProbe.allowsHost("music.youtube.com", platformID: "youtube_music"))
        #expect(ProviderAuthProbe.allowsHost("x.music.youtube.com", platformID: "youtube_music"))
        #expect(!ProviderAuthProbe.allowsHost("xmusic.youtube.com", platformID: "youtube_music"))
        #expect(!ProviderAuthProbe.allowsHost("music.youtube.com.example.net", platformID: "youtube_music"))
        #expect(!ProviderAuthProbe.allowsHost("www.youtube.com", platformID: "youtube_music"))
        #expect(!ProviderAuthProbe.allowsHost(nil, platformID: "youtube_music"))
        #expect(!ProviderAuthProbe.allowsHost("music.youtube.com", platformID: "youtube"))
    }
}

@Suite struct PlatformAccountSummaryTests {
    @Test func labelIsTrimmedAndFallsBackWhenEmpty() {
        #expect(PlatformAccountSummary(platformName: "YouTube", label: "  Main  ").label == "Main")
        #expect(PlatformAccountSummary(platformName: "YouTube", label: "   ").label == "Account")
        #expect(PlatformAccountSummary(platformName: "YouTube", label: nil).label == "Account")
    }

    @Test func initialIsTheUppercasedFirstCharacter() {
        #expect(PlatformAccountSummary(platformName: "YouTube", label: "karunakar").initial == "K")
        #expect(PlatformAccountSummary(platformName: "YouTube", label: nil).initial == "A")
    }

    @Test func savedAccountNeverImpliesSignedIn() {
        // A saved account is only a local label; the status must stay unknown until a page confirms it.
        for label in ["Main", "Work", nil] {
            #expect(PlatformAccountSummary(platformName: "YouTube Music", label: label).status == .unknown)
        }
    }
}

@Suite struct LoadFailureSourceTests {
    private let youtube = Platform(
        id: "youtube", name: "YouTube", baseUrl: URL(string: "https://m.youtube.com/")!,
        allowedHosts: ["youtube.com", "accounts.google.com"], symbol: "play.rectangle", tagline: nil, isPro: false
    )
    private let youtubeMusic = Platform(
        id: "youtube_music", name: "YouTube Music", baseUrl: URL(string: "https://music.youtube.com/")!,
        allowedHosts: ["music.youtube.com", "youtube.com", "accounts.google.com"],
        symbol: "music.note", tagline: nil, isPro: false
    )
    private let spotify = Platform(
        id: "spotify", name: "Spotify", baseUrl: URL(string: "https://open.spotify.com/")!,
        allowedHosts: ["spotify.com", "accounts.spotify.com"], symbol: "music.note.list", tagline: nil, isPro: false
    )

    private func source(_ urlString: String?, _ platform: Platform) -> LoadFailurePolicy.Source {
        LoadFailurePolicy.source(failingURL: urlString.flatMap(URL.init(string:)), platform: platform)
    }

    @Test func googleSignInFailureIsSignIn() {
        #expect(source("https://accounts.google.com/ServiceLogin", youtube) == .signIn)
        #expect(source("https://accounts.google.com/ServiceLogin", youtubeMusic) == .signIn)
    }

    @Test func platformPagesAreNotSignIn() {
        #expect(source("https://m.youtube.com/watch?v=abc", youtube) == .other)
        // YouTube Music's first host is a YouTube subdomain; www.youtube.com is still the provider's site.
        #expect(source("https://www.youtube.com/", youtubeMusic) == .other)
    }

    @Test func accountsSubdomainOfTheOwnDomainIsSignIn() {
        #expect(source("https://accounts.spotify.com/login", spotify) == .signIn)
        #expect(source("https://open.spotify.com/search", spotify) == .other)
    }

    @Test func unattributedOrDisallowedURLsAreNotGuessed() {
        #expect(source(nil, youtube) == .other)
        #expect(source("https://example.com/login", youtube) == .other)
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

@Suite struct LauncherLinkTests {
    @Test func bundledRegistryIsSafeAndComplete() {
        let platforms = BundledRuleProvider.loadNow().platforms
        let required = Set(["youtube", "youtube_music", "netflix", "amazon_prime", "spotify", "instagram"])
        #expect(required.isSubset(of: Set(platforms.map(\.id))))
        #expect(Set(platforms.map(\.id)).count == platforms.count)
        for platform in platforms {
            #expect(platform.baseUrl.scheme == "https")
            #expect(platform.baseUrl.host.map { host in
                platform.allowedHosts.contains { host == $0 || host.hasSuffix("." + $0) }
            } == true)
        }
    }

    /// QF-STREAMING-EXPANSION-001: the 11 services added 2026-12-08. Each base URL was fetched before
    /// it was registered (ZEE5 and Crunchyroll answered 403 to a command-line fetch and were opened in the app).
    @Test func expansionPlatformsAreRegisteredOnceOverHTTPS() throws {
        let platforms = BundledRuleProvider.loadNow().platforms
        let added = ["aha", "etv_win", "sun_nxt", "apple_tv", "tubi", "pluto_tv", "zee5",
                     "pandora", "amazon_music", "twitch", "crunchyroll"]
        for id in added {
            let platform = try #require(platforms.first { $0.id == id }, "\(id) is registered")
            #expect(platform.baseUrl.scheme == "https")
            #expect(platforms.filter { $0.id == id }.count == 1)
            #expect(!platform.isPro)
        }
        let video: Set = ["aha", "etv_win", "sun_nxt", "apple_tv", "tubi", "pluto_tv", "zee5", "twitch", "crunchyroll"]
        #expect(video.isSubset(of: WebModel.videoPlatformIDs))
        #expect(!WebModel.videoPlatformIDs.contains("pandora") && !WebModel.videoPlatformIDs.contains("amazon_music"))
        // Paid and protected video services say their official app may be needed; Twitch is open web video.
        for id in ["aha", "etv_win", "sun_nxt", "apple_tv", "zee5", "crunchyroll"] {
            #expect(try #require(platforms.first { $0.id == id }).preferredLaunchMethod == .websiteWithAppFallback)
        }
        #expect(try #require(platforms.first { $0.id == "twitch" }).preferredLaunchMethod == .embeddedWebsite)
        // Each service has a banner switch and an opt-in recommendation filter.
        let rules = BundledRuleProvider.loadNow().rules.filter { added.contains($0.platformId) }
        for id in added {
            let own = rules.filter { $0.platformId == id }
            #expect(own.count == 5)
            #expect(own.filter { $0.key == "block_ad_banners" && $0.defaultOn && $0.action == FilterRule.Action.hide }.count == 1)
            #expect(own.filter { $0.key == "hide_recommendation_rows" && !$0.defaultOn && $0.action == FilterRule.Action.hide }.count == 1)
            #expect(own.filter { $0.action == FilterRule.Action.skipAds && $0.mediaUntouched == true }.count == 1)
            #expect(own.filter { $0.key == "stay_in_quietfeed" && $0.action == FilterRule.Action.hide }.count == 2)
            #expect(Set(own.filter { $0.key == "stay_in_quietfeed" }.map(\.title)).count == 1, "\(id) shows one switch")
        }
    }

    /// Social platforms added 2026-12-10. Each base URL answered 200 before it was registered. Their sponsored-post
    /// rules are experimental: off by default, exact-label only, and every one still gets the global ad rule.
    @Test func socialPlatformsAreRegisteredWithExperimentalSponsoredRules() throws {
        let set = BundledRuleProvider.loadNow()
        for id in ["facebook", "x", "reddit", "threads", "tiktok", "linkedin"] {
            let platform = try #require(set.platforms.first { $0.id == id }, "\(id) is registered")
            #expect(platform.baseUrl.scheme == "https" && !platform.isPro)
            #expect(set.platforms.filter { $0.id == id }.count == 1)
            #expect(platform.preferredLaunchMethod == .embeddedWebsite)
            #expect(!WebModel.videoPlatformIDs.contains(id))
            // Facebook defaults to the shared capsule. The other social providers default to floating controls.
            let header = try #require(set.rules.first { $0.platformId == id && $0.key == "hide_header" })
            #expect(header.defaultOn == (id != "facebook"))
            #expect(set.rules.contains { $0.platformId == id && $0.key == "stay_in_quietfeed" && $0.defaultOn
                && $0.action == FilterRule.Action.click })
            #expect(PlatformScreen.edgeToEdgePlatformIDs.contains(id), "\(id) is edge to edge")
        }
        // Streaming services keep QuietFeed's capsule.
        #expect(PlatformScreen.edgeToEdgePlatformIDs.isDisjoint(with: WebModel.videoPlatformIDs))
        for id in ["instagram", "facebook", "x", "reddit", "threads", "tiktok", "linkedin"] {
            let sponsored = try #require(set.rules.first { $0.platformId == id && $0.key == "hide_sponsored" })
            // Facebook's is on by owner choice (QF-SOCIAL-007); the rest ship off until checked on a live feed.
            #expect(sponsored.defaultOn == (id == "facebook"), "\(id) default")
            #expect(sponsored.action == FilterRule.Action.hide)
            #expect(sponsored.labelMatches?.isEmpty == false && sponsored.textMatches?.isEmpty != false)
            #expect(sponsored.labelMatches?.allSatisfy { $0.hasPrefix("^") && $0.hasSuffix("$") } == true, "exact labels only")
        }
        // Facebook keeps only ad handling and the app-like layout; its videos and Reels are not filtered.
        let facebookKeys = Set(set.rules.filter { $0.platformId == "facebook" }.map(\.key))
        #expect(facebookKeys.isDisjoint(with: ["hide_reels", "hide_watch", "lock_single_reel", "hide_suggested"]))
        #expect(set.rules.filter { $0.platformId == "instagram" && $0.key == "hide_reels" }
            .allSatisfy { !$0.defaultOn })
        #expect(set.rules.first { $0.platformId == "instagram" && $0.key == "lock_single_reel" }?.defaultOn == false)
        #expect(set.validationIssues.isEmpty)
    }

    /// QF-ZERO-ADS-001: every platform without its own ad rule, including one added later, gets the press-only
    /// global rule; platforms with their own rule keep exactly those.
    @Test func everyPlatformGetsGlobalAdProtectionWithoutDuplicates() throws {
        let set = BundledRuleProvider.loadNow()
        let adActions: Set = [FilterRule.Action.skipAds, FilterRule.Action.skipAdButton]
        for platform in set.platforms {
            #expect(set.rules.contains { $0.platformId == platform.id && adActions.contains($0.action) }, "\(platform.id) is protected")
        }
        // Own rules win: YouTube keeps its button-mode rules and gets no press-only duplicate.
        #expect(!set.rules.contains { $0.platformId == "youtube" && $0.mediaUntouched == true })
        #expect(!set.rules.contains { $0.platformId == "spotify" && $0.mediaUntouched == true })
        #expect(set.validationIssues.isEmpty)

        let later = try #require(set.platforms.first)
        let future = Platform(id: "future_service", name: "Future", baseUrl: later.baseUrl, allowedHosts: later.allowedHosts,
                              symbol: "play", tagline: nil, isPro: false)
        let extended = RuleSet(version: set.version, platforms: [future], rules: []).withGlobalAdProtection()
        let rule = try #require(extended.rules.first)
        #expect(rule.platformId == "future_service" && rule.key == "skip_ads" && rule.defaultOn && rule.mediaUntouched == true)
        #expect(extended.withGlobalAdProtection().rules.count == 1, "applying twice adds nothing")
    }

    @Test func launchMetadataUsesSafeWebFirstBehavior() throws {
        let platforms = BundledRuleProvider.loadNow().platforms
        let prime = try #require(platforms.first { $0.id == "amazon_prime" })
        let youtube = try #require(platforms.first { $0.id == "youtube" })
        #expect(prime.preferredLaunchMethod == .websiteWithAppFallback)
        #expect(youtube.preferredLaunchMethod == .embeddedWebsite)
        #expect(platforms.allSatisfy { $0.deepLinkBehavior == .quietFeedRoute })
    }

    @Test func openLinksNameThePlatform() {
        #expect(LauncherSnapshot.platformID(from: URL(string: "quietfeed://open/youtube")!) == "youtube")
        #expect(LauncherSnapshot.platformID(from: URL(string: "quietfeed://open/amazon_prime")!) == "amazon_prime")
    }

    @Test func libraryLinksRouteToTheirLabeledDestination() {
        #expect(LauncherSnapshot.destination(from: URL(string: "quietfeed://library/favorites")!) == .favorites)
        #expect(LauncherSnapshot.destination(from: URL(string: "quietfeed://library/recents")!) == .recents)
        #expect(LauncherSnapshot.destination(from: URL(string: "quietfeed://library/all")!) == .all)
        #expect(LauncherSnapshot.destination(from: URL(string: "quietfeed://library/unknown")!) == nil)
    }

    @Test(arguments: ["quietfeed://home", "quietfeed://open", "quietfeed://open/", "https://open/youtube", "other://open/youtube"])
    func otherLinksOpenNoPlatform(_ link: String) {
        #expect(LauncherSnapshot.platformID(from: URL(string: link)!) == nil)
    }
}

@Suite struct WatchLaterLinkTests {
    private let platforms = BundledRuleProvider.loadNow().platforms

    @Test func validatesSupportedLinksAndRejectsUnsafeOnes() throws {
        let link = try #require(WatchLaterLinkValidator.validate(
            URL(string: "https://m.youtube.com/watch?v=abc123&utm_source=test")!, platforms: platforms))
        #expect(link.platformID == "youtube")
        #expect(link.canonicalKey == "youtube:video:abc123")
        #expect(link.hasStableContentID)
        #expect(link.url.absoluteString.contains("utm_source") == false)
        #expect(WatchLaterLinkValidator.validate(URL(string: "http://m.youtube.com/watch?v=abc")!, platforms: platforms) == nil)
        #expect(WatchLaterLinkValidator.validate(URL(string: "https://youtube.example/watch?v=abc")!, platforms: platforms) == nil)
        #expect(WatchLaterLinkValidator.validate(URL(string: "https://m.youtube.com/")!, platforms: platforms)?.hasStableContentID == false)
    }

    @Test func equivalentProviderLinksDeduplicateByContentID() throws {
        let mobile = try #require(WatchLaterLinkValidator.validate(
            URL(string: "https://m.youtube.com/watch?v=same&si=one")!, platforms: platforms))
        let short = try #require(WatchLaterLinkValidator.validate(
            URL(string: "https://youtu.be/same?si=two")!, platforms: platforms))
        #expect(mobile.canonicalKey == short.canonicalKey)
    }

    @Test func pageTitlesAreReadableAndUserRenamesRemainExplicit() {
        #expect(SavedVideoTitle.pageTitle("A Quiet Journey - YouTube", platformName: "YouTube") == "A Quiet Journey")
        #expect(SavedVideoTitle.pageTitle("YouTube", platformName: "YouTube") == nil)
        #expect(SavedVideoTitle.fallback(platformName: "YouTube") == "YouTube video")

        let item = WatchLaterItem(canonicalKey: "youtube:video:title", platformID: "youtube",
                                  url: URL(string: "https://m.youtube.com/watch?v=title")!, title: "YouTube video")
        item.rename(to: "My saved title")
        #expect(item.title == "My saved title")
        #expect(item.isTitleUserEdited)
    }

    @Test func failedInboxImportRemainsPendingAndRetryDoesNotDuplicate() throws {
        let suite = "WatchLaterInboxTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=retry"))

        #expect(WatchLaterInbox.enqueue(url, defaults: defaults) == .queued)
        let firstAttempt = try #require(WatchLaterInbox.pending(defaults: defaults).first)
        // A failed SwiftData save does not acknowledge the entry.
        #expect(WatchLaterInbox.pending(defaults: defaults) == [firstAttempt])
        #expect(WatchLaterInbox.enqueue(url, defaults: defaults) == .duplicate)

        #expect(WatchLaterInbox.acknowledge(firstAttempt.id, defaults: defaults))
        #expect(WatchLaterInbox.pending(defaults: defaults).isEmpty)
    }
}

@Suite struct SavedLibraryTests {
    private let platforms = BundledRuleProvider.loadNow().platforms

    @Test func oneVideoCanBelongToTwoCollectionsWithoutDuplicatingTheSavedItem() {
        let item = WatchLaterItem(canonicalKey: "youtube:video:one", platformID: "youtube",
                                  url: URL(string: "https://m.youtube.com/watch?v=one")!, title: "One")
        let first = UUID()
        let second = UUID()
        let memberships = [
            SavedCollectionMembership(collectionID: first, itemKey: item.canonicalKey),
            SavedCollectionMembership(collectionID: second, itemKey: item.canonicalKey)
        ]

        #expect(SavedLibraryLogic.contains(itemKey: item.canonicalKey, in: first, memberships: memberships))
        #expect(SavedLibraryLogic.contains(itemKey: item.canonicalKey, in: second, memberships: memberships))
        #expect(Set(memberships.map(\.itemKey)) == [item.canonicalKey])
    }

    @Test func deletingACollectionDeletesOnlyItsMemberships() {
        let item = WatchLaterItem(canonicalKey: "youtube:video:keep", platformID: "youtube",
                                  url: URL(string: "https://m.youtube.com/watch?v=keep")!, title: "Keep")
        let deletedCollection = UUID()
        let remainingCollection = UUID()
        let deletedMembership = SavedCollectionMembership(collectionID: deletedCollection, itemKey: item.canonicalKey)
        let remainingMembership = SavedCollectionMembership(collectionID: remainingCollection, itemKey: item.canonicalKey)
        let toDelete = SavedLibraryLogic.membershipsToDelete(
            withCollectionID: deletedCollection,
            memberships: [deletedMembership, remainingMembership]
        )

        #expect(toDelete.map(\.id) == [deletedMembership.id])
        #expect(item.canonicalKey == "youtube:video:keep")
        #expect(remainingMembership.itemKey == item.canonicalKey)
    }

    @Test func removingAnItemRemovesEveryCollectionMembership() {
        let key = "youtube:video:remove"
        let memberships = [
            SavedCollectionMembership(collectionID: UUID(), itemKey: key),
            SavedCollectionMembership(collectionID: UUID(), itemKey: key),
            SavedCollectionMembership(collectionID: UUID(), itemKey: "youtube:video:other")
        ]
        #expect(SavedLibraryLogic.membershipsToDelete(withItemKey: key, memberships: memberships).count == 2)
    }

    @Test func removedItemCanBeRestoredWithItsCollectionMemberships() throws {
        let savedAt = Date(timeIntervalSince1970: 1_700_000_000)
        let item = WatchLaterItem(canonicalKey: "youtube:video:undo", platformID: "youtube",
                                  url: URL(string: "https://m.youtube.com/watch?v=undo")!,
                                  title: "Undo video", savedAt: savedAt)
        let collectionIDs = [UUID(), UUID()]
        let memberships = collectionIDs.map {
            SavedCollectionMembership(collectionID: $0, itemKey: item.canonicalKey)
        }
        let snapshot = try #require(SavedItemRemovalSnapshot(item: item, memberships: memberships))
        let restored = snapshot.restoredItem()

        #expect(restored.canonicalKey == item.canonicalKey)
        #expect(restored.url == item.url)
        #expect(restored.savedAt == savedAt)
        #expect(Set(snapshot.restoredMemberships().map(\.collectionID)) == Set(collectionIDs))
        #expect(snapshot.restoredMemberships().allSatisfy { $0.itemKey == item.canonicalKey })
    }

    @Test func existingWatchLaterItemsNeedNoCollectionMigrationAndRemainSearchable() {
        let legacy = WatchLaterItem(canonicalKey: "youtube:video:legacy", platformID: "youtube",
                                    url: URL(string: "https://m.youtube.com/watch?v=legacy")!,
                                    title: "Legacy favorite")
        let matches = LocalSearch.savedVideos(matching: "legacy", items: [legacy], platforms: platforms,
                                               collections: [], memberships: [])
        #expect(matches.map(\.canonicalKey) == [legacy.canonicalKey])
    }

    @Test func savedSearchMatchesPlatformAndCollectionName() {
        let item = WatchLaterItem(canonicalKey: "youtube:video:trip", platformID: "youtube",
                                  url: URL(string: "https://m.youtube.com/watch?v=trip")!, title: "Mountain walk")
        let collection = SavedCollection(name: "Weekend Plans", sortOrder: 0)
        let membership = SavedCollectionMembership(collectionID: collection.id, itemKey: item.canonicalKey)

        #expect(LocalSearch.savedVideos(matching: "YouTube", items: [item], platforms: platforms,
                                       collections: [collection], memberships: [membership]).count == 1)
        #expect(LocalSearch.savedVideos(matching: "weekend", items: [item], platforms: platforms,
                                       collections: [collection], memberships: [membership]).count == 1)
    }

    @Test func legacySavedItemDefaultsAreMigrationSafe() {
        let item = WatchLaterItem(canonicalKey: "youtube:video:legacy-fields", platformID: "youtube",
                                  url: URL(string: "https://m.youtube.com/watch?v=legacy-fields")!, title: "Legacy")

        #expect(item.thumbnailURL == nil)
        #expect(item.mediaType == .unknown)
        #expect(item.progress == nil)
        #expect(item.tags.isEmpty)
        #expect(!item.isFavorite)
        #expect(item.availability == .unknown)
    }

    @Test func universalLibraryMergesSavedAndHistoryWithoutDuplicates() throws {
        let url = URL(string: "https://m.youtube.com/watch?v=merge")!
        let saved = WatchLaterItem(canonicalKey: "youtube:video:merge", platformID: "youtube", url: url,
                                   title: "My renamed title")
        saved.rename(to: "My renamed title")
        saved.tags = ["Learning", "learning", "Swift"]
        let history = PlaybackHistoryItem(canonicalKey: saved.canonicalKey, platformID: "youtube", url: url,
                                          title: "Provider title", position: 30, wasPlaying: false, accountID: nil)
        history.totalDuration = 120

        let merged = UniversalLibraryLogic.merge(saved: [saved], history: [history])
        let item = try #require(merged.first)
        #expect(merged.count == 1)
        #expect(item.title == "My renamed title")
        #expect(item.progress == 0.25)
        #expect(item.tags == ["Learning", "Swift"])
        #expect(item.isSaved)
    }

    @Test func smartCollectionsExcludeMissingMetadata() {
        let known = UniversalLibraryItem(
            canonicalKey: "known", platformID: "youtube", url: nil, title: "Known", thumbnailURL: nil,
            creatorName: nil, mediaType: .video, duration: 1_800, position: 300, dateAdded: .now,
            lastPlayed: .now, isFavorite: true, tags: [], availability: .available, isSaved: true
        )
        let unknown = UniversalLibraryItem(
            canonicalKey: "unknown", platformID: "youtube", url: nil, title: "Unknown", thumbnailURL: nil,
            creatorName: nil, mediaType: .unknown, duration: nil, position: 0, dateAdded: nil,
            lastPlayed: nil, isFavorite: false, tags: [], availability: .unknown, isSaved: true
        )

        #expect(UniversalLibraryLogic.items([known, unknown], in: .longMedia).map(\.id) == [known.id])
        #expect(UniversalLibraryLogic.items([known, unknown], in: .unfinished).map(\.id) == [known.id])
        #expect(UniversalLibraryLogic.items([known, unknown], in: .favorites).map(\.id) == [known.id])
    }

    @Test func universalSearchMatchesCreatorPlatformAndTags() {
        let item = UniversalLibraryItem(
            canonicalKey: "search", platformID: "spotify", url: nil, title: "Morning Focus", thumbnailURL: nil,
            creatorName: "Quiet Artist", mediaType: .audio, duration: 180, position: 0, dateAdded: .now,
            lastPlayed: nil, isFavorite: false, tags: ["Coding"], availability: .available, isSaved: true
        )

        #expect(UniversalLibraryLogic.search([item], query: "artist").count == 1)
        #expect(UniversalLibraryLogic.search([item], query: "spotify").count == 1)
        #expect(UniversalLibraryLogic.search([item], query: "coding").count == 1)
        #expect(UniversalLibraryLogic.search([item], query: "travel").isEmpty)
    }

    @Test func tenThousandRecordSearchRemainsBounded() {
        let items = (0..<10_000).map { index in
            UniversalLibraryItem(
                canonicalKey: "youtube:video:\(index)", platformID: "youtube", url: nil,
                title: "Synthetic media \(index)", thumbnailURL: nil, creatorName: "Creator \(index % 50)",
                mediaType: .video, duration: 600, position: 30, dateAdded: .now, lastPlayed: nil,
                isFavorite: false, tags: ["tag\(index % 20)"], availability: .available, isSaved: true
            )
        }
        let clock = ContinuousClock()
        let elapsed = clock.measure {
            _ = UniversalLibraryLogic.search(items, query: "Synthetic media 9999")
        }

        #expect(elapsed < .seconds(2))
    }

    @Test func libraryArchiveRoundTripsWithoutCredentials() throws {
        let timestamp = Date(timeIntervalSince1970: 1_700_000_000)
        let item = WatchLaterItem(canonicalKey: "youtube:video:archive", platformID: "youtube",
                                  url: URL(string: "https://m.youtube.com/watch?v=archive")!, title: "Archive",
                                  savedAt: timestamp)
        item.tags = ["Learning"]
        let collection = SavedCollection(name: "Study", sortOrder: 0, createdAt: timestamp)
        let membership = SavedCollectionMembership(collectionID: collection.id, itemKey: item.canonicalKey)
        let archive = LibraryArchiveCodec.makeArchive(saved: [item], collections: [collection],
                                                      memberships: [membership], history: [], exportedAt: timestamp)
        let data = try LibraryArchiveCodec.encode(archive)
        let decoded = try LibraryArchiveCodec.decodeAndValidate(data)
        let text = try #require(String(data: data, encoding: .utf8))

        #expect(decoded == archive)
        #expect(!text.localizedCaseInsensitiveContains("cookie"))
        #expect(!text.localizedCaseInsensitiveContains("password"))
        #expect(!text.localizedCaseInsensitiveContains("accountID"))
    }

    @Test func libraryArchiveRejectsInsecureURLsAndBrokenMemberships() throws {
        let unsafe = LibraryArchive(
            version: LibraryArchive.currentVersion, exportedAt: .now,
            savedItems: [.init(canonicalKey: "unsafe", platformID: "youtube",
                               urlString: "http://youtube.com/watch?v=unsafe", title: "Unsafe", savedAt: .now,
                               thumbnailURLString: nil, creatorName: nil, mediaType: MediaType.video.rawValue,
                               totalDuration: nil, playbackPosition: 0, lastPlayedAt: nil, isFavorite: false,
                               tags: [], availability: MediaAvailability.unknown.rawValue)],
            collections: [], memberships: [], history: []
        )
        let unsafeData = try LibraryArchiveCodec.encode(unsafe)
        #expect(throws: LibraryArchiveError.invalidURL) {
            try LibraryArchiveCodec.decodeAndValidate(unsafeData)
        }

        let safeURL = "https://m.youtube.com/watch?v=valid"
        let broken = LibraryArchive(
            version: LibraryArchive.currentVersion, exportedAt: .now,
            savedItems: [.init(canonicalKey: "valid", platformID: "youtube", urlString: safeURL,
                               title: "Valid", savedAt: .now, thumbnailURLString: nil, creatorName: nil,
                               mediaType: MediaType.video.rawValue, totalDuration: nil, playbackPosition: 0,
                               lastPlayedAt: nil, isFavorite: false, tags: [],
                               availability: MediaAvailability.available.rawValue)],
            collections: [], memberships: [.init(collectionID: UUID(), canonicalKey: "valid")], history: []
        )
        let brokenData = try LibraryArchiveCodec.encode(broken)
        #expect(throws: LibraryArchiveError.invalidMembership) {
            try LibraryArchiveCodec.decodeAndValidate(brokenData)
        }
    }
}

@MainActor
@Suite struct HomeLayoutDraftTests {
    private func draft() -> HomeLayoutDraft {
        HomeLayoutDraft(platforms: [
            HomePlatformLayout(id: "youtube", name: "YouTube", symbol: "play.rectangle",
                               isEnabled: true, isFavorite: true, sortOrder: 0),
            HomePlatformLayout(id: "netflix", name: "Netflix", symbol: "play.tv",
                               isEnabled: true, isFavorite: true, sortOrder: 1),
            HomePlatformLayout(id: "spotify", name: "Spotify", symbol: "music.note",
                               isEnabled: true, isFavorite: true, sortOrder: 2),
            HomePlatformLayout(id: "instagram", name: "Instagram", symbol: "camera",
                               isEnabled: true, isFavorite: false, sortOrder: 3)
        ], showsRecents: true, showsInsights: true)
    }

    @Test func reordersThreeFavoritesForHomeAndWidgetSnapshotOrder() {
        var draft = draft()
        draft.moveFavorites(from: IndexSet(integer: 2), to: 0)
        #expect(draft.favorites.map(\.id) == ["spotify", "youtube", "netflix"])
    }

    @Test func editingADraftDoesNotChangeSettingsUntilApplied() {
        let youtube = PlatformSetting(platformID: "youtube", isEnabled: true, sortOrder: 0)
        youtube.isFavorite = true
        var draft = draft()
        draft.platforms[0].isEnabled = false
        draft.showsInsights = false

        #expect(youtube.isEnabled)
        #expect(youtube.isFavorite)

        draft.apply(to: [youtube])
        #expect(!youtube.isEnabled)
    }

    @Test func hidingPlatformExcludesItFromVisiblePreview() {
        var draft = draft()
        draft.platforms[1].isEnabled = false
        #expect(draft.visiblePlatforms.map(\.id).contains("netflix") == false)
        #expect(draft.favorites.map(\.id).contains("netflix") == false)
    }

    @Test func widgetEntriesMatchFavoriteOrderAndExcludeHiddenPlatforms() {
        let platforms = BundledRuleProvider.loadNow().platforms
        let youtube = PlatformSetting(platformID: "youtube", isEnabled: true, sortOrder: 1)
        let netflix = PlatformSetting(platformID: "netflix", isEnabled: false, sortOrder: 0)
        let spotify = PlatformSetting(platformID: "spotify", isEnabled: true, sortOrder: 0)
        youtube.isFavorite = true
        netflix.isFavorite = true
        spotify.isFavorite = true

        let entries = LauncherSnapshot.entries(settings: [youtube, netflix, spotify], platforms: platforms)
        #expect(entries.map(\.id) == ["spotify", "youtube"])
    }
}

@MainActor
@Suite struct PlaybackHistoryTests {
    @Test func existingHistoryDefaultsToMigrationSafeMetadata() {
        let item = PlaybackHistoryItem(
            canonicalKey: "youtube:video:legacy", platformID: "youtube",
            url: URL(string: "https://m.youtube.com/watch?v=legacy")!, title: "YouTube",
            position: 30, wasPlaying: false, accountID: nil
        )

        #expect(item.thumbnailURL == nil)
        #expect(item.totalDuration == nil)
        #expect(item.progress == nil)
        #expect(item.metadataStatus == .unavailable)
    }

    @Test func metadataEnrichmentPreservesProgressAndDerivesRemainingTime() {
        let item = PlaybackHistoryItem(
            canonicalKey: "youtube:video:metadata", platformID: "youtube",
            url: URL(string: "https://m.youtube.com/watch?v=metadata")!, title: "YouTube",
            position: 45, wasPlaying: true, accountID: nil
        )
        item.apply(MediaMetadata(
            canonicalKey: item.canonicalKey,
            title: "A verified page title",
            thumbnailURL: URL(string: "https://i.ytimg.com/vi/metadata/mqdefault.jpg"),
            creatorName: "Creator", creatorArtworkURL: nil, duration: 180,
            mediaType: .video, status: .available
        ))

        #expect(item.title == "A verified page title")
        #expect(item.creatorName == "Creator")
        #expect(item.progress == 0.25)
        #expect(item.remainingDuration == 135)
        #expect(item.metadataStatus == .available)
    }

    @Test func staleMetadataCannotOverwriteAnotherVideo() {
        let item = PlaybackHistoryItem(
            canonicalKey: "youtube:video:current", platformID: "youtube",
            url: URL(string: "https://m.youtube.com/watch?v=current")!, title: "Current",
            position: 12, wasPlaying: true, accountID: nil
        )
        item.apply(MediaMetadata(
            canonicalKey: "youtube:video:previous", title: "Stale", thumbnailURL: nil,
            creatorName: nil, creatorArtworkURL: nil, duration: 100,
            mediaType: .video, status: .available
        ))

        #expect(item.title == "Current")
        #expect(item.totalDuration == nil)
    }

    @Test func historyKeepsExactLinkLatestPositionAndPlaybackState() {
        let account = UUID()
        let first = URL(string: "https://m.youtube.com/watch?v=exact")!
        let item = PlaybackHistoryItem(
            canonicalKey: "youtube:video:exact", platformID: "youtube", url: first,
            title: "YouTube", position: 12, wasPlaying: true, accountID: account
        )
        item.update(url: first, position: 93.5, wasPlaying: false, accountID: account)

        #expect(item.url == first)
        #expect(item.position == 93.5)
        #expect(!item.wasPlaying)
        #expect(item.accountID == account)
    }

    @Test func restoringHistoryRoutesTheExactVideoAndPosition() {
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let session = PlayerSession(defaults: defaults)
        let youtube = Platform(
            id: "youtube", name: "YouTube", baseUrl: URL(string: "https://m.youtube.com/")!,
            allowedHosts: ["youtube.com"], symbol: "play.rectangle", tagline: nil, isPro: false
        )
        let video = URL(string: "https://m.youtube.com/watch?v=restore")!

        session.open(youtube, at: video, resumePosition: 48, resumeShouldPlay: false)

        #expect(session.startURL == video)
        #expect(session.resumePosition == 48)
        #expect(!session.resumeShouldPlay)
    }
}

/// QF-PLATFORM-SKIN-002: the provider skin's tokens come from the same palette as the SwiftUI theme.
@Suite struct ObsidianGlassWebTokenTests {
    @Test func tokensUseThePaletteValues() {
        let css = ObsidianGlassWeb.tokenCSS(reduceTransparency: false, increaseContrast: false)
        #expect(css.hasPrefix(":root{"))
        #expect(css.contains("--qf-bg: rgb(5, 8, 15);"))
        #expect(css.contains("--qf-cyan: rgb(104, 234, 245);"))
        #expect(css.contains("--qf-text: rgb(245, 247, 250);"))
        #expect(css.contains("--qf-hairline: rgba(255, 255, 255, 0.16);"))
        #expect(css.contains("--qf-radius: 16px;"))
        #expect(!css.contains("backdrop-filter"), "glass is a light gradient, never a blur")
    }

    @Test func reduceTransparencyMakesSurfacesOpaque() {
        let css = ObsidianGlassWeb.tokenCSS(reduceTransparency: true, increaseContrast: false)
        #expect(css.contains("--qf-bar: linear-gradient(180deg, rgba(20, 35, 51, 1.0), rgba(8, 18, 30, 1.0));"))
        #expect(css.contains("--qf-surface: rgb(16, 28, 43);"))
    }

    @Test func increaseContrastStrengthensTheHairline() {
        let css = ObsidianGlassWeb.tokenCSS(reduceTransparency: false, increaseContrast: true)
        #expect(css.contains("--qf-hairline: rgba(255, 255, 255, 0.32);"))
    }

    @Test func swiftUIColoursMatchThePalette() {
        #expect(ObsidianGlassPalette.background == .init(red: 5, green: 8, blue: 15))
        #expect(ObsidianGlassPalette.cyan == .init(red: 104, green: 234, blue: 245))
        #if canImport(UIKit)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(ObsidianGlass.cyan).getRed(&r, green: &g, blue: &b, alpha: &a)
        #expect(abs(r * 255 - 104) < 0.5 && abs(g * 255 - 234) < 0.5 && abs(b * 255 - 245) < 0.5)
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
        // YouTube keeps its Dec 11 page behaviour: its players are ordinary pages (revert of QF-SOCIAL-073…077).
        #expect(!still("youtube", "https://m.youtube.com/watch?v=abc"))
        #expect(!still("youtube", "https://m.youtube.com/shorts/abc"))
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
            "home", "watch", "friends", "groups", "messages", "notifications", "marketplace", "menu"
        ])
        // The footer follows Facebook's iOS tab bar; Messages and Marketplace stay in Facebook's header.
        #expect(PlatformTabs.facebookFooterIDs == ["home", "watch", "friends", "groups", "notifications", "menu"])
        // The header's profile photo is accepted only from Facebook's HTTPS image CDN.
        #expect(WebModel.facebookAvatarURL("https://scontent.xx.fbcdn.net/v/p.jpg") != nil)
        #expect(WebModel.facebookAvatarURL("http://scontent.xx.fbcdn.net/v/p.jpg") == nil)
        #expect(WebModel.facebookAvatarURL("https://fbcdn.net.example.com/p.jpg") == nil)
        #expect(WebModel.facebookAvatarURL("https://example.com/p.jpg") == nil)
        #expect(WebModel.facebookAvatarURL(nil) == nil)
        #expect(PlatformTabs.activeFacebookDestinationID(for: URL(string: "https://m.facebook.com/")) == "home")
        #expect(PlatformTabs.activeFacebookDestinationID(for: URL(string: "https://m.facebook.com/friends/requests/")) == "friends")
        #expect(PlatformTabs.activeFacebookDestinationID(for: URL(string: "https://m.facebook.com/groups/feed/")) == "groups")
        #expect(PlatformTabs.activeFacebookDestinationID(for: URL(string: "https://m.facebook.com/messages/t/123")) == "messages")
        #expect(PlatformTabs.activeFacebookDestinationID(for: URL(string: "https://example.com/")) == nil)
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

    @Test func providerMenuLabelsCarryNoProviderData() {
        #expect(ProviderHeaderControl.menu.menuItem(platformName: "YouTube").title == "YouTube Menu")
        #expect(ProviderHeaderControl.menu.menuItem(platformName: "YouTube Music").title == "YouTube Music Menu")
        #expect(ProviderHeaderControl.profile.menuItem(platformName: "YouTube Music").title == "YouTube Music Account")
        #expect(ProviderHeaderControl.search.menuItem(platformName: "Reddit").title == "Search Reddit")
    }

    @Test func borderTokenIsTheGlassSurfaceEdge() {
        #expect(ObsidianGlassWeb.tokenCSS(reduceTransparency: false, increaseContrast: false).contains("--qf-border: rgba(104, 234, 245, 0.22);"))
        #expect(ObsidianGlassWeb.tokenCSS(reduceTransparency: false, increaseContrast: true).contains("--qf-border: rgba(104, 234, 245, 0.45);"))
    }
}

/// QF-015 groundwork: a page-reported media error adds only its standard code to diagnostics,
/// without counting as a second error or changing what people are shown.
@Suite struct MediaErrorDiagnosticsTests {
    @Test(arguments: [(1, "media error: aborted (1)"), (2, "media error: network (2)"),
                      (3, "media error: decode (3)"), (4, "media error: source not supported (4)")])
    func standardCodesMapToFixedNames(code: Int, name: String) {
        #expect(PlaybackDiagnosticOutcome.mediaError(code: code)?.rawValue == name)
    }

    @Test(arguments: [0, -1, 5, 9999])
    func otherCodesAreIgnored(code: Int) {
        #expect(PlaybackDiagnosticOutcome.mediaError(code: code) == nil)
    }

    @Test func detailAppearsInTheSummaryButCountsAsOneError() throws {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        var diagnostics = PlaybackDiagnostics(platformName: "Prime Video", isOnline: true, enabledFilterNames: [])
        diagnostics.record(.playbackFailed, at: start)
        diagnostics.record(try #require(PlaybackDiagnosticOutcome.mediaError(code: 3)), at: start)
        #expect(diagnostics.summary().contains("- media error: decode (3)"))
        let report = PlatformHealthReport.make(capabilities: [], filterCount: 0, enabledFilterCount: 0,
                                               isOnline: true, entries: diagnostics.entries)
        #expect(report.rows.first { $0.id == "errors" }?.value == "1 in recent events")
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

@MainActor
@Suite struct MediaIdentityTests {
    private let providers = SharedWatchLaterValidator.defaultProviders

    private func resolve(_ url: String) throws -> SharedValidatedWatchLaterLink {
        let link = try #require(URL(string: url))
        return try #require(SharedWatchLaterValidator.validate(link, providers: providers))
    }

    @Test func registryAndShareExtensionAgree() throws {
        let platforms = BundledRuleProvider.loadNow().platforms
        #expect(Set(platforms.map(\.id)) == Set(providers.map(\.id)))
        for platform in platforms {
            let result = try resolve(platform.baseUrl.absoluteString)
            #expect(result.platformID == platform.id)
            #expect(!result.hasStableContentID)
        }
    }

    @Test func exactContentOwnerWinsOverLoginOrParentHosts() throws {
        let samples = [
            ("https://music.youtube.com/watch?v=same", "youtube_music:video:same"),
            ("https://youtu.be/same", "youtube:video:same"),
            ("https://www.youtube.com/shorts/same", "youtube:video:same"),
            ("https://music.amazon.com/albums/album?trackAsin=track", "amazon_music:tracks:track"),
            ("https://m.facebook.com/watch/?v=123", "facebook:video:123"),
            ("https://www.instagram.com/reel/abc/", "instagram:reel:abc"),
            ("https://www.max.com/video/abc", "hbo_max:video:abc"),
            ("https://www.hbomax.com/video/abc", "hbo_max:video:abc"),
            ("https://www.reddit.com/r/test/comments/123/story", "reddit:post:123"),
            ("https://redd.it/123", "reddit:post:123"),
            ("https://x.com/creator/status/123/video/1", "x:status:123"),
            ("https://www.crunchyroll.com/watch/E1/same-title", "crunchyroll:watch:E1")
        ]
        for (address, expected) in samples {
            let link = try resolve(address)
            #expect(link.canonicalKey == expected)
            #expect(link.hasStableContentID)
        }
        let onlyVideo = providers.filter { $0.id == "youtube" }
        let music = try #require(URL(string: samples[0].0))
        #expect(SharedWatchLaterValidator.validate(music, providers: onlyVideo) == nil)
        let firstSeries = try resolve("https://www.etvwin.com/shows/sample/1")
        let secondSeries = try resolve("https://www.etvwin.com/shows/another/1")
        #expect(firstSeries.canonicalKey != secondSeries.canonicalKey)
        let page = try resolve("https://www.reddit.com/search/?q=sample")
        #expect(!page.hasStableContentID)
        for input in ["https://youtube.com.evil.example/watch?v=x", "https://user:pass@youtube.com/watch?v=x",
                      "https://accounts.google.com/login", "https://www.facebook.com/login/",
                      "https://www.youtube.com/watch?v=x&access_token=private"] {
            let url = try #require(URL(string: input))
            #expect(SharedWatchLaterValidator.validate(url, providers: providers) == nil)
        }
    }

    @Test func switchingProfilesDropsThePreviousPlaybackDestination() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)
        let platform = try #require(BundledRuleProvider.loadNow().platforms.first { $0.id == "spotify" })
        let url = try #require(URL(string: "https://open.spotify.com/track/one"))
        session.open(platform, at: url, resumePosition: 72, resumeShouldPlay: true)
        session.accountDidChange(platformID: platform.id)
        #expect(session.startURL == nil)
        #expect(session.resumePosition == nil)
        #expect(!session.resumeShouldPlay)
    }

    @Test func sharedLinkDeduplicationAndResaving() throws {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let first = try resolve("https://youtu.be/one")
        let second = try resolve("https://m.youtube.com/watch?v=one&t=5")
        #expect(WatchLaterInbox.enqueue(first.url, defaults: defaults) == .queued)
        #expect(WatchLaterInbox.enqueue(second.url, defaults: defaults) == .duplicate)
        WatchLaterInbox.replaceSavedKeys([first.canonicalKey], defaults: defaults)
        #expect(WatchLaterInbox.isKnownSaved(second.canonicalKey, defaults: defaults))
        WatchLaterInbox.replaceSavedKeys([], defaults: defaults)
        #expect(!WatchLaterInbox.isKnownSaved(second.canonicalKey, defaults: defaults))
    }

    @Test func twoProfilesCanResumeTheSameVideoIndependently() throws {
        let a = Account(platformID: "youtube", label: "A")
        let b = Account(platformID: "youtube", label: "B", isActive: false)
        let link = try resolve("https://m.youtube.com/watch?v=history")
        func makeRow(_ id: UUID?, _ position: Double) -> PlaybackHistoryItem {
            PlaybackHistoryItem(canonicalKey: link.canonicalKey, platformID: link.platformID,
                url: link.url, title: "Title", position: position, wasPlaying: true, accountID: id)
        }
        let first = makeRow(a.id, 10)
        let second = makeRow(b.id, 40)
        let rows = [first, second, makeRow(nil, 5)]
        #expect(first.canonicalKey != second.canonicalKey)
        #expect(first.contentKey == second.contentKey)
        first.update(url: link.url, position: 90, wasPlaying: false, accountID: b.id)
        #expect(first.position == 10)
        #expect(PlaybackHistoryItem.visible(rows, accounts: [a,b]).map(\.position) == [10])
        AccountSelection.select(b, in: [a,b])
        let visible = PlaybackHistoryItem.visible(rows, accounts: [a,b])
        #expect(visible.map(\.position) == [40])
        let archive = LibraryArchiveCodec.makeArchive(saved: [], collections: [], memberships: [], history: visible)
        #expect(archive.history.first?.canonicalKey == link.canonicalKey)
        let text = String(decoding: try LibraryArchiveCodec.encode(archive), as: UTF8.self)
        #expect(!text.contains(b.id.uuidString))
        let saved = WatchLaterItem(canonicalKey: link.canonicalKey, platformID: "youtube", url: link.url, title: "Saved")
        saved.playbackPosition = 55
        #expect(UniversalLibraryLogic.merge(saved: [saved], history: []).first?.position == 0)
        #expect(UniversalLibraryLogic.merge(saved: [saved], history: visible).first?.position == 40)
    }

    @Test func repairPreservesMembershipAndExistingProfiles() throws {
        let url = try #require(URL(string: "https://music.youtube.com/watch?v=sample"))
        let saved = WatchLaterItem(canonicalKey: "youtube:video:sample", platformID: "youtube", url: url, title: "Edited")
        let member = SavedCollectionMembership(collectionID: UUID(), itemKey: saved.canonicalKey)
        let row = PlaybackHistoryItem(canonicalKey: "youtube_music:video:sample", platformID: "youtube_music",
            url: url, title: "Title", position: 42, wasPlaying: false, accountID: UUID())
        let key = row.canonicalKey
        row.canonicalKey = row.contentKey
        for _ in 0..<2 {
            MediaIdentityRepair.apply(saved: [saved], history: [row], memberships: [member])
            #expect(saved.platformID == "youtube_music")
            #expect(saved.title == "Edited")
            #expect(member.itemKey == saved.canonicalKey)
            #expect(member.id == SavedCollectionMembership.identifier(collectionID: member.collectionID, itemKey: saved.canonicalKey))
            #expect(row.canonicalKey == key)
            #expect(row.position == 42)
        }
    }
}
