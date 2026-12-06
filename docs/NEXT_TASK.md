# Next Task

## Current Phase
Phase 26 — Native Platform Experience (QF-NATIVE-UI-001). 001A (header search), 001B (YouTube feed adapter), 001B2 (watch-page player), and 001C (YouTube Music home adapter) are done. Playback controls and search on the adapted pages are unverified.

## Task ID
QF-NATIVE-UI-001D

## Objective
Give YouTube Music a native-style music mini player above the bottom navigation, and an expanded Now Playing view. Show artwork, title, artist, previous, play/pause, next, and progress, using only the controls the active playback session supports. Drive it from the existing `PlayerSession` and `MediaPlaybackEngine`; do not create a second playback owner.

## Relevant Files
`QuietFeed/Web/PlayerSession.swift`, `QuietFeed/Web/MediaPlaybackEngine.swift` (playback owner and state), `QuietFeed/Web/WebModel.swift` (`TrackButtons`, track-control script), `QuietFeed/App/RootView.swift` (where the mini player sits), `QuietFeed/Screens/PlatformScreen.swift`. Docs: `docs/MINI_PLAYER.md` (module), `docs/PLAYBACK.md`, `docs/COMPONENT_REGISTRY.md`.

## Required Changes
1. Reuse the existing mini player and its playback state. Inspect `PlayerSession` for what title, artist, artwork, and progress it already exposes for `youtube_music`; add only the missing fields, read from the page's media session metadata.
2. Restyle the mini player with Obsidian Glass: artwork, title, artist, previous, play/pause, next, and a progress bar. Hide any control the session does not support.
3. Tapping the mini player opens an expanded Now Playing sheet with large artwork, the same controls, and elapsed and total time when available.
4. Add focused Swift tests for control availability and metadata fallback. Capture simulator screenshots of the mini player and Now Playing.

## Acceptance Criteria
The mini player shows real metadata when the session provides it and hides unsupported controls. Playback is not interrupted by opening or closing Now Playing. No second playback owner is created. Build and focused tests pass.

## Required Tests
Focused Swift tests for control availability and metadata fallback. Xcode build-for-testing. Simulator screenshots and playback checks are manual.

## Known Constraints
Simulator results are not device results. Previous track is not exposed in the current mini player, so do not show it unless the session supports it. Do not claim background audio or Control Center behaviour without device checks.

## Previous Task Results
- QF-NATIVE-UI-001C (2026-12-05, commit pending docs): YouTube Music home adapter v1. Probe measured 20 two-row cards, 11 chips, 5 shelves. Card and artwork corners are visibly rounded in the carousel. 51 JS tests pass (5 new). Screenshots saved.
- QF-NATIVE-UI-001B2 (2026-12-05, `2d2bf28`): watch-page player container with 12pt margins and rounded corners; aspect ratio unchanged.
- QF-NATIVE-UI-001B (2026-12-05, `e234167`): YouTube feed adapter v1.
- QF-NATIVE-UI-001A (2026-12-05, `abb54f8`): platform header search control and sheet.
- QF-010 (2026-12-05, `39d89c9`): seven streaming providers checked logged out.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- YouTube Music mini player has no previous control (this task checks what the session supports).
- Playback controls and search on the adapted YouTube pages are not verified.
- QF-018: YouTube Music Premium "No thanks" card, not reproduced.
- QF-019: Spotify audio ads on a user device; needs a device capture.
- QF-020: Hulu bundle promo modal not hidden.
- Reference images for QF-NATIVE-UI-001 were not attached; fidelity is unverified.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-UI-001D (this task), 001E (search and native navigation integration), 001F (performance, accessibility, and regression validation). Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-UI-001D as above.
