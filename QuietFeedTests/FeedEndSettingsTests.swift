import Foundation
import Testing
@testable import QuietFeed

@MainActor
@Suite struct FeedEndSettingsTests {
    private func makeDefaults() -> (UserDefaults, String) {
        let suiteName = "QuietFeedTests.FeedEnd.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return (defaults, suiteName)
    }

    @Test func startsOffWithTwentyPosts() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = FeedEndSettings(defaults: defaults)
        #expect(!store.isEnabled)
        #expect(store.postCount == 20)
        #expect(FeedEndSettings.configuration(in: defaults) == .init(enabled: false, limit: 20))
    }

    @Test func choicesAreSavedAndReset() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = FeedEndSettings(defaults: defaults)
        store.isEnabled = true
        store.setPostCount(50)
        #expect(FeedEndSettings(defaults: defaults).configuration == .init(enabled: true, limit: 50))
        #expect(FeedEndSettings.configuration(in: defaults) == store.configuration)

        store.reset()
        #expect(store.configuration == .init(enabled: false, limit: 20))
        #expect(FeedEndSettings.configuration(in: defaults) == store.configuration)
    }

    @Test(arguments: [(Int.min, 10), (0, 10), (12, 10), (15, 10), (29, 30), (41, 50), (1_000_000, 50)])
    func storedCountsAreClampedToTheOfferedOnes(stored: Int, expected: Int) {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set(stored, forKey: "feedEndPostCount")
        #expect(FeedEndSettings(defaults: defaults).postCount == expected)
    }

    @Test func damagedValuesFallBackToDefaults() {
        let (defaults, suite) = makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        defaults.set("many", forKey: "feedEndPostCount")
        defaults.set("sure", forKey: "feedEndEnabled")
        #expect(FeedEndSettings(defaults: defaults).configuration == .init(enabled: false, limit: 20))
    }

    @Test func everySupportedPlatformExistsAndHasAnHTTPSHome() throws {
        let rules = BundledRuleProvider.loadNow()
        for id in FeedEndSettings.supportedPlatformIDs {
            let platform = try #require(rules.platforms.first { $0.id == id })
            #expect(platform.baseUrl.scheme == "https")
        }
    }
}
