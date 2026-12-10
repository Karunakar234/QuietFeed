# Next Task

## QF-PRIME-STALL-008 — simulator and engine identity

Owner simulator capture confirms no Prime network probe output and a 30-second preroll stall at 1s with ready=4, network=2, paused=no, seeking=no, buffered=29s. Park occurs after suspected deadlock, not before. Root cause unresolved. DEBUG bundle loader now emits one QF-ENGINE environment, SHA256 of loaded UTF-8 engine and byte count. Compare with shasum -a 256 QuietFeed/Filtering/FilterEngine.js; test actual iPhone, then inspect WKWebView configuration if reproduced. No provider playback changes. Native compilation not executed for this commit.

## QF-PRIME-STALL-004 — native lifecycle isolation

Prime now leaves recommended audio-interruption resumption to its provider player instead of calling play() on the first document media element or optimistically reporting playing. DEBUG fixed lifecycle markers record park, unpark, shutdown, audio interruption and app activation transitions. Other providers unchanged. No confirmed connection to the reported preroll stall; native compilation and device behavior not yet verified. Review polling overhead next, then consolidated validation. If an interruption leaves Prime paused, use its own Play control.

## QF-PRIME-STALL-002 — read-only buffer diagnostics

Added DEBUG-only readyState, networkState, paused/seeking flags and bounded buffered-ahead duration to Prime waiting/stalled/error and suspected-deadlock logs. Main frame reports details; child diagnostics remain event-only. No playback or request changes. Build and tests not yet executed. Reproduce on signed-in iPhone after disabling network probe; compare with filter off and Safari if stall persists. Interpret buffering vs stalled-with-data without claiming root cause.

## QF-PRIME-STALL — isolate DEBUG network probe

Owner reports a mandatory 45s preroll, no Skip, stall at 2s and no progress for 10s. Remove Prime from DEBUG fetch/XHR response inspection to eliminate potential diagnostic overhead; retain event/Skip logging. This is an isolation experiment, not a proven root cause or ad removal. Added a synthetic test for untouched fetch/XHR. Build/test not yet executed. Rebuild and compare signed-in playback with a fresh WebView; record whether the stall persists. If so, compare with the Skip rule disabled and Safari under the same network conditions.

## QF-PRIME-SKIP-ONLY — signed-in playback capability verification

PR #6 merged at 236d417. Hosted PR run 48464998002 passed JavaScript filters; native job failed the Xcode 27 compatibility gate before compilation. On compatible Xcode, build and verify a signed-in Prime session: official Skip availability, delayed Skip, no-Skip breaks, normal playback and mini-player, and whether the provider itself offers playback-speed controls. Do not force seek or rate changes on mandatory ads. No Conceal or Strict native modes. No live capability claim until observed. Preserve YouTube and YouTube Music.

## QF-PRIME-SKIP-ONLY — consolidated validation

Five implementation phases and three additional synthetic regression tests are committed. Production uses official Skip only; the native mode picker, cover and pause controls, presentation bridge state and shared Prime Strict notices are removed. The legacy JS modes remain in the engine for fixture compatibility. Validate full JS suite, native compilation using compatible Xcode, filter toggles, mini-player and signed-in playback. Mandatory ads without Skip still play. No ad acceleration or protected stream modification. No tests or builds on this feature branch verified yet.

## QF-PRIME-SKIP-ONLY — validate single-mode Prime handling

Owner requested removing Conceal and Strict modes. Native app always selects Standard, ignores saved legacy mode choices, removes mode picker and cover/stop UI, and retains the existing automatic official Skip rule. Mandatory ads still play; no acceleration or stream removal is claimed. Legacy engine modes remain for fixture compatibility. Validate native build, rule toggles, mini-player, and signed-in playback. No build or test executed for this change.

## Next phase: QF-PRIME-ADS-017 — natural programme transition

Review current player signal scope, natural ad end and media replacement. Restore normal player visibility when reliable ad signals disappear; no protected stream advancement. Build/tests deferred until planned implementation is complete.

