# Next Task

## Current Phase
Phase 24 — Music provider checks (partial). Open: YouTube Music Premium card (QF-018, not reproduced today). Next: Instagram (Phase 25).

## Task ID
QF-IG-001

## Objective
Check Instagram in the simulator's in-app browser: page load, whether the feed is reachable without signing in, and whether the shipped Instagram rules (Reels hiding, Explore redirect, suggested posts, single-reel lock, header and footer) behave as documented. Fix only reproduced defects, and keep essential website controls working.

## Relevant Files
`QuietFeed/Filtering/rules.json` (instagram rules), `QuietFeed/Filtering/FilterEngine.js` (redirect, scroll lock, text hide), `Tests/js/` (existing Instagram fixtures), `QuietFeed/Web/PlatformCapabilities.swift`. Docs: `docs/PLATFORM_ENHANCEMENTS.md`, `docs/KNOWN_ISSUES.md`.

## Required Changes
1. Open Instagram (`quietfeed://platform/instagram`) and record load and whether a login wall appears. Record every outcome as passed, failed, or not reachable without sign-in.
2. If the feed is reachable, check the Explore redirect and the Reels hide. Record what the page shows.
3. Do not sign in or use any account. Do not bypass login.
4. Fix only reproduced defects, each with a fixture from captured markup or an existing Instagram fixture.

## Acceptance Criteria
Each check is recorded with its outcome. Any fix has a fixture that fails before and passes after. The JS suite passes.

## Required Tests
`cd Tests/js && npm test`. Build-for-testing if Swift changes. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not sign in or bypass login. Do not commit probes. Preserve filters, sessions, and playback.

## Previous Task Results
- QF-YTM-002 (2026-12-05, commit pending docs): the YouTube Music Premium "No thanks" card was not found in the DOM across two probe windows. No rule change; logged as QF-018 (open).
- QF-SPOTIFY-002 (2026-12-05, `d71c4ae`): the Spotify Premium home card is hidden after the text pattern accepted its "Spotify logo" prefix. Fixture from captured markup; JS suite 40/40.
- QF-SPOTIFY-001 (2026-12-05, `6f7c8c1`): Spotify load and play without sign-in passed.
- QF-YTM-001 (2026-12-05, `e909a2b`): YouTube Music checked; search route enabled.
- QF-SEARCH-004 (2026-12-05, `3e321c7`): search history verified in the running app.
- QF-SEARCH-003 (2026-12-05, `0ec96b7`): bounded local history with a Settings clear control.
- QF-SEARCH-002 (2026-12-05, `4512b28`): in-browser search route check.
- QF-016 (2026-12-05, `b520e8a`): accessibility XXL layout fixes on Home and the tab bar.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- QF-019: Spotify audio ads reported on a user device. Needs a `[QF-AD]` console capture from a real ad on the user's own debug build (see KNOWN_ISSUES). Not reproducible on the simulator, logged out.
- QF-018: YouTube Music Premium "No thanks" card, not reproduced today.
- YouTube Music: no previous control in the mini-player.
- Spotify search: the route opens without applying the query; disabled.
- Search suggestions: no in-app platform search field exists. Adding one is a design decision.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-IG-001 (this task), QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-IG-001 as above.
