# Next Task

## Current Phase
Phase 13 — YouTube Stability

## Task ID
QF-YT-PERF-002

## Objective
Measure YouTube scrolling and playback after removal of the global JSON interception, then fix only remaining reproduced bottlenecks.

## Relevant Files
`QuietFeed/Filtering/FilterEngine.js`, `QuietFeed/Web/WebModel.swift`, `Tests/js/`, `docs/PERFORMANCE.md`, `docs/PLATFORM_ENHANCEMENTS.md`.

## Required Changes
On an available iPhone, reproduce cold open, feed scroll, video start, fullscreen, minimize/restore, and repeated reopen with filters on and paused. Capture Instruments and Safari Web Inspector evidence. Change observer, bridge, or timer behavior only when measurements identify a bottleneck.

## Acceptance Criteria
Comparable before/after results are recorded; native controls remain responsive; no duplicate WebViews/audio; filter, playback, and navigation regressions pass.

## Required Tests
JavaScript fixtures, focused browser/playback Swift tests, build-for-testing, and the documented physical-device scenario.

## Known Constraints
Do not infer device performance from jsdom or simulator tests. Preserve provider controls, authentication, playback, and public-API boundaries.

## Previous Task Result
Platform audit completed. Removed YouTube's document-wide JSON hooks while retaining bounded filter behavior. Build passed, JavaScript fixtures passed 34/34, and focused native tests passed 36/36; physical performance remains unmeasured.

## Next Recommended Task
QF-DEVICE-PLAY-001: provider-by-provider physical playback and PiP matrix.
