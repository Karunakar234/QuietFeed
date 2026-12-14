# Performance

## QF-095 — Phase 10 performance and battery (2026-12-14)

The original observer queued a newly inserted wrapper and each child rendered inside it. The engine now resolves overlapping roots once at the end of the debounce. History fallback checks share the player safety timer while it is active.

From `Tests/js`, run `node bench/engine-cost.js --nested` on the current engine. To reproduce the baseline with the same instrumentation, run `git show 996544a:QuietFeed/Filtering/FilterEngine.js > /tmp/qf-baseline.js` and `node bench/engine-cost.js /tmp/qf-baseline.js --nested`. Omit `--nested` to fill the wrapper before insertion.

Linux, Node 24.24.0, jsdom, 400 initial cards plus 40 batches of 10. Each row is one sample. CPU includes fixture work and varies with host load.

| Engine and insertion order | Subtree queries per batch | Document queries per batch | Process CPU while streaming (ms) | Idle timer callbacks in 5 s |
|---|---:|---:|---:|---:|
| 996544a, nested | 55 | 0 | 656 | 8 |
| QF-095, nested | 5 | 0 | 340 | 6 |
| QF-095, prefilled | 5 | 0 | 321 | 6 |

These are synthetic JavaScript observations. The timer count includes callbacks scheduled around the sampling boundary. Device energy, WebKit CPU, and frame rate remain unmeasured.

## Current concerns

- YouTube's default ad rule previously replaced global JSON parsing and recursively traversed all parsed response objects. This source-confirmed cost was removed on 2026-12-04; the existing bounded DOM/player-state detection remains. JavaScript fixtures verify behavior, but no live latency, CPU, memory, or hang improvement is claimed yet.

- YouTube/WebKit hangs have historically involved DOM observers, repeated bridge events, session churn, and stale tasks.
- WKWebViews are expensive; `PlayerSession` uses a bounded 1–5 session pool (default 2), LRU eviction, playing/pinned protection, and explicit `WebModel.shutdown()`.
- `FilterEngine.js` and WebModel bridge work should remain event-driven, deduplicated, and throttled; avoid new polling loops.
- Widget snapshots skip identical writes; playback persistence is throttled; SwiftUI lists use lazy containers where implemented.
- Thumbnail/network caching remains provider- and view-dependent; do not introduce unbounded caches or synchronous decoding.

- Provider skin (QF-PLATFORM-SKIN-002): CSS only. One token style and one skin style per document; the skin re-applies only on history changes. No MutationObserver, polling, DOM scans, or backdrop blur were added. QF-OBSIDIAN-SKIN-003 added only CSS rules and one shadow per thumbnail and row (no blur). Not measured.

## Verified measurements

Measured 2026-12-04 on commit `0399005`, iPhone 18 Pro simulator, iOS 27.2 (24B8117), arm64, Debug test build. Each XCTest metric used five iterations:

| Benchmark | Average | Relative standard deviation | Scope |
|---|---:|---:|---|
| Bundled rule decode | 0.001 s | 9.5% | `BundledRuleProvider.loadNow()` |
| Bundled rule decode peak physical memory | 49,629.728 kB | 0.0% | Test-process peak; not app steady-state memory |
| 1,000 navigation decisions | 0.013 s | 18.7% | `NavigationGuard.decide` fixture URLs |
| Five local-search query passes over 2,000 tracks | 0.040 s | 23.6% | Filter and offline-track search |

All three benchmarks passed. The search and navigation timings have high variance and are reference samples, not locked Xcode baselines. They do not measure live WebKit, scrolling, launch, energy, hangs, or playback.

No comparable Instruments FPS, CPU, energy, allocations, leaks, network, live WebView memory, or launch baseline is recorded. `xctrace` 27.2 was available, but its command-line process could not connect to CoreSimulatorService even though Xcode launched the app; both device-specific and host-PID attachment failed and produced no trace. Do not infer improvement from architecture or XCTest metrics.

## Profiling

Use Xcode Instruments on the same device/build/scenario before and after changes: Time Profiler, Allocations, Leaks, Core Animation, Network, Energy, and Main Thread Checker. Primary flow: cold launch; open/play/scroll YouTube; minimize/restore; switch among three platforms 20 times; background/foreground; close sessions. Record device, OS, commit, build, duration, and raw result location.

For hang triage, record with the Hangs-capable template and run `xcrun xctrace triage --style hangs <trace>`. Classify busy versus blocked hangs before inspecting the relevant time profile or system calls. Explore a captured trace with `xcrun xctrace toc`, `list tracks`, then focused `show` commands; do not parse raw XML when a curated detail exists.

Do not run speculative optimizations without a reproducible symptom or measurement.
