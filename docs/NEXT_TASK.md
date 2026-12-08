# Next Task

## Current Phase
QF-OBSIDIAN-SKIN-004/005. Home screens of both platforms match the targets on the simulator (header, chips, cards, rows, mini player, bottom bar, background). Internal pages and states are next.

## Task ID
QF-OBSIDIAN-SKIN-004 — Internal pages and menus (visual pass), continued

## Objective
Done in the first pass: YouTube search, sheet, watch page, landscape home; YouTube Music search (see PLATFORM_SKIN). Remaining:
Open and capture, on the simulator, each "styled, not seen" and "pending" surface in the coverage matrix (`docs/modules/PLATFORM_SKIN.md`), fix what does not match using the DEBUG tap logger to read class names, and record each as verified, partial, or unsupported:
1. YouTube comments and description, channel and playlist pages; inset search-result and related cards (QF-SKIN-005).
2. YouTube Music explore, library, an album and an artist page, the queue and lyrics tabs, a menu, the guide; glass search rows; section gaps.
3. YouTube Music landscape; fullscreen video entry and exit; a shorter bottom bar in landscape.
Save screenshots under `artifacts/screenshots/obsidian-glass/deep-skin-audit/`.

## Done in pass 2 (2026-12-07)
Search and related cards inset; landscape bottom bar shorter; YouTube Music rail kept (hiding broke ☰). See PLATFORM_SKIN.

## Then
- QF-SKIN-004: keep the integrated header during YouTube search (anchor to the row, not the logo).
- YouTube Music section gaps (inside `ytmusic-carousel-shelf-renderer`; capture its fixed height), row inset, and glass search rows.
- Signed-in device check (Cast, Notifications, profile avatar), and the PERFORMANCE.md scroll measurement.

## Known Constraints
No fake controls; never extract provider account data; sign-in pages stay unmodified; Obsidian Glass only; do not fabricate screenshots or measurements.

## Previous Task Results
- QF-OBSIDIAN-SKIN-005 (2026-12-07): see CHANGELOG. Swift 213/214, JS 97/97.
