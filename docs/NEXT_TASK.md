# Next Task

## QF-PRIME-STALL-014 — physical-device comparison

Prime Debug launch argument `-QFPrimeUnfiltered` omits native network content rules and all document-start scripts installed by installScripts, including filter engine, media hooks and progress bridge. Rule updates cannot reinstall scripts; automatic saved-position restore is suppressed in this comparison. Same persistent account store, WebView configuration, native navigation policy and explicit close/park controls remain. Read-only auth check and other native actions remain; not a standalone bare WebKit test. Fresh launch required. Ads will be visible and native progress/history may be absent. Default/Release and other providers unchanged. Native compilation and playback validation deferred.

On a compatible Xcode build and physical iPhone, compare same signed-in title with normal configuration, individual isolation flags, and unfiltered mode; compare Safari. Capture sanitized QF-ENGINE and QF-PRIME-CONFIG markers and playback outcomes. No device access from hosted agent; do not claim observed results. Complete consolidated regression validation after implementation.
