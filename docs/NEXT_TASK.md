# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A built; 005B to 005E partial; 005F, 005G, and 005H audited; 005G.1 built. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005H.1 — Music library section from stored items

## Objective
Add a compact music section to the library that shows real counts from QuietFeed's own stores: recently played, saved collections, Watch Later, and imported offline audio. Provider library lists stay out until a route is verified.

## Relevant Files
`QuietFeed/Screens/UniversalLibraryScreen.swift` (`SavedLibraryScreen`, `LibraryQuickAccessSection`, `LibraryPlatformSection`), `QuietFeed/Models/OfflineAudioLibrary.swift` (`tracks`), `QuietFeed/Models/SavedLibrary.swift` (`PlaybackHistoryItem`, collections), `QuietFeed/Screens/StubScreens.swift` (offline audio screen, reached from Settings).

## Required Changes
1. A "Music" section in the library listing: Recently Played (history items whose platform is YouTube Music), Saved Collections (count), Watch Later (count of YouTube Music items), and Imported Audio (count from OfflineAudioLibrary). Show each row only when its count is above zero, and label counts with real numbers.
2. Each row opens the existing destination (for example, the offline audio screen, the collection list). Do not create duplicate stores.
3. Pure count helper with Swift tests: counts filter by platform and ignore items from other platforms.
4. Simulator screenshots under `artifacts/screenshots/obsidian-glass/native-media-v2/`.

## Acceptance Criteria
Only real counts. No provider lists. Existing library sections unchanged. Tests and build pass.

## Required Tests
Swift tests for the count helper. Build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. The simulator has no imported audio or YouTube Music history unless the user creates it. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005H (2026-12-06, uncommitted, audit only): no queue or lyrics source; library sources identified (history, collections, Watch Later, imported audio); provider library lists left out.
- QF-NATIVE-005G.1 (`7c4400a`): album under the artist in Now Playing; transient.
- QF-NATIVE-005G (`351bcf6`, audit): mini player and Now Playing verified.
- QF-NATIVE-005F (`8a2861c`, audit): YouTube Music home probed; no new style rule.
- QF-NATIVE-005E (`363fd0e`, partial): search recent-searches label.
- QF-NATIVE-005D (`37c1de9`, partial): video mini player controls on tap.
- QF-NATIVE-005C (`6c92c83`, partial): feed spacing in adapter v3.
- QF-NATIVE-005B (`e2f6631`, partial): active-profile card and verified actions.
- QF-NATIVE-005A (`4efe396`): QuietFeed brand row removed.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- QF-HEADER-008: the provider's menu, search, and Sign in row show under the capsule on YouTube Music when signed out.
- Native shuffle, repeat, favorite, queue, and audio route for Now Playing: no verified source.
- Lyrics and queue: no native source; provider player only.
- Phase 28 sub-tasks 005I and 005J (see ROADMAP).
- YouTube categories and provider library routes need verification (see 005E).
- The "Delete weekly insight data?" and "Delete everything…?" dialogs may hide Cancel; not checked.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005H.1 (this task), 005I–005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005H.1 as above.
