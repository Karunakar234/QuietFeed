# Next Task

## Current Phase
QF-MEDIA-FINAL-001: final media pass for YouTube and YouTube Music in Obsidian Glass. Done: headers (YouTube logo/Search/Close; YouTube Music menu/logo/Search/profile/Close, no Open App or Upgrade), portrait and landscape headers, fullscreen entry and exit (see PLATFORM_SKIN).

## Task ID
QF-MEDIA-FINAL-001 — part 2: global mini players

## Objective
On the simulator, using the existing `PlayerSession.minimize/expand/close` path (no new player):
1. YouTube: play a video, minimize, go to Home and another platform; the same video keeps playing in the floating mini player; expand returns to the watch page at the same time; close stops it.
2. YouTube Music: play a song, leave the platform; check what QuietFeed shows (audio-only playback is "Mini-player unavailable" today, QF-SPOTIFY-001 note). If a music mini player is in scope, build it on `PlayerSession` and `MediaPlaybackEngine` state, with real metadata only.
3. Check both in landscape, and Obsidian Glass styling of the floating frame.
Record each result in `docs/modules/MINI_PLAYER.md` and save screenshots under `artifacts/screenshots/obsidian-glass/media-final/`.

## Then
- QF-019 / QF-GLOBAL-AD-002 live check (needs your signed-in device, free account): DEBUG build, play 15+ songs and skip a few; when an ad plays, copy the `[QF-AD]` lines. Expected `ad=yes signal=title|session|label media=detached`. If `ad=no` during the ad, also send the tab title wording you see (no account details).
- QF-PRIME-AD-001 live check (needs your signed-in device): play a Prime title with ads in a DEBUG build and copy the `[QF-AD]` lines; confirm detection, a Skip press if offered, no change to Skip Intro, and stable quality after the ad. Capture any Prime promotion banners for a rule.
- Native PiP (YouTube video, where WebKit allows it) and background audio (YouTube Music): simulator check, then physical device; record as unverified until seen.
- Remaining internal surfaces from QF-OBSIDIAN-SKIN-004: YouTube comments, channel, playlist; YouTube Music library, artist, queue, lyrics, ⋮ menu; keyboard search; iPad.
- YouTube Music section gaps, radio card inset, search field frame. Signed-in device check and the PERFORMANCE.md scroll measurement.

## Known Constraints
No DRM or provider-restriction bypass; no fake controls; never extract provider account data; sign-in pages stay unmodified; Obsidian Glass only; do not fabricate screenshots or measurements.

## Previous Task Results
- QF-GLOBAL-AD-002 (2026-12-07): see CHANGELOG. JS 114/114, Swift 215/216.
- QF-PRIME-AD-001 (2026-12-07): see CHANGELOG. JS 108/108, Swift 215/216.
- QF-MEDIA-FINAL-001 part 1 (2026-12-07): see CHANGELOG. Swift 215/216, JS 102/102.
