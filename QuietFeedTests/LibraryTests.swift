import Foundation
import SwiftUI
import Testing
#if canImport(UIKit)
import UIKit
#endif
@testable import QuietFeed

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

    /// Dailymotion, added 2026-12-30. Its home, search page and dai.ly redirect answered before registration.
    @Test func dailymotionIsRegisteredAsOpenWebVideo() throws {
        let set = BundledRuleProvider.loadNow()
        let platform = try #require(set.platforms.first { $0.id == "dailymotion" })
        #expect(platform.baseUrl.absoluteString == "https://www.dailymotion.com/")
        #expect(set.platforms.filter { $0.id == "dailymotion" }.count == 1 && !platform.isPro)
        #expect(platform.preferredLaunchMethod == .embeddedWebsite)
        #expect(PlatformCategory.of("dailymotion") == .video)
        #expect(WebModel.videoPlatformIDs.contains("dailymotion"))
        let own = set.rules.filter { $0.platformId == "dailymotion" }
        #expect(own.filter { $0.key == "block_ad_banners" && $0.defaultOn }.count == 1)
        #expect(own.filter { $0.key == "hide_recommendation_rows" && !$0.defaultOn }.count == 1)
        // Only the provider's own Skip control is pressed; the player's ads are never removed.
        #expect(own.filter { $0.action == FilterRule.Action.skipAds }.allSatisfy { $0.mediaUntouched == true })

        let providers = SharedWatchLaterValidator.defaultProviders
        func key(_ link: String) throws -> String? {
            SharedWatchLaterValidator.validate(try #require(URL(string: link)), providers: providers)?.canonicalKey
        }
        #expect(try key("https://www.dailymotion.com/video/x8j7k6a") == "dailymotion:video:x8j7k6a")
        #expect(try key("https://dai.ly/x8j7k6a") == "dailymotion:video:x8j7k6a")
        #expect(try key("https://www.dailymotion.com/embed/video/x8j7k6a") == "dailymotion:video:x8j7k6a")
        #expect(try key("https://geo.dailymotion.com/player.html?video=x8j7k6a") == "dailymotion:video:x8j7k6a")
        #expect(try key("https://www.dailymotion.com/video/x8j7k6a?utm_source=share") == "dailymotion:video:x8j7k6a")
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
        item.rename(to: "My undo title")
        item.thumbnailURLString = "https://img.example/thumb.jpg"
        item.creatorName = "Creator"
        item.creatorArtworkURLString = "https://img.example/creator.jpg"
        item.mediaTypeRawValue = MediaType.video.rawValue
        item.totalDuration = 120
        item.playbackPosition = 42
        item.lastPlayedAt = savedAt
        item.lastMetadataRefresh = savedAt
        item.isFavorite = true
        item.tagsString = "travel"
        item.availabilityRawValue = MediaAvailability.available.rawValue
        item.metadataSourceRawValue = MediaMetadataSource.providerPage.rawValue
        let collectionIDs = [UUID(), UUID()]
        let memberships = collectionIDs.map {
            SavedCollectionMembership(collectionID: $0, itemKey: item.canonicalKey)
        }
        let snapshot = try #require(SavedItemRemovalSnapshot(item: item, memberships: memberships))
        let restored = snapshot.restoredItem()

        #expect(restored.canonicalKey == item.canonicalKey)
        #expect(restored.url == item.url)
        #expect(restored.savedAt == savedAt)
        #expect(restored.title == "My undo title")
        #expect(restored.isTitleUserEdited)
        #expect(restored.thumbnailURLString == item.thumbnailURLString)
        #expect(restored.creatorName == item.creatorName)
        #expect(restored.creatorArtworkURLString == item.creatorArtworkURLString)
        #expect(restored.mediaTypeRawValue == item.mediaTypeRawValue)
        #expect(restored.totalDuration == item.totalDuration)
        #expect(restored.playbackPosition == item.playbackPosition)
        #expect(restored.lastPlayedAt == item.lastPlayedAt)
        #expect(restored.lastMetadataRefresh == item.lastMetadataRefresh)
        #expect(restored.isFavorite == item.isFavorite)
        #expect(restored.tagsString == item.tagsString)
        #expect(restored.availabilityRawValue == item.availabilityRawValue)
        #expect(restored.metadataSourceRawValue == item.metadataSourceRawValue)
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

/// Home redesign (2026-12-18): the dashboard's protection status comes only from real filter switches.
@Suite struct HomeDashboardTests {
    typealias Filters = HomeProtectionSummary.PlatformFilters

    @Test func protectionReflectsTheSwitchedOnPlatformsFilters() {
        let active = HomeProtectionSummary([Filters(on: 3, total: 4), Filters(on: 1, total: 2)])
        #expect(active.state == .active)
        #expect(active.protectedCount == 2 && active.filterableCount == 2)

        let limited = HomeProtectionSummary([Filters(on: 2, total: 4), Filters(on: 0, total: 3)])
        #expect(limited.state == .limited)
        #expect(limited.protectedCount == 1 && limited.filterableCount == 2)

        #expect(HomeProtectionSummary([Filters(on: 0, total: 4)]).state == .off)
        // Platforms with no filters neither count as protected nor make protection look limited.
        let withUnfilterable = HomeProtectionSummary([Filters(on: 1, total: 1), Filters(on: 0, total: 0)])
        #expect(withUnfilterable.state == .active)
        #expect(withUnfilterable.filterableCount == 1)
        #expect(HomeProtectionSummary([]).state == .noPlatforms)
        #expect(HomeProtectionSummary([Filters(on: 0, total: 0)]).state == .noPlatforms)
    }

    @Test func protectionStatusIsReadableWithoutColour() {
        let cases: [[Filters]] = [[Filters(on: 1, total: 1)], [Filters(on: 1, total: 2), Filters(on: 0, total: 1)],
                                  [Filters(on: 0, total: 1)], []]
        for state in cases {
            let summary = HomeProtectionSummary(state)
            #expect(!summary.title.isEmpty)
            #expect(!summary.detail.isEmpty)
        }
        #expect(Set([HomeProtectionSummary([Filters(on: 1, total: 1)]).symbol,
                     HomeProtectionSummary([Filters(on: 0, total: 1)]).symbol]).count == 2)
    }

    @Test func protectionCountsAppsWithFiltersWithoutClaimingAdBlocking() {
        let summary = HomeProtectionSummary([Filters(on: 2, total: 4), Filters(on: 0, total: 3)])
        #expect(summary.detail == "1/2 apps")
        #expect(summary.accessibilityDetail == "Filters on in 1 of 2 apps")
        for text in [summary.title, summary.detail, summary.accessibilityDetail] {
            #expect(!text.localizedCaseInsensitiveContains("ad"), "protection must not imply advertisements are blocked")
        }
        // Short enough for a quarter-width card on a 375 pt iPhone without truncating.
        #expect(HomeProtectionSummary([Filters(on: 28, total: 28)]).detail.count <= 10)
    }

    @Test func favoriteDragPlacesTheItemAtTheTargetAndKeepsEachOnce() {
        let ids = ["youtube", "spotify", "reddit", "x"]
        #expect(HomeFavoriteOrder.reordered(ids, moving: "x", to: "spotify") == ["youtube", "x", "spotify", "reddit"])
        #expect(HomeFavoriteOrder.reordered(ids, moving: "youtube", to: "reddit") == ["spotify", "reddit", "youtube", "x"])
        #expect(HomeFavoriteOrder.reordered(ids, moving: "x", to: "x") == ids)
        #expect(HomeFavoriteOrder.reordered(ids, moving: "netflix", to: "x") == ids, "unknown items are never inserted")
        let moved = HomeFavoriteOrder.reordered(ids, moving: "reddit", to: "youtube")
        #expect(Set(moved).count == moved.count && Set(moved) == Set(ids))
    }

    @Test func homeDefaultsToTheCompactGridAndModerateGlass() {
        #expect(HomeAppearance.PlatformLayout(rawValue: "grid") == .grid)
        #expect(HomeAppearance.PlatformLayout.allCases == [.grid, .detailed])
        let levels = HomeAppearance.GlassIntensity.allCases
        #expect(levels.map(\.fillOpacity) == levels.map(\.fillOpacity).sorted())
        #expect(levels.allSatisfy { $0.glowOpacity <= 0.25 }, "neon glow stays low")
    }

    @Test func heroStaysCompact() {
        #expect((110...130).contains(HomeHeroCarousel.height(for: .large)))
        #expect(HomeHeroCarousel.height(for: .accessibility3) > HomeHeroCarousel.height(for: .large))
    }

    @Test func everyBundledProviderHasARecognisableMarkAndLiveChannelsHaveTheirOwnCategory() {
        for platform in BundledRuleProvider.loadNow().platforms {
            #expect(ProviderLogoRegistry.drawnMarks.contains(platform.id) || ProviderLogoRegistry.hasBundledAsset(platform.id),
                    "\(platform.id) would show the neutral fallback")
        }
        #expect(PlatformCategory.of("twitch") == .live && PlatformCategory.of("pluto_tv") == .live)
        #expect(PlatformCategory.of("aha") == .indian && PlatformCategory.of("zee5") == .indian)
    }

    @Test func notificationPagesComeFromKnownProviderRoutesOnly() {
        let make = { (id: String) in
            Platform(id: id, name: id, baseUrl: URL(string: "https://example.com")!, allowedHosts: [],
                     symbol: "globe", tagline: nil, isPro: false)
        }
        let entries = HomeNotificationsSheet.entries(for: ["facebook", "youtube", "x", "netflix"].map(make))
        #expect(entries.map(\.platform.id) == ["facebook", "x"])
        #expect(entries.allSatisfy { $0.url.scheme == "https" })
    }

    @Test func heroHasFourPagesEachWithADistinctAction() {
        #expect(HomeHeroPage.allCases == [.explore, .focus, .protection, .history])
        #expect(Set(HomeHeroPage.allCases.map(\.actionLabel)).count == 4)
        #expect(HomeHeroPage.allCases.allSatisfy { $0.colors.count == 2 })
    }
}
