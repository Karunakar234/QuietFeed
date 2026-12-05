# Next Task

## Current Phase
Phase 23 — Universal Platform Search (partial). Enabled and confirmed in-browser: YouTube, Prime Video.

## Task ID
QF-SEARCH-003

## Objective
Add local, bounded search history for platform searches, and let the user clear it. Store only the query text the user typed, with a timestamp, in the existing UserDefaults pattern. No new network calls.

## Relevant Files
`QuietFeed/Web/PlatformCapabilities.swift` (`PlatformSearchRoute`), `QuietFeed/App/RootView.swift` (`.platformSearch` routing), `QuietFeed/App/AppIntents.swift` (`SearchPlatformIntent`), `QuietFeed/Screens/HomeScreen.swift` (the entry point), `QuietFeed/Screens/StubScreens.swift` (Settings, for "Clear search history"). Docs: `docs/PLATFORM_CAPABILITIES.md`, `docs/FEATURE_MATRIX.md`, `docs/PRIVACY` notes in `docs/SECURITY.md` if present.

## Required Changes
1. Add a bounded per-platform history (for example, 10 queries, most recent first). Follow `PlatformHealthLedger`'s UserDefaults pattern. Do not add a parallel service.
2. Record a query only when the search route opens successfully.
3. Offer the platform's recent queries as suggestions where the search entry point already exists. Do not add a new entry point without a design decision.
4. Add "Clear search history" in Settings.
5. Validate stored values with the same rules as `PlatformSearchRoute` before reuse.

## Acceptance Criteria
History stays bounded and per platform. Clearing removes all stored queries. Queries are not stored for disabled platforms. Stored data contains no URLs.

## Required Tests
Focused Swift tests for bounding, per-platform separation, clearing, validation of stored values, and rejection of disabled platforms. Build-for-testing plus `PlatformSearchRouteTests`, `NativeIntegrationTests`, and `WidgetSystemTests`.

## Known Constraints
Keep the Obsidian Glass appearance. Do not alter authentication, sessions, filters, or playback. Do not store anything beyond the query text and a timestamp.

## Previous Task Results
- QF-SEARCH-002 (2026-12-05, commit pending): in-browser check in the simulator. YouTube applied the query and showed results; Prime Video showed results; Spotify opened an empty search screen without applying the query, so it was disabled. 16/16 focused tests pass.
- QF-016 (2026-12-05, `b520e8a`): accessibility XXL layout fixes on Home and the tab bar. Verified in the simulator; default layout unchanged.
- Phase 23 partial (2026-12-05, `f1c3079`): consolidated search routes into `PlatformSearchRoute`.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator.
- QF-HEALTH-002 and QF-HEALTH-001 (2026-12-05, `47e4bd7`, `6b2537f`): health report persisted across launches.
- QF-015 partial (2026-12-05, `d099065`): sign-in failure classification.
- QF-013 (2026-12-05, `122db3a`): scoped scans, 39/39 JavaScript fixtures.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice and the device-interaction tool offered only simulators. No trace exists.

## Found But Not Yet Fixed
- Spotify search (disabled): the route opens without applying the query. Re-enable only after a route that applies the query is found and confirmed in-browser.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-YTM-001, QF-SPOTIFY-001, QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-SEARCH-003 as above.
