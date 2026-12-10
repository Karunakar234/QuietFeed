# Next Task

## QF-PRIME-SKIPPER-005 — experimental diagnostics review

Phase 004 source `6aac2aa` measures experimental no-progress time from its own start, sampling selected media position on the existing ad-check loop, rather than inheriting earlier idle time. Fixtures `366e665` cover initial idle and continuing progress. No builds/tests manually executed; timing and restoration remain unverified.

Next: review bounded diagnostic event codes for requested, rejected, restored and stalled experimental media changes, including child-frame allowlists. Fix only confirmed diagnostic gaps; do not log private data or claim ads removed. Preserve YouTube and YouTube Music, official Skip default and DEBUG-only `-QFPrimeExperimentalAcceleration`. No manual builds/tests per owner; automatic CI may run after pushes. Physical-device validation remains pending.
