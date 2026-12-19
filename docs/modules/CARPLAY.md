# CarPlay audio and eligible video

## Scope

The iOS app declares a system CarPlay scene with an offline audio list and local title search. It shares the existing OfflineAudioLibrary and observes existing phone PlayerSessions. The system Now Playing template uses local track metadata and play, pause, toggle, next and previous remote commands while the connected scene owns that track. End-of-list commands decline without wrapping. Disconnect, blocking Focus, enabling App Lock or opening a website relinquishes CarPlay-owned audio and handlers. Late callbacks must still match the connection or command revision.

An eligible, already-open website audio session can offer system Now Playing through WebKit's existing media session. No website launch, feed or account browsing, media extraction or forced playback is introduced. Website audio and controls remain provider-dependent and unverified. Offline titles require completed onboarding, App Lock disabled and no blocking Focus session. The existing OS-level WebKit Now Playing behavior is unchanged.

## Video presentation (QF-CARPLAY-002)

The phone offers Apple's AirPlay route picker on a supported provider's active, recognized video page. The WebKit bridge observes whether the active video has video dimensions, allows wireless playback and has an actual wireless route. Source changes, route disconnects, page navigation and ended media expire the signal. Nothing extracts a media URL or changes a provider's restrictions.

An opt-in iOS 27 CarPlay video scene reads `CPSessionConfiguration.supportsVideoPlayback` and offers the system's video presentation for an already-routed eligible video. The flag describes session capability, not the vehicle's motion or parking state. CarPlay independently decides whether to display the video or fall back to its audio track. QuietFeed does not determine gear, speed or playback permission, override the vehicle, mirror a web view or force video to render. If a provider or receiver does not allow the route, no video row is offered. No passenger-screen-specific API or availability is assumed.

Video providers include YouTube, YouTube Music music videos and the existing streaming-video registry (Netflix, Prime Video, Disney+, Hulu, HBO Max, etc.). This is eligibility only. Provider restrictions, signed-in playback, geographic restrictions, DRM and AirPlay support still determine actual playback. Facebook/Instagram feeds stay on the phone. The existing media player and account sessions are reused.

## Hands-free imported audio (QF-CARPLAY-003)

Two background [AudioPlaybackIntent](https://developer.apple.com/documentation/appintents/audioplaybackintent) actions are defined for Shortcuts: **Play Imported CarPlay Audio** and **Control Imported CarPlay Audio**. They reuse the existing connected scene and audio library. A unique exact title match takes precedence; otherwise only a unique partial match is accepted. Empty, oversized, ambiguous or unmatched queries never start playback. Titles are not logged by these actions.

After installing an approved audio build, open Shortcuts on the iPhone while parked, add the Play Imported CarPlay Audio action, set the title to Ask Each Time, and name the shortcut (for example, "Play QuietFeed audio"). For transport, add the Control Imported CarPlay Audio action and choose Resume, Pause, Next Track or Previous Track, then name each shortcut. Invoke by name with Siri where the system permits. QuietFeed retains its existing ten automatic App Shortcuts; these new actions are intended for user-created shortcuts. Native Siri media-domain discovery and invocation from CarPlay have not been verified.

Both actions require exactly one connected CarPlay scene, the existing audio entitlement mode, completed onboarding, no App Lock or blocking Focus, and no active website session. Transport commands also require the CarPlay scene to own the current imported track. No provider website is opened, no remote catalog is queried, and no video route is started.

## Enable on an approved iPhone

1. Request the audio category at [Apple's CarPlay entitlement form](https://developer.apple.com/contact/carplay) for the QuietFeed app ID.
2. After approval, create or refresh the matching iOS provisioning profile. In Xcode select the QuietFeed target, use that provisioning profile and set Code Signing Entitlements for the iOS SDK to `Configuration/QuietFeedCarPlayAudio.entitlements`. This alternate file preserves the App Group and requests audio only. Default signing is unchanged because an unapproved entitlement could break signing.
   - For a video-only approval select `Configuration/QuietFeedCarPlayVideo.entitlements` and set the user-defined iOS build setting `QUIETFEED_CARPLAY_MODE = video`. The Info.plist value enables video browsing mode and removes audio-only library rows.
   - Apple's WWDC26 describes combined audio and video entitlements for iOS 27, while entitlement reference pages carry a restriction on combining CarPlay entitlements. If Apple explicitly approves both for the target profile/OS, use that approved entitlement file and `QUIETFEED_CARPLAY_MODE = audioAndVideo`. Do not combine unapproved entitlements. No combined signing file or default signing change ships here.
3. Build and install on a connected iPhone when builds are authorized. Open CarPlay Simulator from Xcode's Device Hub or Additional Tools for Xcode. Test on a compatible physical head unit afterward.

Apple guides: [Preparing your iOS app](https://developer.apple.com/documentation/carplay/preparing-your-ios-app-for-carplay-development), [CarPlay audio](https://developer.apple.com/documentation/carplay/audio), [CarPlay Simulator](https://developer.apple.com/documentation/carplay/testing-your-app-in-carplay-simulator).

## Verification backlog

- Native compile and signed iPhone launch, regular phone scene, iPad multi-window isolation, cold CarPlay launch without a phone scene, reconnect.
- Imported audio list/search, repeated taps, missing tracks, steering-wheel commands, audio interruptions, switching to a phone website, external audio routing, Now Playing and stale commands.
- User-created Siri shortcut discovery and title prompts, ambiguity, unavailable or multiple scenes, video-only signing, stale/unowned tracks and transport.
- App Lock, onboarding, Focus and account isolation. Disconnect must only stop audio acquired by the CarPlay scene.
- Validate websites individually. Capability matrix entries alone do not establish playable website audio.
- Verify the route picker with an actual AirPlay video receiver and vehicle. Start a permitted provider video on the phone while parked and choose the car display. Check the Current video row on the approved video build. Test system-driven video-to-audio fallback in CarPlay Simulator, then with a stationary test setup or passenger/second tester following the vehicle manufacturer's safety procedures. Verify no video appears when the system disallows it.
- Verify YouTube, YouTube Music, Netflix, Prime Video, Disney+, and each remaining streaming provider individually. Native Siri media-domain intents, provider catalog browsing, saved website items and any separately supported passenger display remain pending. See [Apple's overview](https://developer.apple.com/carplay/), [WWDC26](https://developer.apple.com/videos/play/wwdc2026/212/) and [session capability documentation](https://developer.apple.com/documentation/carplay/cpsessionconfiguration/supportsvideoplayback).

## Tests

`python3 -B Tests/static/test_carplay_configuration.py -v` verifies scene and signing plist consistency and preservation of background audio and URL routing, and the new background audio action wiring and shortcut count. `node --test Tests/js/playback-metadata.test.js` tests wireless video lifecycle and ignored stale media events. CarPlay policy cases in NativeIntegrationTests require Xcode and remain unexecuted until builds are permitted.
