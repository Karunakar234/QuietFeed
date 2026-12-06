# Next Task

## Current Phase
Phase 23 — Universal Platform Search (partial). Enabled and confirmed in-browser: YouTube, Prime Video. History stored locally; no UI suggestions yet.

## Task ID
QF-SEARCH-004

## Objective
Check the search-history behavior in the running app on the iPhone 18 Pro simulator: run a YouTube and a Prime Video search through the deep link, confirm the history is written once per successful search, and confirm "Clear Search History" in Settings removes it. Record the result as a manual check.

## Relevant Files
`QuietFeed/Web/PlatformCapabilities.swift` (`PlatformSearchHistory`), `QuietFeed/App/RootView.swift` (`.platformSearch` recording), `QuietFeed/Screens/StubScreens.swift` (Settings clear control). Docs: `docs/FEATURE_MATRIX.md`, `docs/TEST_STATUS.md`.

## Required Changes
1. Run the app on the simulator. Open each enabled search with `xcrun simctl openurl <udid> "quietfeed://search/<platform>?q=<query>"` and accept the confirmation dialog.
2. Inspect the stored value with the app's UserDefaults through a test or debugger, not by reading the app container by hand. Confirm one entry per query, most recent first.
3. Open Settings > Storage and Cache, tap Clear Search History, confirm, and verify the stored value is gone.
4. Record each step and any issue.

## Acceptance Criteria
Each successful search adds one entry. A disabled route adds nothing. Clearing removes all entries. Nothing beyond query text and time is stored.

## Required Tests
Build-for-testing and `PlatformSearchHistoryTests`, `PlatformSearchRouteTests`, `NativeIntegrationTests`, and `WidgetSystemTests`. The simulator check is manual.

## Known Constraints
Do not alter sessions, authentication, filters, or playback. Do not add a new search entry point without a design decision.

## Previous Task Results
- QF-SEARCH-003 (2026-12-05, commit pending): bounded local history (10 per platform, no URLs), recorded after the search route opens, with a Settings clear control. 21/21 focused tests pass. The running app was not checked.
- QF-SEARCH-002 (2026-12-05, `4512b28`): in-browser check. YouTube and Prime Video showed results; Spotify's query was not applied, so it was disabled.
- QF-016 (2026-12-05, `b520e8a`): accessibility XXL layout fixes on Home and the tab bar.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-HEALTH-002 and QF-HEALTH-001 (2026-12-05, `47e4bd7`, `6b2537f`): health report persisted across launches.
- QF-015 partial (2026-12-05, `d099065`): sign-in failure classification.
- QF-013 (2026-12-05, `122db3a`): scoped scans, 39/39 JavaScript fixtures.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice and the device-interaction tool offered only simulators. No trace exists.

## Found But Not Yet Fixed
- Spotify search (disabled): the route opens without applying the query. Re-enable only after a route that applies the query is confirmed in-browser.
- Search suggestions: no in-app platform search field exists. Adding one is a design decision.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-YTM-001, QF-SPOTIFY-001, QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-SEARCH-004 as above.
