# Next Task

## Current Phase
Phase 29 (ad handling, partial). YouTube and YouTube Music now use skip-button mode (QF-024 decision "a", 2026-12-06). Spotify stays on the generic path.

## Task ID
QF-019 / QF-AD-003 — Spotify and Instagram ad removal (blocked on a signed-in probe run)

## Blocker
Spotify has no verified structural ad indicator. Its only signal is label text, which the skip-button mode does not use. Spotify therefore cannot move to skip-button mode yet. A reported Spotify ad was not reproduced in the simulator.

## Objective (once unblocked)
The ad probe is built (DEBUG only; see `modules/AD_HANDLING.md`). Run it signed in on Spotify (until an ad plays) and Instagram (until a sponsored post shows), and send the `mode=probe` lines. From them, add a removal rule for each, as `get_watch` was handled for YouTube, with fixtures.

Earlier plan: On a debug build with your own account, play until an ad plays and copy the `[QF-AD]` lines from the console around it (filter `QF-AD`). Send the lines only. From them, find a structural ad element and add a `skip_ad_button` rule for Spotify with `selectors` and `ad_selectors`, with fixtures.

## Relevant Files
`QuietFeed/Filtering/rules.json` (Spotify rules), `QuietFeed/Filtering/FilterEngine.js` (`skipPlaybackAd`, `checkSkipButtonAd`), `Tests/js/ad-skip-button.test.js`. Docs: `docs/modules/AD_HANDLING.md`, `docs/KNOWN_ISSUES.md` (QF-019).

## Known Constraints
Simulator results are not device results. Do not record URLs, page text, labels, or account data. Do not add a Spotify rule from label text alone.

## Previous Task Results
- QF-024 (2026-12-06): YouTube ad schedule removed from `get_watch` and `player` responses. Simulator: `removed=3`, no ad, video played. Not checked on device or YouTube Music.
- QF-024 (2026-12-06, decision "a"): YouTube and YouTube Music moved to `skip_ad_button`. Only the visible Skip Ad control is pressed. Seek, speed, and mute are removed for these two. `npm test` 71/71; build passes; `RunSomeTests` 6/6. Not verified live.
- QF-023 (partial): skip-button mode and sanitized `[QF-AD]` diagnostics; 11 fixtures.

## Found But Not Yet Fixed
- QF-AD-002: device `[QF-AD]` logs for YouTube and YouTube Music are needed to confirm the new selectors. Rules for Instagram, Netflix, HBO Max, Disney+, Hulu, Paramount+, and Peacock need captured markup.
- QF-AUTH-001 and QF-HEADER-013: signed-in session needed.
- Report an Issue: its label overstates the action. Decision needed: rename, or add a share of the sanitized summary.
- Fullscreen hiding of platform bars: not checked.
- QF-018, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002, QF-DEVICE-PLAY-001, QF-014, QF-RELEASE-001, QF-AD-002, QF-AUTH-001, QF-HEADER-013, QF-019 (Spotify log).

## Next Recommended Task
QF-019 once you send a Spotify `[QF-AD]` log from a real ad.
