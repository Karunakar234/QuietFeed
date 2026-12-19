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


@Suite("CarPlay audio policy")
struct CarPlayPolicyTests {
    @Test("Privacy, onboarding and Focus block CarPlay access")
    func accessPolicy() {
        #expect(QuietFeedCarPlayPolicy.canAccess(onboarded: true, appLockEnabled: false, focusBlocks: false))
        #expect(!QuietFeedCarPlayPolicy.canAccess(onboarded: false, appLockEnabled: false, focusBlocks: false))
        #expect(!QuietFeedCarPlayPolicy.canAccess(onboarded: true, appLockEnabled: true, focusBlocks: false))
        #expect(!QuietFeedCarPlayPolicy.canAccess(onboarded: true, appLockEnabled: false, focusBlocks: true))
    }

    @Test("An existing web session excludes offline playback")
    func offlinePolicy() {
        #expect(QuietFeedCarPlayPolicy.canSelectOffline(canAccess: true, hasWebSession: false))
        #expect(!QuietFeedCarPlayPolicy.canSelectOffline(canAccess: true, hasWebSession: true))
        #expect(!QuietFeedCarPlayPolicy.canSelectOffline(canAccess: false, hasWebSession: false))
    }

    @Test("Website controls require eligible audio and a live playback state")
    func websitePolicy() {
        for id in ["youtube", "youtube_music", "spotify", "pandora", "amazon_music"] {
            let capabilities = PlatformPlaybackCapabilities.forPlatform(id)
            #expect(QuietFeedCarPlayPolicy.canShowWebsitePlayback(canAccess: true, capabilities: capabilities, phase: .playing))
            #expect(!QuietFeedCarPlayPolicy.canShowWebsitePlayback(canAccess: true, capabilities: capabilities, phase: .completed))
            #expect(!QuietFeedCarPlayPolicy.canShowWebsitePlayback(canAccess: false, capabilities: capabilities, phase: .playing))
        }
        for id in ["facebook", "instagram", "netflix", "amazon_prime", "twitch", "reddit"] {
            #expect(!QuietFeedCarPlayPolicy.canShowWebsitePlayback(canAccess: true,
                capabilities: PlatformPlaybackCapabilities.forPlatform(id), phase: .playing))
        }
        #expect(!QuietFeedCarPlayPolicy.canShowWebsitePlayback(canAccess: true, capabilities: nil, phase: .playing))
    }

    @Test("Offline next and previous never wrap or target removed tracks")
    func adjacentTrack() {
        let a = UUID(), b = UUID(), c = UUID()
        #expect(QuietFeedCarPlayPolicy.adjacentTrack(in: [a, b], current: a, offset: 1) == b)
        #expect(QuietFeedCarPlayPolicy.adjacentTrack(in: [a, b], current: b, offset: -1) == a)
        #expect(QuietFeedCarPlayPolicy.adjacentTrack(in: [a, b], current: c, offset: 1) == nil)
        #expect(QuietFeedCarPlayPolicy.adjacentTrack(in: [a, b], current: a, offset: -1) == nil)
        #expect(QuietFeedCarPlayPolicy.adjacentTrack(in: [a, b], current: b, offset: 1) == nil)
        #expect(QuietFeedCarPlayPolicy.adjacentTrack(in: [a, b], current: a, offset: 0) == nil)
    }

    @Test("Stale imported-audio selections cannot create a playback owner")
    @MainActor
    func missingTrack() {
        let library = OfflineAudioLibrary(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        let id = UUID()
        #expect(!library.playTrack(id: id))
        #expect(!library.setPlayback(true, trackID: id))
        #expect(library.playingTrackID == nil)
        #expect(!library.isPlaying)
    }
}

