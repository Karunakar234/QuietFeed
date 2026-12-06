# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A built; 005B, 005C, and 005D partial. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005E — YouTube search and library

## Objective
Give the YouTube search and library entry points a native presentation using only verified provider routes and data QuietFeed already holds. Keep the typed search router, history, and the Universal Media Library.

## Relevant Files
`QuietFeed/Screens/PlatformScreen.swift` (`PlatformSearchBar`, search button), `QuietFeed/Web/PlatformCapabilities.swift` (`PlatformSearchRoute`, `PlatformSearchHistory`), `QuietFeed/Screens/UniversalLibraryScreen.swift`, `QuietFeed/Screens/SavedLibraryScreen.swift`.

## Required Changes
1. Audit the existing search bar and library screens against 005E. Record which items already exist (recent searches, clear, typed route) and which need data QuietFeed does not hold (result thumbnails, durations, channel info, category counts). Do not fabricate counts or results.
2. Implement only verified items: the search bar's recent searches section styling, and library rows that use real saved items from the Universal Media Library (for example, Watch Later and saved collections already stored in QuietFeed). Show actual counts or none.
3. Liked Videos, Playlists, History, and Your Videos are provider data: list them only as links into the provider's own library page if a verified route exists; otherwise leave them out and say so.
4. Simulator screenshots under `artifacts/screenshots/obsidian-glass/native-media-v2/`.

## Acceptance Criteria
Audit recorded. Only real counts shown. Search still runs through the typed route, and history still records. Build and tests pass.

## Required Tests
Build-for-testing. Tests for any new pure helper (for example, which library destinations are shown). Simulator checks are manual.

## Known Constraints
Simulator results are not device results. The simulator is logged out. Do not scrape provider library data or use undocumented APIs. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005D (2026-12-06, uncommitted, partial): audit recorded; mini player shows temporary play or pause, Expand, and Close on tap. Verified on the simulator: shrink, controls, and expand.
- QF-NATIVE-005C (`6c92c83`, partial): feed spacing in adapter v3.
- QF-NATIVE-005B (`e2f6631`, partial): active-profile card, verified actions, and Cancel on account confirmations.
- QF-NATIVE-005A (`4efe396`): QuietFeed brand row removed; platform switch in the title menu.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- The "Delete weekly insight data?" and "Delete everything…?" dialogs may hide Cancel the same way as the account dialogs; not checked.
- Video mini player drag and corner snapping not re-verified after 005D.
- Chips on the YouTube feed are not compacted; no measured target yet.
- Provider's own header rows under the capsule on YouTube Music when signed out (QF-HEADER-008 candidate).
- Phase 28 sub-tasks 005F through 005J (see ROADMAP). Provider catalogs need verified surfaces first.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005E (this task), 005F–005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005E as above.
