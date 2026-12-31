# Ad Handling

## V6.17 Fire TV audit and V6.18 provider adapters (2026-12-25)

- V6.17: no Fire TV change. The TV app (`QuietFeedFireTV/`, Kotlin) opens Prime in `com.amazon.avod` and loads `legacy-filter-assets`, so the V6 Prime contracts do not apply there. Changing the pinned assets needs the owner's decision.
- V6.18 adapters: video providers use `RuleSet.withGlobalAdProtection` (press-only, `mediaUntouched`), one switch per provider, and are DRM-safe. Spotify's `fastForwardAdMedia` (Spotify branch only) watches `volumechange`. An unmute during the ad sets `userAudio`, which stops re-muting, and `restoreMedia` then leaves the mute alone. The YouTube path (`!saved.spotify`) is unchanged.

## V6.15 Prime testing laboratory (2026-12-25)

- `skipPlaybackAd` calls `primeHandleAd` inside a try. On an exception it logs `handling-fault` and runs `primeRelease('engine-fault')`, which restores every owned property and posts the cover and stop as inactive. Checks continue.
- Lab (`Tests/js/twin/prime-lab.js`): faults `mute-throw`, `mute-ignore`, `rate-throw`, `rate-ignore`, `pause-throw`, `frames-throw` and `ready-throw` (engine requests only; restores and simulated user actions are unaffected). Also `minimize(script, fails)` and `differential(stable, candidate, seeds, {policies, faults})`. CLI: `node Tests/js/twin/prime-lab.js <git-ref> <seeds>`. The twin now records throwing timer callbacks as `uncaught-exception`, as a browser would report them.

## V6.14 Prime bounded model check (2026-12-25)

- `primeTransition` also carries `stopped` (the transaction stopped, or had `stopSpent`) through `gap` and `confirm` into `claim`, which sets `transaction.stopSpent`. A Strict break pauses at most once, across player gaps. A gap still withdraws Watch ad: the stop is posted inactive, because the player may never return.
- Model (`Tests/js/twin/prime-model.js`): Strict alphabet ad, end, gap, resume, resume-stale, resume-twice, user-play, user-pause and title. Conceal alphabet ad, end, gap, reveal, reveal-stale, reveal-twice, user-unmute and title. Observables: engine pauses and plays, the active stop, the cover, and mute outside an ad. Bounds: one player element, no concurrent frames, events settle within one 1.1 s check, and timers (stale, stall) are out of scope. Retained counterexamples are in Tests/js/prime-model.test.js.

## V6.13 Prime failure quarantine (2026-12-25)

- `state.primeQuarantine = { mute, pause }`, set via `primeQuarantine(capability, reason)`, which logs `capability-quarantined`. Mute is quarantined on a thrown write (`request-failed`), a write that reads back as not muted (`ignored`), or a mute stall (`no-progress`). Pause is quarantined on a throw or on being ignored by the same connected player with the same source; a replacement is not a fault. `primeAccelerationQuarantined` is unchanged. A user `volumechange` override never quarantines.
- WebModel's DEBUG child-frame diagnostic allowlist adds `capability-quarantined` and `ad-segment`.

## V6.12 Prime digital twin (2026-12-25)

- Twin (`Tests/js/twin/prime-twin.js`, test-only, never bundled): `scenario(seed)` generates one to three breaks with segments, Skip timing and disturbances: pause, unmute, rate reset, gap, hide, Watch ad, Show player and title change. `replay(script, policy)` uses virtual `setTimeout`, `setInterval`, `Date.now` and `performance.now`. It checks for play without Watch ad, a pressed non-ad Skip, muted or wrong-rate content 3 s after an ad, intervention while hidden, seeks, and pauses outside Strict. `shadow(trace, candidate)` only returns would-be commands. `accept` rejects a candidate that adds false actions or violations.
- 12-seed comparison (`node Tests/js/twin/prime-twin.js 12`), simulated only:

| policy | runs | violations | false actions | skips | audible ad steps | commands |
| --- | --- | --- | --- | --- | --- | --- |
| observe | 12 | 0 | 0 | 0 | 1460 | 0 |
| standard | 12 | 0 | 0 | 12 | 737 | 12 |
| conceal | 12 | 0 | 0 | 12 | 227 | 46 |
| strict | 12 | 0 | 0 | 7 | 198 | 24 |
| accelerate | 12 | 0 | 0 | 10 | 214 | 74 |

## V6.11 Prime adaptive strategy (2026-12-25)

- `primeTransition` carries `rejected` from a transaction (`accelerationRejected`) through `gap` (suspected) and `confirm` into the next `claim`. The new transaction for the same break starts rejected. `reset` and `release` clear it, so the next break may try once.
- Strategy order (fixture-checked): rules disabled means no action; an eligible Skip comes before acceleration, Conceal or Strict; ineffective acceleration rolls back and is never retried in the break. Outcomes are logged as `not-removed`, and no `adMetric` counts acceleration or savings.

## V6.10 Prime ad classification (2026-12-25)

- `PRIME_AD_LABEL` matches a whole label with an optional segment (`N of/de/von/sur/di/van/z/av/af// M`), a countdown and a "remaining" suffix. Supported words: ad, advertisement, anuncio, publicidad, werbung, publicité, annonce, pubblicità, annuncio, anúncio, publicidade, advertentie, reclame, reklama, annons, reklame, mainos, 広告, विज्ञापन, ప్రకటన and விளம்பரம். It applies only when `findPrimeAdLabel` receives a Prime owner. Generic providers keep the English pattern. "Anzeige" (German for display) is deliberately excluded.
- `PRIME_LOCAL_AD_SKIP` is an exact list of localized Skip Ad labels. `PRIME_NON_AD_SKIP` adds localized intro, recap, credits, preview and next-episode terms, used only in Prime's `isAdSkip` and `primeSkipChoice`. `NON_AD_SKIP` is unchanged for YouTube and other providers.
- `primeSegment` parses the segment, and `state.primeSegment` logs `ad-segment segment=N total=M` on a change within a break. The value resets when the ad ends. The break, its cover and its acceleration sample continue.

## V6.09 Native watchdog (2026-12-25)

