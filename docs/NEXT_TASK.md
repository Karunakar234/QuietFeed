# Next Task

## Current Phase
Phase 26 — Native Platform Experience (QF-NATIVE-UI-001). 001A (header search), 001B (YouTube feed adapter), and 001B2 (watch-page player) are done. Playback controls on the adapted YouTube pages remain unverified.

## Task ID
QF-NATIVE-UI-001C

## Objective
Style the YouTube Music home page to match Obsidian Glass: rounded artwork cards, compact typography, reduced empty space between sections, and horizontal mood chips. Use a versioned, scoped adapter on `music.youtube.com` home only. Preserve login, consent, dialogs, and playback controls.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (new `youTubeMusicStyleSource`, registered for `youtube_music` only), `Tests/js/` (new adapter fixture file). Existing `keepVisibleSource` and `releaseHiddenModalSource` must not change. Docs: `docs/DESIGN_SYSTEM.md`, `docs/COMPONENT_REGISTRY.md`, `docs/TEST_STATUS.md`.

## Required Changes
1. Measure the YouTube Music home selectors (cards, artwork, section spacing, chips) with a temporary, uncommitted DEBUG probe. Revert before committing.
2. Add a versioned adapter that styles only the confirmed selectors. Scope it to `music.youtube.com` home (`/`) and exclude login, account, and consent paths.
3. Keep artwork aspect ratio (no `object-fit` changes). Do not hide the mini player or any dialog.
4. Add fixtures for scope: home styles, login and consent do not, and no `object-fit` is set.
5. Capture before and after home screenshots under `artifacts/screenshots/obsidian-glass/native-platforms/`.

## Acceptance Criteria
The home page is visibly closer to the Obsidian Glass references, with no loss of controls. Login and consent pages are unchanged. JS suite passes. Build-for-testing passes.

## Required Tests
`cd Tests/js && npm test`. Build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Reference images were not attached, so fidelity is unverified. Do not alter playback, search, or the existing YouTube Music release and keep-visible scripts.

## Previous Task Results
- QF-NATIVE-UI-001B2 (2026-12-05, commit pending docs): the watch-page player is measured as `#player-container-id` (402x226). The rule now gives it 12pt margins and rounded corners. Aspect ratio and `object-fit` are unchanged. Simulator-verified. 46 JS tests pass.
- QF-NATIVE-UI-001B (2026-12-05, `e234167`): YouTube feed adapter v1. Cards show 12pt margins and rounded corners.
- QF-NATIVE-UI-001A (2026-12-05, `abb54f8`): platform header search control and sheet.
- QF-010 (2026-12-05, `39d89c9`): seven streaming providers checked logged out.
- QF-IG-001 (2026-12-05, `28039b3`): Instagram logged-out landing.
- QF-019 (2026-12-05, `8082e3f`): Spotify ad report; device `[QF-AD]` capture still needed.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- Playback controls on the adapted YouTube pages are not verified.
- QF-018: YouTube Music Premium "No thanks" card, not reproduced.
- QF-019: Spotify audio ads on a user device; needs a device capture.
- QF-020: Hulu bundle promo modal not hidden.
- YouTube Music: no previous control in the mini-player.
- Reference images for QF-NATIVE-UI-001 were not attached; fidelity is unverified.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-UI-001C (this task), 001D (music mini player and Now Playing), 001E (search and native navigation integration), 001F (performance, accessibility, and regression validation). Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-UI-001C as above.
