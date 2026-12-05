# Next Task

## Current Phase
Phase 22 — Platform Health Center is DONE for the diagnostics sheet (simulator-verified). Next actionable: Universal Platform Search.

## Task ID
QF-SEARCH-001

## Objective
Extend the existing typed search route (`SearchPlatformIntent`, `PlatformEntity.supportsSearch`, `QuietFeedDeepLink.platformSearch`) to every registry platform whose search route is verified. Disable search for the rest.

## Relevant Files
`QuietFeed/App/AppIntents.swift`, `QuietFeed/App/NativeIntegrations.swift`, `QuietFeed/Web/WebModel.swift` (`load`, start URL handling), `QuietFeed/Models/` (only if search history needs a SwiftData model), `docs/PLATFORM_ENHANCEMENTS.md`, `docs/PLATFORM_CAPABILITIES.md`.

## Required Changes
1. For each of the 11 registry platforms, verify the provider's search URL with a live browser check before enabling it. Record the exact route and the verification date. Do not infer routes from other providers.
2. Validate and percent-encode the query (`IntentValidation.search` already trims input). Reject empty or overlong queries.
3. Route through the existing platform session path so the existing browser session is reused.
4. Add local search history only if it can reuse an existing store. Make no new network calls.

## Acceptance Criteria
Only platforms with a verified route show search. Unverified platforms report search as unavailable. Existing YouTube search behavior is unchanged. No WebView is created outside `PlayerSession`.

## Required Tests
Focused Swift tests for route construction, query encoding, and the `supportsSearch` set. Build-for-testing. Live route checks are manual and must be recorded as manual.

## Known Constraints
Use only provider-supported public search pages. Do not change authentication, cookies, or filters. Live routes change over time, so record the verification date.

## Previous Task Results
- QF-HEALTH-003 (2026-12-05, `47e4bd7` base; styling and inline-title commit follows): simulator check passed. Relaunch shows earlier-launch history. Obsidian Glass backdrop applied to the sheet. Readable at accessibility XXL after switching to an inline title. Recorded in TEST_STATUS and CHANGELOG. Device verification still open.
- QF-HEALTH-002 partial (2026-12-05, `47e4bd7`): persisted 12-event per-platform ledger.
- QF-HEALTH-001 partial (2026-12-05, `6b2537f`): pure health report.
- QF-015 partial (2026-12-05, `d099065`): sign-in failure classification, 13/13 focused tests.
- QF-013 (2026-12-05, `122db3a`): scoped scans, 39/39 JavaScript fixtures.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device build and launch worked, but `xctrace` failed twice and the device-interaction tool offered only simulators. No trace exists. Measure with Xcode Product > Profile on the phone.

## Found But Not Yet Fixed
- QF-016: Home and tab-bar labels break mid-word at accessibility XXL (simulator, 2026-12-05). Outside this task; schedule after QF-SEARCH-001 or sooner if requested.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-YTM-001, QF-SPOTIFY-001, QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-SEARCH-001 as above, then QF-016.
