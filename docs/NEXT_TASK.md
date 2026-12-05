# Next Task

## Current Phase
Phase 23 — Universal Platform Search (partial).

## Task ID
QF-SEARCH-002

## Objective
Confirm in a real in-app browser session that the Spotify and Prime Video search routes render results, and that the existing search deep link opens them. Only routes confirmed this way stay enabled; a route that fails is disabled in `PlatformSearchRoute`.

## Relevant Files
`QuietFeed/Web/PlatformCapabilities.swift` (`PlatformSearchRoute`), `QuietFeed/App/RootView.swift` (`.platformSearch` routing), `QuietFeed/App/AppIntents.swift` (`SearchPlatformIntent`). Docs: `docs/PLATFORM_CAPABILITIES.md`, `docs/FEATURE_MATRIX.md`, `docs/TEST_STATUS.md`.

## Required Changes
1. On the iPhone 18 Pro simulator, open Spotify and Prime Video through the app's search deep link (`quietfeed://search/<platform>/<query>` or the Shortcuts search action). Capture screenshots showing whether results render, or whether a sign-in wall appears.
2. Record the result per platform. Disable any route whose page shows a sign-in wall or no results, and keep the rest.
3. If a route is disabled, update `PlatformSearchRoute` and its tests; `supportsSearch` and the intent description must match.

## Acceptance Criteria
Each enabled route shows results or a clear search page in the embedded browser. Each disabled route is documented with the observed reason. Build and the search-route tests pass after any change.

## Required Tests
`PlatformSearchRouteTests`, `NativeIntegrationTests`, and `WidgetSystemTests`, plus build-for-testing. Simulator results are manual and must be recorded as manual.

## Known Constraints
Simulator results are not device results. Do not infer results from server-side fetches. Do not bypass sign-in or subscription walls. Preserve sessions, authentication, filters, playback, and routing.

## Previous Task Results
- QF-016 (2026-12-05, commit pending): Home title on its own line, icon-only tab bar, and stacked resume buttons at accessibility XXL. Verified on the simulator; default size unchanged.
- Phase 23 partial (2026-12-05, `f1c3079`): consolidated search routes into `PlatformSearchRoute`. Spotify and Prime Video enabled, YouTube kept. Route checks were server-side only (25/25 focused tests passed).
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-HEALTH-002 and QF-HEALTH-001 (2026-12-05, `47e4bd7`, `6b2537f`): health report persisted across launches.
- QF-015 partial (2026-12-05, `d099065`): sign-in failure classification.
- QF-013 (2026-12-05, `122db3a`): scoped scans, 39/39 JavaScript fixtures.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice and the device-interaction tool offered only simulators. No trace exists.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
Search history and Home or widget search entry points (after QF-SEARCH-002), QF-YTM-001, QF-SPOTIFY-001, QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-SEARCH-002 as above.