@Suite("CarPlay video eligibility")
struct CarPlayVideoPolicyTests {
    @Test("Default and invalid signing modes preserve audio-only behavior")
    func signingModes() {
        #expect(QuietFeedCarPlaySigningMode(configuredValue: nil) == .audio)
        #expect(QuietFeedCarPlaySigningMode(configuredValue: "unexpanded") == .audio)
        #expect(!QuietFeedCarPlaySigningMode.video.allowsAudio)
        #expect(QuietFeedCarPlaySigningMode.video.allowsVideo)
        #expect(QuietFeedCarPlaySigningMode.audioAndVideo.allowsAudio)
        #expect(QuietFeedCarPlaySigningMode.audioAndVideo.allowsVideo)
    }

    @Test("Video requires opt-in signing mode, compatible session, routed video and allowed access")
    func eligibility() {
        #expect(QuietFeedCarPlayPolicy.canShowVideo(canAccess: true, videoProfile: true,
            vehicleSupportsVideo: true, routedVideo: true, phase: .playing))
        #expect(!QuietFeedCarPlayPolicy.canShowVideo(canAccess: false, videoProfile: true,
            vehicleSupportsVideo: true, routedVideo: true, phase: .playing))
        #expect(!QuietFeedCarPlayPolicy.canShowVideo(canAccess: true, videoProfile: false,
            vehicleSupportsVideo: true, routedVideo: true, phase: .playing))
        #expect(!QuietFeedCarPlayPolicy.canShowVideo(canAccess: true, videoProfile: true,
            vehicleSupportsVideo: false, routedVideo: true, phase: .playing))
        #expect(!QuietFeedCarPlayPolicy.canShowVideo(canAccess: true, videoProfile: true,
            vehicleSupportsVideo: true, routedVideo: false, phase: .playing))
        #expect(!QuietFeedCarPlayPolicy.canShowVideo(canAccess: true, videoProfile: true,
            vehicleSupportsVideo: true, routedVideo: true, phase: .completed))
    }

    @Test("Video providers include streaming services but exclude social and music-only surfaces")
    func providers() {
        for id in ["youtube", "youtube_music", "netflix", "amazon_prime", "disney_plus", "apple_tv"] {
            #expect(QuietFeedCarPlayPolicy.supportsVideoProvider(id))
        }
        for id in ["facebook", "instagram", "reddit", "spotify", "pandora"] {
            #expect(!QuietFeedCarPlayPolicy.supportsVideoProvider(id))
        }
    }
}

@Suite("CarPlay voice audio policy")
struct CarPlayVoicePolicyTests {
    @Test("Title matching prefers an exact normalized match over a partial match")
    func exactAndPartial() {
        let a = UUID(), b = UUID()
        let tracks = [(id: a, title: "Café"), (id: b, title: "Café Morning")]
        let locale = Locale(identifier: "en_US")
        #expect(QuietFeedCarPlayPolicy.voiceMatch("  CAFE ", tracks: tracks, locale: locale) == .match(a))
        #expect(QuietFeedCarPlayPolicy.voiceMatch("morning", tracks: tracks, locale: locale) == .match(b))
    }

    @Test("Ambiguous titles and invalid commands do not choose a track")
    func failClosed() {
        let tracks = [(id: UUID(), title: "Evening One"), (id: UUID(), title: "Evening Two")]
        #expect(QuietFeedCarPlayPolicy.voiceMatch("evening", tracks: tracks) == .ambiguous)
        #expect(QuietFeedCarPlayPolicy.voiceMatch("missing", tracks: tracks) == .noMatch)
        #expect(QuietFeedCarPlayPolicy.voiceMatch("  ", tracks: tracks) == .invalid)
        #expect(QuietFeedCarPlayPolicy.voiceMatch(String(repeating: "a", count: 201), tracks: tracks) == .invalid)
        #expect(QuietFeedCarPlayPolicy.voiceMatch("same", tracks: [
            (UUID(), "Same"), (UUID(), "SAME")
        ]) == .ambiguous)
        #expect(QuietFeedCarPlayVoiceCommand.allCases.map(\.rawValue) == ["resume", "pause", "next", "previous"])
    }
}
