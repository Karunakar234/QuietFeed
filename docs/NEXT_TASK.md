# Next Task

## Current Phase
Phase 27 — Platform Header (QF-NATIVE-HEADER-003, partial). The brand row, platform switcher, glass account panel, and inline search bar are in.

## Task ID
QF-HEADER-005

## Objective
Close two header gaps: confirm the account panel's Sign Out path on the simulator, and stop the YouTube Music header title from truncating to "YouTube…".

## Relevant Files
`QuietFeed/Theme/Primitives.swift` (`WebTopBar.titleLabel`, `PlatformAccountPanel`), `QuietFeed/Screens/PlatformScreen.swift` (`browserTopBar`, `PlatformSearchBar`). Docs: `docs/KNOWN_ISSUES.md`, `docs/ROADMAP.md` (Phase 27).

## Required Changes
1. Open the account panel on YouTube and tap Sign Out…. Confirm it opens the account screen and that the confirmation names the provider logout and is distinct from removing the local QuietFeed account. Record what the simulator shows. Do not sign in and do not read cookies or tokens.
2. On YouTube Music, check the header title. If it truncates, shorten the layout so the full name fits at default size. Keep the `ViewThatFits` behavior at accessibility sizes.
3. Simulator screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
Sign Out path observed and recorded honestly. "YouTube Music" fits at default size. No change to sessions, cookies, or sign-in. Build passes.

## Required Tests
Build-for-testing. `PlatformAccountSummaryTests` and `PlatformSwitcherTests` still pass. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not reach into the provider's page. Obsidian Glass is the only appearance. Do not infer signed-in status from a saved account.

## Previous Task Results
- QF-NATIVE-HEADER-003 (2026-12-06, uncommitted, partial): inline glass search bar replaces the sheet. Submit runs "lofi music" through the existing route on YouTube. Landscape header checked. 5 Swift tests pass.
- QF-NATIVE-HEADER-004 (2026-12-06, `d0e0206`, partial): glass account panel restyled to the reference. Local label and "Account status unknown" only.
- QF-HEADER-004 (2026-12-06, `de49c0b`): brand row and platform switcher.
- QF-021 (2026-12-06, `1cba66f`): YouTube Music track metadata from the Media Session.

## Found But Not Yet Fixed
- Signed-in state, name, masked email, Manage Account, Profile, Re-authenticate, and Open in Official App need a verified provider signal and URLs. Decision needed from the user (see final report).
- The provider's own header rows (search and chips) still show under the capsule on YouTube. Hiding them needs adapter work checked per page.
- Search does not yet show local-library results or suggestions.
- Scroll-hiding of the header, haptics beyond the search toggle, and a Reduce Motion check for the new bar are not built.
- Capsule icons grow past the bar at accessibility XXXL (`WebTopBar`, pre-existing).
- Signed-out and collapsed-header screenshots not captured.
- Expanded Now Playing sheet not checked on the simulator.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-HEADER-005 (this task), then the remaining QF-NATIVE-HEADER-003 items above, QF-NATIVE-UI-001E, QF-NATIVE-UI-001F. Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-005 as above.
