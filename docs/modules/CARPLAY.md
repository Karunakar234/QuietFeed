# CarPlay audio (QF-CARPLAY-001)

## Scope

The iOS app declares a system CarPlay scene with an offline audio list and local title search. It shares the existing OfflineAudioLibrary and observes existing phone PlayerSessions. The system Now Playing template uses local track metadata and play, pause, toggle, next and previous remote commands while the connected scene owns that track. End-of-list commands decline without wrapping. Disconnect, blocking Focus, enabling App Lock or opening a website relinquishes CarPlay-owned audio and handlers. Late callbacks must still match the connection or command revision.

An eligible, already-open website audio session can offer system Now Playing through WebKit's existing media session. No website launch, feed or account browsing, media extraction or forced playback is introduced. Website audio and controls remain provider-dependent and unverified. Offline titles require completed onboarding, App Lock disabled and no blocking Focus session. The existing OS-level WebKit Now Playing behavior is unchanged.

## Enable on an approved iPhone

1. Request the audio category at [Apple's CarPlay entitlement form](https://developer.apple.com/contact/carplay) for the QuietFeed app ID.
2. After approval, create or refresh the matching iOS provisioning profile. In Xcode select the QuietFeed target, use that provisioning profile and set Code Signing Entitlements for the iOS SDK to `Configuration/QuietFeedCarPlayAudio.entitlements`. This alternate file preserves the App Group and requests audio only. Default signing is unchanged because an unapproved entitlement could break signing.
3. Build and install on a connected iPhone when builds are authorized. Open CarPlay Simulator from Xcode's Device Hub or Additional Tools for Xcode. Test on a compatible physical head unit afterward.

Apple guides: [Preparing your iOS app](https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development), [CarPlay audio](https://developer.apple.com/documentation/carplay/audio), [CarPlay Simulator](https://developer.apple.com/documentation/carplay/testing-your-app-in-carplay-simulator).

## Verification backlog

- Native compile and signed iPhone launch, regular phone scene, iPad multi-window isolation, cold CarPlay launch without a phone scene, reconnect.
- Imported audio list/search, repeated taps, missing tracks, steering-wheel commands, audio interruptions, switching to a phone website, external audio routing, Now Playing and stale commands.
- App Lock, onboarding, Focus and account isolation. Disconnect must only stop audio acquired by the CarPlay scene.
- Validate websites individually. Capability matrix entries alone do not establish playable website audio.
- Siri media intents, provider catalog browsing, saved website items, and native CarPlay video are separate work. iOS 27 parked video requires approved entitlement, a compatible vehicle, AirPlay-compatible media and system-enforced video availability. The audio variant does not request the video entitlement. See [Apple's overview](https://developer.apple.com/carplay/) and [WWDC26](https://developer.apple.com/videos/play/wwdc2026/212/).

## Tests

`python3 -B Tests/static/test_carplay_configuration.py -v` verifies scene and signing plist consistency and preservation of background audio and URL routing. CarPlay policy cases in NativeIntegrationTests require Xcode and remain unexecuted until builds are permitted.
