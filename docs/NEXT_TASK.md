# Next Task

## Current Phase
Phase 27 and 28 (partial), Phase 29 (ad handling, partial). Platform overflow: QF-HEADER-009 built; QF-HEADER-010 partial (Provider Settings offered for YouTube Music through the provider ⋮ menu).

## Task ID
QF-HEADER-011 — Native routes for the remaining provider-only overflow items

## Objective
Verify and add routes for the provider-only items still hidden: Language and region, playback and quality settings, Manage Account, and Open in official app. Offer each only after it works on the simulator. Remove the provider ⋮ icon only when every provider-only item is native.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`clickProviderMenuItem(labelled:)`, extend the fixed label list), `QuietFeed/Web/PlatformCapabilities.swift` (`PlatformOverflowRules.isOffered`), `QuietFeed/Theme/Primitives.swift` (provider entries). Docs: `docs/modules/BROWSER.md`.

## Required Changes
1. Language and region: the provider Settings sheet has "Language & location". Verify that a bridge click opens its page, then offer "Language and Region". Keep it hidden if the click doesn't work.
2. Playback and quality: look for matching items in the Settings sheet or the provider's player menu. Offer only verified ones.
3. Manage Account and Open App: record what the provider offers. Offer Open App only if it opens the app on device; otherwise mark it device-gated.
4. Screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
Every new route checked on the simulator and covered by `PlatformOverflowRulesTests`. Unverified items stay hidden. The provider ⋮ icon stays unless every provider-only item is native.

## Required Tests
`PlatformOverflowRulesTests` (RunSomeTests). Build-for-testing. Simulator checks are manual; device checks are recorded separately.

## Known Constraints
Simulator results are not device results. The simulator is signed out. Do not read link targets, cookies, tokens, or account names. Obsidian Glass is the only appearance; the provider's Settings sheet keeps the provider's own styling.

## Previous Task Results
- QF-HEADER-010 (`7d9cda8`, partial): click bridge to the provider ⋮ Settings item; Provider Settings offered for YouTube Music; verified on the simulator.
- QF-HEADER-009 (`7c1d74a`): native Obsidian Glass overflow panel; verified-route rules; provider ⋮ kept.
- QF-HEADER-008 (`8a40f6b`, partial): provider search hidden on YouTube Music home.
- QF-NATIVE-005J (`9ddfb41`): validation pass (Swift 200 of 201 plus 1 skipped; JS 70 of 70).

## Found But Not Yet Fixed
- QF-AD-002 (device logs and QF-024 decision) and QF-AUTH-001 (signed-in log) need your device.
- Report an Issue, Browser Sessions, Share: not opened on the simulator.
- Fullscreen hiding of platform bars: not checked.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks, QF-AD-002, QF-AUTH-001.

## Not Yet Started (in dependency order)
QF-HEADER-011 (this task), QF-AD-002 (blocked), QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-011 as above.
