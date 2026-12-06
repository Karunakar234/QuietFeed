# Next Task

## Current Phase
Phase 24 — Music provider checks. YouTube Music checked in the simulator (QF-YTM-001). Next in dependency order: Spotify.

## Task ID
QF-SPOTIFY-001

## Objective
Check Spotify's web player in the simulator's in-app browser: page load, the Premium prompts and their dismissal, the account-tier message if shown, and track controls once a track plays without signing in. Fix only reproduced defects. The Spotify search route stays disabled unless a route applies the query.

## Relevant Files
`QuietFeed/Filtering/rules.json` (spotify rules), `QuietFeed/Filtering/FilterEngine.js` (spotify click and text rules), `QuietFeed/Web/WebModel.swift` (`TrackButtons`), `QuietFeed/Web/PlatformCapabilities.swift` (`PlatformSearchRoute`). Docs: `docs/PLATFORM_ENHANCEMENTS.md`, `docs/KNOWN_ISSUES.md`.

## Required Changes
1. Open Spotify (`quietfeed://platform/spotify`) and record load, any Premium or app prompts, and whether each is dismissed by the shipped rules.
2. Try a play action without signing in. Record whether playback is offered, and if not, the page's own message.
3. Check whether the Spotify click rule presses a button it should not. Record the button text from the hierarchy.
4. Fix a dialog-selector problem only if it reproduces; add a fixture for it in `Tests/js`.

## Acceptance Criteria
Each check is recorded as passed, failed, or not reachable without sign-in. Any fix has a JavaScript fixture and the existing tests still pass.

## Required Tests
`cd Tests/js && npm test` if `FilterEngine.js` or `rules.json` change. Build-for-testing and `PlatformSearchRouteTests` if Swift changes.

## Known Constraints
Simulator results are not device results. Do not bypass sign-in, subscription, or account-tier limits. Preserve filters, sessions, and playback.

## Previous Task Results
- QF-YTM-001 (2026-12-05, commit pending): YouTube Music load, in-page search, deep-link search, mini-player, next, and pause passed in the simulator. The YouTube Music search route is now enabled and applies the query. Not verified: previous control (not in the mini-player), the Premium card's "No thanks" (not dismissed; a promo, not the open-app prompt), sign-in, and device audio.
- QF-SEARCH-004 (2026-12-05, `3e321c7`): search history verified in the running app.
- QF-SEARCH-003 (2026-12-05, `0ec96b7`): bounded local history with a Settings clear control.
- QF-SEARCH-002 (2026-12-05, `4512b28`): in-browser check. Spotify's query was not applied, so its route stayed disabled.
- QF-016 (2026-12-05, `b520e8a`): accessibility XXL layout fixes on Home and the tab bar.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice and the device-interaction tool offered only simulators. No trace exists.

## Found But Not Yet Fixed
- YouTube Music: no previous control in the mini-player; Premium card "No thanks" not dismissed (promo; out of the open-app prompt rule's scope).
- Spotify search: the route opens without applying the query; disabled.
- Search suggestions: no in-app platform search field exists. Adding one is a design decision.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-SPOTIFY-001 (this task), QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-SPOTIFY-001 as above.
