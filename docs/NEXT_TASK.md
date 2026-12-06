# Next Task

## Current Phase
Phase 26 — Native Platform Experience (QF-NATIVE-UI-001). 001A (platform header search) is done and simulator-verified. Next: 001B, YouTube feed and player styling.

## Task ID
QF-NATIVE-UI-001B

## Objective
Style the YouTube feed and player to match Obsidian Glass: rounded thumbnail cards, consistent content padding, category chips, and a rounded player container that keeps the original aspect ratio. Use scoped CSS and a lightweight, event-driven script. Preserve login, dialogs, playback controls, and filters.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (script injection and the existing `FilterEngine` boot), `QuietFeed/Filtering/FilterEngine.js` (existing YouTube rules; do not duplicate), `QuietFeed/Web/PlatformCapabilities.swift`, `QuietFeed/Screens/PlatformScreen.swift`, `Tests/js/`. Docs: `docs/DESIGN_SYSTEM.md`, `docs/COMPONENT_REGISTRY.md`, `docs/PLATFORM_ENHANCEMENTS.md`.

## Required Changes
1. Add a versioned, YouTube-only styling adapter as a separate script, scoped to `youtube.com` feed and watch pages. Do not inject it on login or consent pages.
2. Style only: card corners, thumbnail presentation, content padding, category chip shape, and the player container. Do not hide playback or account controls.
3. Use a single style element that is updated, not repeatedly injected. No polling or continuous DOM scans.
4. Add JavaScript fixtures for scoping: the style applies on feed and watch routes and is absent on sign-in routes.
5. Capture simulator screenshots of the YouTube feed and a video before and after, under `artifacts/screenshots/obsidian-glass/native-platforms/`.

## Acceptance Criteria
The feed and player look closer to the Obsidian Glass references, with no loss of controls. Login and consent pages are unchanged. JS fixtures pass. The Swift build passes. Before/after screenshots are saved.

## Required Tests
`cd Tests/js && npm test`. Build-for-testing. Simulator checks are manual.

## Known Constraints
No reference images were attached to QF-NATIVE-UI-001, so fidelity is measured against the existing Obsidian Glass screenshots only and is unverified. Do not extract streams, bypass DRM, or hide required provider controls. Keep the style adapter versioned and removable.

## Previous Task Results
- QF-NATIVE-UI-001A (2026-12-05, commit pending): platform header search control and `PlatformSearchSheet`. Simulator-verified: the icon shows on YouTube, the sheet opens, and "quiet feed" runs in the current session. 12/12 focused tests pass. Screenshots saved in `artifacts/screenshots/obsidian-glass/native-platforms/`.
- QF-010 (2026-12-05, `39d89c9`): seven streaming providers checked logged out; Hulu promo modal logged (QF-020).
- QF-IG-001 (2026-12-05, `28039b3`): Instagram logged-out landing loads; feed rules unverified without sign-in.
- QF-019 (2026-12-05, `8082e3f`): Spotify ad report; device `[QF-AD]` capture still needed.
- QF-SPOTIFY-002 (2026-12-05, `d71c4ae`): Spotify Premium home card hidden.
- QF-YTM-001 (2026-12-05, `e909a2b`): YouTube Music checked; search route enabled.
- QF-SEARCH-004 (2026-12-05, `3e321c7`): search history verified in the running app.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- QF-018: YouTube Music Premium "No thanks" card, not reproduced.
- QF-019: Spotify audio ads reported on a user device; needs a device capture.
- QF-020: Hulu bundle promo modal not hidden.
- YouTube Music: no previous control in the mini-player.
- Spotify search route disabled (query not applied).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-UI-001B (this task), 001C (YouTube Music home), 001D (music mini player and Now Playing), 001E (search and native navigation integration), 001F (performance, accessibility, and regression validation). Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-UI-001B as above.
