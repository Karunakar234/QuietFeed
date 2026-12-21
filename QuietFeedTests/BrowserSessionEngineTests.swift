import Foundation
import Testing
@testable import QuietFeed

@Suite struct BrowserSessionEngineTests {
    @Test func lifecycleRejectsInvalidAndStaleTransitions() {
        var machine = BrowserSessionStateMachine()
        let invalidActivation = machine.handle(.activate)
        let beganLoading = machine.handle(.beginLoading)
        let activated = machine.handle(.activate)
        #expect(!invalidActivation)
        #expect(beganLoading)
        #expect(activated)
        let activeGeneration = machine.generation
        let evicted = machine.handle(.evict, generation: activeGeneration)
        let staleRestore = machine.handle(.restore, generation: activeGeneration)
        let restored = machine.handle(.restore, generation: machine.generation)
        #expect(evicted)
        #expect(!staleRestore)
        #expect(restored)
        #expect(machine.state == .restoring)
    }

    @Test func poolEvictsLeastRecentlyUsedUnprotectedSession() {
        let policy = BrowserSessionPoolPolicy(maximumCachedSessions: 2)
        let old = summary("youtube", accessed: 1)
        let middle = summary("spotify", accessed: 2)
        let recent = summary("reddit", accessed: 3)
        #expect(policy.evictionCandidate(in: [recent, old, middle]) == old.key)
    }

    @Test func poolProtectsPinnedAndPlayingSessions() {
        let policy = BrowserSessionPoolPolicy(maximumCachedSessions: 2)
        var pinned = summary("youtube", accessed: 1)
        pinned.isPinned = true
        var playing = summary("spotify", accessed: 2)
        playing.isPlayingMedia = true
        let disposable = summary("reddit", accessed: 3)
        #expect(policy.evictionCandidate(in: [pinned, playing, disposable]) == disposable.key)
    }

    @Test func cacheLimitIsClampedToConservativeBounds() {
        #expect(BrowserSessionPoolPolicy(maximumCachedSessions: 0).maximumCachedSessions == 1)
        #expect(BrowserSessionPoolPolicy(maximumCachedSessions: 99).maximumCachedSessions == 5)
    }

    @Test func restorationMetadataContainsNoCredentials() throws {
        let value = summary("youtube", accessed: 1)
        let data = try JSONEncoder().encode(value)
        let encoded = String(decoding: data, as: UTF8.self)
        #expect(!encoded.localizedCaseInsensitiveContains("cookie"))
        #expect(!encoded.localizedCaseInsensitiveContains("password"))
        #expect(!encoded.localizedCaseInsensitiveContains("authorization"))
    }

    @Test func restorationURLRemovesCredentialsQueryAndFragment() {
        let source = URL(string: "https://user:secret@example.com/watch/123?token=private#comments")
        let sanitized = PlayerSession.sanitizedRestorationURL(source)

        #expect(sanitized?.absoluteString == "https://example.com/watch/123")
        #expect(PlayerSession.sanitizedRestorationURL(URL(string: "file:///private/page")) == nil)
    }

    @Test func restorationTitleRemovesControlsAndAppliesABound() {
        let value = "  Private\n\tTitle  " + String(repeating: "x", count: 200)
        let sanitized = PlayerSession.sanitizedRestorationTitle(value)

        #expect(sanitized?.hasPrefix("Private Title ") == true)
        #expect(sanitized?.count == 160)
    }

    @MainActor
    @Test func restorationOptOutRemovesRestartCardsAndPersistedMetadata() throws {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: BrowserSessionPreferences.restoreKey)
        defaults.set(try JSONEncoder().encode([summary("youtube", accessed: 1)]),
                     forKey: "browserSessionRestorationMetadata.v1")
        let session = PlayerSession(defaults: defaults)
        #expect(session.sessionSummaries.count == 1)

        defaults.set(false, forKey: BrowserSessionPreferences.restoreKey)
        session.restorationPreferenceDidChange(false)

        #expect(session.sessionSummaries.isEmpty)
        #expect(defaults.data(forKey: "browserSessionRestorationMetadata.v1") == nil)
    }

    @Test func oneHundredRapidSwitchesKeepDeterministicEvictionOrder() {
        let policy = BrowserSessionPoolPolicy(maximumCachedSessions: 3)
        var sessions: [BrowserSessionSummary] = []
        for index in 0..<100 {
            sessions.append(summary("platform-\(index)", accessed: TimeInterval(index)))
            while let candidate = policy.evictionCandidate(in: sessions) {
                sessions.removeAll { $0.key == candidate }
            }
        }
        #expect(sessions.map(\.key.platformID) == ["platform-97", "platform-98", "platform-99"])
    }

    private func summary(_ platformID: String, accessed: TimeInterval) -> BrowserSessionSummary {
        BrowserSessionSummary(
            key: BrowserSessionKey(platformID: platformID, dataStoreID: UUID()),
            platformName: platformID,
            pageTitle: nil,
            lastSafeURL: URL(string: "https://example.com/\(platformID)"),
            lastAccessedAt: Date(timeIntervalSince1970: accessed),
            isPinned: false,
            isPlayingMedia: false,
            lifecycleState: .backgrounded
        )
    }
}
