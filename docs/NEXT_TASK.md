# Next Task

## Current Phase
Phase 29 — Ad Handling (QF-023, QF-024). The skip-button mode, sanitized diagnostics, and the platform audit are built. Live verification needs a signed-in or ad-serving session on a device, so it is pending. Phase 28 (compact native media) and Phase 27 remain partial.

## Task ID
QF-HEADER-009 — Decide the YouTube Music provider header rows (guide, sign-in, overflow) and continue QF-HEADER-008

## Current objective (unblocked)
QF-HEADER-008 hid the duplicate provider search on the YouTube Music home (adapter v2). The guide button, sign-in link, and overflow menu are kept on purpose. Remaining decision: whether to hide the overflow menu (provider settings, no QuietFeed equivalent yet), and whether to keep the guide. Simulator checks already recorded.

## Deferred: QF-AD-002 — Capture provider ad markup and decide the existing seek and speed behavior

## Objective
Capture the ad and Skip markup for the seven providers without rules, and the live behavior of the four with rules, using a debug build on a device signed in with the user's own account. Then add narrowly scoped rules, and resolve QF-024.

## Blocker
Needs your device. Please run a debug build, signed in with your own account, play until an ad plays on each platform, and send the `[QF-AD]` lines from the console around each ad (status codes only). Also decide QF-024: move YouTube, YouTube Music, and Spotify to skip-button mode, or keep the current seek and speed behavior and document its compliance basis.

## Required Changes (once unblocked)
1. For each platform, record the sanitized `[QF-AD]` lines and the ad state observed.
2. Capture the Skip control's attributes and structure with a temporary probe (counts and attribute names only; no text, URLs, or account data). Remove the probe before commit.
3. Add a `skip_ad_button` rule per platform with `selectors` (the control) and `ad_selectors` (the ad indicator), only for controls seen. Fixture-test each rule in `Tests/js` with deterministic markup.
4. Re-check on device: skip clicked once, no unrelated control clicked, playback continues after the ad.
5. Update `docs/modules/AD_HANDLING.md` with the verified matrix and the device results.

## Acceptance Criteria
Each rule backed by captured markup and a fixture. Device results recorded separately from simulator results. No fabricated live results. JS suite and build pass.

## Required Tests
`npm test` in `Tests/js`. Swift `SkipAdButtonRuleTests`. Build-for-testing. Device checks are manual and recorded separately.

## Known Constraints
Simulator results are not device results. Do not seek, speed up, or mute ads on providers other than those already covered. Do not bypass DRM, subscription, or provider restrictions. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-AD-001 (2026-12-06, uncommitted, built): skip-button mode with 11 fixtures; sanitized [QF-AD] diagnostics for all platforms (DEBUG only); removed the URL-logging Spotify dump; audit of all 11 platforms in `docs/modules/AD_HANDLING.md`. JS 69 of 69; Swift `SkipAdButtonRuleTests` 2 of 2.
- QF-NATIVE-005I (`656bb10`, partial): three platform tabs; capsule Dynamic Type capped.
- QF-NATIVE-005I.1 and earlier 005 sub-tasks: see ROADMAP.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on your `AUTH-STATUS youtube_music` line.
- QF-024: existing YouTube, YouTube Music, and Spotify seek and speed behavior needs a compliance decision.
- QF-HEADER-008 partial: provider search hidden (adapter v2). Guide, sign-in, and overflow kept on purpose; see the decision above.
- Delete confirmations (weekly insight data, everything stored): converted to alerts with Cancel; not yet checked on the simulator (Settings route not reached).
- QF-018, QF-019 (Spotify live ads), QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks, and QF-AD-002 above.

## Not Yet Started (in dependency order)
QF-AD-002 (blocked on device), QF-AUTH-001 (blocked), QF-NATIVE-005J, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-AD-002 once you send the device logs and the QF-024 decision.
