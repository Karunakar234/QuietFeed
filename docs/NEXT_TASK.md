# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A built; 005B to 005E partial; 005F to 005H audited; 005G.1 and 005H.1 built. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005I — Navigation and adaptive layouts

## Objective
Audit the platform navigation and layouts against 005I: the three contextual tabs (Home, Subscriptions, Library for YouTube; Home, Explore, Library for YouTube Music), safe areas above the music mini player, fullscreen and immersive hiding, and Dynamic Type or landscape fit. Fix only defects the audit finds.

## Relevant Files
`QuietFeed/Screens/PlatformScreen.swift` (`PlatformNavigationBar`, bottom inset, `items`), `QuietFeed/Theme/Primitives.swift` (`WebTopBar`), `QuietFeed/App/RootView.swift` (global tab bar, unchanged), `docs/DESIGN_SYSTEM.md`.

## Required Changes
1. Audit on the simulator, YouTube and YouTube Music, portrait and landscape, default and accessibility text size: the bottom navigation's three tabs and their labels; the music mini player's position above the navigation; that the navigation hides in immersive or fullscreen playback; that QuietFeed's global navigation is not duplicated inside the platform.
2. Record each check as pass, defect, or not checked, with screenshots under `artifacts/screenshots/obsidian-glass/native-media-v2/`.
3. Fix only confirmed defects, each with a focused change and a simulator re-check.
4. Keep the platform navigation's destinations as they are unless a route is verified; do not add tabs the provider does not expose.

## Acceptance Criteria
Every check recorded with its status. Confirmed defects fixed and re-checked. No overlap of mini player, navigation, and content. Build passes.

## Required Tests
Build-for-testing. Existing navigation tests pass. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. Do not change provider navigation. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005H.1 (2026-12-06, uncommitted, built): library Music section from stored counts; zero rows hidden. Two Swift tests pass. Simulator: section correctly hidden (no YouTube Music records); populated state not verified.
- QF-NATIVE-005H (`d512baa`, audit): queue and lyrics have no native source; library sources identified.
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
- Populated Music library section not verified: needs a YouTube Music history record (play a track through a watch URL that records history).
- Native shuffle, repeat, favorite, queue, and audio route for Now Playing: no verified source.
- Phase 28 sub-task 005J (see ROADMAP).
- YouTube categories and provider library routes need verification (see 005E).
- The "Delete weekly insight data?" and "Delete everything…?" dialogs may hide Cancel; not checked.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005I (this task), 005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005I as above.
