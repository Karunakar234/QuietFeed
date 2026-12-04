import Foundation
import Testing
@testable import QuietFeed

@Suite("Widget shared data and routing")
struct WidgetSystemTests {
    @Test("Versioned snapshot round-trips without URLs or credentials")
    func snapshotSerialization() throws {
        let media = WidgetMediaSummary(
            id: LauncherSnapshot.routeID(for: "youtube:abc123"), canonicalKey: "youtube:abc123",
            platformID: "youtube", platformName: "YouTube", title: "A video",
            thumbnailURLString: nil, position: 30, duration: 120, lastPlayedAt: .now
        )
        let snapshot = QuietFeedWidgetSnapshot(
            version: QuietFeedWidgetSnapshot.currentVersion, generatedAt: .now,
            platforms: [LauncherPlatform(id: "youtube", name: "YouTube", symbol: "play.rectangle",
                                         isFavorite: true, lastOpenedAt: .now)],
            continueWatching: [media], watchLaterCount: 1, favoriteMediaCount: 0,
            historyCount: 1, collections: [], privacy: WidgetPrivacyPreferences()
        )

        let data = try JSONEncoder().encode(snapshot)
        let decoded = try JSONDecoder().decode(QuietFeedWidgetSnapshot.self, from: data)

        #expect(decoded == snapshot)
        #expect(!String(decoding: data, as: UTF8.self).localizedCaseInsensitiveContains("cookie"))
        #expect(decoded.continueWatching.first?.thumbnailURLString == nil)
    }

    @Test("Media route IDs are URL-safe and reversible")
    func mediaResumeRouteRoundTrip() throws {
        let key = "youtube:video/abc?variant=1"
        let identifier = LauncherSnapshot.routeID(for: key)
        let url = try #require(URL(string: "quietfeed://media/resume/\(identifier)"))

        #expect(LauncherSnapshot.deepLink(from: url) == .resumeMedia(key))
        #expect(!identifier.contains("/"))
        #expect(!identifier.contains("="))
    }

    @Test("Router accepts only typed QuietFeed destinations")
    func deepLinkValidation() throws {
        #expect(LauncherSnapshot.deepLink(from: try #require(URL(string: "quietfeed://platform/youtube"))) == .platform("youtube"))
        #expect(LauncherSnapshot.deepLink(from: try #require(URL(string: "quietfeed://library/watch-later"))) == .watchLater)
        #expect(LauncherSnapshot.deepLink(from: try #require(URL(string: "https://example.com/platform/youtube"))) == nil)
        #expect(LauncherSnapshot.deepLink(from: try #require(URL(string: "quietfeed://platform/../../private"))) == nil)
        #expect(LauncherSnapshot.deepLink(from: try #require(URL(string: "quietfeed://media/resume/not+safe"))) == nil)
    }

    @Test("Collection routes require a valid UUID")
    func collectionValidation() throws {
        let id = UUID()
        #expect(LauncherSnapshot.deepLink(from: try #require(URL(string: "quietfeed://collection/\(id.uuidString)"))) == .collection(id))
        #expect(LauncherSnapshot.deepLink(from: try #require(URL(string: "quietfeed://collection/deleted"))) == nil)
    }

    @Test("Legacy installs receive private-safe widget defaults")
    func legacyPrivacyDefaults() throws {
        let suite = "WidgetSystemTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let value = LauncherSnapshot.privacyPreferences(from: defaults)

        #expect(value == WidgetPrivacyPreferences())
    }

    @Test("Playback progress is shown only with a valid duration")
    func validatedProgress() {
        let unknown = WidgetMediaSummary(id: "a", canonicalKey: "a", platformID: "youtube",
                                         platformName: "YouTube", title: nil, thumbnailURLString: nil,
                                         position: 30, duration: nil, lastPlayedAt: .now)
        let known = WidgetMediaSummary(id: "b", canonicalKey: "b", platformID: "youtube",
                                       platformName: "YouTube", title: nil, thumbnailURLString: nil,
                                       position: 30, duration: 120, lastPlayedAt: .now)

        #expect(unknown.progress == nil)
        #expect(known.progress == 0.25)
    }
}
