# Next Task

## Current Phase
Provider skin (QF-PLATFORM-SKIN-002, visual only). Original YouTube and YouTube Music interfaces are kept and restyled with the shared Obsidian Glass tokens. Earlier tasks that hid or replaced provider controls are superseded.

## Task ID
QF-SKIN-003 — Match the remaining provider components (QF-SKIN-001)

## Objective
Restyle the components that kept their original colours, without changing layout or behavior:
- YouTube selected category chip, Subscribe button, comments box.
- YouTube Music chips and Now Playing progress slider.

Capture their markup on the simulator with a temporary DEBUG probe (tag and class names only, no text or links), add matched rules to the skins, extend `Tests/js/youtube-style-adapter.test.js` and `youtube-music-style-adapter.test.js`, and take after screenshots.

## Then
- Visual pass on reachable unvisited surfaces: YouTube search and results, menus and bottom sheets, player settings; YouTube Music explore, library, artist, album, menus, guide.
- Device check (signed in): account switcher, notifications, settings, and fullscreen, PiP, and captions.
- Performance check per PERFORMANCE.md (scroll responsiveness with the skin on and off).

## Relevant Files
`QuietFeed/Web/WebModel.swift` (skins, token injection), `QuietFeed/Theme/ObsidianGlass.swift` (palette, tokens), `Tests/js/skin-rules.js`. Docs: `docs/modules/PLATFORM_SKIN.md`.

## Known Constraints
Visual only: no display, visibility, position, size, or spacing changes; no DOM changes. Sign-in, account, and consent pages keep the provider's look. Obsidian Glass is the only appearance. Do not fabricate screenshots or results.

## Previous Task Results
- QF-PLATFORM-SKIN-002 (2026-12-07): skins v4/v3, shared tokens, provider navigation and search restored, QuietFeed replacement navigation and native mini player removed. Full Swift suite 210/211 (1 skipped by design), JS 93/93, simulator screenshots of 5 screens.

## Still Blocked (device or signed-in session)
QF-019 / QF-AD-003 (Spotify and Instagram probe run), QF-AUTH-001, QF-HEADER-013, QF-AD-002, QF-YT-PERF-002, QF-DEVICE-PLAY-001, QF-RELEASE-001.