## QF-PRIME-ADS-016 — bounded native cover lifecycle (2026-12-09)

Main-document concealment now has a monotonic seven-second native lease checked by the existing two-second expiry task. Active concealment renews every two seconds; an expired cover clears and requests the existing reveal/audio-restore action without changing playback. Heartbeats cannot reopen a dismissed cover. Main cover events require the current Prime HTTPS WebView; activation and renewal require the enabled skip rule and Conceal preference. Reset lease on navigation, explicit reveal and filter disable. Child-frame expiry remains as before. Added two synthetic heartbeat fixtures; builds/tests deferred. Native timing, throttling, and actual provider playback remain unverified; expiry may reveal a non-skippable ad when reports stop. No stream changes.

## QF-PRIME-ADS-015 — playback-first cover recovery (2026-12-09)

Owner screenshot shows the native advertisement cover, not proof of content playback. Prime ad detection now searches for a visible indicator instead of accepting the first matching element; a user-controlled Show player action releases the cover and restores saved audio for the current detected break, including known covered frames. The next break can be concealed normally. No seek, rate change, stream manipulation or forced playback. A non-skippable ad can still be visible after explicit reveal. Added one synthetic fixture; build and tests deferred. Actual recovery and signed-in playback remain unverified.


## Signed-in iPhone verification (after QF-PRIME-ADS-017)

Native build and tests now pass locally (before the QF-PRIME-ADS-015/016 merge: simulator 235/236, 1 skipped; JS 174/174). Remaining is the physical check, which needs the owner's signed-in iPhone. First free an app slot on the device (the free developer profile is at its installed-app limit) or use a paid team. Then, in a DEBUG build of `main`, play a Prime title with ads and record the `[QF-AD]` lines for: inline and mini-player concealment, sound returning after a natural ad end, delayed or failed Skip, Strict Watch and Leave, switching modes mid-break, and the session surviving a platform switch. System fullscreen and PiP are not guaranteed covered. Record only what is seen.

Also on the device: confirm the YouTube portrait player no longer shows the "More videos" row and drawer, and that the full-screen button works (`WebModel.swift`, style version 9).

## QF-PRIME-ADS-013 — validation checkpoint (2026-12-09)

PR #4, tested source 9366d22: GitHub Actions run 48354344739 JavaScript suite passed 174/174, zero failures, cancellations or skips (job 148483273049; retry job 148495568926 also returned the same totals). Native jobs 148483272998 and 148495566027 both cancelled without recorded steps; logs unavailable (404). No native compilation result or cancellation cause established. Previous Xcode mismatch is historical, not a confirmed cause here. Preserve draft PR until compatible local/native validation or explicit owner merge decision. Current signed-in device verification remains pending. No source changes or further build requested by this documentation-only checkpoint.

## QF-PRIME-ADS-010 / Phase 7 — diagnostics and regression preparation (2026-12-09)

Added trusted DEBUG-only child-frame event codes (native allowlist, no URLs or page text), explicit frame disposal on pagehide, registered-frame check for presentation messages, teardown guards, immediate mode recheck and filter re-enable play hook. Added two synthetic settings regression fixtures. All seven implementation phases committed; no builds or tests executed. Phase 8 must verify JavaScript fixtures and native compilation, then signed-in iPhone inline, mini-player, fullscreen, delayed Skip, consecutive breaks, mode changes, child-frame navigation and audio restoration. Hosted Xcode previously incompatible; do not downgrade or claim live ad removal. No stream modification.

## QF-PRIME-ADS-009 / Phase 6 — active frame settings (2026-12-09)

Register trusted Prime child documents with bounded ephemeral frame references, synchronize revisioned mode and enabled state with targeted WebKit calls, reinstall future document scripts when mode changes, and clear presentation state when filtering is disabled. Keep the Prime engine available in future child documents even when initially disabled. Reject older settings revisions; no page reload. No builds/tests executed. Live frame registration, mode races, rule re-enable and strict pause recovery need validation; no protected stream changes.

