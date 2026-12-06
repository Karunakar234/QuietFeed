# Next Task

## Current Phase
Phase 27 and 28 (partial), Phase 29 (ad handling, partial). Platform overflow: QF-HEADER-009 built; QF-HEADER-010 and QF-HEADER-011 partial. Provider Settings and Language and Region are offered for YouTube Music.

## Task ID
QF-HEADER-012 — Playback and quality routes, and the remaining provider-only items

## Objective
Find verified routes for playback settings and audio and video quality, check whether Manage Account has a route in the provider's Settings, and decide Open App. Offer each only after it works on the simulator. Remove the provider ⋮ icon only when every provider-only item is native.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`openProviderSettingsRow(labelled:)`, extend the fixed list), `QuietFeed/Web/PlatformCapabilities.swift` (`PlatformOverflowRules.isOffered`), `QuietFeed/Theme/Primitives.swift` (provider entries). Docs: `docs/modules/BROWSER.md`.

## Required Changes
1. Check the Settings sheet's "General" row (through the bridge, already allowed) for playback or quality items. Record the row titles only.
2. If a verified row exists, add it to the fixed list and offer it in the provider section, with a simulator check.
3. Manage Account: record whether the provider's Settings or Privacy & data offers an account link. Offer only a verified route.
4. Open App: record it as device-gated unless it opens the app on the simulator (it will not, so it stays hidden).
5. Screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
Every new route checked on the simulator and covered by `PlatformOverflowRulesTests`. Unverified items stay hidden. The provider ⋮ icon stays unless every provider-only item is native.

## Required Tests
`PlatformOverflowRulesTests` (RunSomeTests). Build-for-testing. Simulator checks are manual; device checks are recorded separately.

## Known Constraints
Simulator results are not device results. The simulator is signed out. Do not read link targets, cookies, tokens, or account names; do not record the location or language values shown on the page. Obsidian Glass is the only appearance; the provider's Settings sheet keeps the provider's own styling.

## Previous Task Results
- QF-HEADER-011 (uncommitted, partial): Language & location bridge; Language and Region offered for YouTube Music; simulator verified. 5 of 5 overflow tests pass.
- QF-HEADER-010 (`01f8ce9`, partial): Provider Settings offered through the bridge.
- QF-HEADER-009 (`7c1d74a`): native Obsidian Glass overflow panel; verified-route rules; provider ⋮ kept.
- QF-HEADER-008 (`8a40f6b`, partial): provider search hidden on the YouTube Music home.

## Found But Not Yet Fixed
- QF-AD-002 (device logs and QF-024 decision) and QF-AUTH-001 (signed-in log) need your device.
- Report an Issue, Browser Sessions, Share: not opened on the simulator.
- Fullscreen hiding of platform bars: not checked.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks, QF-AD-002, QF-AUTH-001.

## Not Yet Started (in dependency order)
QF-HEADER-012 (this task), QF-AD-002 (blocked), QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-012 as above.
