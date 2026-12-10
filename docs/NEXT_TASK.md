# Next Task

## QF-PRIME-SKIPPER-003 — consecutive advertisement lifecycle review

Phase 002 source `918f826` relinquishes experimental rate/mute ownership on pause, readiness loss, player replacement or provider reset; an ambiguous replacement is left untouched for the current detected break. It tracks actual rate and mute writes separately. Fixtures `b5b4467` cover pause and replacement restoration; not executed. DEBUG-only activation remains `-QFPrimeExperimentalAcceleration`; Release remains official Skip only. No builds or tests manually triggered.

Next: review consecutive ad segments and break boundary cleanup, preserving external media preferences and respecting provider controls. Fix only confirmed lifecycle defects. No stream changes or server enforcement workarounds. Preserve YouTube and YouTube Music. Defer builds/tests until authorized; real 16x support and playback behavior require signed-in physical-device validation. Automatic CI may run after pushes.