## QF-PRIME-ADS-008 / Phase 5 — presentation reliability (2026-12-09)

Prime concealment now covers the app-owned inline and compact mini-player WebView surfaces. Compact cover is icon-only, underlying web accessibility content is hidden while covered, and existing mini controls stay above it. Strict stop expands the mini-player to expose Leave/Watch and prevents minimizing while stopped, including an asynchronous minimize race. Cover copy no longer guarantees mute; Filters explicitly warns that system fullscreen and PiP cannot be guaranteed covered. No attempt to override native fullscreen or provider restrictions. No builds/tests executed; layering, accessibility, fullscreen and real device transitions unverified.

## QF-PRIME-ADS-007 / Phase 4 — scoped shadow media discovery (2026-12-09)

Discover connected media inside recognised Prime player boundaries, including nested open shadow roots and media initialized without a play() call. Prefer active tracked Prime media over unrelated previews; never apply Prime concealment to unscoped media. Reset stale discovery and Skip state when media disappears and associate stall tracking with the selected media. Three synthetic fixtures added; no builds or tests executed. Closed shadow roots, unrecognised provider markup and actual signed-in player selection remain unverified. No protected stream changes.

## QF-PRIME-ADS-006 / Phase 3 — Skip outcome and concealment reliability (2026-12-09)

Prime Conceal gives an initial official Skip a three-second grace interval; persistent ad signals trigger concealment after an unconfirmed attempt. An existing cover stays active while the detected break persists, even if a Skip appears. Official Skip attempts are bounded to two per detected break and reset on signal clear. Strict does not fight an enabled Skip or automatically resume a paused player. Two synthetic regression fixtures added; no builds or tests executed. Actual provider outcome, brief signal loss and retry timing remain unverified. No protected stream changes.

## QF-PRIME-ADS-005 / Phase 2 — trusted player-frame lifecycle (2026-12-09)

Prime-only HTTPS child-frame ad presentation messages are origin-gated against the active platform, main page and enabled skip rule. Native overlay state aggregates independent main/child reports; child reports use ephemeral UUIDs, bounded storage and heartbeat expiry. Explicit Watch ad routes to reporting stopped frames. Navigation, process termination, rule disable and shutdown clear native state. Existing main-frame-only policy remains for every other bridge message. No build or tests executed. Live frame origin, background heartbeat, fullscreen and cross-frame mode updates remain unverified.

Prime reliability roadmap: 1 mode defaults; 2 frame-aware events; 3 Skip outcome and concealment; 4 shadow DOM/media discovery; 5 fullscreen/PiP UI; 6 mode synchronization; 7 sanitized diagnostics and regression fixtures; 8 consolidated validation.

## QF-PRIME-ADS-004 / Phase 1 — consistent mode defaults (2026-12-09)

Conceal is the shared native fallback for absent or invalid Prime mode preferences. Explicit saved Standard, Conceal and Strict choices are preserved. Filters and player settings use the same fallback. UI and rule descriptions explain detection, audio and cover limitations, and the Skip ads prerequisite. No builds or tests executed; signed-in playback unverified. No provider stream changes.


## QF-ADS-002 — player-scoped generic detection (2026-12-09)

Audited 22 registered platforms; YouTube and YouTube Music dedicated paths excluded. Generic press-only detection now requires an active connected media element in a local structural player boundary (`.player`, region/group with exactly one media element, or open shadow root); ad indicators and Skip controls are scoped to that boundary. Added three illustrative regression fixtures for unrelated feed badges, timers and controls. No live provider markup was captured, so provider-specific selectors are not verified; unknown layouts fail open and may miss ads. No build or tests executed. Source commits de139c2 and 417e790.


## Next phase: QF-ADS-011 — complete remaining Prime fixtures

Run 48339635932: 161 passed, 0 assertion failures, 1 file cancelled at 120 seconds. Prime fixtures passed through concealment stall recovery before the file deadline. Extend the file budget to 240 seconds without dropping fixtures; iOS job was queued at inspection. Verify fresh CI before merging.

