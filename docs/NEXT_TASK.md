# Next Task

## QF-PRIME-STALL-018 — selected-media regression coverage

Source commit `56440a4` binds Prime stall monitoring to selected media, ignores unrelated media diagnostic events, excludes disconnected media, rebinds cached selection and clears missing-media monitoring. This is a source-confirmed reference defect, not a confirmed live stall root cause. No tests or builds executed by the agent.

Next: add synthetic regression coverage for unrelated play calls, cached player selection, disconnected media and player replacement. Preserve YouTube and YouTube Music. Do not add protected-stream manipulation. Defer builds and tests per owner; when authorized execute consolidated JS/native tests and physical-device A/B protocol in docs/modules/PLAYBACK.md. Do not claim mandatory ad removal or freeze resolution without evidence.
