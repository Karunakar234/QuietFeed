# Next Task

## Current Phase
QF-OBSIDIAN-SKIN-004/005. Home screens of both platforms match the targets on the simulator. Internal pages: YouTube search, sheet, watch, fullscreen, landscape; YouTube Music search, album, Explore are verified (see the PLATFORM_SKIN coverage matrix).

## Task ID
QF-OBSIDIAN-SKIN-004 — Internal pages and menus (visual pass), remaining screens

## Objective
On the simulator, open and capture each remaining "styled, not seen" or "pending" surface in `docs/modules/PLATFORM_SKIN.md`. Fix what does not match, using the DEBUG tap logger to read class names. Record each as verified, partial, or unsupported:
1. YouTube: comments and description, a channel page, a playlist page.
2. YouTube Music: library, an artist page, the queue and lyrics tabs, a ⋮ menu, the ☰ guide, the selected chip.
3. Keyboard-visible search on both platforms.
4. iPad (one regular-width destination), if one is available.
Save screenshots under `artifacts/screenshots/obsidian-glass/deep-skin-audit/`.

## Then
- YouTube Music section gaps (inside `ytmusic-carousel-shelf-renderer`; capture its fixed height); the radio mix card's extra inset; the faint frame around the music search field.
- Signed-in device check (Cast, Notifications, profile avatar), and the PERFORMANCE.md scroll measurement.

## Known Constraints
No fake controls; never extract provider account data; sign-in pages stay unmodified; Obsidian Glass only; do not fabricate screenshots or measurements.

## Previous Task Results
- QF-OBSIDIAN-SKIN-004 pass 3 (2026-12-07): see CHANGELOG. Swift 214/215, JS 100/100.
