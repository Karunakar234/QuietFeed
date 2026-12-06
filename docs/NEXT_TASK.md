# Next Task

## Current Phase
Phase 27 — Platform Header (QF-NATIVE-HEADER-003, partial). Read-only provider sign-in status is in for YouTube Music (signed-out only). Signed-in indicators are not verified.

## Task ID
QF-HEADER-007 (needs your decision first)

## Objective
Resolve QF-022: on YouTube Music, the page actions menu offers "Shrink to mini player", which always reports "Mini-player unavailable".

## Decision needed
1. **Hide** the item for `youtube_music` (recommended). QuietFeed's music mini player already covers this.
2. **Route** it to the music mini player (same action as the track in the mini player).

## Required Changes (after the decision)
1. Apply the chosen option in `WebTopBar`'s page actions menu, keyed by platform.
2. Keep the video path unchanged for YouTube and other video platforms.
3. Simulator check on YouTube Music (menu item absent or working) and on YouTube (menu item still works). Screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
No menu item on YouTube Music that always fails. YouTube's Shrink still works. Build passes.

## Required Tests
Build-for-testing. Add a small test for the menu's platform rule if the rule is extracted to a pure helper.

## Known Constraints
Simulator results are not device results. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-HEADER-006 (2026-12-06, uncommitted): Shrink from menu checked (refused with and without a track playing; QF-022 recorded). Expanded Now Playing on YouTube Music checked: artwork, title, progress, and controls shown. No code change.
- QF-HEADER-005 (`ae76d26`): Sign Out confirmation is now an alert with Cancel.
- Header capsule (`54330d7`): Search and Shrink in the page actions menu; "YouTube Music" fits.
- QF-NATIVE-HEADER-003 (`6768f2e`): read-only provider sign-in status (YouTube Music signed-out verified).

## Found But Not Yet Fixed
- QF-022: Shrink on YouTube Music (this task).
- QF-AUTH-001 (signed-in indicator) is blocked on a signed-in device log: a debug build's `AUTH-STATUS youtube_music` line.
- Provider's own header (menu, search, Sign in) shows under the capsule on YouTube Music when signed out. Hiding it needs adapter work per page.
- Manage Account, Profile, and Open in Official App need verified provider URLs.
- Capsule icons grow past the bar at accessibility XXXL (`WebTopBar`, pre-existing).
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-HEADER-007 (after your decision), QF-AUTH-001 (blocked on device log), QF-NATIVE-UI-001E, QF-NATIVE-UI-001F, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-007 once you pick hide or route.
