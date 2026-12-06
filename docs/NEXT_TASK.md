# Next Task

## Current Phase
Phase 27 — Platform Header (QF-NATIVE-HEADER-003, partial). The brand row and platform switcher are in (QF-HEADER-004).

## Task ID
QF-HEADER-005

## Objective
Close two header gaps found while checking the account panel and the YouTube Music header: exercise the account panel's Sign Out confirmation on the simulator, and stop the YouTube Music header title from truncating to "YouTube…".

## Relevant Files
`QuietFeed/Theme/Primitives.swift` (`WebTopBar.titleLabel`, `PlatformAccountPanel`), `QuietFeed/Screens/PlatformScreen.swift` (`browserTopBar`), the existing account screen (Sign Out confirmation). Docs: `docs/KNOWN_ISSUES.md`, `docs/ROADMAP.md` (Phase 27).

## Required Changes
1. Open the account panel on YouTube and Sign Out. Confirm the confirmation names the provider logout and is distinct from removing the local QuietFeed account. Record what the simulator shows. Do not sign in or extract any cookie or token.
2. On YouTube Music, check the header title. If it truncates, shorten the layout (for example, drop the account initial's width first) so the full name fits at default size. Keep `ViewThatFits` behavior at accessibility sizes.
3. Simulator screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
Sign Out confirmation observed on the simulator and recorded honestly. "YouTube Music" fits at default size. No behavior change to sessions, cookies, or sign-in. Build passes.

## Required Tests
Build-for-testing. Existing focused suites for `PlatformAccountSummary` still pass. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not reach into the provider's page. Obsidian Glass is the only appearance. Do not infer signed-in status from a saved account.

## Previous Task Results
- QF-NATIVE-HEADER-004 (2026-12-06, uncommitted, partial): glass account panel restyled to the reference (Account title, local label, "Account status unknown", Switch Account, Open in Safari, Sign Out… with subtitle, Cancel). No provider name, email, or signed-in state, because QuietFeed has no verified signal. Manage Account, Profile, and Re-authenticate not built (no verified provider URLs). Simulator-verified on YouTube at default size.
- QF-HEADER-004 (2026-12-06, uncommitted): brand row above the capsule with BrandMark, "QuietFeed", and an "N Platforms" switcher. Accessibility XXXL keeps "QuietFeed" unclipped. 2 Swift tests pass. Switcher opened on the simulator; a platform switch was not exercised.
- QF-021 (2026-12-06, `1cba66f`): YouTube Music track metadata from the Media Session.
- QF-NATIVE-HEADER-003 (2026-12-06, `24316ff`): header account avatar and native account panel.

## Found But Not Yet Fixed
- The provider's own header rows (YouTube and YouTube Music search and chips area) still show under the QuietFeed capsule. Hiding them needs the adapter to be extended and checked per page.
- Reference gap: signed-in state, display name, masked email, and profile actions need a verified provider signal and URLs, which need a decision before building.
- Capsule icons grow past the bar at accessibility XXXL (`WebTopBar`, pre-existing).
- QF-NATIVE-HEADER-003 not built: signed-in status (needs a verified signal), profile and re-authenticate (no verified provider URLs), expanding search bar, header hiding on scroll, haptics, landscape, website header removal, visual fidelity measurement against references.
- Expanded Now Playing sheet not checked on the simulator.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-HEADER-005 (this task), then the remaining QF-NATIVE-HEADER-003 items, QF-NATIVE-UI-001E, QF-NATIVE-UI-001F. Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-005 as above.
