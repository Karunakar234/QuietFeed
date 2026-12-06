# Next Task

## Current Phase
Phase 24 — Music provider checks (partial). YouTube Music checked (QF-YTM-001); Spotify checked with one open gap (QF-SPOTIFY-001 / QF-017).

## Task ID
QF-SPOTIFY-002

## Objective
Fix the Spotify home "Come back to Premium" card (QF-017), which the shipped rules do not hide. First capture its real markup, then write a selector and a fixture that uses that markup.

## Relevant Files
`QuietFeed/Filtering/rules.json` (spotify `hide_upsells` rules), `QuietFeed/Filtering/FilterEngine.js` (`scan`, `needsDocumentScope`), `Tests/js/` (new fixture file), `QuietFeed/Web/WebModel.swift` (script injection, only for a temporary probe). Docs: `docs/KNOWN_ISSUES.md` (QF-017), `docs/PLATFORM_ENHANCEMENTS.md`.

## Required Changes
1. Capture the card's DOM ancestors and attributes. Options: Safari Web Inspector on the simulator (Develop menu, if available), or a temporary, uncommitted debug probe that posts the card's outerHTML to the existing `stillfeed` message handler. Do not commit the probe.
2. Choose the narrowest selector that matches the card by its structure and Close button, and confirm it does not match the Spotify player or other dialogs.
3. Add a fixture in `Tests/js` that uses the captured markup. It must fail on the current rules and pass after the change.
4. Rebuild, relaunch, and recheck the card in the simulator. Update QF-017 with the result.

## Acceptance Criteria
The card is hidden in the simulator. The fixture passes and fails before the change. The JS suite passes, and no other Spotify element is hidden in the fixture page.

## Required Tests
`cd Tests/js && npm test`. Build-for-testing. Simulator recheck is manual.

## Known Constraints
Simulator results are not device results. Do not commit any debug probe. Do not change the Spotify search route or other rules. Keep the filter's click and dialog behavior unchanged.

## Previous Task Results
- QF-SPOTIFY-001 (2026-12-05, commit pending docs): Spotify loads; playback starts without sign-in; audio-only minimize shows "Mini-player unavailable" (intended). The "Come back to Premium" card is not hidden (QF-017). A text-pattern-only change was tried, found ineffective on the page, and reverted, leaving no net code change.
- QF-YTM-001 (2026-12-05, `e909a2b`): YouTube Music checked; search route enabled.
- QF-SEARCH-004 (2026-12-05, `3e321c7`): search history verified in the running app.
- QF-SEARCH-003 (2026-12-05, `0ec96b7`): bounded local history with a Settings clear control.
- QF-SEARCH-002 (2026-12-05, `4512b28`): in-browser check; Spotify's search route stayed disabled.
- QF-016 (2026-12-05, `b520e8a`): accessibility XXL layout fixes on Home and the tab bar.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- QF-017: Spotify "Come back to Premium" card not hidden (this task).
- YouTube Music: no previous control in the mini-player; the Premium card's "No thanks" is not dismissed (promo, outside the open-app rule).
- Spotify search: the route opens without applying the query; disabled.
- Search suggestions: no in-app platform search field exists. Adding one is a design decision.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-SPOTIFY-002 (this task), QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-SPOTIFY-002 as above.
