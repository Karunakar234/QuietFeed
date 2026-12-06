# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A built; 005B to 005E partial; 005F and 005G audited. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005G.1 — Album in Now Playing

## Objective
Show the album name under the artist in the music mini player's Now Playing sheet, using the page's Media Session value, without persisting it.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`metadata(media)` in the playback status script, the metadata parse site that builds `MediaMetadata`, and `setPlaybackProgressHandler`), `QuietFeed/Models/SavedLibrary.swift` (`MediaMetadata`, do not add the field here), `QuietFeed/Web/MediaPlaybackEngine.swift` (`NowPlayingInfo`), `QuietFeed/Screens/PlatformScreen.swift` (progress handler and `YouTubeMusicNowPlayingSheet`), `Tests/js/playback-metadata.test.js`.

## Required Changes
1. Playback script: add `album` from `navigator.mediaSession.metadata.album` for music.youtube.com only, trimmed and length-limited, and include it in the message.
2. Pass the album to the progress handler without storing it in `MediaMetadata` or SwiftData. Either add a separate transient parameter, or send the album through a side channel the handler already has. Keep the saved-history path unchanged.
3. `NowPlayingInfo` gets `album: String?`. Show it in the Now Playing sheet under the artist, in secondary text, only when present.
4. Tests: a JS fixture for the album value (including missing album), and a Swift test that a missing album stays nil and an empty one is dropped.
5. Simulator: a track with an album shows it; a track without one shows no empty line. Screenshot under `artifacts/screenshots/obsidian-glass/native-media-v2/`.

## Acceptance Criteria
Album shows in Now Playing when the media session provides it, and is absent otherwise. Saved history and library records are unchanged. JS and Swift tests pass. Build passes.

## Required Tests
`npm test` in `Tests/js`; Swift tests for the new parsing; build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not persist album in this task. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005G (2026-12-06, uncommitted, audit): mini player and Now Playing verified on the simulator with a playing track. Album, native shuffle, repeat, favorite, queue, and audio route not built. The provider's full player remains for its own controls.
- QF-NATIVE-005F (`8a2861c`, audit only): YouTube Music home probed; no new style rule.
- QF-NATIVE-005E (`363fd0e`, partial): search recent-searches label; audit.
- QF-NATIVE-005D (`37c1de9`, partial): video mini player controls on tap.
- QF-NATIVE-005C (`6c92c83`, partial): feed spacing in adapter v3.
- QF-NATIVE-005B (`e2f6631`, partial): active-profile card and verified actions.
- QF-NATIVE-005A (`4efe396`): QuietFeed brand row removed.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- QF-HEADER-008: the provider's menu, search, and Sign in row show under the capsule on YouTube Music when signed out.
- Native shuffle, repeat, favorite, queue, and audio route for Now Playing: no verified source; they stay on the provider's player.
- Phase 28 sub-tasks 005H to 005J (see ROADMAP).
- YouTube categories and provider library routes need verification (see 005E).
- The "Delete weekly insight data?" and "Delete everything…?" dialogs may hide Cancel; not checked.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005G.1 (this task), 005H–005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005G.1 as above.
