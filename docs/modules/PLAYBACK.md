# Playback

**Purpose:** Coordinate WebKit playback state, progress, presentation, recovery, and history without duplicate audio.

**Implementation:** `PlayerSession.swift` owns the active session; `MediaPlaybackEngine.swift` defines generation-checked `PlaybackStateMachine`, presentations, capabilities, persistence policy, and mini-player geometry. `WebModel` emits validated media events; `PlaybackHistoryItem` persists optional metadata/progress; `PlaybackDiagnostics.swift` stores sanitized outcomes.

**Flow:** bridge event → generation validation → playback snapshot → throttled persistence → Home/library/widget snapshot. Presentation changes reuse the same WebView.

**Dependencies/interfaces:** `PlatformPlaybackCapabilities`, `PlatformCapabilities`, `PlatformScreen`, library models, app lifecycle.

**Limits:** PiP, background audio, seeking, metadata, remote controls, AirPlay, and interruptions depend on provider/WebKit and are physically UNVERIFIED. No protected-stream extraction.

**Tests:** `MediaPlaybackEngineTests`, playback/history cases in `ReliabilityAndPrivacyTests`; device flow required for real media.

**Pending:** capability matrix, interruption/PiP/device verification, Instruments profiling.
