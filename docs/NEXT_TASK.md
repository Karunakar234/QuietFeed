# Next Task

## Current Phase
Phase 22 — Platform Health Center (partial; see [ROADMAP](ROADMAP.md))

## Task ID
QF-HEALTH-003

## Objective
Verify the Health sheet on the iPhone 18 Pro simulator: open a platform, open the diagnostics sheet, and check the Health section for layout, Obsidian Glass consistency, and Dynamic Type. Close Phase 22 only if the check passes. This is a manual simulator check, not a device check.

## Relevant Files
`QuietFeed/Screens/PlatformScreen.swift` (`healthReport`, `PlaybackDiagnosticsSheet`), `QuietFeed/Web/PlaybackDiagnostics.swift` (`PlatformHealthReport`, `PlatformHealthLedger`), `QuietFeed/Theme/ObsidianGlass.swift` (only if a glass treatment exists for lists or sheets). Docs: `docs/FEATURE_MATRIX.md`, `docs/ROADMAP.md`.

## Required Changes
1. Run the app on the iPhone 18 Pro simulator. Open a platform, open the diagnostics sheet, and capture a screenshot with the Health section visible.
2. Check at default and accessibility Dynamic Type sizes that row titles and values wrap without truncation.
3. Compare the sheet's appearance with Obsidian Glass. The sheet is a standard `List` and has not been reviewed against the glass styling. Change only what the audit shows is inconsistent, and keep the privacy copy and share behavior.
4. Record the screenshots' location and results in the docs.

## Acceptance Criteria
The Health section is readable at default and accessibility sizes. No row is truncated. Any styling change matches existing Obsidian Glass usage. Either Phase 22 closes with this manual check recorded, or the remaining issues are listed.

## Required Tests
Re-run `PlatformHealthLedgerTests` and `PlatformHealthReportTests` after any code change, plus build-for-testing. The simulator check is manual and must be recorded as manual.

## Known Constraints
No new WebView creation to read health. No polling. Do not alter sessions, authentication, filters, playback, or stored data.

## Previous Task Results
- QF-HEALTH-002 partial (2026-12-05, `6b2537f` base): sanitized 12-event per-platform ledger across launches, labelled "in an earlier launch." 28/28 focused tests passed. The relaunch path is covered by unit tests on an isolated defaults suite, not by an actual relaunch.
- QF-HEALTH-001 partial (2026-12-05, `6b2537f`): pure `PlatformHealthReport` in the platform diagnostics sheet.
- QF-015 partial (2026-12-05, `d099065`): sign-in failure classification, 13/13 focused tests.
- QF-013 (2026-12-05, `122db3a`): scoped scans, 39/39 JavaScript fixtures; the committed engine fails the two query-count tests.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device build and launch succeeded, but `xctrace` failed twice (`XRAugmentationManager` assertion) and the device-interaction tool offered only simulators. No trace exists. Measure with Xcode Product > Profile on the phone.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-SEARCH-001 (needs a manual route check per provider first), QF-YTM-001, QF-SPOTIFY-001, QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HEALTH-003 as above, then QF-SEARCH-001.