## QF-ADS-009 — consolidated validation retry

First CI run 48335600337: 123 passed, 3 cancelled, no assertion failures; iOS cancelled. Increase file-level test timeout to 120 seconds and guard the location read during teardown. Inspect retry results before merging.

## QF-ADS-008 — consolidated validation

Implementation phases 1–7 committed. Draft PR #3 opened for validation. The previous head included a CI skip marker; this documentation commit deliberately omits it to request the PR workflow. Review branch diff against main, run JS regression tests and fix failures, then run one consolidated iOS build and Swift suite on a compatible Xcode runner. Keep YouTube and YouTube Music regression coverage. Do not merge unverified changes. Signed-in physical-device verification remains separate; do not claim protected stream ad removal or measured performance without evidence.

## QF-ADS-007 — bounded filtering and diagnostics (2026-12-09)

Source commit 67ccddef: bounded non-YouTube scan queues, stale media cleanup, idle Spotify gating, bounded diagnostic deduplication, response-size guard, one-time XHR listeners and banner observer configuration on rule updates. Added banner toggle regression fixture. No build, tests or profiling executed. Shared engine regression and signed-in provider captures remain pending.

## QF-ADS-006 — local provider metrics (2026-12-09)
Source 970c0f4. Weekly local counters distinguish observed breaks, attempts, unconfirmed attempts, unavailable Skip, conceal requests and filtered items. No verified removal metric. Main-frame bridge uses native platform identity; YouTube and YouTube Music excluded. Swift and JS fixtures added; no tests or builds executed.

## QF-ADS-005 — audio session safety (2026-12-09)
Source fd54e75; fixtures f713e06. Spotify prefers its tracked audio player over unrelated previews, avoids automatic resume and playback-rate restoration it does not need, restores mute on page exit, and isolates restoration errors. Amazon Music and Pandora live player evidence pending; no invented selectors or verified removal claim. No builds or tests executed.

## QF-ADS-004 — Prime playback recovery (2026-12-09)
Source d88f412; fixtures 54efb12. Preserve volume changes, restore replaced media, handle delayed Strict pause and resume only the stopped media. No tests or builds run. Other streaming providers still need live player markup and playback verification.

## QF-ADS-003 — banner safety (2026-12-09)
Source 0ffa045; fixtures fe4d1db. Existing banner filters protect media and controls for five providers. No tests or builds run; Instagram signed-in markup pending.

## QF-ADS-001 — non-YouTube ad lifecycle (2026-12-09)

Source changes committed on `qf-ad-improvements-deferred-build`: generic press-only providers require explicitly labelled ad Skip controls; disabled controls surface a strict notice; notices and Prime cover/audio state clear on filter disable or missing media; an enabled Prime Skip releases concealment. Four global regression fixtures added. No build or tests run by owner request. Dedicated YouTube/YouTube Music paths unchanged; shared engine regression validation pending. No claim of server-inserted ad removal.


## Current Phase
QF-STREAMING-EXPANSION-001, in priority order. Priority 1 (Prime ad investigation) is done as far as the simulator allows; QF-PRIME-AD-002 stays open for the device run.

## QF-PRIME-ADS-003 device follow-up (next)
Confirmed on the iPhone: Conceal cover and mute, Strict pause and Leave (see AD_HANDLING). Still to check, from an Xcode run with QuietFeed kept open:
1. Conceal: let one ad end on its own; expect `handling-end reason=ad-ended` and sound back when the programme resumes. Also landscape/fullscreen and a consecutive break.
2. Strict: tap Watch Ad; expect `strict-resume result=played` and the ad playing to the end without another pause.

## QF-PRIME-ADS-DEBUG-001 (2026-12-09)
- **Findings:**
  - Prime ads are server-inserted and Prime offers no Skip.
  - On the iPhone: two mid-roll breaks of 90 s, content resumed after each, and no deadlock. The earlier deadlock lines were a trace bug, now fixed.
  - Detector false positive fixed (an "Ad" text outside the player).
