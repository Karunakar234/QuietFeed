# Project State — archive 2026-12-24

Moved from `docs/PROJECT_STATE.md` on 2026-12-26 to keep the files agents read on every task short. Entry text is unchanged.

## QF-247 — Playback continuity after interruptions (2026-12-24)

Root cause of YouTube/YouTube Music staying stopped: `WebModel` treated every iOS 27 `didBecomeInactive` as a system interruption, including deactivations QuietFeed requests itself (voice search, offline audio). iOS sends no resumption recommendation for those, so `systemAudioInterruptionActive` stayed set for the life of the page. That blocked background continuation, retained-music restoration on provider close, and the recording of later calls. Fixes:

- Only `.system` (or context-less) deactivations latch an interruption (`PlaybackContinuity.Deactivation`).
- `AVAudioSession.didBecomeActiveNotification` clears a latch whose resumption notice never arrived, without starting playback.
- Resume after an interruption is bounded and verified: up to 3 attempts at 0, 0.7 and 1.8 s, retrying only a rejected `play()`. One session activation is requested, only in the background and only after a rejection. It is cancelled by a deliberate pause, a new interruption, navigation, parking or a tab. Failure keeps the session and shows Paused for one-tap resume.
- Settings → Playback Continuity: "Resume After Calls and Interruptions" and "Resume Music After Closing Another Provider" (both on, both wired).
- New fixed-string diagnostics: resume requested, succeeded, failed or blocked, and stale interruption cleared.

Not changed: one provider page plays at a time, so music still pauses while another provider is open and resumes when that provider closes. Concurrent playback across providers, a new global coordinator, remote-command changes and cold-launch autoplay were deliberately not added. Calls, other apps' audio, Bluetooth/CarPlay and background playback remain device-only checks (see the checklist in `docs/modules/PLAYBACK.md`).
