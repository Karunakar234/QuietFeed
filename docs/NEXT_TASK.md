# Next Task

## Current Phase
Phase 27 and 28 (partial), Phase 29 (ad handling, partial). Platform header: QF-HEADER-009 built (native overflow panel, provider ⋮ kept).

## Task ID
QF-HEADER-010 — Verify provider settings routes so the provider ⋮ icon can be removed

## Objective
Find verified routes for the overflow items that are not offered yet (provider settings, manage account, playback, quality, language and region, open in official app). Offer each one only when its route is verified on the simulator. Remove the provider ⋮ icon on YouTube Music only when every provider-only item has a native equivalent, and restore it automatically otherwise.

## Relevant Files
`QuietFeed/Web/PlatformCapabilities.swift` (`PlatformOverflowRules.isOffered`), `QuietFeed/Theme/Primitives.swift` (`WebTopBar` entries, `PlatformOverflowPanel`), `QuietFeed/Web/WebModel.swift` (adapter, route helpers). Docs: `docs/modules/BROWSER.md` (overflow table).

## Required Changes
1. Open the provider's ⋮ menu on YouTube Music (signed out) and record the item titles and whether each one opens a page in the same session. Record route paths only, never account data or full URLs in logs.
2. For each verified item, add a route in `PlatformOverflowRules` and a panel entry that opens it in the existing session. Keep unverified items hidden.
3. Only if every provider-only item is natively available, hide the provider ⋮ icon in the YouTube Music style adapter. Otherwise keep it.
4. Simulator screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
Every new route verified on the simulator and tested in `PlatformOverflowRulesTests`. Provider ⋮ kept unless all provider-only items are native. Build and JS suite pass.

## Required Tests
`PlatformOverflowRulesTests` (RunSomeTests). `npm test` in `Tests/js` if the adapter changes. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. The simulator is signed out; signed-in-only items need a device check. Do not read cookies, tokens, or account names. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-HEADER-009 (2026-12-06, uncommitted, built): native Obsidian Glass overflow panel with QuietFeed and page sections; verified-route rules; provider ⋮ kept. Simulator: panel renders in both sections; Refresh Page runs and dismisses. 4 Swift tests pass.
- QF-HEADER-008 (`8a40f6b`, partial): provider search hidden on the YouTube Music home.
- QF-NATIVE-005J (`9ddfb41`): full validation pass (Swift 200 of 201 plus 1 skipped; JS 70 of 70). Performance on device still pending.
- QF-NATIVE-005I.1 (`74a0f5d`, partial): landscape checked; fullscreen not checked.
- QF-AD-001 (`cad9e5c`): skip-button mode, sanitized diagnostics, platform audit.

## Found But Not Yet Fixed
- QF-AD-002 (device logs and QF-024 decision) and QF-AUTH-001 (signed-in indicator log) need your device.
- Report an Issue, Browser Sessions, and Share in the new panel: not opened on the simulator.
- Fullscreen hiding of platform bars: not checked (needs a playing video).
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks, QF-AD-002, QF-AUTH-001.

## Not Yet Started (in dependency order)
QF-HEADER-010 (this task), QF-AD-002 (blocked), QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-010 as above.
