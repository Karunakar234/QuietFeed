# Next Task

## QF-GLOBAL-SKIPPER-021 — live evidence round (owner session needed)

Live evidence remains needed for the items below. Independent audit continues: QF-GLOBAL-SKIPPER-022 fixed hidden indicator masking; next inspect scoped Skip fallback and restoration. Shutdown fixture `978a510` added, unexecuted.

1. **Social (QF-SOCIAL-001/002/004):** check sign-in and the edge-to-edge layout on Facebook and TikTok while signed in; capture TikTok's X-only "get the app" dialog markup. DEBUG build, signed in, scroll each social feed until an ad shows; send `mode=label-probe` lines. Then adjust `hide_sponsored` selectors and decide default-on per platform.
2. **Prime (QF-PRIME-ADS-019, QF-GLOBAL-SKIPPER-009):** signed-in iPhone in Conceal mode; frozen ad releases the cover; "Playback stuck" strip appears and clears.
3. **Simulator UI (owner approval; turn off I/O > Keyboard > Connect Hardware Keyboard first):** keyboard hides the tab bar; search keyboard dismissed on opening a platform; VoiceOver over covered tabs (QF-UI-021); landscape Platforms sheet; Filters large title.
4. **Media error codes (QF-015):** diagnostics summaries after real playback failures.

5. **Upstream (merged 2026-12-10, origin `9778273`):** non-YouTube provider filtering audit (social ad-break gap fixed in QF-SOCIAL-007; continue with remaining providers) — review verified provider indicators, scoped Skip controls and restoration paths; PiP fixes `90ffd45`/`4cb4448` unverified at runtime; direct WebView shutdown and SwiftUI callback fixtures pending.

Validation rule (owner, 2026-12-10): do not manually build or run tests until explicitly authorized. Simulator UI runs, device runs and pushes still need approval; automatic CI may run on pushes.

Preserve account data, Obsidian Glass, Prime DEBUG-only experimental behavior and dedicated YouTube/YouTube Music paths. Do not claim runtime fixes or universal ad removal without evidence.
