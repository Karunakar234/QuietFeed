# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A built; 005B to 005E partial; 005F audited; 005G audited with 005G.1 built. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005H — Queue, lyrics, and music library

## Objective
Audit the music queue, lyrics, and music library against the 005H list. Build only what a verified source supports: the page's own queue and lyrics stay on the provider's player; the music library entries use only items QuietFeed already stores.

## Relevant Files
`QuietFeed/Screens/UniversalLibraryScreen.swift` (library sections and counts), `QuietFeed/Models/SavedLibrary.swift` (stored items, `MediaType`), `QuietFeed/Web/WebModel.swift` (provider page script), `QuietFeed/Screens/PlatformScreen.swift` (Now Playing sheet).

## Required Changes
1. Audit each 005H item and record its status: queue (current song, upcoming tracks, reorder, remove, shuffle, repeat), lyrics (timed or untimed, text size, playing and lyrics selector), and library (liked music, playlists, albums, artists, podcasts, recently played, saved collections, offline or imported media).
2. Queue and lyrics: do not build from provider text or undocumented APIs. Leave them on the provider's player, and say so in the report.
3. Music library: show only counts from stored items (Watch Later, collections, platform items already in the Universal Library). Liked music, albums, artists, and podcasts are provider data; leave them out unless a verified route exists.
4. Screenshots of any new library section under `artifacts/screenshots/obsidian-glass/native-media-v2/`.

## Acceptance Criteria
Audit recorded for every item. Only real counts shown. No queue or lyrics content fabricated. Build and tests pass.

## Required Tests
Build-for-testing. Tests for any new count helper. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not scrape provider lyrics or queue data. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005G.1 (2026-12-06, uncommitted, built): album under the artist in Now Playing; transient, not saved. JS 58 of 58; Swift YouTubeMusicNowPlayingTests 7 of 7. Simulator verified with a track that has an album.
- QF-NATIVE-005G (`351bcf6`, audit): mini player and Now Playing verified.
- QF-NATIVE-005F (`8a2861c`, audit): YouTube Music home probed; no new style rule.
- QF-NATIVE-005E (`363fd0e`, partial): search recent-searches label; audit.
- QF-NATIVE-005D (`37c1de9`, partial): video mini player controls on tap.
- QF-NATIVE-005C (`6c92c83`, partial): feed spacing in adapter v3.
- QF-NATIVE-005B (`e2f6631`, partial): active-profile card and verified actions.
- QF-NATIVE-005A (`4efe396`): QuietFeed brand row removed.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- QF-HEADER-008: the provider's menu, search, and Sign in row show under the capsule on YouTube Music when signed out.
- Native shuffle, repeat, favorite, queue, and audio route for Now Playing: no verified source.
- Phase 28 sub-tasks 005I and 005J (see ROADMAP).
- YouTube categories and provider library routes need verification (see 005E).
- The "Delete weekly insight data?" and "Delete everything…?" dialogs may hide Cancel; not checked.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005H (this task), 005I–005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005H as above.
