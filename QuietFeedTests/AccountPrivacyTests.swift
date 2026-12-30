import Foundation
import SwiftData
import SwiftUI
import Testing
#if canImport(UIKit)
import UIKit
#endif
@testable import QuietFeed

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

    @Test func browserSessionRestorationRequiresTheExactPlatformAccount() {
        let targetID = UUID()
        let target = Account(id: targetID, platformID: "youtube", label: "Work", isActive: false)
        let sibling = Account(platformID: "youtube", label: "Main")
        let wrongPlatform = Account(id: targetID, platformID: "youtube_music", label: "Music")
        let key = BrowserSessionKey(platformID: "youtube", dataStoreID: targetID)

        let selected = AccountSelection.restorationAccount(
            for: key,
            in: [sibling, wrongPlatform, target]
        )

        #expect(selected === target)
        #expect(AccountSelection.restorationAccount(for: key, in: [sibling, wrongPlatform]) == nil)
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
        let (defaults, suite) = makeIsolatedDefaults()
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
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let lock = AppLock(defaults: defaults) { _ in .success(()) }
        lock.lock()
        #expect(!lock.isEnabled)
        #expect(!lock.isLocked)
    }

    @Test func enablingNeedsASuccessfulUnlock() async {
        let (defaults, suite) = makeIsolatedDefaults()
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
        let (defaults, suite) = makeIsolatedDefaults()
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
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let lock = AppLock(defaults: defaults) { _ in .success(()) }
        await lock.setEnabled(true)
        lock.reset()
        #expect(!lock.isEnabled)
        #expect(!AppLock(defaults: defaults) { _ in .success(()) }.isLocked)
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

@Suite struct YouTubeMomentTests {
    @Test func legacyTimestampsRemainSearchableAfterLabelEdits() throws {
        let account = Account(platformID: "youtube", label: "Main")
        let key = "youtube:video:abc123"
        account.youtubeMomentsData = try JSONEncoder().encode([key: [61, 0, 61]])
        #expect(account.moments(for: key) == [0, 61])
        let id = try #require(account.savedMoments.last?.id)
        try account.renameMoment(id, label: "  Café break  ")
        try account.setMoment(61, for: key, saved: true, title: "Road Trip")
        let mark = try #require(account.savedMoments.first { $0.id == id })
        #expect(mark.label == "Café break")
        #expect(mark.title == "Road Trip")
        #expect(mark.matches("cafe TRIP 1:01", displayTitle: "Road Trip"))
        #expect(!mark.matches("abc123", displayTitle: "Road Trip"))
        #expect(mark.url?.absoluteString == "https://m.youtube.com/watch?v=abc123")
        try account.renameMoment(id, label: " ")
        #expect(account.savedMoments.last?.label == nil)
        #expect(account.moments(for: key) == [0, 61])
    }

    @Test func momentsRejectUnsafeVideoKeysAndPositions() {
        for key in ["youtube:video:", "youtube:video:abc&t=1", "youtube:video:../x", "other:video:abc"] {
            #expect(YouTubeMoment(key: key, second: 12).url == nil)
        }
        #expect(YouTubeMoment(key: "youtube:video:a", second: -1).url == nil)
    }

    @MainActor @Test func bookmarksSurviveRefetchAndLeaveWithTheAccount() throws {
        let container = try ModelContainer(for: Account.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let writer = ModelContext(container)
        let account = Account(platformID: "youtube", label: "Main")
        writer.insert(account)
        try account.setMoment(42, for: "youtube:video:abc123", saved: true)
        try writer.save()
        let reader = ModelContext(container)
        let rows = try reader.fetch(FetchDescriptor<Account>())
        let restored = try #require(rows.first)
        #expect(restored.moments(for: "youtube:video:abc123") == [42])
        reader.delete(restored)
        try reader.save()
        let remaining = try ModelContext(container).fetchCount(FetchDescriptor<Account>())
        #expect(remaining == 0)
    }

    @Test func bookmarksStaySortedUniqueAndScopedToAccountAndVideo() throws {
        let first = Account(platformID: "youtube", label: "Main")
        let other = Account(platformID: "youtube", label: "Work")
        let key = "youtube:video:abc123"
        for second in [23, 0, 23, 8] { try first.setMoment(second, for: key, saved: true) }
        #expect(first.moments(for: key) == [0, 8, 23])
        #expect(other.moments(for: key).isEmpty)
        #expect(first.moments(for: "youtube:video:different").isEmpty)
        for second in [0, 8, 23] { try first.setMoment(second, for: key, saved: false) }
        #expect(first.youtubeMomentsData == nil)
    }

    @Test func undecodableBookmarksArePreserved() {
        let account = Account(platformID: "youtube", label: "Main")
        let original = Data([0, 1, 2])
        account.youtubeMomentsData = original
        #expect(throws: (any Error).self) {
            try account.setMoment(10, for: "youtube:video:abc123", saved: true)
        }
        #expect(account.youtubeMomentsData == original)
    }
}

@Suite struct YouTubeCreatorTests {
    @Test func pinningUsesChannelIdentityAndStaysLocalToOneAccount() throws {
        let first = Account(platformID: "youtube", label: "Main")
        let other = Account(platformID: "youtube", label: "Work")
        let creator = YouTubeCreator(path: "@QuietFeed", name: "Creator")
        try first.setPinnedCreator(creator, pinned: true)
        try first.setPinnedCreator(YouTubeCreator(path: "@quietfeed", name: "Updated"), pinned: true)
        #expect(first.pinnedCreators.map { $0.name } == ["Updated"])
        #expect(other.pinnedCreators.isEmpty)
        #expect(creator.url(.videos)?.absoluteString == "https://m.youtube.com/@QuietFeed/videos")
        #expect(YouTubeCreator(path: "@bad/checkout", name: "Unsafe").url() == nil)
        try first.setPinnedCreator(creator, pinned: false)
        #expect(first.pinnedCreatorsData == nil)
    }

    @MainActor @Test func forYouPromotesOnlyPinnedIdentityAndSkipsQueuedVideos() throws {
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=a1234567890"))
        let a = WebModel.QueueCard(id: "a", title: "First", url: url, channel: "Creator",
                                  creator: YouTubeCreator(path: "@first", name: "Creator"))
        let b = WebModel.QueueCard(id: "b", title: "Second", url: url, channel: "Creator",
                                  creator: YouTubeCreator(path: "@second", name: "Creator"))
        let picks = LocalSearch.queuePicks(cards: [a,b], queue: [], library: [], pinned: ["@second"])
        #expect(picks.map { $0.id } == ["b"])
        #expect(picks.first?.reason == "Pinned channel")
        #expect(LocalSearch.queuePicks(cards: [b], queue: [b], library: [], pinned: ["@second"]).isEmpty)
    }
}

@MainActor @Suite struct YouTubePlaylistTests {
    private func card(_ id: String) throws -> WebModel.QueueCard {
        let url = try #require(URL(string: "https://m.youtube.com/watch?v=" + id + "&si=discard"))
        return WebModel.QueueCard(id: "youtube:video:" + id, title: id, url: url)
    }

    @Test func playlistStoresCleanUniqueVideosInOrderOnOneAccount() throws {
        let a = try card("a1234567890")
        let b = try card("b1234567890")
        var list = YouTubePlaylist(id: UUID(), name: "Study", items: [])
        list.append([a, b, a, try card("invalid")])
        let owner = Account(platformID: "youtube", label: "Main")
        owner.youtubePlaylistsData = try JSONEncoder().encode([list])
        let saved = try owner.youtubePlaylists()
        let restored = try #require(saved.first)
        let cards = restored.items.compactMap { $0.card }
        #expect(cards.map { $0.id } == [a.id, b.id])
        #expect(cards.first?.url.absoluteString == "https://m.youtube.com/watch?v=a1234567890")
        let other = Account(platformID: "youtube", label: "Other")
        let otherLists = try other.youtubePlaylists()
        #expect(otherLists.isEmpty)
    }

    @Test func repeatRotatesWithoutSkippingOrDuplicatingTheCurrentVideo() throws {
        let a = try card("a1234567890")
        let b = try card("b1234567890")
        let c = try card("c1234567890")
        let mode = YouTubeRepeat.all
        var queue = mode.consuming(a, in: [a,b,c])
        var playing = a
        for expected in [b,c,a,b] {
            let next = try #require(mode.next(in: queue, current: playing))
            #expect(next.id == expected.id)
            queue = mode.consuming(next, in: queue, completed: playing.id)
            #expect(Set(queue.map { $0.id }).count == 3)
            playing = next
        }
        #expect(mode.next(in: [a], current: a)?.id == a.id)
        #expect(YouTubeRepeat.one.next(in: [b,c], current: a)?.id == a.id)
        #expect(YouTubeRepeat.off.next(in: [a], current: a) == nil)
        #expect(YouTubeRepeat.off.next(in: [a,b], current: a)?.id == b.id)
    }
}
