# Next Task

## QF-PRIME-STALL-022 — performance audit

Phase 021 reviewed AdBlocker.swift, WebModel.swift and bundled rules.json. The five native network patterns target DoubleClick, Google Syndication, Google Ad Services and two YouTube ad paths; no explicit Prime playback/CDN endpoint is blocked. Prime DEBUG NoNetworkRules and Unfiltered configurations omit native rule installation; normal and Release behavior remains unchanged. Cold rule compilation attaches asynchronously, so the configuration flag records intent, not proof of attachment before the first request. No confirmed Prime-specific network defect was established by source inspection. Do not add speculative Amazon domain blocks. Signed-in A/B playback validation remains necessary.

Next: inspect Prime observer scheduling, repeated DOM discovery and stale references for confirmed performance defects. Preserve provider playback and YouTube/YouTube Music. Defer builds and tests per owner; execute consolidated JS/native and physical-device A/B validation when authorized. No tests or builds executed during phase 021. Do not claim mandatory ad removal or freeze resolution without evidence.
