# Next Task

## QF-GLOBAL-SKIPPER-021 — VoiceOver over covered tabs, and keyboard verification

Phase 017: Platforms Done and mini-player Close verified on the iPad simulator. Covered tab pages and bar are marked accessibility-hidden, but the automation hierarchy still lists them; keyboard behavior is still unverified because no on-screen keyboard appears in the simulator (global ConnectHardwareKeyboard=false had no effect).

Phase 018 did preview-verifiable QF-UI-024 polish instead (no simulator approval). Next: confirm with Accessibility Inspector or VoiceOver whether the covered tabs are reachable; if they are, hide them by removing them from the hierarchy or with an accessibility container approach, and re-check. For the keyboard, ask the owner to toggle I/O > Keyboard > Connect Hardware Keyboard in Simulator (or test on an iPhone/iPad) before re-running. Also look at landscape Platforms sheet rows drawn under the floating tab bar. Without simulator approval: QF-UI-024 is done; QF-012 is fixed in source (phase 020); QF-SOCIAL-001 added six social platforms with experimental, off-by-default sponsored-post hiding that needs a signed-in live check; the remaining backlog needs a simulator, device, Instruments, or live provider markup, so ask the owner which access to provide.

Still pending on device: Prime frozen-ad cover release and "Playback stuck" strip; media error codes from real failures.

Validation rule (owner, 2026-12-10): builds and the relevant unit/JS tests may run on "next" without asking. Simulator UI runs, device runs and pushes still need approval; automatic CI may run on pushes.

Preserve account data, Obsidian Glass, Prime DEBUG-only experimental behavior and dedicated YouTube/YouTube Music paths. Do not claim runtime fixes or universal ad removal without evidence.
