# Next Task

## QF-PRIME-STALL-019 — countdown reliability audit

Phase 018 added two synthetic diagnostic ownership regressions in `be4e67d`: unrelated preview playback and disconnected/replacement media events. Tests have not been executed. Direct timing coverage of cached-selection stall detection remains pending.

Next: inspect existing countdown parsing and continuous ad-pod fixtures before making any changes. Fix only confirmed defects; preserve the provider timeline and YouTube/YouTube Music. Defer builds and tests per owner. Physical-device A/B validation in docs/modules/PLAYBACK.md remains required; do not claim mandatory ad removal or freeze resolution.
