# Test Status

Only executed results are listed as passed.

| Suite | Command/tool | Date | Commit | Total | Passed | Failed | Skipped/Pending | Environment |
|---|---|---|---|---:|---:|---:|---:|---|
| Build | Xcode `BuildProject` | 2026-12-04 | `bb3b0fd` | 1 | 1 | 0 | 0 | Active Xcode destination |
| Adaptive build-for-testing | Xcode `BuildProject(buildForTesting: true)` | 2026-12-04 | Working tree on `8517284` | 1 | 1 | 0 | 0 | Active Xcode destination |
| Mini-player adaptive geometry | Xcode `RunSomeTests` | 2026-12-04 | `0399005` source | 2 | 2 | 0 | 0 | iOS simulator |
| Performance benchmarks | Xcode `RunSomeTests` | 2026-12-04 | `0399005` | 3 | 3 | 0 | 0 | iPhone 18 Pro simulator, iOS 27.2 |
| Security/navigation/privacy focus | Xcode `RunSomeTests` | 2026-12-04 | Working tree on `d596fad` | 40 | 40 | 0 | 0 | iOS simulator |
| Privacy manifests and shared storage | Xcode `BuildProject(buildForTesting: true)`, `plutil -lint`, `RunSomeTests` | 2026-12-04 | Working tree on `796b9cf` | 18 | 18 | 0 | 0 | Active iOS simulator; 1 build, 3 plist validations, 14 tests |
| Platform audit / YouTube filter regression | `cd Tests/js && npm test`, Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` | 2026-12-04 | Working tree on `3d24acb` | 71 | 71 | 0 | 0 | Node jsdom fixtures: 34; browser/playback/navigation tests: 36; simulator build: 1 |
| Search history in the running app (QF-SEARCH-004) | Manual: `RunProject` with debugger, `xcrun simctl openurl`, LLDB `expr` on `UserDefaults`, Settings tap on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `0ec96b7` | — | — | — | — | Manual: YouTube and Prime Video each stored one entry; disabled Spotify stored nothing; Settings > Clear Search History (confirmed) emptied both keys. Note: the first `openurl` timed out while the debugger was attached; a retry succeeded |
| Platform search history (QF-SEARCH-003) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformSearchHistoryTests`, `PlatformSearchRouteTests`, `NativeIntegrationTests`, `WidgetSystemTests`) | 2026-12-05 | Working tree on `4512b28` | 21 | 21 | 0 | 0 | Build passed; store and routing tests only. Settings control and recording in the running app not checked |
| Search routes in-browser (QF-SEARCH-002) | Manual `RunProject`, `xcrun simctl openurl`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator; plus Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformSearchRouteTests`, `NativeIntegrationTests`, `WidgetSystemTests`) | 2026-12-05 | Working tree on `b520e8a` | 16 | 16 | 0 | 0 | Manual in-browser: YouTube results applied, Prime Video results shown, Spotify query not applied (disabled). Automated tests 16/16 |
| Home accessibility layout (QF-016) | Xcode `BuildProject(buildForTesting: true)`; manual `RunProject` and `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `f1c3079` | — | — | — | — | Manual: at accessibility XXL the title sits on its own line, the tab bar is icon-only, and the resume card stacks; default size unchanged; text size restored to large |
| Platform search routes (QF-SEARCH-001) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformSearchRouteTests`, `PlatformHealthReportTests`, `PlatformCapabilitiesTests`, `NativeIntegrationTests`, `WidgetSystemTests`) | 2026-12-05 | Working tree on `1155c10` | 25 | 25 | 0 | 0 | iPhone 18 Pro simulator; build passed; route existence checked with server-side WebFetch only (manual, not in-browser) |
| Health sheet manual simulator check (QF-HEALTH-003) | Xcode `RunProject` plus manual `DeviceInteractionSynthesize` steps and `xcrun simctl ui content_size` on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `47e4bd7` | — | — | — | — | Manual: relaunch shows "Page loaded ... in an earlier launch"; Obsidian Glass backdrop applied; accessibility XXL readable after inline title; text size restored to large. Home XXL issues logged as QF-016 |
| Platform health ledger and report (QF-HEALTH-002) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformHealthLedgerTests`, `PlatformHealthReportTests`, `PlaybackRecoveryDiagnosticsTests`, `LoadFailureSourceTests`, `LoadFailurePolicyTests`, `PlatformCapabilitiesTests`) | 2026-12-05 | Working tree on `6b2537f` | 28 | 28 | 0 | 0 | iPhone 18 Pro simulator; build passed; ledger tests use an isolated defaults suite; no real app relaunch; sheet not visually checked |
| Platform health report (QF-HEALTH-001) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformHealthReportTests`, `PlaybackRecoveryDiagnosticsTests`, `LoadFailureSourceTests`, `LoadFailurePolicyTests`, `PlatformCapabilitiesTests`) | 2026-12-05 | Working tree on `d099065` | 21 | 21 | 0 | 0 | iPhone 18 Pro simulator; build passed; sheet not visually checked |
| Sign-in failure classification (QF-015) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`LoadFailureSourceTests`, `LoadFailurePolicyTests`, `PlatformCapabilitiesTests`) | 2026-12-05 | Working tree on `122db3a` | 13 | 13 | 0 | 0 | iPhone 18 Pro simulator; build passed |
| Scan query-count fixtures (QF-013) | `cd Tests/js && npm test` | 2026-12-05 | Working tree on `c788d40` | 39 | 39 | 0 | 0 | Local Node/jsdom; 5 new `filter-scan` tests; old engine fails 2 query-count tests |
| JavaScript fixtures rerun | `cd Tests/js && npm test` | 2026-12-05 | `0782566` | 34 | 34 | 0 | 0 | Local Node/jsdom; not live-provider verification |
| Capability PiP claim regression | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformCapabilitiesTests`) | 2026-12-05 | Working tree on `f7e0bfe` | 3 | 3 | 0 | 0 | Active iOS simulator; build passed; 3 suite tests including new PiP-claim test |
| Static analysis | `xcodebuild analyze` | 2026-12-04 | Working tree on `d596fad` | 1 | 0 | 1 | 0 | BLOCKED: WidgetKit preview macro plugin failed under command-line sandbox |
| UI launch/stability | Xcode `RunSomeTests` | 2026-12-04 | `d4b2452` | 2 | 2 | 0 | 0 | iOS simulator |
| Swift unit/integration | `QuietFeedTests` | Not recorded for latest commit | — | — | — | — | PENDING | Test declarations exist |
| JavaScript fixtures | `cd Tests/js && npm test` | 2026-12-04 | Working tree on `3d24acb` | 34 | 34 | 0 | 0 | Local Node/jsdom; not live-provider verification |
| Live provider tests | Manual | — | — | — | — | — | PENDING | Physical iPhone required |
| Accessibility/device | Manual/UI automation | — | — | — | — | — | PENDING | Physical iPhone/iPad required |
| iPad adaptive visual matrix | Manual/UI automation | — | — | — | — | — | PENDING | Portrait, landscape, Split View/live resize |
| Instruments | `xcrun xctrace record` | 2026-12-04 | `0399005` | 0 | 0 | 0 | BLOCKED | CLI could not connect to CoreSimulatorService; no trace produced |
| Instruments, physical iPhone | `xcrun xctrace record --device <UDID> --attach` (name and PID) | 2026-12-05 | `0782566` | 2 | 0 | 0 | BLOCKED | Device online and app running; both attempts stopped at `XRAugmentationManager` assertion `_coreForNextRun != core`; no trace produced |

The UI tests are target-bound through `TEST_TARGET_NAME = QuietFeed`; they intentionally perform deterministic launch/stability smoke checks rather than flaky XCTest metric iterations. Memory is not measured by `testMemoryAfterLaunch`; use Instruments.

When updating this file include exact totals, commit, destination, failures, and skipped tests. Do not convert the number of declared tests into an execution result.
