# Next Task

## Current Phase
Phase 26 — Native Platform Experience (QF-NATIVE-UI-001). 001A (header search) and 001B (YouTube feed adapter v1) are done; 001B's player styling is unverified.

## Task ID
QF-NATIVE-UI-001B2

## Objective
Verify and fix the YouTube watch-page player styling. Measure the player container and video selectors on a watch page first. Keep the player's original aspect ratio and every control. Then decide whether the change is visible and keep it only if it is.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`youTubeStyleSource`, version 1), `Tests/js/youtube-style-adapter.test.js`. Docs: `docs/DESIGN_SYSTEM.md`, `docs/KNOWN_ISSUES.md`, `docs/TEST_STATUS.md`.

## Required Changes
1. Measure the watch-page selectors with a temporary, uncommitted DEBUG probe (count the player container, the `video` element, and the controls; check its bounding box and aspect ratio). Revert the probe before committing.
2. Update the player rule only with selectors the probe confirmed. Keep `video` aspect ratio unchanged (no `object-fit` cover).
3. Add a fixture that checks the player rule is present only on watch pages.
4. Capture watch-page screenshots before and after under `artifacts/screenshots/obsidian-glass/native-platforms/`.

## Acceptance Criteria
The player's rounded container is visible, or the selector is removed and the limitation recorded. The aspect ratio and all controls are unchanged. JS suite passes. Build-for-testing passes.

## Required Tests
`cd Tests/js && npm test`. Build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not alter playback, fullscreen, captions, or PiP behaviour. Do not commit probes.

## Previous Task Results
- QF-NATIVE-UI-001B (2026-12-05, commit pending docs): YouTube feed adapter v1. The selectors matched (4 feed cards, 22 chips, 8 card images, measured by probe). Full-bleed cards hid the rounding; 12pt side margins made the rounded cards visible. Watch-page player styling not visibly applied. 45 JS (5 new) and 7 Swift tests pass.
- QF-NATIVE-UI-001A (2026-12-05, `abb54f8`): platform header search control and `PlatformSearchSheet`. Simulator-verified on YouTube.
- QF-010 (2026-12-05, `39d89c9`): seven streaming providers checked logged out.
- QF-IG-001 (2026-12-05, `28039b3`): Instagram logged-out landing.
- QF-019 (2026-12-05, `8082e3f`): Spotify ad report; device `[QF-AD]` capture still needed.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- QF-018: YouTube Music Premium "No thanks" card, not reproduced.
- QF-019: Spotify audio ads on a user device; needs a device capture.
- QF-020: Hulu bundle promo modal not hidden.
- YouTube Music: no previous control in the mini-player.
- Reference images for QF-NATIVE-UI-001 were not attached; fidelity is unverified.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-UI-001B2 (this task), 001C (YouTube Music home), 001D (music mini player and Now Playing), 001E (search and native navigation integration), 001F (performance, accessibility, and regression validation). Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-UI-001B2 as above.
