# Next Task

## Current Phase
QF-OBSIDIAN-SKIN-003. Done on the simulator: chips, cards, rows, progress, bottom navigation (phases 4–6, partly) and the single-row header (phase 3).

## Task ID
QF-SKIN-002 — Inset glass mini player for YouTube Music (collapsed state only)

## Objective
Make the provider's mini player a rounded, inset glass card above the bottom navigation, as in the target, without affecting the expanded Now Playing page. The first attempt (left, right, bottom, overflow on `ytmusic-player-bar`) blanked Now Playing.

Steps: capture, with the DEBUG tap logger, the attribute or class YouTube Music sets while Now Playing is open (on `ytmusic-player-bar`, `ytmusic-app-layout`, or `ytmusic-player-page`); scope the inset to the collapsed state; check both states on the simulator; extend the layout allowlist and tests.

## Then
- QF-SKIN-004: wordmarks beside logos; keep the integrated header during YouTube search.
- QF-SKIN-001: confirm Subscribe, comments, and the selected music chip.
- Internal pages, menus and dialogs, landscape and fullscreen, device check (signed in).

## Relevant Files
`QuietFeed/Web/WebModel.swift` (skins, anchor), `Tests/js/youtube-music-style-adapter.test.js`, `Tests/js/skin-rules.js`. Docs: `docs/modules/PLATFORM_SKIN.md`.

## Known Constraints
No fake controls; never extract provider account data; Obsidian Glass only; do not fabricate screenshots.

## Previous Task Results
- Phase 3 (2026-12-07): single-row header on both platforms; Swift 213/214, JS 96/96.
