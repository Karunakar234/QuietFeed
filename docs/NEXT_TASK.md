# Next Task

## Current Phase
Phase 22 — Platform Health Center (partial; see [ROADMAP](ROADMAP.md))

## Task ID
QF-HEALTH-002

## Objective
Persist sanitized per-platform observations across launches, so the Health section can show the last successful operation and last sign-in failure after relaunch. Store outcome, timestamp, and counts only: no URLs, titles, or account data.

## Relevant Files
`QuietFeed/Web/PlaybackDiagnostics.swift` (`PlaybackDiagnostics`, `PlatformHealthReport`), `QuietFeed/Web/WebModel.swift` (`diagnosticsSnapshot`, `diagnostics` writes), `QuietFeed/Screens/PlatformScreen.swift` (`healthReport`, `PlaybackDiagnosticsSheet`), and the existing UserDefaults-backed settings pattern used by `PlatformSetting`. Docs: `docs/FEATURE_MATRIX.md`, `docs/KNOWN_ISSUES.md`.

## Required Changes
1. Choose the storage that matches the existing app pattern (UserDefaults for small preferences/recovery state). Do not add a parallel service: extend the existing diagnostics or settings path.
2. Persist only sanitized fields per platform: outcome raw value, timestamp, and bounded counts. Cap retention to the existing 12-event bound.
3. Restore those observations when the platform's health is first shown, and label restored entries as from a previous launch.
4. Check the Health sheet visually against Obsidian Glass styling. The current sheet uses a standard `List`; keep the existing look unless a glass treatment exists in `ObsidianGlass.swift`.

## Acceptance Criteria
Last successful operation and last sign-in failure survive relaunch. Stored data contains no URL, title, cookie, or account value. The sheet works with no open page. No WebView is created to read health.

## Required Tests
Focused Swift tests for encoding and restoring sanitized entries, the retention bound, and the privacy rule (no URL or title text in stored values). Re-run `PlatformHealthReportTests`, `PlaybackRecoveryDiagnosticsTests`, `LoadFailureSourceTests`, and `PlatformCapabilitiesTests`. Build-for-testing. A visual check on the simulator is manual and must be recorded as manual.

## Known Constraints
Passive observations only; no polling. Preserve sessions, authentication, filters, playback, and user data. The Health view must keep its current privacy-safe copy and share behavior.

## Previous Task Results
- QF-HEALTH-001 partial (2026-12-05, `d099065` base): pure `PlatformHealthReport` in the platform diagnostics sheet, with timestamped entries. 21/21 focused tests passed; the sheet is not visually verified and health is in-memory only.
- QF-015 partial (2026-12-05, `d099065`): sign-in failure classification, 13/13 focused tests.
- QF-013 (2026-12-05, `122db3a`): scoped scans, 39/39 JavaScript fixtures; the committed engine fails the two query-count tests.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device build and launch succeeded, but `xctrace` failed twice (`XRAugmentationManager` assertion) and the device-interaction tool offered only simulators. No trace exists. Measure with Xcode Product > Profile on the phone.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-SEARCH-001 (needs a manual route check per provider first), QF-YTM-001, QF-SPOTIFY-001, QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HEALTH-002 as above, then QF-SEARCH-001.
