# Project State

## V6.05 Prime settings delivery (2026-12-25)

V6.05 settings delivery is checked in JS fixtures. WebModel and the injected engine use two-step delivery with separate monotonic deadlines, one reservation per document and a 16-child registry. The active Standard and experimental modes are unchanged. Native compilation and physical WebKit delivery remain unverified.

## V6.04 Prime action validation (2026-12-25)

Prime page actions now require one media owner, scoped ad evidence and an unambiguous eligible control for Skip. V6.04 is fixture-checked. Live Prime behavior, including CPU cost of repeated ownership checks, remains unverified. Native bridge ordering is next.

## Reddit menu recovery after comments close (2026-12-25)

The Reddit header used a local dialog check that kept a fully transparent, noninteractive comments sheet blocking the menu. The shortcut now uses the shared dialog check while retaining its existing layout checks. The jsdom fixtures cover both a fading sheet and its wrapper. Signed-in iPhone and VoiceOver checks remain open.

## V6.03 Prime break coordination (2026-12-25)

V6.03 page-level break transitions are in FilterEngine.js. The active WebModel selects Standard or opt-in experimental acceleration. Strict and Conceal are script paths tested in fixtures. This change does not expose new controls on iOS. Next is V6.04 action validation.

## Prime Video V6 plan and acceleration isolation (2026-12-25)

[V6 architecture and implementation prompt](prompts/QUIETFEED_V6.md) tracks implementation and validation separately. Prime experimental acceleration now stops for the current document after rejected rate or mute writes or a failed restoration. Official Skip remains eligible. The full V6 rollout is outstanding.

## Prime Video playback safeguards (2026-12-25)

Prime Video now checks net forward progress and the visible countdown during experimental acceleration. It restores owned settings when the countdown stays near real time. Show Player survives temporary media loss. Strict resume is single-use and requires the original connected player, media source and current ad evidence. Equal or older frame settings revisions are ignored. Signed-in WebKit behavior remains unverified.

## QF-250 — Keep episode section shortcuts available (2026-12-25)

Fixtures for Netflix, Prime Video, Disney+, Hulu, HBO Max, Paramount+ and Peacock reproduced duplicate Episodes controls suppressing a later catalog heading with the same label. Shortcut discovery now confines that ambiguity to player controls. A fresh shortcut can scroll to the catalog heading, and a pending shortcut tied to a player control expires if the target changes. Live provider layout, captions, mini-player and VoiceOver still need signed-in checks.

## QF-248 — Continuity simulator checks and restored-dock fixes (2026-12-25)

The simulator subset of the QF-247 checklist ran on an iPhone 17 simulator, iOS 27.2, signed out. Passed: the Playback Continuity settings (shown, on by default, persisted); YouTube Music playback; music restored and resumed after closing Instagram; no restore with the setting off; background playback continuing for 28 s.

Defects found and fixed:
- The restored music dock left the full-size web view able to receive touches outside the dock, so tab-bar and Home taps did nothing. `WebViewContainer` now sets `isUserInteractionEnabled = false` while docked and re-enables it on dismantle.
- A restored dock never received track state and showed a clipped artwork slice with no controls. `adoptRestoredMusicDock` now tries 5 times about 600 ms apart. If no track is reported, it opens the full page, the same rule "Shrink to Mini Player" follows. The dock stays invisible while it waits.

Simulator re-check after the fix: the full page opened about 3 s after closing Instagram, music kept playing (0:11 → 0:41), and the tab bar worked after closing it. The invisible-while-waiting change is build-verified only.

Still open: `PlayerAction` `inspect` returns no track on live signed-out YouTube Music, so "Shrink to Mini Player" reports "Mini-player unavailable" while a song plays, and the dock's own controls stay unverified. The checklist steps for calls, Siri, other apps, routes, CarPlay and the Lock Screen need a physical device.

## QF-247 — Playback continuity after interruptions (2026-12-24)

Root cause of YouTube/YouTube Music staying stopped: `WebModel` treated every iOS 27 `didBecomeInactive` as a system interruption, including deactivations QuietFeed requests itself (voice search, offline audio). iOS sends no resumption recommendation for those, so `systemAudioInterruptionActive` stayed set for the life of the page. That blocked background continuation, retained-music restoration on provider close, and the recording of later calls. Fixes:

- Only `.system` (or context-less) deactivations latch an interruption (`PlaybackContinuity.Deactivation`).
- `AVAudioSession.didBecomeActiveNotification` clears a latch whose resumption notice never arrived, without starting playback.
- Resume after an interruption is bounded and verified: up to 3 attempts at 0, 0.7 and 1.8 s, retrying only a rejected `play()`. One session activation is requested, only in the background and only after a rejection. It is cancelled by a deliberate pause, a new interruption, navigation, parking or a tab. Failure keeps the session and shows Paused for one-tap resume.
- Settings → Playback Continuity: "Resume After Calls and Interruptions" and "Resume Music After Closing Another Provider" (both on, both wired).
- New fixed-string diagnostics: resume requested, succeeded, failed or blocked, and stale interruption cleared.

Not changed: one provider page plays at a time, so music still pauses while another provider is open and resumes when that provider closes. Concurrent playback across providers, a new global coordinator, remote-command changes and cold-launch autoplay were deliberately not added. Calls, other apps' audio, Bluetooth/CarPlay and background playback remain device-only checks (see the checklist in `docs/modules/PLAYBACK.md`).

## Search reliability follow-up — 2026-12-22

Following QF-246, the native Search action now submits independently of autocomplete, reuses the active provider WebView where available, and tracks search navigation for local history. Cancellation is request-scoped; the bridge rejects replaced fields and stale requests, retries transient unavailable/stale replies once, and uses text plus row identity to detect refreshed suggestions. Unchanged rows after a changed query are conservatively rejected. The YouTube skin recognizes current and legacy search-box markup, and recommendation shelf filtering protects /results as well as /search.

Regression fixtures cover multilingual URL encoding, empty/unavailable suggestions, late cancellation, search-route protection, identical refreshed rows and replaced search fields. Implementation commits include 072453b, d46699e, 282fbea, 5934101, 5fc7669, 7563666 and dffc96f. Builds and test execution were deferred during this implementation sequence; these changes are not a release-readiness claim.

### Verification gate

- On signed-in iPhone and simulator, test English, Telugu, Hindi and punctuation queries on both providers; confirm suggestions, direct results even when suggestions are empty, filters and pagination.
- Exercise rapid typing, retry, cancel, provider handoff, Back navigation, portrait/landscape, keyboard and VoiceOver.
- Confirm account isolation, local history preferences, no persisted suggestion text, and no unexpected navigation or playback resets. Continuous playback across provider navigation is provider-dependent.
- Run the existing JavaScript suite and Swift tests on a supported Xcode host; investigate failures before declaring search complete.
- DOM identity is a heuristic, not proof of response-query association; identical reused rows may be rejected. Signed-in WKWebView behavior remains unverified.

