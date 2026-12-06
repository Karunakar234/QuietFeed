# Next Task

## Current Phase
Phase 27 — Platform Header (QF-NATIVE-HEADER-003, partial). Read-only provider sign-in status is in for YouTube Music (signed-out only). Signed-in indicators are not verified.

## Task ID
QF-HEADER-008

## Objective
On YouTube Music with the signed-out page, hide the provider's own duplicate header rows (menu, search, Sign in) that show under the QuietFeed capsule, without touching playback, filters, search, or sign-in.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`youTubeMusicStyleSource`, style adapter version), `QuietFeed/Filtering/FilterEngine.js` (chrome hiding), `Tests/js/youtube-music-style-adapter.test.js`. Docs: `docs/DESIGN_SYSTEM.md`, `docs/COMPONENT_REGISTRY.md`.

## Required Changes
1. Capture the signed-out header markup on the simulator with a temporary probe (counts and element names only). Remove the probe before commit.
2. Hide only the elements that duplicate QuietFeed's header: the provider's top bar with its menu, search, and Sign in. Keep the page content, chips, and the sign-in link itself reachable, because sign-in must stay usable.
3. Bump the adapter version and add a fixture test for the new rule.
4. Simulator check: no double header, page content unobstructed, Sign in still tappable (verify the element stays in the hierarchy).

## Acceptance Criteria
One header visible on YouTube Music. Sign in remains reachable. Playback and filters unchanged. JavaScript fixtures and build pass.

## Required Tests
`npm test` (Tests/js) for the adapter and a build. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not hide authentication challenges, required provider controls, or essential navigation. Preserve a way to reach the original provider interface. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-HEADER-007 (2026-12-06, uncommitted): Shrink hidden on YouTube Music (default option; QF-022 resolved). Build and `PlatformHeaderMenuRulesTests` pass. Simulator verified on both platforms.
- QF-HEADER-006 (`a0b404e`): Shrink and expanded Now Playing checked on YouTube Music.
- QF-HEADER-005 (`ae76d26`): Sign Out confirmation is now an alert with Cancel.
- Header capsule (`54330d7`): Search and Shrink in the page actions menu; "YouTube Music" fits.
- QF-NATIVE-HEADER-003 (`6768f2e`): read-only provider sign-in status (YouTube Music signed-out verified).

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a signed-in device log: a debug build's `AUTH-STATUS youtube_music` line.
- Manage Account, Profile, and Open in Official App need verified provider URLs.
- Capsule icons grow past the bar at accessibility XXXL (`WebTopBar`, pre-existing).
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-HEADER-008 (this task), QF-AUTH-001 (blocked on device log), QF-NATIVE-UI-001E, QF-NATIVE-UI-001F, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-008 as above.
