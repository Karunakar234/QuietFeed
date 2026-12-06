# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A built; 005B to 005E partial; 005F to 005H audited; 005G.1 and 005H.1 built; 005I partial. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005I.1 — Finish navigation and layout checks

## Objective
Complete the 005I checks that were not run: landscape, immersive and fullscreen hiding of the platform bars, and the YouTube Music mini player's position above the bottom bar. Fix only confirmed defects.

## Relevant Files
`QuietFeed/Screens/PlatformScreen.swift` (bottom inset, `PlatformNavigationBar`, `YouTubeMusicMiniPlayer`, `barHidden`), `QuietFeed/Theme/Primitives.swift` (`WebTopBar`).

## Required Changes
1. Landscape on YouTube and YouTube Music: header, bottom bar, and content do not overlap. Screenshot.
2. Fullscreen video on YouTube: the platform bar hides (`barHidden`) and returns on exit. Record what happens. Screenshot.
3. YouTube Music with a track playing: the mini player sits above the bottom bar, with no overlap of controls and content. Screenshot.
4. Record each as pass, defect, or not checked. Fix only confirmed defects with a focused change and a re-check.

## Acceptance Criteria
All three checks recorded. Any confirmed defect fixed and re-checked. Build passes.

## Required Tests
Build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Fullscreen may depend on the provider's player. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005I (2026-12-06, uncommitted, partial): platform bar reduced to three tabs; capsule Dynamic Type capped at the first accessibility size (XXXL defect fixed, re-checked on the simulator).
- QF-NATIVE-005H.1 (`17caedc`): library Music section from stored counts.
- QF-NATIVE-005H (`d512baa`, audit): queue and lyrics have no native source.
- QF-NATIVE-005G.1 (`7c4400a`): album under the artist in Now Playing; transient.
- QF-NATIVE-005G (`351bcf6`, audit): mini player and Now Playing verified.
- QF-NATIVE-005F (`8a2861c`, audit): YouTube Music home probed.
- QF-NATIVE-005E (`363fd0e`, partial): search recent-searches label.
- QF-NATIVE-005D (`37c1de9`, partial): video mini player controls on tap.
- QF-NATIVE-005C (`6c92c83`, partial): feed spacing in adapter v3.
- QF-NATIVE-005B (`e2f6631`, partial): active-profile card and verified actions.
- QF-NATIVE-005A (`4efe396`): QuietFeed brand row removed.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- QF-HEADER-008: the provider's menu, search, and Sign in row show under the capsule on YouTube Music when signed out.
- Populated Music library section not verified (needs a YouTube Music history record).
- Native shuffle, repeat, favorite, queue, and audio route for Now Playing: no verified source.
- Phase 28 sub-task 005J (see ROADMAP).
- YouTube categories and provider library routes need verification (see 005E).
- The "Delete weekly insight data?" and "Delete everything…?" dialogs may hide Cancel; not checked.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005I.1 (this task), 005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005I.1 as above.
