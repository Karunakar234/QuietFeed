# Development Changelog — archive 2026-12-24

Moved from `docs/CHANGELOG.md` on 2026-12-26 to keep the files agents read on every task short. Entry text is unchanged.

## QF-247 — Playback continuity after interruptions (2026-12-24)

YouTube and YouTube Music no longer stay stopped after QuietFeed's own audio use, such as voice search. After a call or Siri they resume from the same position when iOS allows it, with bounded, verified retries. If iOS declines, playback stays paused in the mini-player for one-tap resume. Two new Settings toggles control automatic resume.
