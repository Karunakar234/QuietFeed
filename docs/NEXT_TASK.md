# Next Task

## Current Phase
Phase 27 — Platform Header (QF-NATIVE-HEADER-003, partial). Read-only provider sign-in status is in for YouTube Music (signed-out only). Signed-in indicators are not verified.

## Task ID
QF-HEADER-006

## Objective
Finish the header checks that don't need a signed-in session: Shrink to mini player from the page actions menu, and the expanded Now Playing sheet on YouTube Music.

## Relevant Files
`QuietFeed/Theme/Primitives.swift` (`WebTopBar` page actions menu), `QuietFeed/Screens/PlatformScreen.swift` (`YouTubeMusicNowPlayingSheet`, mini player). Docs: `docs/ROADMAP.md` (Phase 27), `docs/KNOWN_ISSUES.md`.

## Required Changes
1. Open YouTube Music, then Page actions → Shrink to mini player. Confirm the mini player appears and the page keeps playing or stays put. Record what the simulator shows.
2. If a track is playing, open the mini player's Now Playing. Check the expanded sheet's artwork, title, progress, and controls. Record it honestly; if nothing is playing, say so.
3. Screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
Both checks are recorded with screenshots or an honest "not checked" note. No code change unless a check finds a defect; any defect gets its own entry in KNOWN_ISSUES.

## Required Tests
Build passes if code changes. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. The simulator is logged out; do not sign in. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-HEADER-005 (2026-12-06, partial): Sign Out confirmation is now an alert with Cancel. Verified on the simulator; Cancel dismissed it, sign-out not run.
- Header capsule (2026-12-06, `54330d7`): Search and Shrink moved into the page actions menu. "YouTube Music" fits in full at 402pt.
- QF-NATIVE-HEADER-003 (2026-12-06, `6768f2e`): read-only provider sign-in status (YouTube Music signed-out verified).
- QF-NATIVE-HEADER-003 (`b5471ab`): inline glass search bar.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a signed-in device log from you: a debug build's `AUTH-STATUS youtube_music` line.
- Provider's own header (menu, search, Sign in) shows under the capsule on YouTube Music when signed out. Hiding it needs adapter work per page.
- Manage Account, Profile, and Open in Official App need verified provider URLs.
- Capsule icons grow past the bar at accessibility XXXL (`WebTopBar`, pre-existing).
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-HEADER-006 (this task), QF-AUTH-001 (blocked on device log), QF-NATIVE-UI-001E, QF-NATIVE-UI-001F, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-006 as above.
