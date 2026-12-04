# Next Task

## Current Phase
Phase 09 — iPad and Adaptive Layout

## Task ID
QF-ADAPT-001

## Objective
Audit and fix the highest-impact iPad/resizable-window layout problems without changing iPhone behavior.

## Relevant Files
`RootView.swift`, `HomeScreen.swift`, `PlatformScreen.swift`, `UniversalLibraryScreen.swift`, `StubScreens.swift`, `Theme/Theme.swift`, `docs/modules/ADAPTIVE_LAYOUT.md`.

## Required Changes
Identify hard-coded widths/overlays that fail in compact/regular size classes; make tab bar, mini-player, browser controls, Home, library, and Settings respect safe areas and live window resizing.

## Acceptance Criteria
No clipped primary actions or overlapping mini-player/tab bar at supported iPad sizes; iPhone layout remains unchanged; Dynamic Type still reflows.

## Required Tests
Build; focused layout/UI checks in portrait, landscape, and two resizable widths. Record simulator/device truth only.

## Known Constraints
Preserve the active WKWebView and playback session. Do not redesign completed screens.

## Previous Task Result
Native integrations merged; iOS 27 Share Extension warning fixed; build passed.

## Next Recommended Task
QF-PERF-001 Instruments baseline after adaptive-layout work.
