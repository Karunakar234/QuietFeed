# Project State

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

