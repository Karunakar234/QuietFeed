# Next Task

## Current Phase
Phase 18 — YouTube Scroll Measurement (device-gated; see [ROADMAP](ROADMAP.md))

## Task ID
QF-YT-PERF-002

## Objective
Measure YouTube scrolling and playback on a physical iPhone, then change only the scroll, click-scan, or observer paths that the measurements identify.

## Relevant Files
`QuietFeed/Filtering/FilterEngine.js` (`chromeScrolled`, `hideChrome`, `scheduleScan`), `QuietFeed/Web/WebModel.swift`, `Tests/js/`, `docs/PERFORMANCE.md`, `docs/PLATFORM_ENHANCEMENTS.md`, `docs/KNOWN_ISSUES.md` (QF-002, QF-012, QF-013).

## Required Changes
On an available iPhone, reproduce cold open, feed scroll with hide-header on and off, video start, fullscreen, minimize/restore, and repeated reopen with filters on and paused. Capture Instruments and Safari Web Inspector evidence. Record whether QF-012 (scroll-chrome layout reads per scroll event) and QF-013 (full-document scan when click rules exist, on YouTube Music, Spotify, and Prime Video) appear in the traces. Change code only for reproduced bottlenecks.

## Acceptance Criteria
Comparable before/after results are recorded with device, OS, commit, and trace location; native controls remain responsive; no duplicate WebViews or audio; filter, playback, and navigation regressions pass.

## Required Tests
JavaScript fixtures (`cd Tests/js && npm test`), focused browser/playback Swift tests, build-for-testing, and the documented physical-device scenario.

## Known Constraints
Do not infer device performance from jsdom or simulator tests. Instruments CLI is blocked (QF-004). Preserve provider controls, authentication, playback, and public-API boundaries.

## Previous Task Result
QF-YT-PERF-002 attempt (2026-12-05, commit `0782566`): built and launched QuietFeed on Karunakar's iPhone (iOS 27.2.1, process running). The device-interaction tool offered only simulators, and `xctrace` failed twice with `XRAugmentationManager` assertion `_coreForNextRun != core`, so no trace exists. Start the measurement from Xcode Product > Profile on the phone, then run the scenario. No performance result is claimed.

QF-PLAT-002: re-verified the platform backlog against source. Fixed the capability sheet's Picture in Picture claim (only YouTube has a QuietFeed PiP start path) with a regression test; build-for-testing passed and `PlatformCapabilitiesTests` passed 3/3. Recorded QF-012 and QF-013 as unmeasured candidates. No device, live-provider, or performance result is claimed.

## Next Recommended Task
QF-DEVICE-PLAY-001: provider-by-provider physical playback and PiP matrix, starting with YouTube, YouTube Music, and one subscription provider.
