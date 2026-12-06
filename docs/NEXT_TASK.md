# Next Task

## Current Phase
Phase 26 — Native Platform Experience (QF-NATIVE-UI-001). 001D is partial: the mini player and Now Playing are built and unit-tested, but they don't appear on the simulator because track metadata maps to nil (QF-021).

## Task ID
QF-021

## Objective
Find which gate in `WebModel.mediaMetadata(from:currentURL:)` returns nil for a YouTube Music watch page, then fix it so `PlayerSession.nowPlaying` receives the track. Then verify the mini player and Now Playing on the simulator.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`mediaMetadata(from:currentURL:)`, the progress path around `playbackStatus`), `QuietFeed/Models/WatchLater.swift` (`WatchLaterLinkValidator`), the shared watch-later validator it calls, `QuietFeed/Screens/PlatformScreen.swift` (progress handler feeding `session.receiveNowPlaying`), `QuietFeedTests/ReliabilityAndPrivacyTests.swift` (`YouTubeMusicNowPlayingTests`). Docs: `docs/KNOWN_ISSUES.md` (QF-021).

## Required Changes
1. Add one temporary DEBUG print that shows, for a music watch page, the current URL, the page URL from the metadata, the validator result for each, and their canonical keys. Run it with a short, reliable sequence (open YouTube Music, start one track, then read the console once). Revert it before committing.
2. Fix only the failing gate. If the validator rejects `music.youtube.com` watch links, fix it in the shared validator with a unit test. Do not loosen validation for other platforms.
3. Add a focused test for the fixed case.
4. Re-run the simulator check: the mini player shows artwork, title, artist, the progress line, and controls; tapping it opens Now Playing; playback continues.

## Acceptance Criteria
The mini player appears while a YouTube Music track plays and disappears on close. Previous appears only if the page defines it. Opening Now Playing does not interrupt playback. Validation for other platforms is unchanged. Build and focused tests pass.

## Required Tests
Focused Swift tests for the validator fix and `YouTubeMusicNowPlayingTests`. Build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Device-channel and shell-hook instability interrupted earlier probe runs, so keep each run short. Do not commit probes. Do not claim background audio or Control Center behaviour.

## Previous Task Results
- QF-NATIVE-UI-001D (2026-12-05, commit pending docs): `NowPlayingInfo` in `PlayerSession` (ephemeral, scoped, cleared on close or platform switch); `YouTubeMusicMiniPlayer` and `YouTubeMusicNowPlayingSheet` in `PlatformScreen`. 5 unit tests pass. Simulator: track plays, but the bar doesn't appear (QF-021).
- Reference-match pass (2026-12-05, `3dcb1ff`): native bottom capsule for YouTube and YouTube Music; YouTube adapter v2.
- QF-NATIVE-UI-001C (2026-12-05, `87e8531`): YouTube Music home adapter v1.
- QF-NATIVE-UI-001B2 (2026-12-05, `2d2bf28`): watch-page player container.
- QF-NATIVE-UI-001B (2026-12-05, `e234167`): YouTube feed adapter v1.
- QF-NATIVE-UI-001A (2026-12-05, `abb54f8`): header search control and sheet.
- QF-010 (2026-12-05, `39d89c9`): seven streaming providers checked logged out.

## Found But Not Yet Fixed
- QF-021: mini player never receives track metadata (this task).
- YouTube Music header title truncates to "YouTube…" beside the account control.
- Playback controls and search on the adapted YouTube pages are not verified.
- Reference images for QF-NATIVE-UI-001: the pass matched the bottom navigation and chips; feed content (channel avatars, durations) is provider content and is not rebuilt natively.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-021 (this task), QF-NATIVE-UI-001E (search and native navigation integration), QF-NATIVE-UI-001F (performance, accessibility, and regression validation). Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-021 as above.
