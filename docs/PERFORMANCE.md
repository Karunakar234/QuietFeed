# Performance

## Current concerns

- YouTube/WebKit hangs have historically involved DOM observers, repeated bridge events, session churn, and stale tasks.
- WKWebViews are expensive; `PlayerSession` uses a bounded 1–5 session pool (default 2), LRU eviction, playing/pinned protection, and explicit `WebModel.shutdown()`.
- `FilterEngine.js` and WebModel bridge work should remain event-driven, deduplicated, and throttled; avoid new polling loops.
- Widget snapshots skip identical writes; playback persistence is throttled; SwiftUI lists use lazy containers where implemented.
- Thumbnail/network caching remains provider- and view-dependent; do not introduce unbounded caches or synchronous decoding.

## Verified measurements

No comparable Instruments FPS, CPU, energy, allocations, leaks, memory, network, or launch baseline is currently recorded. Do not infer improvement from architecture alone. The launch UI smoke test logs elapsed foreground time but is not a statistical benchmark. `QuietFeedTests/PerformanceBenchmarks.swift` contains local XCTest measures; last results are not recorded here.

## Profiling

Use Xcode Instruments on the same device/build/scenario before and after changes: Time Profiler, Allocations, Leaks, Core Animation, Network, Energy, and Main Thread Checker. Primary flow: cold launch; open/play/scroll YouTube; minimize/restore; switch among three platforms 20 times; background/foreground; close sessions. Record device, OS, commit, build, duration, and raw result location.

Do not run speculative optimizations without a reproducible symptom or measurement.
