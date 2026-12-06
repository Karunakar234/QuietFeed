# Next Task

## Current Phase
Phase 27 — Platform Header (QF-NATIVE-HEADER-003, partial). The avatar and native account panel are built and simulator-verified on YouTube. Open: QF-021 (YouTube Music mini player never receives metadata).

## Task ID
QF-021

## Objective
Find which gate in `WebModel.mediaMetadata(from:currentURL:)` returns nil for a YouTube Music watch page, fix it, then verify the mini player and Now Playing on the simulator. The header work resumes after this, since the mini player sits in the same bottom area.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`mediaMetadata(from:currentURL:)`, progress path), `QuietFeed/Models/WatchLater.swift` (`WatchLaterLinkValidator`), the shared watch-later validator, `QuietFeed/Screens/PlatformScreen.swift` (progress handler feeding `session.receiveNowPlaying`), `QuietFeedTests/ReliabilityAndPrivacyTests.swift`. Docs: `docs/KNOWN_ISSUES.md` (QF-021).

## Required Changes
1. Add one temporary DEBUG print showing the current URL, the metadata page URL, each validator result, and their canonical keys on a music watch page. Keep the run short: open YouTube Music, start one track, read the console once. Revert before committing.
2. Fix only the failing gate, with a focused test. Do not loosen validation for other platforms.
3. Re-check on the simulator: the mini player appears while a track plays, shows artwork, title, artist, and progress, and Now Playing opens from it.

## Acceptance Criteria
The mini player appears while a YouTube Music track plays and disappears on close. Previous appears only if the page defines it. Validation for other platforms is unchanged. Build and focused tests pass.

## Required Tests
`YouTubeMusicNowPlayingTests`, the validator test for the fix, build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. The simulator's deep link often times out right after a rebuild; a retry works. Do not commit probes. Do not claim background audio or Control Center behaviour.

## Previous Task Results
- QF-NATIVE-HEADER-003 (2026-12-06, commit pending docs): header avatar opens a native account panel (popover, sheet on iPhone) on the Obsidian panel. Shows the local label, platform, "Account status unknown", and Switch Account, Open in Safari, Sign Out. 8 focused tests pass. Simulator screenshots in `artifacts/screenshots/obsidian-glass/platform-header/`.
- QF-NATIVE-UI-001D (2026-12-05, `57f336b`): mini player and Now Playing built and unit-tested; the bar does not appear on the simulator until QF-021.
- Reference-match pass (2026-12-05, `3dcb1ff`): native bottom capsule for YouTube and YouTube Music.
- QF-NATIVE-UI-001C (2026-12-05, `87e8531`): YouTube Music home adapter v1.
- QF-NATIVE-UI-001B2 / 001B / 001A: watch-page player, feed adapter, and header search (`2d2bf28`, `e234167`, `abb54f8`).
- QF-010 (2026-12-05, `39d89c9`): seven streaming providers checked logged out.

## Found But Not Yet Fixed
- QF-021: mini player never receives track metadata (this task).
- QF-NATIVE-HEADER-003 not built: QuietFeed wordmark row, platform switcher, signed-in status (needs a verified signal), profile and re-authenticate actions (no provider URLs verified), expanding search bar, header hiding on scroll, haptics, landscape, removing website header elements, and visual fidelity to the supplied references (not measured).
- The account panel's "Sign Out…" opens the existing account screen; its confirmation was not exercised in the simulator.
- YouTube Music header title truncates to "YouTube…".
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-021 (this task), then QF-NATIVE-HEADER-003 follow-ups (wordmark and platform switcher first), QF-NATIVE-UI-001E, QF-NATIVE-UI-001F. Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-021 as above.
