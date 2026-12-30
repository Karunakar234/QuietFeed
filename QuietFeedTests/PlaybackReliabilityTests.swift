import Foundation
import SwiftUI
import Testing
#if canImport(UIKit)
import UIKit
#endif
@testable import QuietFeed

@Suite struct LoadFailurePolicyTests {
    @Test func cancelledLoadsAreIgnored() {
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: NSURLErrorCancelled, attempt: 0) == .ignore)
        #expect(LoadFailurePolicy.outcome(domain: "WebKitErrorDomain", code: 102, attempt: 0) == .ignore)
    }

    @Test(arguments: [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost, NSURLErrorDataNotAllowed])
    func noConnectionIsOffline(code: Int) {
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: code, attempt: 0) == .offline)
    }

    @Test func droppedConnectionWithAnOnlinePathHasABoundedRetryBudget() {
        func outcome(_ attempt: Int) -> LoadFailurePolicy.Outcome {
            LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: NSURLErrorNetworkConnectionLost,
                                      attempt: attempt, pathOnline: true)
        }
        #expect(outcome(0) == .retry(after: .seconds(2)))
        #expect(outcome(1) == .retry(after: .seconds(6)))
        #expect(outcome(2) == .fail)
    }

    @Test(arguments: [NSURLErrorNetworkConnectionLost, NSURLErrorTimedOut, NSURLErrorDNSLookupFailed])
    func disconnectedPathWaitsForReconnect(code: Int) {
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: code,
                                          attempt: 0, pathOnline: false) == .offline)
    }

    @Test(arguments: [NSURLErrorDataNotAllowed, NSURLErrorInternationalRoamingOff, NSURLErrorNotConnectedToInternet])
    func pathAvailabilityDoesNotOverrideExplicitRestrictions(code: Int) {
        #expect(LoadFailurePolicy.outcome(domain: NSURLErrorDomain, code: code,
                                          attempt: 0, pathOnline: true) == .offline)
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
        let (defaults, suite) = makeIsolatedDefaults()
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
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        PlayerSession(defaults: defaults).open(platform("youtube"))
        // A new session stands in for the next launch.
        #expect(PlayerSession(defaults: defaults).recoveryPlatformID == "youtube")
    }

    @Test func closingOrDismissingClearsTheOffer() {
        let (defaults, suite) = makeIsolatedDefaults()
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
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("netflix", forKey: "recoverablePlatformID")
        defaults.set(Date.now.addingTimeInterval(-2 * 24 * 60 * 60), forKey: "recoverablePlatformSavedAt")
        #expect(PlayerSession(defaults: defaults).recoveryPlatformID == nil)
    }

    @Test func cleanupBlocksOnlyRequestedPlatformUntilFinished() {
        let (defaults, suite) = makeIsolatedDefaults()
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
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)

        session.open(platform("youtube"), returnFocusToPlatformID: "youtube")
        session.close()

        #expect(session.focusReturnPlatformID == "youtube")
        #expect(session.focusReturnRequest == 1)
    }

    @Test func nonHomeLaunchDoesNotRequestAStaleFocusReturn() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)

        session.open(platform("youtube"), returnFocusToPlatformID: "youtube")
        session.open(platform("spotify"))
        session.close()

        #expect(session.focusReturnRequest == 0)
    }

    @Test func tappingMiniPlayerExpandsWithoutChangingTheVideoRoute() {
        let (defaults, suite) = makeIsolatedDefaults()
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
        let (defaults, suite) = makeIsolatedDefaults()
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
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let session = PlayerSession(defaults: defaults)
        session.open(platform("youtube"))

        #expect(!session.minimize(ifVideoEligible: false))
        #expect(!session.isMinimized)
        #expect(session.platform?.id == "youtube")
    }

    @Test func foregroundPresentationTracksMiniPlayerState() {
        let (defaults, suite) = makeIsolatedDefaults()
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

@MainActor
@Suite struct PlaybackHistoryTests {
    @Test func continueWatchingFiltersBeforeLimitingAndKeepsNewestEligibleRows() throws {
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=example"))
        func item(_ key: String, _ provider: String = "youtube", _ seconds: Double = 30) -> PlaybackHistoryItem {
            let row = PlaybackHistoryItem(canonicalKey: key, platformID: provider, url: url,
                title: key, position: seconds, wasPlaying: true, accountID: nil)
            row.totalDuration = 100
            return row
        }
        let live = item("live")
        live.mediaTypeRawValue = MediaType.liveStream.rawValue
        let hidden = (0..<8).map { item("hidden\($0)", "disabled") }
        let excluded = [live, item("finished", "youtube", 90), item("unstarted", "youtube", 0)]
        let candidates = (0..<10).map { item("watch\($0)") }
        let rows = hidden + excluded + [item("watch0", "youtube", 45)] + candidates
        let result = PlaybackHistoryItem.continueWatching(rows, platformIDs: ["youtube"])
        #expect(result.map(\.contentKey) == (0..<8).map { "watch\($0)" })
        #expect(result.first?.position == 45)
    }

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
        let (defaults, suite) = makeIsolatedDefaults()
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
        let (defaults, suite) = makeIsolatedDefaults()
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

/// V6.09: the native "Playback stuck" banner is a lease; the JS side renews it (prime-video-ads.test.js).
@Suite struct PrimeUILeaseTests {
    @Test func aReportExpiresWithoutRenewal() {
        let start = ContinuousClock.now
        var lease = PrimeUILease()
        #expect(!lease.isActive(at: start))
        lease.renew(at: start)
        #expect(lease.isActive(at: start.advanced(by: .seconds(11))))
        #expect(!lease.isActive(at: start.advanced(by: PrimeUILease.duration)))
    }

    @Test func renewalExtendsAndClearReleasesAtOnce() {
        let start = ContinuousClock.now
        var lease = PrimeUILease()
        lease.renew(at: start)
        lease.renew(at: start.advanced(by: .seconds(5)))
        #expect(lease.isActive(at: start.advanced(by: .seconds(16))))
        lease.clear()
        #expect(!lease.isActive(at: start.advanced(by: .seconds(1))))
    }

    @Test func theLeaseIsShorterThanTwoMissedRenewalsPlusMargin() {
        // The page renews every 5 s; one missed renewal must not drop a real stall.
        #expect(PrimeUILease.duration > .seconds(10))
        #expect(PrimeUILease.duration <= .seconds(15))
    }
}