- **Tests:** JS 136/136 (pre-roll, mid-roll, enabled Skip once, false positive, deadlock, stall with progress, sanitised lines).
- **Unresolved:**
  - Ad removal is not possible (provider-enforced).
  - The countdown label is not read inside the player.
  - Duplicate `ad-end` lines from the child frame.
- **Done 2026-12-09:** countdown read on the device (`countdown=90s`), child-frame lines removed, false deadlock gone.
- **Next:** confirm one `ad-end` line on a run that reaches the end of a break.

## QF-PRIME-AD-005 (2026-12-08)
Audit reconciled (see AD_HANDLING); deep-scan cache and rules.json network blocks done. Device run done (pre-roll, consecutive, mid-roll over about 21 min; all provider-enforced, no Skip, no stalls). Remaining: push local HEAD to GitHub when the owner chooses (109 commits ahead).

## QF-PRIME-AD-003 (2026-12-08)
Video ads are server-side inserted (unsupported); the trial promo is hidden. Next: run the same DEBUG probe on Netflix, Disney+, Hulu, HBO Max, Paramount+, Peacock, and the new services with ads (Tubi, Pluto TV), and record client- vs server-side delivery for each. Then block only independent ad requests that playback does not wait on, with a fixture per rule.

## Earlier: QF-ZERO-ADS-001, device run (blocker)
Physical-iPhone Prime Video diagnostics are required and cannot be done from this environment. On your iPhone: run a DEBUG build, play a Prime title with ads, and send the `[QF-AD]` lines. Look for `kind=skippable` or `skip=visible` (a real Skip appeared), `strict=notice outcome=not-removed` (an enforced ad), and `recovery=ad-ended`. Also check the new notice and Leave on that ad.

## Next steps
Done 2026-12-08: Strict hold on Prime confirmed on the simulator; Spotify 100-transition fixture.
- Per-provider ad statistics (detected, skipped, stopped) instead of hidden items only.
- Device: signed-in Prime and Spotify runs with `[QF-AD]` lines.

## Queued: QF-GLOBAL-SKIN-004, in-page skins
The header part is done for every platform (logo-only capsule; account in page actions). Next: a scoped, versioned Obsidian Glass page skin for the platforms whose own pages clash most, starting with Tubi, Twitch, and ETV Win. Capture their markup with the DEBUG tap logger first, reuse the `--qf-*` tokens and the YouTube skin's structure, keep the provider's layout, and guard each with a skin-rules test.

## Done 2026-12-08
- QF-GLOBAL-SKIN-004 header: logo-only capsule on every platform; see CHANGELOG.
11 platforms added (aha, ETV Win, Sun NXT, Apple TV, Tubi, Pluto TV, ZEE5, Pandora, Amazon Music, Twitch, Crunchyroll); see CHANGELOG.

