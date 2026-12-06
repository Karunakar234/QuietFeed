# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A built; 005B to 005E partial; 005F audited. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005G — Music player and mini player

## Objective
Audit the YouTube Music player against the 005G list, and tighten the music mini player that already exists: artwork, title, artist, play or pause, next track, thin cyan progress, and tap to expand. Use the provider's media session for metadata, as today.

## Relevant Files
`QuietFeed/Screens/PlatformScreen.swift` (`YouTubeMusicMiniPlayer`, `YouTubeMusicNowPlayingSheet`, `NowPlayingFormat`), `QuietFeed/Web/WebModel.swift` (`togglePlayback`, `nextTrack`, `previousTrack`, `window.__quietfeedTrack`), `QuietFeed/Web/PlayerSession.swift` (`receiveNowPlaying`), `QuietFeed/Web/MediaPlaybackEngine.swift`.

## Required Changes
1. Audit: list each 005G control and mark it native (SwiftUI), provider-only, or absent: artwork, title, artist, album, progress with elapsed and total time, shuffle, previous, play or pause, next, repeat, favorite, more, lyrics, queue, audio route. Record it in the changelog. Do not invent controls the provider does not expose.
2. Mini player: confirm it has artwork, title, artist, play or pause, next, and thin cyan progress, and sits above bottom navigation. Only adjust spacing or corner radius if a screenshot shows a defect.
3. Now Playing: confirm the sheet shows artwork, title, artist, progress with times, and only working controls. Do not add shuffle, repeat, favorite, or queue unless the provider page or media session exposes them.
4. Simulator screenshots of the mini player and Now Playing sheet under `artifacts/screenshots/obsidian-glass/native-media-v2/`.

## Acceptance Criteria
Audit recorded with each control's status. Mini player and sheet show only working controls. Playback and media-session metadata unchanged. Build passes.

## Required Tests
Build-for-testing. Existing `YouTubeMusicNowPlayingTests` still pass. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Playback needs a track started on the simulator. Do not extract stream URLs or protected media. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005F (2026-12-06, uncommitted, audit only): signed-out home probed; v1 adapter already targets confirmed elements; no new rule. Provider header duplicate still visible (QF-HEADER-008).
- QF-NATIVE-005E (`363fd0e`, partial): search recent-searches label; audit of categories, suggestions, and library routes.
- QF-NATIVE-005D (`37c1de9`, partial): video mini player controls on tap.
- QF-NATIVE-005C (`6c92c83`, partial): feed spacing in adapter v3.
- QF-NATIVE-005B (`e2f6631`, partial): active-profile card and verified actions.
- QF-NATIVE-005A (`4efe396`): QuietFeed brand row removed.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- QF-HEADER-008: the provider's menu, search, and Sign in row show under the capsule on YouTube Music when signed out.
- YouTube Music signed-in sections (Listen Again, Recently Played, artists, community playlists, favorites, podcasts) need a signed-in view or verified classes. Section headers have no verified class.
- YouTube categories and provider library routes need verification (see 005E).
- The "Delete weekly insight data?" and "Delete everything…?" dialogs may hide Cancel; not checked.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005G (this task), 005H–005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005G as above.
