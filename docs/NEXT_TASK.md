# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A built; 005B and 005C partial. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005D — Video player and mini player

## Objective
Audit the current YouTube video player and video mini player against the 005D list, and implement the items the existing code and provider controls support: a rounded, glass-bordered mini player that shows only the video, and tap-to-expand. Leave out anything the provider does not expose.

## Relevant Files
`QuietFeed/Screens/PlatformScreen.swift` (`FloatingControls`, mini player, `minimize`, `expand`), `QuietFeed/Web/WebModel.swift` (`setMiniPlayerMode`, `isVideoFullscreen`), `QuietFeed/Web/PlayerSession.swift`, `QuietFeed/Web/MediaPlaybackEngine.swift`.

## Required Changes
1. Audit: list which 005D controls exist now (play and pause, seek, fullscreen, captions, speed, PiP, audio route, info, subscribe, like, share, save, comments). Mark each as native, provider-only, or absent. Record the audit in the changelog. Do not invent controls.
2. Mini player: confirm it shows only the playing video, with no title or channel. Add rounded corners and a 0.5 to 1pt glass border if missing, in the mini player's existing frame.
3. Keep the existing playback session. Do not reload the web view.
4. Simulator checks: shrink with a playing eligible video (YouTube, not YouTube Music), expand, and drag or corner-snap if it exists. Screenshots under `artifacts/screenshots/obsidian-glass/native-media-v2/`.

## Acceptance Criteria
Audit recorded. Mini player shows only the video with rounded glass styling. Playback position and session survive shrink and expand. Build and tests pass.

## Required Tests
Build-for-testing. Any new pure helper gets a Swift test. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not extract stream URLs or protected media. Picture-in-Picture outside QuietFeed is a device check. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005C (2026-12-06, uncommitted, partial): feed card gap 18 to 14pt and section gap 4pt in adapter v3. Simulator and JS tests pass (55 of 55). Visual size not compared like-for-like; chips unchanged.
- QF-NATIVE-005B (`e2f6631`, partial): active-profile card, verified actions, and Cancel on account confirmations.
- QF-NATIVE-005A (`4efe396`): QuietFeed brand row removed; platform switch in the title menu; status under the title.
- QF-HEADER-007 (`40e6794`): Shrink hidden on YouTube Music (QF-022 resolved).

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- The "Delete weekly insight data?" and "Delete everything…?" dialogs may hide Cancel the same way as the account dialogs; not checked.
- Chips on the YouTube feed are not compacted; no measured target yet.
- Provider's own header rows under the capsule on YouTube Music when signed out (QF-HEADER-008 candidate).
- Phase 28 sub-tasks 005E through 005J (see ROADMAP). Provider catalogs need verified surfaces first.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005D (this task), 005E–005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005D as above.
