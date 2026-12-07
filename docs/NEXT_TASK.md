# Next Task

## Current Phase
QF-OBSIDIAN-SKIN-003, Obsidian Glass transformation of YouTube and YouTube Music. Phases 4–6 are partly done (chips, cards, rows, progress, bottom navigation).

## Task ID
QF-OBSIDIAN-SKIN-003 phase 3 — Compact single-row header

## Objective
Match the target header order: Menu | Provider logo | space | (Cast) | (Notifications) | Search | Profile | Close, in one row.

Planned design (reuses the site bar anchor, no new engine):
1. For YouTube and YouTube Music, hide QuietFeed's capsule header and keep the provider's own top bar, with its logo visible (stop hiding the logo slot).
2. Extend `navAnchorSource` to reserve a trailing slot in the provider bar (inline-end padding on the bar) and report the bar's frame, as it already reports the logo slot.
3. Overlay a native trailing cluster there: the QuietFeed account button (local initial; opens the existing `PlatformAccountPanel`, which shows the status and gains a "Page actions" entry for the overflow panel) and Close. Back stays available by swipe and in the panel.
4. Fall back to the current capsule when the provider bar is not found (`siteNavAnchor == .missing`).
5. Keep accessibility labels with the platform name; 44pt targets.

Cast and Notifications are the provider's own controls; they appear only when the provider shows them (signed in).

## Then
- QF-SKIN-002: inset the mini player only while collapsed (capture the open-state attribute first).
- Verify Subscribe, comments, and the selected music chip (QF-SKIN-001).
- Internal pages (search, channel, playlists, library, menus, dialogs), landscape and fullscreen, device check.

## Relevant Files
`QuietFeed/Screens/PlatformScreen.swift` (`browserTopBar`, `FloatingControls`, overlays), `QuietFeed/Web/WebModel.swift` (`navAnchorSource`, `SiteBarSlot`, skins), `QuietFeed/Theme/Primitives.swift` (`WebTopBar`, `PlatformAccountPanel`). Docs: `docs/modules/PLATFORM_SKIN.md`.

## Known Constraints
No fake controls; do not hide a provider control before its access is verified; never extract provider account data; Obsidian Glass only; do not fabricate screenshots.

## Previous Task Results
- QF-OBSIDIAN-SKIN-003 phases 4–6 (2026-12-07, partial): see CHANGELOG. Swift 213/214, JS 96/96.