- `primeClearStall` posts `primeStall` inactive when the media is missing, on pagehide and on a title change. A measured stall re-posts as active every `PRIME_STALL_RENEW_MS` (5 s), main frame only.
- `WebModel.setPrimeStall` keeps a `PrimeUILease` of 12 s on the monotonic clock, with one cancellable expiry task. `applicationBecameActive` releases a lapsed lease at once, for example after PiP or background. Shutdown, load start and process termination clear it. `adNoticeActive` is also cleared on termination, didCommit and shutdown. Nothing reloads, seeks or plays.
- Audit result: native code does not handle `primeAdCover`, `primeCoverHeartbeat`, `primeAdStop` or `primeFrameAdState`. The child-frame registry stays bounded at 16 and is cleared on commit, termination and shutdown.

## V6.08 Prime monitoring (2026-12-25)

- `primeMonitor(media, countdown, now)` runs inside `primeHandleAd` (non-Standard modes only) and needs no new timers. It records elapsed (normal or gap at 5 s), position, countdown, frames (`getVideoPlaybackQuality().totalVideoFrames`), audio, buffer (readyState), player, navigation, intent, lifecycle (visibilityState), pressure (always unknown) and age. Every read goes through `primeRead`, so a missing API or a throwing getter becomes `unknown`.
- Decisions use only measured evidence. `lifecycle=hidden` blocks a new break transaction, the Strict stop and the acceleration request. `frames=stuck` (visible, same media, position up 2 s or more, no new frame for 6 s) runs `primeRelease('frames-stuck')` for Conceal and an acceleration rollback with the same reason. `elapsed=gap` resets the countdown-effectiveness sample and the frame baseline.
- `window.__stillfeed.primeSignals()` returns a copy of the last snapshot, enums only. The sample holds one media reference and is cleared on title change.

## V6.07 Prime transactions and compensation (2026-12-25)

- `primeWatch` listens for `volumechange` and `ratechange` on each element this break writes. An event whose current value is not the written value (muted on, or rate 16) ends ownership of that property: Conceal entries become `userOwned`, and acceleration clears `rateOwned` or `muteOwned`. The break's own writes never release themselves.
- `primeForgetSaved` and `primeRestoreAcceleration` remove the listeners before restoring. Every property is restored in its own try, so a throwing or ignored setter quarantines acceleration (V6.13) without skipping the next property or element.
- Conceal stops re-muting after any user-owned change in the break, which is logged as `mute-reverted reason=audio-reset`.

## V6.06 Prime session fencing and user intent (2026-12-25)

