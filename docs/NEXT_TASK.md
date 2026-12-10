# Next Task

## QF-GLOBAL-SKIPPER-016 — accessibility hit areas and hidden tab bar (QF-UI-020, QF-UI-021)

Phase 015 fixed tab-bar clearance on all tabs (simulator-verified) and added keyboard handling that still needs a software-keyboard run (disconnect the simulator hardware keyboard, owner approval for simulator UI).

Next (code + unit/preview validation): give platform header Back/Close and mini-player controls 44 pt hit areas, and hide the floating tab bar from accessibility while a platform page covers it. Verify hit areas in the next approved simulator run, together with the keyboard checks. Then QF-UI-022 (Platforms sheet Done button).

Still pending on device: Prime frozen-ad cover release and "Playback stuck" strip; media error codes from real failures.

Validation rule (owner, 2026-12-10): builds and the relevant unit/JS tests may run on "next" without asking. Simulator UI runs, device runs and pushes still need approval; automatic CI may run on pushes.

Preserve account data, Obsidian Glass, Prime DEBUG-only experimental behavior and dedicated YouTube/YouTube Music paths. Do not claim runtime fixes or universal ad removal without evidence.
