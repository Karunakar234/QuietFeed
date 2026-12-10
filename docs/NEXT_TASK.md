# Next Task

## QF-PRIME-SKIPPER-004 — playback stall protection review

Phase 003 reviewed observed ad-break boundaries and added two synthetic fixtures in `3239ce1` for independent rate/mute restoration and persistent provider rejection across continuous ad evidence. No confirmed additional production lifecycle defect established; engine unchanged. Tests unexecuted.

Next: review experimental stall detection and restoration, including elapsed time ownership, paused and buffering media, and failure cleanup. Fix confirmed defects only, never retry against provider rejection or manipulate protected streams. Preserve YouTube and YouTube Music. DEBUG-only activation remains `-QFPrimeExperimentalAcceleration`. No manual builds/tests per owner; automatic CI may run after pushes. Signed-in physical-device validation remains pending.
