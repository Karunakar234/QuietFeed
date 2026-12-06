# Next Task

## Current Phase
Phase 25 — Streaming provider checks. All seven logged-out checks are recorded. One observed gap: the Hulu bundle promo modal (QF-020).

## Task ID
QF-HULU-001

## Objective
Capture the Hulu bundle promo modal's markup with a temporary, uncommitted probe, decide whether it is an advertisement the shipped Hulu rule should hide, and only then add a selector with a fixture built from the captured markup.

## Relevant Files
`QuietFeed/Filtering/rules.json` (hulu `block_ad_banners`), `QuietFeed/Filtering/FilterEngine.js`, `Tests/js/` (new fixture file), `QuietFeed/Web/WebModel.swift` (temporary probe only, to be reverted). Docs: `docs/KNOWN_ISSUES.md` (QF-020), `docs/PLATFORM_ENHANCEMENTS.md`.

## Required Changes
1. Open Hulu on the simulator, logged out, and wait for the modal. Probe the modal's ancestors, close control, and any "Advertisement" or "Sponsored" label.
2. Decide whether the modal is an advertisement or an upsell. The shipped rule's scope is "clearly labeled advertising banners," so hide the modal only if its markup carries an ad label.
3. If a change is justified, add a fixture from the captured markup (fails before, passes after), change the narrowest rule, then recheck in the simulator.
4. Revert the probe before committing. Record the decision and its reason either way.

## Acceptance Criteria
The decision is recorded with the captured markup. Any rule change has a fixture that fails before and passes after. The JS suite passes. No probe code is committed.

## Required Tests
`cd Tests/js && npm test`. Build-for-testing if Swift changes. Simulator recheck is manual.

## Known Constraints
Simulator results are not device results. Do not sign in or bypass login. Do not commit probes. Do not hide content that isn't clearly an advertisement.

## Previous Task Results
- QF-010 (2026-12-05, commit pending docs): seven streaming providers checked logged out. Netflix, Prime Video, Disney+, Paramount+, and Peacock load with no login wall. HBO Max shows a legal "Agree" dialog, which is intended and not auto-accepted. Hulu shows a bundle promo modal the rule doesn't match (QF-020).
- QF-IG-001 (2026-12-05, `28039b3`): Instagram logged-out landing loads; feed rules not reachable without signing in.
- QF-019 (2026-12-05, `8082e3f`): Spotify ad report; no ad reproduced logged out; a device `[QF-AD]` capture is still needed.
- QF-YTM-002 (2026-12-05, `050c134`): YouTube Music Premium card not reproduced (QF-018).
- QF-SPOTIFY-002 (2026-12-05, `d71c4ae`): Spotify Premium home card hidden after the text pattern accepted its "Spotify logo" prefix.
- QF-SPOTIFY-001 (2026-12-05, `6f7c8c1`): Spotify load and play without sign-in passed.
- QF-YTM-001 (2026-12-05, `e909a2b`): YouTube Music checked; search route enabled.
- QF-SEARCH-004 (2026-12-05, `3e321c7`): search history verified in the running app.
- QF-SEARCH-003 (2026-12-05, `0ec96b7`): bounded local history with a Settings clear control.
- QF-SEARCH-002 (2026-12-05, `4512b28`): in-browser search route check.
- QF-016 (2026-12-05, `b520e8a`): accessibility XXL layout fixes.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- QF-020: Hulu bundle promo modal not hidden (this task).
- QF-019: Spotify audio ads reported on a user device; needs a device `[QF-AD]` capture.
- QF-018: YouTube Music Premium "No thanks" card, not reproduced.
- YouTube Music: no previous control in the mini-player.
- Spotify search: the route opens without applying the query; disabled.
- Search suggestions: no in-app platform search field exists. Adding one is a design decision.
- HBO Max: legal "Agree" dialog requires the person's own choice (intended; not a defect).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-HULU-001 (this task), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HULU-001 as above.
