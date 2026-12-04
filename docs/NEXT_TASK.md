# Next Task

## Current Phase
Phase 10 — Performance and Battery Optimization

## Task ID
QF-PERF-001

## Objective
Establish a reproducible Instruments baseline for launch, platform opening, repeated session switching, and YouTube browsing before making performance changes.

## Relevant Files
`WebModel.swift`, `PlayerSession.swift`, `PlatformScreen.swift`, `FilterEngine.js`, browser/session diagnostics, `docs/PERFORMANCE.md`.

## Required Changes
Define repeatable scenarios and capture Time Profiler, Allocations, Leaks, and Core Animation evidence where available. Record launch time, WebView count, memory growth, bridge activity, and hangs without changing behavior until a bottleneck is confirmed.

## Acceptance Criteria
Comparable baseline artifacts and truthful measurements are recorded with device/simulator, OS, scenario, and commit. Any confirmed bottleneck has an issue ID and source location.

## Required Tests
Build; existing focused tests; xctrace/Instruments captures for the defined scenarios. Do not invent unavailable energy or physical-device measurements.

## Known Constraints
Profiling must not expose URLs, account data, cookies, or credentials. Preserve active playback and browser sessions.

## Previous Task Result
Adaptive tab bar/library widths and mini-player geometry implemented. Build-for-testing passed; focused tests passed 2/2. Visual iPad orientation/live-resize checks remain pending.

## Next Recommended Task
QF-SEC-001 close the security/stability audit after performance findings are documented.