## Next (for the new platforms)
- Pluto TV: auto-press "Continue On Web" (a click rule like Prime's "play here"), after capturing the button.
- Per platform: sign-in through the in-app flow, then playback of one free title (Tubi, Pluto TV, Twitch need no subscription) on the simulator, recording fullscreen and mini-player behavior.
- Obsidian Glass skins only where a platform keeps its own dark layout readable; start with Tubi and Twitch.

## Then
Priority 2: shared platform registry. Extend `Platform` and rules.json with category, regions, and capability fields (auth method, search, PiP, background audio, ad handling, compatibility status), validated by tests. Duplicate IDs and non-HTTPS URLs fail. Home and views read capabilities instead of hard-coded platform IDs. No new platforms in this step.

## Queue (QF-STREAMING-EXPANSION-001)
- P3: US movies and free streaming (Apple TV, discovery+, STARZ, AMC+, BET+, Tubi, Pluto TV, Roku Channel, Plex, Xumo Play). Each verified by loading its official site in the simulator before it is registered; compatibility starts UNVERIFIED.
- P4: Indian and regional (aha, Sun NXT, ZEE5, SonyLIV, YuppTV, JioHotstar, Hoichoi, ETV Win). Check US availability; never bypass geo restrictions.
- P5: music and audio. P6: live TV and sports. P7: social, anime, other.
- P8: Discover Platforms and Custom Platform. P9: per-provider auth and playback checks. P10: performance and security audits.
- Ad statistics split by provider (detected, filtered, skipped, failed, unsupported). Spotify 100-transition regression test.

## Earlier Phase
QF-AUTH-BROWSER-001 (partial, 2026-12-08): in-app sign-in tabs, pop-ups and the login chooser are in. Remaining: sign-in persistence checks per platform on a real account, iPad and landscape, Retry in the chooser, memory-pressure and MFA checks, and screenshots of tab switching.

## Previous Phase (kept for reference)
QF-MEDIA-FINAL-001: final media pass for YouTube and YouTube Music in Obsidian Glass. Done: shared floating capsule header for YouTube and YouTube Music (QF-UNIFIED-HEADER-010, portrait and landscape), no Open App or Upgrade, fullscreen entry and exit. YouTube minimize to Home was seen playing in the mini player (see PLATFORM_SKIN).

## Task ID
QF-MEDIA-FINAL-001 — part 2: global mini players

## Objective
On the simulator, using the existing `PlayerSession.minimize/expand/close` path (no new player):
1. YouTube (minimize to Home seen playing, 2026-12-08): go on to another platform; the same video keeps playing in the floating mini player; expand returns to the watch page at the same time; close stops it.
2. YouTube Music: play a song, leave the platform; check what QuietFeed shows (audio-only playback is "Mini-player unavailable" today, QF-SPOTIFY-001 note). If a music mini player is in scope, build it on `PlayerSession` and `MediaPlaybackEngine` state, with real metadata only.
3. Check both in landscape, and Obsidian Glass styling of the floating frame.
Record each result in `docs/modules/MINI_PLAYER.md` and save screenshots under `artifacts/screenshots/obsidian-glass/media-final/`.

## Then
- QF-UNIFIED-HEADER-010 follow-ups: signed-in check of YouTube's avatar sheet and YouTube Music's account menu from the capsule; YouTube's Home menu fallback; YouTube's search-results filters (they lived in the hidden bar); iPad portrait and landscape.
- QF-019 / QF-GLOBAL-AD-002 live check (needs your signed-in device, free account): DEBUG build, play 15+ songs and skip a few; when an ad plays, copy the `[QF-AD]` lines. Expected `ad=yes signal=title|session|label media=detached`. If `ad=no` during the ad, also send the tab title wording you see (no account details).
- QF-PRIME-AD-001 live check (needs your signed-in device): play a Prime title with ads in a DEBUG build and copy the `[QF-AD]` lines; confirm detection, a Skip press if offered, no change to Skip Intro, and stable quality after the ad. Capture any Prime promotion banners for a rule.
- Native PiP (YouTube video, where WebKit allows it) and background audio (YouTube Music): simulator check, then physical device; record as unverified until seen.
- Remaining internal surfaces from QF-OBSIDIAN-SKIN-004: YouTube comments, channel, playlist; YouTube Music library, artist, queue, lyrics, ⋮ menu; keyboard search; iPad.
- YouTube Music section gaps, radio card inset, search field frame. Signed-in device check and the PERFORMANCE.md scroll measurement.

## Known Constraints
No DRM or provider-restriction bypass; no fake controls; never extract provider account data; sign-in pages stay unmodified; Obsidian Glass only; do not fabricate screenshots or measurements.

## Previous Task Results
- QF-UNIFIED-HEADER-010 (2026-12-08): see CHANGELOG. Swift 217/218, JS 114/114.
- QF-GLOBAL-AD-002 (2026-12-07): see CHANGELOG. JS 114/114, Swift 215/216.
- QF-PRIME-AD-001 (2026-12-07): see CHANGELOG. JS 108/108, Swift 215/216.
- QF-MEDIA-FINAL-001 part 1 (2026-12-07): see CHANGELOG. Swift 215/216, JS 102/102.
