# Next Task

## QF-GLOBAL-SKIPPER-002 — scoped provider detection and regression coverage

Owner requested expansion of ad filtering to all 20 non-YouTube platforms. Phase 001 source `8ddaed6` improves existing generic press-only media discovery: connected active media within a local player boundary, including open shadow roots without a play hook; dedicated YouTube paths excluded. Existing Prime experimental DEBUG mode and Spotify-specific handling retained. No builds/tests executed. Prior Prime validation gate remains deferred.

Next: add synthetic regression fixtures for unrelated preview media, shadow players and explicit Skip controls. Audit provider detection boundaries; use confirmed indicators only. Do not assume 16x playback support across providers or bypass provider enforcement. Preserve authentication, Obsidian Glass, YouTube and YouTube Music. Defer builds/tests per owner; automatic CI may run on pushes. Live coverage and actual advertisement removal remain unverified.
