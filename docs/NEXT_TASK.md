# Next Task

## Current Phase
Phase 24 — Music provider checks (partial). Spotify's Premium card is fixed (QF-017). Next: the YouTube Music Premium card's "No thanks" (QF-YTM-002).

## Task ID
QF-YTM-002

## Objective
Capture the YouTube Music "Go premium with your music tastes" card's markup and decide whether a shipped rule should dismiss its "No thanks" button. Use the same method as QF-SPOTIFY-002: a temporary, uncommitted probe, then a fixture from the captured markup that fails before any change.

## Relevant Files
`QuietFeed/Filtering/rules.json` (youtube_music `hide_open_app_prompt` click and hide rules), `QuietFeed/Filtering/FilterEngine.js` (click rules, `needsDocumentScope`), `Tests/js/` (new fixture file), `QuietFeed/Web/WebModel.swift` (temporary probe only, to be reverted). Docs: `docs/KNOWN_ISSUES.md`, `docs/PLATFORM_ENHANCEMENTS.md`.

## Required Changes
1. Open YouTube Music on the simulator, start playback, and open the now-playing screen where the card appears. Probe the card's ancestors and its "No thanks" button.
2. Decide whether the card is a promo to hide, or an open-app prompt the shipped click rule should press. Only the open-app prompt is in scope for `hide_open_app_prompt`. Record the decision and the reason.
3. If a change is justified, add a fixture from the captured markup (fails before, passes after), change the narrowest rule, rebuild, and recheck in the simulator.
4. Revert the probe before committing.

## Acceptance Criteria
The decision is recorded with the captured markup. Any rule change has a fixture that fails before and passes after. The JS suite passes. No probe code is committed.

## Required Tests
`cd Tests/js && npm test`. Build-for-testing if Swift changes. Simulator recheck is manual.

## Known Constraints
Simulator results are not device results. Do not commit any probe. Do not change Spotify's rules or the YouTube Music search route. Keep playback and filter behavior unchanged otherwise.

## Previous Task Results
- QF-SPOTIFY-002 (2026-12-05, commit pending): the Spotify "Come back to Premium" card is hidden. A debug probe captured its markup. The rule's text pattern now accepts the "Spotify logo" prefix; a fixture from the captured markup fails before and passes after. JS suite 40/40. Simulator recheck passed.
- QF-SPOTIFY-001 (2026-12-05, `6f7c8c1`): Spotify load and play without sign-in passed.
- QF-YTM-001 (2026-12-05, `e909a2b`): YouTube Music checked; search route enabled.
- QF-SEARCH-004 (2026-12-05, `3e321c7`): search history verified in the running app.
- QF-SEARCH-003 (2026-12-05, `0ec96b7`): bounded local history with a Settings clear control.
- QF-SEARCH-002 (2026-12-05, `4512b28`): in-browser search route check.
- QF-016 (2026-12-05, `b520e8a`): accessibility XXL layout fixes on Home and the tab bar.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- YouTube Music: no previous control in the mini-player; the Premium card's "No thanks" is not dismissed (this task).
- Spotify search: the route opens without applying the query; disabled.
- Search suggestions: no in-app platform search field exists. Adding one is a design decision.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-YTM-002 (this task), QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-YTM-002 as above.
