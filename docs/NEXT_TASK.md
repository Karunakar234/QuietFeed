# Next Task

## QF-PRIME-STALL-013 — unfiltered comparison

Prime expanded non-fullscreen player now offers a compact Playback waiting recovery strip when the existing native state reports buffering. Reload page and Safari reuse existing user-controlled actions. Reload may restart playback or an ad; no automatic reload, media seeking, or speed changes. The strip is not a deadlock detector and may not appear for stalls without a native buffering event, including Debug bridge isolation. Other providers unchanged. Build/tests deferred.

Add an explicit Debug-only fresh Prime WebView comparison without injected filtering or playback instrumentation, preserving authentication and navigation safeguards. Native/device validation pending.
