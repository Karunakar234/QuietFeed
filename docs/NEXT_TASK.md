# Next Task

## Current Phase
Phase 23 — Universal Platform Search: DONE for the enabled routes (YouTube, Prime Video), with history verified in the simulator. Next in dependency order: YouTube Music (Phase 24).

## Task ID
QF-YTM-001

## Objective
Verify YouTube Music in the simulator's in-app browser: page loads, search works through the existing route, the "open in app" prompt is dismissed by the shipped rule, and the mini-player controls appear during playback. Record what works, and fix only defects that reproduce.

## Relevant Files
`QuietFeed/Filtering/rules.json` (youtube_music rules), `QuietFeed/Filtering/FilterEngine.js` (click rules), `QuietFeed/Web/WebModel.swift` (`TrackButtons`, track-control script), `QuietFeed/Screens/PlatformScreen.swift`, `QuietFeed/Web/PlatformCapabilities.swift` (`PlatformSearchRoute`: YouTube Music is currently disabled). Docs: `docs/PLATFORM_ENHANCEMENTS.md`, `docs/KNOWN_ISSUES.md`.

## Required Changes
1. Open YouTube Music in the simulator and record the result of: initial load, the open-app prompt, and a search typed in the page.
2. Start a track if one is available without signing in. Record whether the mini-player shows and whether previous, next, and play-pause act on the page.
3. Do not enable YouTube Music search in `PlatformSearchRoute` unless a route is confirmed to apply the query, the same standard used for Spotify.
4. Fix only reproduced defects. Keep the filter behavior and the sign-in path unchanged.

## Acceptance Criteria
Each check is recorded as passed, failed, or not reachable without sign-in. Any fix has a focused regression test. Build-for-testing and the existing focused suites pass.

## Required Tests
Build-for-testing, `PlatformSearchRouteTests`, `PlatformCapabilitiesTests`, and the JavaScript fixtures (`cd Tests/js && npm test`) if `FilterEngine.js` changes. Simulator results are manual.

## Known Constraints
Simulator results are not device results. Do not bypass sign-in or subscription walls. Do not alter sessions, authentication, or filters beyond reproduced defects.

## Previous Task Results
- QF-SEARCH-004 (2026-12-05, commit pending docs): search history verified in the running app. YouTube and Prime Video each stored one entry, the disabled Spotify route stored nothing, and Settings clear emptied the keys.
- QF-SEARCH-003 (2026-12-05, `0ec96b7`): bounded local history with a Settings clear control. 21/21 focused tests pass.
- QF-SEARCH-002 (2026-12-05, `4512b28`): in-browser check. YouTube and Prime Video showed results; Spotify's query was not applied, so it was disabled.
- QF-016 (2026-12-05, `b520e8a`): accessibility XXL layout fixes on Home and the tab bar.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-HEALTH-002 and QF-HEALTH-001 (2026-12-05, `47e4bd7`, `6b2537f`): health report persisted across launches.
- QF-015 partial (2026-12-05, `d099065`): sign-in failure classification.
- QF-013 (2026-12-05, `122db3a`): scoped scans, 39/39 JavaScript fixtures.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice and the device-interaction tool offered only simulators. No trace exists.

## Found But Not Yet Fixed
- Spotify search (disabled): the route opens without applying the query.
- Search suggestions: no in-app platform search field exists. Adding one is a design decision.
- The first `xcrun simctl openurl` timed out while the debugger was attached, and a retry succeeded. Not investigated.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-YTM-001 (this task), QF-SPOTIFY-001, QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-YTM-001 as above.
