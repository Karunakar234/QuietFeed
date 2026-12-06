# Next Task

## Current Phase
Phase 27 — Platform Header (QF-NATIVE-HEADER-003, partial). The YouTube Music mini player now shows on the simulator (QF-021 resolved).

## Task ID
QF-HEADER-004

## Objective
Add the QuietFeed brand to the platform header: the existing QuietFeed logo and name in a compact row above the glass capsule, and a platform switcher that opens the available platforms. Treat YouTube and YouTube Music as integrated QuietFeed modules. Keep the capsule compact and do not add vertical space beyond the brand row's height.

## Relevant Files
`QuietFeed/Theme/Primitives.swift` (`WebTopBar`, `PlatformAccountPanel` pattern for popovers), `QuietFeed/Screens/PlatformScreen.swift` (header placement in `browserTopBar`), `QuietFeed/Theme/PreviewSupport.swift`, `QuietFeed/Assets.xcassets` (look for an existing QuietFeed logo before adding one), `QuietFeed/Filtering/rules.json` (platform list). Docs: `docs/DESIGN_SYSTEM.md`, `docs/COMPONENT_REGISTRY.md`.

## Required Changes
1. Find the existing QuietFeed logo in `Assets.xcassets` or the app icon. Use it, and do not draw a new mark.
2. Add a compact brand row above `WebTopBar` on the platform screen: logo, "QuietFeed", and a "N Platforms" control that opens the registered platforms, using the existing platform list.
3. Keep the row's height small, adapt it to Dynamic Type, and keep it out of the way when the header is collapsed or fullscreen.
4. Verify on the simulator: header layout, the switcher opening, and no overlap with the page. Capture screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
QuietFeed branding is visible on the platform screen, the switcher lists the registered platforms, and the page is not covered. No new WebView reloads. Build and focused tests pass.

## Required Tests
Build-for-testing. A focused test that the switcher lists the registered platforms. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not reach into the provider's page to change its header. Keep Obsidian Glass as the only appearance.

## Previous Task Results
- QF-021 (2026-12-06, commit pending docs): YouTube Music track metadata. The page's document title stays "YouTube Music" while a track plays, so the title was rejected. The playback script now reads the Media Session on music.youtube.com only. 54 JS tests pass; the mini player shows on the simulator. Previous and next now use the track-skip symbols.
- QF-NATIVE-HEADER-003 (2026-12-06, `24316ff`): header account avatar and a native account panel with the local label and "Account status unknown". Screenshots saved.
- QF-NATIVE-UI-001D (2026-12-05, `57f336b`): mini player and Now Playing (mini player verified after QF-021; expanded sheet not yet checked).
- Reference-match pass (2026-12-05, `3dcb1ff`): native bottom capsule.
- QF-NATIVE-UI-001C / 001B2 / 001B / 001A (`87e8531`, `2d2bf28`, `e234167`, `abb54f8`).
- QF-010 (2026-12-05, `39d89c9`): streaming providers checked logged out.

## Found But Not Yet Fixed
- QF-NATIVE-HEADER-003 not built: signed-in status (needs a verified signal), profile and re-authenticate (no verified provider URLs), expanding search bar, header hiding on scroll, haptics, landscape, website header removal, visual fidelity to the references (not measured). These follow QF-HEADER-004.
- Expanded Now Playing sheet not checked on the simulator; queue, lyrics, favorites, and audio route not built.
- The account panel's "Sign Out…" confirmation was not exercised.
- YouTube Music header title truncates to "YouTube…".
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-HEADER-004 (this task), then the remaining QF-NATIVE-HEADER-003 items, QF-NATIVE-UI-001E, QF-NATIVE-UI-001F. Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-004 as above.
