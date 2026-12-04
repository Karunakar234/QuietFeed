# Test Status

Only executed results are listed as passed.

| Suite | Command/tool | Date | Commit | Total | Passed | Failed | Skipped/Pending | Environment |
|---|---|---|---|---:|---:|---:|---:|---|
| Build | Xcode `BuildProject` | 2026-12-04 | `bb3b0fd` | 1 | 1 | 0 | 0 | Active Xcode destination |
| UI launch/stability | Xcode `RunSomeTests` | 2026-12-04 | `d4b2452` | 2 | 2 | 0 | 0 | iOS simulator |
| Swift unit/integration | `QuietFeedTests` | Not recorded for latest commit | — | — | — | — | PENDING | Test declarations exist |
| JavaScript fixtures | `cd Tests/js && npm ci && npm test` | Not recorded for latest commit | — | — | — | — | PENDING | Local Node |
| Live provider tests | Manual | — | — | — | — | — | PENDING | Physical iPhone required |
| Accessibility/device | Manual/UI automation | — | — | — | — | — | PENDING | Physical iPhone/iPad required |
| Instruments | Instruments/xctrace | — | — | — | — | — | PENDING | Comparable device runs required |

The UI tests are target-bound through `TEST_TARGET_NAME = QuietFeed`; they intentionally perform deterministic launch/stability smoke checks rather than flaky XCTest metric iterations. Memory is not measured by `testMemoryAfterLaunch`; use Instruments.

When updating this file include exact totals, commit, destination, failures, and skipped tests. Do not convert the number of declared tests into an execution result.
