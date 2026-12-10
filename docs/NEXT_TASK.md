# Next Task

## QF-PRIME-STALL-VALIDATE — awaiting owner authorization

Consolidated the three Prime launch-flag checks in one nonisolated, pure provider-scoped helper and added a Swift regression covering absent/exact flags, provider isolation and Release behavior. Existing lifecycle/recovery checks remain device-validation items; no new runtime results. Reviewed cumulative source paths; no build or tests executed, CI deferred per owner. Prior JS result 186/186 applies only to f4d1ae2, not this head. Native Xcode compatibility and signed-in device playback remain pending.

When authorized, run consolidated JS and native tests on compatible Xcode, then the physical-device protocol in docs/modules/PLAYBACK.md. Record actual outcomes in TEST_STATUS. Do not claim freeze resolution or mandatory ad removal. No further speculative implementation required before comparison.
