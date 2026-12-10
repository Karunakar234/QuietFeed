# Next Task

## QF-PRIME-SKIPPER-007 — validation gate (build deferred by owner)

Phase 005 source `3aae510` adds bounded experimental request/rejection/rollback/restoration diagnostics and native `8f955f5` adds trusted child-frame event codes. Phase 006 reviewed the diagnostic paths and added synthetic rejected-request and restoration-failure/privacy fixtures in `9d53a98`. No tests or builds manually executed. A failed restoration is reported, not guaranteed recovered. The experimental mode remains DEBUG-only via `-QFPrimeExperimentalAcceleration`, with official Skip as the Release default.

Implementation phases 001–006 are addressed; integration is not validated. Do not add speculative provider handling. When authorized, run consolidated JS tests and compatible native Xcode build/tests, then signed-in physical-device A/B validation per docs/modules/PLAYBACK.md, recording actual rate acceptance, progress, audio restoration, failures and normal content playback. Preserve YouTube and YouTube Music. No server enforcement workaround or protected stream modification. Automatic CI may run on pushes. Do not claim actual acceleration, ad removal or stall resolution until measured.