- Each concealed break issues an ephemeral `coverID` in `primeAdCover` and child `primeFrameAdState`. `primeRevealPlayer(coverID)` ignores untagged and older IDs. A concealed break does not start without `crypto.randomUUID`.
- After a Strict stop, a `play` event on the stopped media (the person used the provider's own control) consumes the stop. It posts `primeAdStop` inactive and logs `strict-resume result=user`. A later `primeResume` with that stopID does nothing, so a manual pause is never overridden. `primeEndAd` removes the listener.
- `checkLocation` calls `primeTitleChanged`. A Prime pathname change runs `primeEndAd('navigation')` (to idle, so Show player does not carry over) and resets Skip attempts. A query-only update keeps the break. A media gap still keeps a released break (V6.03).
- Call and other interruptions: Prime is excluded from native automatic resume, and the page never calls `play()` except in an accepted `primeResume`.

## V6.05 Prime settings delivery (2026-12-25)

WebModel reserves a revision via beginPrimeSettings before sending syncPrimeSettings. Main documents use the main target and may receive serialized rules. Children require their registered UUID and receive mode and activation only. The Swift task checks its revision, frame ownership and a two-second ContinuousClock deadline before dispatch. The receiving page independently allows two seconds from reservation using performance.now(). These are separate local bounds, not an end-to-end latency guarantee. One ticket and a revision high-water mark per document prevent replay. A newer reservation supersedes the previous one. pagehide cancels the reservation and retires the child ID. Foreground and cache restoration reconcile current settings. Tickets prevent stale delivery and do not authenticate page code.

## V6.04 Prime action validation (2026-12-25)

The Prime engine resolves a single playing media element in known player boundaries, or a unique paused candidate if none plays. Conflicts suspend action and release owned effects. Controls and labels must belong to the same nearest recognized player. Enabled controls are counted across selectors and plain text, including discovered open shadow roots. Hidden ancestors and disabled shadow hosts disqualify controls. Before acting, recheck the transaction, player, media source, evidence and selected control. Keep testing provider markup changes and shadow-root cache timing on device.

## V6.03 Prime break coordination (2026-12-25)

FilterEngine.js tracks idle, suspected (media gap), confirmed, intervening, recovering and released break states. Recovery detaches the old transaction before restoring properties. A temporary gap preserves a user release. Recheck media after synchronous Skip and pause callbacks. A Strict stop issues an ephemeral stopID through primeAdStop and child frame state. Any caller must capture it when presenting Watch ad and return that same value to primeResume(stopID). Never look up a newer token at delivery. Untagged, repeated or stale commands are ignored. Current WebModel selects Standard or experimental acceleration only. Historical Strict UI notes below do not establish current availability.

## Prime Video V6 plan and acceleration isolation (2026-12-25)

See the [V6 register](../prompts/QUIETFEED_V6.md). A failed acceleration request, silent mute rejection or failed restore disables experimental acceleration for the current document only. Original controls remain available. A failed browser setter may leave the player changed until the user or provider resets it. Normal pauses, user changes and player replacement alone do not quarantine a capability.

## QF-SOCIAL-007 — Facebook like the real app: ads only (2026-12-11)

Owner request: Facebook must not hide videos or Reels; handle ads only. Removed Facebook Hide Reels, Hide Watch, One reel at a time and Hide suggested posts (all from QF-SOCIAL-006). Facebook keeps the global ad protection, `hide_sponsored` (now **on by default** by owner choice; exact "Sponsored" label only, still experimental and unverified on a live feed), the edge-to-edge layout and Stay in QuietFeed. TikTok's One video at a time is unchanged. Also from the non-YouTube audit: on social feeds a bare "Ad"/"Sponsored" tag next to a playing video is no longer treated as a playback ad break (it inflated detected-break metrics and could raise Strict notices); provider ad-break signals and Skip Ad presses still apply. New fixtures in `global-ad-protection.test.js`; tests updated. JS 231/231; native 260/261 (1 skipped live YouTube probe). Not confirmed: that the new social ad-break fixture fails without the fix (verification command blocked by a hook timeout).
## QF-GLOBAL-SKIPPER-022 — visible scoped ad indicators

Source `b38cd02` searches visible indicators for generic press-only providers instead of allowing a hidden first match to mask a visible timer. Prime and dedicated YouTube paths unchanged. Synthetic regression fixture `d0fea52` added; no tests or builds executed. Live provider behavior unverified.

## QF-SOCIAL-002 — sponsored-label probe for live verification (2026-12-10)

DEBUG-only `mode=label-probe` lines (with ad diagnostics on, on Instagram, Facebook, X, Reddit, Threads, TikTok, LinkedIn): every 3 s, each element whose whole text or aria-label is exactly "Sponsored", "Ad" or "Promoted" is logged once with the label word, `via` (text/aria), whether `hide_sponsored` is on, whether its selectors reach the post (`covered=depthN` or `no`), and up to 10 ancestors as tag + role + data-testid/data-e2e/data-pagelet with digits masked (`FeedUnit_#`). Never logged: post text, URLs, names, IDs, account data; capped at 64 distinct lines. Release builds never enable it. Fixtures: 3 new (structure logged, rule coverage, silent without diagnostics); JS 227/227.

How to use: DEBUG build on a signed-in device, open a social platform, scroll until an ad appears, filter the Xcode console for `mode=label-probe`, and send the lines. If a label word is visibly shown but no line appears, the provider is scrambling the label (expected on Facebook).

## QF-SOCIAL-001 — social platforms and experimental sponsored-post hiding (2026-12-10)

Owner request: add Facebook and other social apps and remove their ads. Added Facebook (m.facebook.com), X, Reddit, Threads (threads.com; Instagram sign-in host allowed), TikTok and LinkedIn; each base URL answered 200 before registration. Every new platform receives the existing global press-only ad rule plus network blocking. New rule field `label_matches`: a `hide` rule hides a matched feed container only when a short element's whole text or an `aria-label` (≤ 24 chars) matches an anchored label — the post's own words never count; containers are found from late-added labels too. `hide_sponsored` added for those six and Instagram ("Sponsored", X "Ad", Reddit/LinkedIn "Promoted", TikTok "Sponsored"/"Ad"), **off by default and titled experimental** per owner choice. Container selectors and labels are unverified against live feeds; Facebook is known to scramble its label, so it may miss ads there. Tests: `Tests/js/social-sponsored.test.js` (6 synthetic fixtures), Swift `socialPlatformsAreRegisteredWithExperimentalSponsoredRules`; JS 224/224, native 251/252 (1 skipped live YouTube probe). No live/simulator/device check.

## QF-PRIME-ADS-019 — frozen ad releases the cover (2026-12-10)

Conceal mode now ends concealment for the current break once the selected Prime media has made no progress for 10 s (`COVER_STALL_MS`), using the same path as the explicit Show player action: cover cleared, saved audio restored, heartbeats stop, next break concealed normally. Previously a frozen ad (seen in the simulator with or without filters) kept the cover renewed for up to `STALE_AD_MS` (5 min), hiding provider controls and recovery. No seek, rate change, pause or forced playback; the freeze itself is not fixed. One synthetic fixture added. JS 214/214 locally; native build and device behavior unverified.

## QF-GLOBAL-SKIPPER-004 — per-check player scope reuse

Source `b10c527` resolves the generic press-only player once per synchronous ad check, avoids an unused document player lookup and drops disconnected/ended tracked media when scope is missing. No persistent scope cache introduced. Fixture `ca80450` covers player removal and rediscovery. No builds/tests manually executed, performance and live compatibility unmeasured. Prime and dedicated YouTube paths retained.

## QF-GLOBAL-SKIPPER-003 — bounded generic Skip lifecycle

Source `d70996b` and fixtures `663bc95`: generic press-only providers receive one Skip attempt per detected break; state clears on observed ad end or missing scoped media. Continuous evidence retains the attempt limit, including replacement controls. Prior fixtures `605125d` cover scoped media discovery and enabled Skip selection. No builds/tests manually executed; live compatibility unverified. Prime experimental and dedicated YouTube behavior unchanged.

## QF-PRIME-ADS-016 — bounded native cover lifecycle (2026-12-09)

Main-document concealment now has a monotonic seven-second native lease checked by the existing two-second expiry task. Active concealment renews every two seconds; an expired cover clears and requests the existing reveal/audio-restore action without changing playback. Heartbeats cannot reopen a dismissed cover. Main cover events require the current Prime HTTPS WebView; activation and renewal require the enabled skip rule and Conceal preference. Reset lease on navigation, explicit reveal and filter disable. Child-frame expiry remains as before. Added two synthetic heartbeat fixtures; builds/tests deferred. Native timing, throttling, and actual provider playback remain unverified; expiry may reveal a non-skippable ad when reports stop. No stream changes.


## QF-PRIME-ADS-015 — playback-first cover recovery (2026-12-09)

Owner screenshot shows the native advertisement cover, not proof of content playback. Prime ad detection now searches for a visible indicator instead of accepting the first matching element; a user-controlled Show player action releases the cover and restores saved audio for the current detected break, including known covered frames. The next break can be concealed normally. No seek, rate change, stream manipulation or forced playback. A non-skippable ad can still be visible after explicit reveal. Added one synthetic fixture; build and tests deferred. Actual recovery and signed-in playback remain unverified.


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


## QF-PRIME-ADS-004 / Phase 1 — consistent mode defaults (2026-12-09)

Conceal is the shared native fallback for absent or invalid Prime mode preferences. Explicit saved Standard, Conceal and Strict choices are preserved. Filters and player settings use the same fallback. UI and rule descriptions explain detection, audio and cover limitations, and the Skip ads prerequisite. No builds or tests executed; signed-in playback unverified. No provider stream changes.


## QF-ADS-007 — bounded filtering and diagnostics (2026-12-09)

Source commit 67ccddef: bounded non-YouTube scan queues, stale media cleanup, idle Spotify gating, bounded diagnostic deduplication, response-size guard, one-time XHR listeners and banner observer configuration on rule updates. Added banner toggle regression fixture. No build, tests or profiling executed. Shared engine regression and signed-in provider captures remain pending.


## QF-ADS-002 — player-scoped generic detection (2026-12-09)

Audited 22 registered platforms; YouTube and YouTube Music dedicated paths excluded. Generic press-only detection now requires an active connected media element in a local structural player boundary (`.player`, region/group with exactly one media element, or open shadow root); ad indicators and Skip controls are scoped to that boundary. Added three illustrative regression fixtures for unrelated feed badges, timers and controls. No live provider markup was captured, so provider-specific selectors are not verified; unknown layouts fail open and may miss ads. No build or tests executed. Source commits de139c2 and 417e790.


## QF-ADS-001 — non-YouTube ad lifecycle (2026-12-09)

Source changes committed on `qf-ad-improvements-deferred-build`: generic press-only providers require explicitly labelled ad Skip controls; disabled controls surface a strict notice; notices and Prime cover/audio state clear on filter disable or missing media; an enabled Prime Skip releases concealment. Four global regression fixtures added. No build or tests run by owner request. Dedicated YouTube/YouTube Music paths unchanged; shared engine regression validation pending. No claim of server-inserted ad removal.


**Purpose:** Skip provider ads only through the provider's own Skip Ad control, when the user has enabled ad skipping for that platform. Keep normal playback, buffering, authentication, and navigation unchanged.

**Implementation:** `QuietFeed/Filtering/FilterEngine.js` runs both paths. `QuietFeed/Filtering/RuleSet.swift` defines the actions (`skip_ads`, `skip_ad_button`) and validates them. `QuietFeed/Filtering/rules.json` carries per-platform rules. `WebModel.swift` injects the engine in all frames for either action and passes the DEBUG-only diagnostics switch.

## Two modes

| Mode | Rule action | What it does | Used by |
|---|---|---|---|
| Skip-button (Option A) | `skip_ad_button` | Clicks only a visible, enabled control matched by the rule's own `selectors`, while a visible control matched by `ad_selectors` is present. Checks run only on pages with a video or audio element. If an ad shows no visible skip control, it falls back to the fast-forward below until the ad ends, then restores the media. While an ad is detected, the engine sets `data-stillfeed-ad` on `<html>`, and `ad_hide_selectors` apply `visibility:hidden` to the player video and ad overlay under that marker (never `display:none`), so the ad is not on screen and the layout and playback are unchanged. Ad detection uses layout rather than visibility, so the hiding does not switch detection off. | YouTube, YouTube Music (QF-024, 2026-12-06). Other providers: no rule shipped yet (see matrix). |
| Generic playback (existing) | `skip_ads` | Clicks provider skip selectors and an exact "Skip" label; when an ad is detected, seeks to the end, sets speed to 16x, and mutes the ad media. | Spotify only, until a verified ad indicator exists (QF-019, blocked) |

**Schedule removal (YouTube, YouTube Music).** A rule may list `ad_response_keys` (`adPlacements`, `playerAds`, `adSlots`). While the rule is on, the engine deletes those keys from the player response before the player reads it, so no ad is scheduled. Hooked: the `ytInitialPlayerResponse` global on first load, and `fetch` and `XMLHttpRequest` responses from the `player` and `get_watch` endpoints (`get_watch` may be a list of parts; each part and its `playerResponse` are pruned). Other requests pass through, and `JSON.parse` is not replaced. On mobile YouTube the ad schedule arrives in `get_watch`, not `player`: simulator 2026-12-06 logged `endpoint=get_watch` then `adKeys=playerAds+adPlacements+adSlots+adBreakHeartbeatParams removed=3`, no `ad=yes` followed, and the video played (`docs/artifacts/screenshots/ad-handling/youtube-get-watch-no-ad.png`). Two earlier runs without `get_watch` coverage each showed an ad about 20 seconds in. Hiding, Skip Ad, and fast-forward remain as fallbacks for any ad that still plays.

Prime Video's `skip_ads` path uses its skip UI only, and does not seek, mute, or change speed (the engine returns before touching media).

**Prime Video audit (QF-PRIME-AD-001, 2026-12-07).**
- Fixed in the generic path, so Spotify gets the same fixes:
  - Each skip control is pressed once (3 s suppression, as in button mode). Before, it was pressed on every check.
  - Disabled controls are not pressed.
  - Controls labelled intro, recap, credits, opening, preview, or next episode are never pressed. Prime's Skip Intro and Skip Recap share the `skipelement` classes, so an ad detected while one was on screen would jump the episode.
  - Diagnostics add `recovery=ad-ended` after a press and `reason=skip-disabled` or `duplicate-suppressed`.
- Detection is unchanged and still not seen live: the player classes, ad timer classes, and exact "Ad", "Ad 1 of 2 0:15" style labels.
- Promotional filtering: no Prime promotion rule is shipped. Signed out, the whole page is sign-up content, and signed-in promotions (channel upsells, "ad-free" offers) have not been captured.
- Statistics: ad skips are not counted. The weekly total counts hidden items only, and click actions never add to it (fixture-tested). Counting skips would need a new statistic.
- Cost: on Prime, each check walks shadow roots, and checks run only while a `video` element exists (at most every 0.5 s after page changes, plus a 1 s safety timer). Not measured.
- Not done: no live Prime ad has been seen in QuietFeed. Signed-in device playback is needed to confirm the selectors, the Skip control, and stream quality and stability during ads.

## Spotify long-session failure (QF-GLOBAL-AD-002, 2026-12-07)

You reported ads getting through after about 15 songs or several skips. Two causes were found in the code. Neither has been confirmed against a live ad.
1. **No media to act on.** Spotify plays from a media element it never adds to the page. On the simulator, signed in and playing, the new diagnostics logged `played=detached` (`docs/artifacts/screenshots/ad-handling/spotify-playing-detached-media.png`). The engine looked for media only in the page, so on Spotify its seek-and-mute never ran, however many songs played. It now records the element the page plays (the page's `play()` runs unchanged) and uses it.
2. **Detection depended on layout test IDs.** QF-019's log showed no now-playing test IDs on the mobile layout. Two layout-independent signals are added:
   - the tab title, exactly "Advertisement" or "Spotify – Advertisement";
   - the Media Session entry, titled exactly "Advertisement" with no artist, or with "Spotify" or "Advertisement" as the artist.
   Songs called "Advertisement" by real artists are not matched. The wording Spotify uses during a live ad has not been captured, so these may need adjusting from a device log.

Fixtures (`spotify-ads.test.js`, 6): title ad muted, seeked, and restored on the next song; Media Session ad; a real song named "Advertisement" left alone; 20 songs with an ad after each, all 20 muted and every song aloud; diagnostics free of titles and URLs; page `play()` still returns its promise and nothing counts as hidden. The previous engine fails 3 of these.

Not addressed: Spotify's free-tier skip limit. After repeated skips Spotify refuses the skip and shows its own prompt. That is a provider restriction, not an ad, and QuietFeed does not work around it.

## 11-platform audit (2026-12-07)

| Platform | Ads in the player | Promotions (optional switch) | Statistics |
|---|---|---|---|
| YouTube | Schedule removed from the player response; hiding, Skip Ad, fast-forward as fallbacks | Shorts and player-control switches; no upsell rule | Hidden items only |
| YouTube Music | Same as YouTube | Open App and Upgrade entries hidden ("Stay in QuietFeed", Skip ads) | Hidden items only |
| Spotify | Generic: labels, title, Media Session; seek and mute on the detached player | "Hide Premium prompts" (4 rules) | Hidden items only |
| Prime Video | Generic: provider Skip control only, once each; media untouched | None captured | Hidden items only |
| Instagram | No video-ad rule. Sponsored posts are not matched (only "Suggested for you"); markup not captured | Suggested, Reels, Explore switches | Hidden items only |
| Netflix | None: ads are in the DRM stream | None | — |
| HBO Max, Disney+, Hulu, Paramount+, Peacock | None: ads are in the DRM stream | "Block ad banners" (labelled banners only) | Hidden items only |

DRM-stream ads (Netflix, HBO Max, Disney+, Hulu, Paramount+, Peacock, and Prime's own ads) are not seeked, muted, or removed. Pressing a Skip control the provider offers is the only action.

Statistics: the weekly total counts elements actually hidden. Ad skips, mutes, and clicks never add to it (fixture-tested for Prime and Spotify). A separate "ads skipped" statistic would need a new store field and Stats row.

## Prime Video live check (QF-PRIME-AD-002, 2026-12-08)

- **Code cause found and fixed:**
  - The engine searched shadow roots for Prime's player and ad UI. But the gate in front of the check (`mightBePlayingAd`) used `getElementsByTagName('video')`, which never sees inside a shadow root.
  - The `play()` hook now also runs on Prime hosts and opens the gate.
  - Fixtures with the player in a shadow root fail on the old engine (5 of 5) and pass now.
- **First live Prime ad seen in QuietFeed** (simulator, signed out, a free title):
  - Logged `ad=yes signal=player kind=provider-enforced skip=none reason=no-skip-control` (`docs/artifacts/screenshots/ad-handling/prime-live-ad-provider-enforced.png`).
  - Prime offered no Skip control. This ad is provider-enforced: QuietFeed leaves it playing and does not seek, mute, hide, or remove it.
  - Removing it would mean altering Prime's protected stream, which the project rules exclude.
- **Playback in the simulator does not progress:** the ad countdown stayed at 0:29. With filters paused (no QuietFeed engine), it froze the same way (`prime-ad-frozen-with-filters-paused.png`). The stall is the simulator's, not the engine's. Prime playback, and any Skip control Prime offers, need a physical device.
- **Diagnostics added:**
  - `kind` (skippable or provider-enforced).
  - `recovery=ad-continues` when a pressed Skip leaves the ad on screen, with a retry after the 3 s cooldown.
  - `since` (detection-to-press seconds) and `lasted` (seconds the ad was on screen).
  - `observer=started|stopped`.
- **Known limit:** changes inside a shadow root don't trigger the page observer, so Prime checks run on the 1 s timer (up to about 1 s latency).

## Global protection and Strict Ad-Free Mode (QF-ZERO-ADS-001, 2026-12-08)

- **Global rule:** `RuleSet.withGlobalAdProtection()` adds a press-only `skip_ads` rule (`media_untouched`) to every platform without its own ad rule, including any registered later.
  - Detects ads from the player's ad classes, or an exact "Ad" / "Ad 1 of 2 0:15" label while media is playing.
  - Presses only a Skip control the provider shows.
  - Never seeks, mutes, hides, or alters media.
- **Strict Ad-Free Mode** (Filters > Ads; off by default), revised 2026-12-08:
  - It no longer pauses. The earlier pause could leave a provider's player frozen.
  - An ad with no Skip control posts one notice. The screen shows "This ad can't be skipped" with Leave until the ad ends.
  - The notice clears when the ad ends, and a consecutive break is reported again.
  - Playback is never paused, muted, or hidden, so no pause/resume loop exists.
  - The ad is logged `outcome=not-removed`, and never counted as removed.
  - Spotify keeps its mute-and-skip handling.
- **Earlier live result (superseded):** the pause held on a Prime ad in the simulator, which is exactly the frozen behavior that was removed.
- **Not possible:** making ads that have no Skip control disappear while still watching. That would mean altering the provider's stream.

## Provider capability matrix

Status meanings: **Built** = code path exists in the shipped rules; **Unverified live** = no live ad was observed in a signed-in session; **Pending capture** = no verified markup, so no rule is shipped.

| Platform | Mode in shipped rules | Seeks or changes speed | Live status (2026-12-06) |
|---|---|---|---|
| YouTube | Skip-button (`skip_ad_button`) with fast-forward fallback and visual hiding | Only when no Skip Ad control is visible (seek to end, 16x, mute) | Unverified live. Simulator fixtures only. Selectors come from the existing skip-control and ad-overlay classes |
| YouTube Music | Skip-button (`skip_ad_button`) with fast-forward fallback and visual hiding | Only when no Skip Ad control is visible (same as YouTube) | Unverified live. Shares YouTube's skip-control selectors |
| Spotify | Generic playback; ad found from the bar's labels, an exact "Advertisement" tab title, or the Media Session entry | Seeks to end and mutes the page's detached player; no speed change | Unverified live. The detached player is confirmed on the simulator (`played=detached`); no ad seen yet (QF-019) |
| Prime Video | Generic path, skip-UI only for media; one press per control; never intro/recap; shadow-root player | No | Live ad detected on the simulator (2026-12-08), provider-enforced, no Skip offered; Skip pressing unverified live; 11 fixture tests |
| Instagram | None | — | Pending capture |
| Netflix | None | — | Pending capture |
| HBO Max | None | — | Pending capture |
| Disney+ | None | — | Pending capture |
| Hulu | None | — | Pending capture (the promo modal is QF-020, not an ad) |
| Paramount+ | None | — | Pending capture |
| Peacock | None | — | Pending capture |

## Selector strategy

- Provider-specific selectors only. A rule names its own skip control (`selectors`) and its ad indicator (`ad_selectors`).
- The skip-button mode never matches by text. The generic path's exact-text "Skip" match is kept for the existing providers and is listed as a compliance item.
- Visible means: rendered client rects and `visibility` not hidden. Disabled means: `disabled` or `aria-disabled="true"`. Disabled and hidden controls are never clicked.
- A control is clicked once. A repeat check within 3 seconds for the same element is suppressed.

## Diagnostics (`[QF-AD]`)

- Enabled only in DEBUG builds. Release builds have `WebModel.adDiagnosticsEnabled == false`, so no `[QF-AD]` line is posted.
- One line per state change, only short codes. Fields: `platform`, `mode` (`button` or `generic`), `ad` (yes or no), `skip` (none, visible, or hidden), `enabled`, `attempted`, `outcome` (none or clicked), `recovery` (none, ad-ended, or ad-continues), `reason`.
- Never logged: URLs, page text, control labels, media sources, cookies, tokens, or account data.
- How to read: run a DEBUG build, open the platform, and filter the Xcode console for `[QF-AD]`. Example shape: `[QF-AD] platform=<id> mode=button ad=yes skip=visible enabled=yes attempted=yes outcome=clicked reason=clicked`.
- The earlier Spotify dump (which logged link URLs and media sources) has been removed.

## Ad probe (Spotify, Instagram; DEBUG only)

Purpose: find where these providers deliver ads, so a removal rule can be written from evidence, as `get_watch` was found for YouTube.

- Runs only when `WebModel.adDiagnosticsEnabled` is true (DEBUG) and the platform is `spotify` or `instagram`. Release builds do not wrap `fetch` or XHR.
- Logs one `[QF-AD] ... mode=probe` line per distinct request type: `source` (fetch or xhr), `host` (label under the provider domain, or the third-party host name), `endpoint` (up to 5 path segments; IDs replaced by `:id`), `op` (Spotify `operationName` or Instagram `fb_api_req_friendly_name`), `body` (json, text, or media), and `adKeys` (up to 12 ad-related key names from a JSON response).
- Never logged: URLs, query strings, variables, IDs, hashes, response values, captions, or account data.
- Simulator smoke (Spotify, logged out, 2026-12-06): 26 lines, all sanitized. No ad played.

How to run (needs your signed-in session):
1. Run a DEBUG build on your device from Xcode.
2. Spotify: sign in, play music until an ad plays, and let it finish. Instagram: sign in and scroll the feed until a sponsored post appears.
3. In the Xcode console, filter `mode=probe` and copy the lines. Send them, with roughly when the ad played.

## Test results

- JavaScript suite (`Tests/js`, `npm test`): 71 of 71 pass. The YouTube fixtures assert that Skip Ad is pressed with no seek, mute, or speed change; that an unskippable ad is fast-forwarded and restored when it ends; and that turning the switch on or off takes effect. `ad-skip-button.test.js` adds 11 fixture tests: a visible skip clicked once; a delayed skip clicked once; a disabled skip never clicked; a visibility-hidden skip never clicked; an unrelated "Skip" button never clicked; no ad means no click; a repeat check does not repeat the click; media is untouched during an ad; media is unchanged with no ad; diagnostics contain no URLs or page text; diagnostics are silent unless enabled.
- Swift: build (`buildForTesting`) passes. `RunSomeTests` passes 6 of 6: `RuleStoreTests` bundled-rule load and release validation, `SkipAdButtonRuleTests` (2), `NavigationGuardTests/platformPagesLoadInTheApp()`, and `PerformanceBenchmarks/testBundledRulesDecode()`. The full suite was not rerun for this change.
- Not run: live provider sessions, physical-device playback, and any signed-in ad observation.

## Known limitations

- No provider rule has been shipped for Instagram, Netflix, HBO Max, Disney+, Hulu, Paramount+, or Peacock. Their markup has not been captured.
- The YouTube and YouTube Music rules have not been checked against a live ad. Their selectors come from existing classes and have not been seen on a live page.
- Visual hiding depends on the engine detecting the ad through `ad_selectors` (confirmed in the simulator log as `ad=yes`). The hidden video and overlay have not been seen on screen during a live ad: the simulator run caught no ad frame.
- Hiding ads is a cosmetic change to a provider page. `AI_CONTEXT.md` says "no DRM/ad/auth bypass". The owner has chosen this behavior; that line should be reviewed against it and against the provider terms before release.
- Schedule removal is verified on one simulator watch page (logged out). Not checked on a device, signed in, or on YouTube Music.
- DEBUG diagnostics now also log the YouTube API endpoint name (for example `player`, `get_watch`) and ad key names. No query strings, IDs, or values are logged.
- YouTube may detect ad removal and show an ad-blocker warning or limit playback. Not observed yet.
- Restoring media after an ad depends on a child-list change or the one-second safety check. On a page with no DOM change, restoring can take up to about two seconds after the ad ends.
- Spotify keeps the generic seek-and-mute path (QF-024 decision "a" applies to it only once a verified indicator exists). Its live ads have not been reproduced (QF-019).
- Physical-device verification is pending. Simulator results are not device results.

## Ad coverage matrix (2026-12-08)

| Platform | Detection | Skip | Unskippable ad | Strict mode | Live evidence |
|---|---|---|---|---|---|
| YouTube, YouTube Music | Own rules + schedule removal | Skip Ad pressed | Hidden and fast-forwarded | Notice with Leave | YouTube schedule removal seen on the simulator |
| Spotify | Labels, title, Media Session | Pressed | Seek and mute (detached player) | Notice with Leave | Detached player seen; no live ad; 100-transition fixture passes |
| Prime Video | Player classes, labels (shadow root) | Pressed if offered | Plays normally (server-side inserted; unsupported) | — | Live ad detected; delivery probed; trial promo hidden |
| 18 other platforms (incl. all 11 new) | Global rule: player classes, exact "Ad" label while playing | Pressed if offered | Plays normally | Notice with Leave | Fixture only |

## Network blocking audit (2026-12-08)

- The app has no `WKContentRuleList` or other network blocking. Ad handling is DOM and script only.
- Not added: a domain block list.
  - On Prime Video, Netflix, Disney+, Hulu, HBO Max, Paramount+, and Peacock, ads are stitched into the provider's own stream, so blocking third-party ad domains does not remove them.
  - A blocked ad SDK can stall a player, the failure this change removes.
- Possible later, only per provider and only after a device capture shows a separate, non-DRM ad request that playback does not wait on.

## Prime Video ad delivery (QF-PRIME-AD-003, 2026-12-08)

DEBUG probe on Prime (simulator, signed out, free title); endpoint and key names only.
- **Video ads are server-side inserted.** The episode and its ad come from one stitched HLS manifest (`…pop-vod-hls…`, with an `iad` segment).
  - There is no separate ad-server, VAST, or ad-SDK request.
  - `playback/prs` carries no ad keys.
  - Nothing independent can be blocked in front of the ad: blocking the manifest stops the episode, and rewriting it would alter Prime's protected stream.
  - **Status: unsupported.** These ads are not removed and are not counted as removed.
- **Page promotions are supported.**
  - The detail page's "30-day free trial" card, which opens Amazon sign-in, is hidden by text match (`hide_upsells`; classes are generated hashes). Seen hidden on the simulator (`prime-trial-card-hidden.png`).
  - Responses also carry `productPromotionMessage`, `promotedAcquisitionGroup`, and a sponsored-label flag. Further promo surfaces can be hidden the same way once seen.
- Skip controls are still pressed when Prime offers one. None was offered on the ads seen.
- **Not done: physical iPhone.** The connected iPhone cannot be driven by the automation tools here, so a device run needs the owner.
- The same conclusion applies to Netflix, Disney+, Hulu, HBO Max, Paramount+, and Peacock until a probe shows otherwise. Their probes are not run yet.
- Strict Ad-Free Mode was removed at the owner's request, so no message appears during an ad.

## Network ad blocker restored (2026-12-08)

- History check: versions 1 to 7 had `AdBlocker.swift`, a `WKContentRuleList` blocking doubleclick.net, googlesyndication.com, googleadservices.com, youtube.com/pagead, and youtube.com/api/stats/ads. Commit `df4aecf` ("version 9") removed it. It is restored, with the same rules, on every platform page.
- The rules compile at launch; pages are no longer held until compiling finishes.
- No commit ever removed Prime Video's video ads. Version 7 already handled Prime by pressing Skip only, and Prime's ads come from its own stitched stream, not these domains.

## Physical iPhone run (2026-12-08, Karunakar's iPhone, signed in, DEBUG build)

- `[QF-AD] platform=amazon_prime mode=generic ad=yes signal=player kind=provider-enforced media=untouched skip=none reason=no-skip-control`: the ad was detected, and Prime offered no Skip control.
- Probe: `playback/prs` had no ad keys, and the media came from one stitched HLS host (`…vod-hls…` with an `iad_2` segment). This is the same server-side insertion seen on the simulator, now confirmed on a device with a signed-in account.
- The player config shows Prime manages ad breaks itself (`enableParallelAdManifestFetch`, `disableViewedAdBreakRemoval`, ad chaptering), with no separate ad request.
- Result: Prime video ads on this account are provider-enforced and cannot be removed without altering Prime's stream. Unsupported; not counted as removed.

## QF-PRIME-AD-005 audit reconciliation (2026-12-08)

The audit was run against GitHub `main`, which is 109 commits behind local HEAD (nothing on `main` is missing locally). Status of each finding in local HEAD:

| Finding (as audited on `main`) | Local HEAD |
|---|---|
| Prime returns right after attempting Skip | By design: Prime media is never seeked, muted, or sped up (it freezes). Skip is pressed once per control, with enabled-state and outcome checks (`skip-disabled`, `duplicate-suppressed`, `ad-continues`) |
| Empty Prime `skip_ads` selectors | Prime uses the engine's built-in player and label detection. A `hide_upsells` rule hides the free-trial card |
| No WKContentRuleList | `AdBlocker`, attached to every page. Block rules are now `network_blocks` in rules.json (v16), validated so none matches a platform's own site |
| `mightBePlayingAd()` misses shadow-DOM media | Fixed: the `play()` hook opens the gate |
| No enabled-state or outcome checks for Skip | Fixed: see the first row |
| Deep DOM scanning overhead | Fixed now: a shared two-second shadow-root cache. 12 full-page walks during an ad before, at most 6 now (fixture) |
| Strict mode pausing | Removed |

Prime video ads remain server-side inserted (device run, signed in): unsupported, and not counted as removed. Pre-roll was seen on the device. Mid-roll, consecutive breaks, and long sessions on a device still need a longer run by the owner.

## Physical iPhone run 2 (2026-12-08, signed in, DEBUG build `a165f41`)

- The log covers about 75 seconds after launch; no mid-roll or long session was captured.
- Ad 1 (pre-roll): `kind=provider-enforced skip=none`. It ended after `lasted=25s` and playback continued (`ad=no`). No freeze.
- Ad 2: a new playback session started about 60 s later (a second `playback/drm` request, likely another title or a restart), and another provider-enforced ad followed with no Skip. The log ends there.
- Pre-roll confirmed on the device. Mid-roll, consecutive breaks within one title, and long sessions are still unverified.

## Physical iPhone run 3 (2026-12-08, signed in, one title, about 21 minutes)

| Break | When | Length | Skip | After |
|---|---|---|---|---|
| 1 | Start (pre-roll) | 106 s (a multi-ad pod) | None offered | Playback continued (`ad=no`) |
| 2 | Shortly after | 105 s | None offered | Playback continued |
| 3 | About 21 min in (mid-roll) | Still playing when the log was read | None offered | — |

- Every break was detected (`signal=player kind=provider-enforced`) and none froze or stalled playback.
- Prime never offered a Skip control, so nothing was pressed. No ad was removed or counted as removed.
- Pre-roll, consecutive breaks, and mid-roll on a long session are now confirmed on the device. All are server-side inserted and unsupported.

## QF-PRIME-ADS-DEBUG-001: `[QF-PRIME-ADS]` trace on the iPhone (2026-12-09, signed in)

| Break | Position | Length | Skip | Countdown read | Afterwards |
|---|---|---|---|---|---|
| 1 | Mid-roll, 1287 s | 90 s | None | No | Content playing |
| 2 | Mid-roll, 2193 s | 90 s | None | No | Content playing |

- **No playback deadlock.** Prime fires `stalled` during and after ads while the position keeps advancing. The first trace counted that as a deadlock; it now measures progress instead (fixed in the same task).
- **Why ads are not removed:** they are stitched into Prime's stream (earlier probe) and Prime offers no Skip control. Nothing fails in QuietFeed: there is no separate ad to block and no button to press.
- **Detector fix:** an "Ad" text outside Prime's player no longer counts as an ad break.
- **Known gaps:**
  - Prime's countdown text was not found inside the player scope (`countdown=none`). Detection used the player state.
  - `ad-end` is logged twice because the engine runs in Prime's main frame and a child frame.

## Countdown and single-frame trace on the iPhone (2026-12-09, `d506e5d`)

- **Countdown read:** `event=ad-start signal=player skip=none countdown=90s t=925s position=mid-roll`. Prime's own countdown is now read.
- **One ad-start line:** child frames no longer log.
- **No false deadlock:** `stalled` events during the ad (t=928s, 941s) no longer produce `deadlock-suspect`.
- **Not seen:** the ad's end. The log stopped about 16 s into the 90 s ad, so a single `ad-end` line still needs a run that reaches the end of a break.

## Prime Video ad modes (QF-PRIME-ADS-003, 2026-12-09)

Filters > Prime Video ads. Prime only; other providers are unchanged. In every mode the ad still plays in full in Prime's player and is never reported as removed (`outcome=not-removed`).

| Mode | Ad with Skip | Ad without Skip |
|---|---|---|
| Standard (default) | Presses Prime's Skip | Plays normally |
| Conceal | Presses Prime's Skip | Media muted and a native black cover ("Ad hidden and muted") until the ad ends; mute and volume restored afterwards |
| Strict | Presses Prime's Skip | Paused once; Watch Ad resumes (never paused again for that ad) or Leave |

- **Safety:** a muted ad that stops moving for 6 s gets its mute undone (cover stays); a confirmed ad over 5 min is released; leaving the page, a new document, or switching to Standard undoes everything. The current mode is re-applied whenever the platform screen appears, so a page kept from an earlier visit uses the new setting.

| Check | Result |
|---|---|
| Fixtures (Standard, Conceal mute/restore, Skip instead, replaced element, mute reverted, Strict once, trailer, switch to Standard) | Passed (JS 147/147) |
| Conceal cover on the iPhone | Passed, seen by the owner: black "Ad hidden and muted" screen during a Prime ad |
| Conceal start on the iPhone (run 2, mid-roll at 14:36, 90 s) | Passed: `conceal-start countdown=90s`; sound off behind the cover (owner); no `mute-reverted`, so muting did not freeze the ad |
| Conceal undone on mode change | Passed: `handling-end mode=conceal reason=mode-changed outcome=not-removed` |
| Conceal: sound back after the ad ends naturally | Pending: the ad was paused and the mode changed before it ended |
| Strict stop on the iPhone (mid-roll at 12:47, 90 s) | Passed: `strict-stop held=yes`; one pause, stayed paused, no loop |
| Strict Leave | Passed: owner tapped Leave; the page closed with the ad still paused |
| Strict Watch Ad | Pending: not tapped. `strict-resume result=played|failed` is now logged |
| Fullscreen and landscape cover, consecutive ads on the device | Pending |

## Native validation (QF-PRIME-ADS-014, 2026-12-09)

Prime reliability work (PR #4) is merged. Native build and unit tests pass on the simulator (235/236, 1 skipped by design); JS fixtures 174/174. Signed-in iPhone behavior is still UNVERIFIED — see NEXT_TASK.

## Prime overlay ownership (V6.16 D01, 2026-12-25)

On a signed-in iPhone, the media's player was `#dv-web-player`. Prime's "Ad" label and `atvwebplayersdk-ad-timer-remaining-time` sat inside it, under a nested player-matching overlay that holds no media. The old innermost-match check rejected them, so live ads were never detected. `primeOwnedBy` now accepts a control when the player is its ancestor and every nested match in between is strictly deeper in Prime's order (`#dv-web-player` > `.webPlayerSDKContainer` > `atvwebplayersdk-player*`) and holds no media. Labels in a nested match that holds media, or that nests in the inverted order, still never count. Ad Skip matching is unchanged, so a seek control or Skip Intro in the overlay is never pressed.

## Dailymotion ad servers blocked (2026-12-31)

Owner decision (2026-12-31, "still ads are coming"): remove Dailymotion player ads, like QF-024 for YouTube. Dailymotion serves them from its own ad server, `dmxleo.dailymotion.com`, through Google IMA in the cross-origin `geo.dailymotion.com` player frame. Google's ad networks were already blocked globally. `rules.json` `provider_network_blocks` now blocks `dmxleo.dailymotion.com` and `imasdk.googleapis.com` only while a Dailymotion page is the top document (WebKit `if-top-url` built from the platform's allowed hosts), so IMA stays available to other providers. Content hosts (`geo.dailymotion.com`, `*.dmcdn.net`) and the consent host are not blocked, and the player still loaded in a WebView check. Verified in a windowed WebView (2026-12-31): without the blocks, one or two pre-rolls played; with them, there were no ad events, content played and seeking worked, on three videos. The app's own page is not yet checked (see NEXT_TASK). `DailymotionPlayer.js` still never reports ad time.
