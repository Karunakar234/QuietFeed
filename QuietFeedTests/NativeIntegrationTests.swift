import Foundation
import Testing
@testable import QuietFeed

@Suite("Native iOS integrations")
struct NativeIntegrationTests {
    @Test("Typed search routes encode and recover user text")
    func searchRouteRoundTrip() throws {
        let route = QuietFeedDeepLink.platformSearch("youtube", "Telugu songs & live")
        let url = try #require(LauncherSnapshot.deepLinkURL(for: route))
        #expect(LauncherSnapshot.deepLink(from: url) == route)
        #expect(!url.absoluteString.contains(" "))
    }

    @Test("Deep links reject oversized and unsafe search input")
    func rejectsUnsafeSearchInput() {
        let oversized = String(repeating: "a", count: 201)
        #expect(LauncherSnapshot.deepLinkURL(for: .librarySearch(oversized)) == nil)
        #expect(LauncherSnapshot.deepLink(from: URL(string: "quietfeed://search/../youtube?q=test")!) == nil)
        #expect(LauncherSnapshot.deepLink(from: URL(string: "https://example.com/search/youtube?q=test")!) == nil)
    }

    @Test("Native destinations round trip through the centralized router")
    func nativeDestinationRoundTrip() throws {
        let routes: [QuietFeedDeepLink] = [
            .automationSettings, .statistics, .platformSessions,
            .filterPreset(FilterPresetIntentValue.distractionFree.rawValue),
            .librarySearch("learning")
        ]
        for route in routes {
            let url = try #require(LauncherSnapshot.deepLinkURL(for: route))
            #expect(LauncherSnapshot.deepLink(from: url) == route)
        }
    }

    @Test("Platform entity query resolves stable registry identifiers")
    func platformEntityResolution() async throws {
        let entities = try await PlatformEntityQuery().entities(for: ["youtube", "not-a-platform"])
        #expect(entities.map(\.id) == ["youtube"])
        #expect(entities.first?.supportsSearch == true)
    }

    @Test("Filter preset identifiers remain stable for saved shortcuts")
    func stableFilterPresetIdentifiers() {
        #expect(FilterPresetIntentValue.minimal.rawValue == "minimal")
        #expect(FilterPresetIntentValue.balanced.rawValue == "balanced")
        #expect(FilterPresetIntentValue.distractionFree.rawValue == "distractionFree")
    }

    #if canImport(UIKit)
    @Test("Quick actions reject injected platform identifiers")
    @MainActor
    func quickActionValidation() {
        #expect(QuietQuickActionManager.route(for: "platform:youtube") == .platform("youtube"))
        #expect(QuietQuickActionManager.route(for: "platform:youtube/../../bad") == nil)
        #expect(QuietQuickActionManager.route(for: "unknown") == nil)
    }
    #endif
}

