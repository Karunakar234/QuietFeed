# Next Task

## Current Phase
Phase 22 — Universal Platform Search (new; see [ROADMAP](ROADMAP.md) once registered)

## Task ID
QF-SEARCH-001

## Objective
Extend the existing typed search route (`SearchPlatformIntent`, `PlatformEntity.supportsSearch`, `QuietFeedDeepLink.platformSearch`) to every registry platform whose search route is verified, and disable search for the rest.

## Relevant Files
`QuietFeed/App/AppIntents.swift`, `QuietFeed/App/NativeIntegrations.swift`, `QuietFeed/Web/WebModel.swift` (`load`, start URL handling), `QuietFeed/Models/`(search history if a SwiftData model is needed), `docs/PLATFORM_ENHANCEMENTS.md`, `docs/PLATFORM_CAPABILITIES.md`.

## Required Changes
1. For each of the 11 registry platforms, verify the provider's search URL with a live browser check before enabling it. Record the exact route and the date verified. Do not infer routes from other providers.
2. Validate and percent-encode the query (`IntentValidation.search` already trims input); reject empty or overlong queries.
3. Route through the existing platform session path so the existing browser session is reused.
4. Add local search history only if it can reuse an existing store; no new network calls.

## Acceptance Criteria
Only platforms with a verified route show search; unverified platforms report search as unavailable. Existing YouTube search behavior is unchanged. No new WebView instances are created outside `PlayerSession`.

## Required Tests
Focused Swift tests for route construction, query encoding, and the `supportsSearch` set; build-for-testing. Live route checks are manual and must be recorded as manual.

## Known Constraints
Use only provider-supported public search pages. Do not alter authentication, cookies, or filters. Live routes change over time; record the verification date.

## Previous Task Results
- QF-013 (2026-12-05, `122db3a`): scoped filter scans. 39/39 JavaScript fixtures; the committed engine fails the two query-count tests.
- QF-015 partial (2026-12-05): sign-in failure classification. 13/13 focused Swift tests. DRM, unsupported-playback, buffering, and unavailable-media classes remain open pending observed signals.
- QF-YT-PERF-002 (2026-12-05, `0782566`): build and launch succeeded on Karunakar's iPhone, but `xctrace` failed twice (`XRAugmentationManager` assertion) and the device-interaction tool offered only simulators. No trace exists. Measure with Xcode Product > Profile on the phone; no performance result is claimed.
- QF-PLAT-002: corrected the capability sheet's PiP claim (YouTube only), with a regression test.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Next Recommended Task
QF-HEALTH-001: Platform Health Center dashboard built on existing `PlaybackDiagnostics` and `PlatformCapabilities`, with passive observations only.
