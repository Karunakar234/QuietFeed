# Next Task

## QF-GLOBAL-SKIPPER-015 — QF-003 runtime layout checks (simulator)

Media error codes are now captured in diagnostics (validated, committed). User-facing QF-015 classification waits for device diagnostics summaries showing real codes per provider.

Next: with owner approval for a simulator UI run, launch on an iPad simulator and check landscape, split widths (including 320 pt), keyboard over search fields, and mini-player/tab-bar overlap; fix confirmed issues with focused coverage. If simulator UI is not approved, take the next code-only backlog item from `docs/KNOWN_ISSUES.md`.

Still pending on device: Prime frozen-ad cover release and "Playback stuck" strip; media error codes from real failures.

Validation rule (owner, 2026-12-10): builds and the relevant unit/JS tests may run on "next" without asking. Simulator UI runs, device runs and pushes still need approval; automatic CI may run on pushes.

Preserve account data, Obsidian Glass, Prime DEBUG-only experimental behavior and dedicated YouTube/YouTube Music paths. Do not claim runtime fixes or universal ad removal without evidence.
