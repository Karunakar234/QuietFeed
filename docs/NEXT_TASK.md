# Next Task

## Current Phase
Phase 26 — Native Platform Experience (QF-NATIVE-UI-001). Reference-match pass done for the bottom navigation and the YouTube chips. Open: the YouTube Music mini player (001D) and the header title truncation.

## Task ID
QF-NATIVE-UI-001D

## Objective
Build the YouTube Music mini player from the reference: a glass bar above the bottom capsule with artwork, title, artist, previous, a cyan play/pause ring, next, and a cyan progress bar with elapsed and total time. Tapping it opens Now Playing. Show only the controls the page's media session supports. Drive it from the existing `PlayerSession` and `MediaPlaybackEngine`; do not create a second playback owner.

## Relevant Files
`QuietFeed/Web/PlayerSession.swift`, `QuietFeed/Web/MediaPlaybackEngine.swift`, `QuietFeed/Web/WebModel.swift` (`TrackButtons`, media-session reads, `playbackStatusSource`), `QuietFeed/Screens/PlatformScreen.swift` (`PlatformNavigationBar`, bottom inset). Docs: `docs/MINI_PLAYER.md`, `docs/PLAYBACK.md`, `docs/COMPONENT_REGISTRY.md`.

## Required Changes
1. Inspect what `PlayerSession` already exposes for `youtube_music` (title, artist, artwork, position, duration, phase). Add only the missing fields, read from `navigator.mediaSession` in the existing playback script.
2. Add a `YouTubeMusicMiniPlayer` view above `PlatformNavigationBar` (same inset). Use `ObsidianGlass` tokens; no new blur layers.
3. Previous track is shown only if the session reports a previous action. Otherwise hide it, as the mini player does today.
4. Tapping the bar opens an expanded Now Playing sheet: large artwork, title, artist, progress, and the same controls.
5. Add focused Swift tests for control availability and metadata fallback. Capture simulator screenshots.

## Acceptance Criteria
The bar shows real metadata when the session provides it, and hides controls the session does not support. Opening or closing Now Playing does not interrupt playback. No second playback owner is created. Build and focused tests pass.

## Required Tests
Focused Swift tests for control availability and metadata fallback. Xcode build-for-testing. JS fixtures if the playback script changes (`cd Tests/js && npm test`). Simulator playback checks are manual.

## Known Constraints
Simulator results are not device results. Do not claim background audio or Control Center behaviour without device checks. Header title truncation on YouTube Music (\"YouTube…\") is a separate small fix; keep it in scope only if it is caused by the header layout.

## Previous Task Results
- Reference-match pass (2026-12-05, commit pending docs): native floating bottom capsule for YouTube and YouTube Music (Home, Subscriptions or Explore, Library, Sessions) as a safe-area inset. YouTube adapter v2 hides the site's bottom bar and adds chip borders. 51 JS tests pass. Simulator screenshots `ref-youtube-nav-v1.png` and `ref-music-nav-v1.png`.
- QF-NATIVE-UI-001C (2026-12-05, `87e8531`): YouTube Music home adapter v1.
- QF-NATIVE-UI-001B2 (2026-12-05, `2d2bf28`): watch-page player container.
- QF-NATIVE-UI-001B (2026-12-05, `e234167`): YouTube feed adapter v1.
- QF-NATIVE-UI-001A (2026-12-05, `abb54f8`): platform header search control and sheet.
- QF-010 (2026-12-05, `39d89c9`): seven streaming providers checked logged out.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice. No trace exists.

## Found But Not Yet Fixed
- YouTube Music header title truncates to "YouTube…" beside the account control.
- YouTube Music mini player (this task).
- Playback controls and search on the adapted YouTube pages are not verified.
- The reference's Subscriptions and Filters destinations: Subscriptions is in the capsule; Filters remains in the header menu (the reference's Settings item was not added as a separate destination).
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-UI-001D (this task), 001E (search and native navigation integration), 001F (performance, accessibility, and regression validation). Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-UI-001D as above.
