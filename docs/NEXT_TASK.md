# Next Task

## QF-GLOBAL-SKIPPER-017 — simulator re-check of recent UI fixes, then polish

Source fixes awaiting a runtime look: keyboard hides the tab bar and is dismissed when opening a platform (needs the simulator hardware keyboard disconnected), mini-player 44 pt hit areas, tabs hidden from accessibility under a full-screen platform, Platforms sheet toolbar Done.

Next: with owner approval for a simulator UI run, re-check those on the iPad simulator (and an iPhone in landscape). Without it, take QF-UI-024 polish items that can be verified by preview (pluralization "1 items", Home empty-search copy, title centring).

Still pending on device: Prime frozen-ad cover release and "Playback stuck" strip; media error codes from real failures.

Validation rule (owner, 2026-12-10): builds and the relevant unit/JS tests may run on "next" without asking. Simulator UI runs, device runs and pushes still need approval; automatic CI may run on pushes.

Preserve account data, Obsidian Glass, Prime DEBUG-only experimental behavior and dedicated YouTube/YouTube Music paths. Do not claim runtime fixes or universal ad removal without evidence.
