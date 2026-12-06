# Next Task

## Current Phase
Phase 25 — Streaming provider checks. Music checks done for YouTube Music and Spotify; Instagram checked logged-out only.

## Task ID
QF-010

## Objective
Check each streaming provider (Netflix, Prime Video, HBO Max, Disney+, Hulu, Paramount+, Peacock) in the simulator's in-app browser, logged out. Record for each: load, whether the page is a sign-in wall, whether the shipped rules' banners or chrome rules act, and whether the search route behaves as documented. Fix only reproduced defects.

## Relevant Files
`QuietFeed/Filtering/rules.json` (per-platform rules), `QuietFeed/Filtering/FilterEngine.js`, `QuietFeed/Web/PlatformCapabilities.swift` (`PlatformSearchRoute`), `Tests/js/`. Docs: `docs/PLATFORM_ENHANCEMENTS.md`, `docs/PLATFORM_CAPABILITIES.md`, `docs/KNOWN_ISSUES.md`.

## Required Changes
1. For each provider, open `quietfeed://platform/<id>` and record the outcome: loads, sign-in wall, or error.
2. Record any visible advertising banner and whether it was hidden by the shipped rule.
3. Do not sign in or bypass any subscription, login, or parental control.
4. Fix only reproduced defects, each with a fixture from captured markup.

## Acceptance Criteria
Each provider is recorded with its outcome. Any fix has a fixture that fails before and passes after. The JS suite passes.

## Required Tests
`cd Tests/js && npm test`. Build-for-testing if Swift changes. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not sign in or bypass login. Do not commit probes. Preserve filters, sessions, and playback.

## Previous Task Results
- QF-IG-001 (2026-12-05, commit pending docs): Instagram's logged-out landing loads ("Open Instagram", "Log in or sign up"). The feed, Reels, Explore, and suggested-post rules are unverified without signing in. No code change.
- QF-019 (2026-12-05, `8082e3f`): Spotify ad report. No ad reproduced in a logged-out simulator run; a real `[QF-AD]` log from a device is still needed (open).
- QF-YTM-002 (2026-12-05, `050c134`): the YouTube Music Premium card was not reproduced; logged as QF-018 (open).
- QF-SPOTIFY-002 (2026-12-05, `d71c4ae`): the Spotify Premium home card is hidden after the text pattern accepted its "Spotify logo" prefix.
- QF-SPOTIFY-001 (2026-12-05, `6f7c8c1`): Spotify load and play without sign-in passed.
- QF-YTM-001 (2026-12-05, `e909a2b`): YouTube Music checked; search route enabled.
- QF-SEARCH-004 (2026-12-05, `3e321c7`): search history verified in the running app.
- QF-SEARCH-003 (2026-12-05, `0ec96b7`): bounded local history with a Settings clear control.
- QF-SEARCH-002 (2026-12-05, `4512b28`): in-browser search route check.
- QF-016 (2026-12-05, `b520e8a`): accessibility XXL layout fixes.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- QF-019: Spotify audio ads reported on a user device. Needs a `[QF-AD]` console capture from a real ad on the user's own debug build.
- QF-018: YouTube Music Premium "No thanks" card, not reproduced.
- YouTube Music: no previous control in the mini-player.
- Spotify search: the route opens without applying the query; disabled.
- Search suggestions: no in-app platform search field exists. Adding one is a design decision.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-010 (this task), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-010 as above.
