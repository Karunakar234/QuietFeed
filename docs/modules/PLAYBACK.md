# Playback

## QF-PRIME-STALL-011 — playback bridge isolation

Added Prime Debug launch argument `-QFPrimeNoPlaybackBridge` to omit native playbackStatus injection, including metadata DOM reads and five-second progress messages. Filter engine, play hook, Skip detection, network configuration and account store remain unchanged. Use a fresh app launch, compare separately from the network-rule argument. During isolation native playback state/history/progress can be incomplete; this is not a production mode. Other providers and Release unchanged. No native compile or device validation performed.


## QF-PRIME-STALL-010 — suspension callback safeguards

Prime does not support app-initiated PiP. Its presentation-stop callback now leaves playback to the provider instead of scheduling the generic delayed pause of every video. Park and unpark cancel any pending Prime PiP close task; explicit park/shutdown suspension is retained. The observed foreground stall preceded park, so this is a defensive lifecycle change, not a confirmed fix. Other providers unchanged. Build/tests deferred.


**Purpose:** Coordinate WebKit playback state, progress, presentation, recovery, and history without duplicate audio.

**Implementation:** `PlayerSession.swift` owns the active session; `MediaPlaybackEngine.swift` defines generation-checked `PlaybackStateMachine`, presentations, capabilities, persistence policy, and mini-player geometry. `WebModel` emits validated media events; `PlaybackHistoryItem` persists optional metadata/progress; `PlaybackDiagnostics.swift` stores sanitized outcomes.

**Flow:** bridge event → generation validation → playback snapshot → throttled persistence → Home/library/widget snapshot. Presentation changes reuse the same WebView.

**Dependencies/interfaces:** `PlatformPlaybackCapabilities`, `PlatformCapabilities`, `PlatformScreen`, library models, app lifecycle.

**Limits:** PiP, background audio, seeking, metadata, remote controls, AirPlay, and interruptions depend on provider/WebKit and are physically UNVERIFIED. No protected-stream extraction.

**Tests:** `MediaPlaybackEngineTests`, playback/history cases in `ReliabilityAndPrivacyTests`; device flow required for real media.

**Pending:** capability matrix, interruption/PiP/device verification, Instruments profiling.
