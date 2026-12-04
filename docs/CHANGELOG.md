# Development Changelog

## 2026-12-04 — Context foundation (`QF-DOC-001`)

- Added persistent agent guidance, architecture/state indexes, module handoffs, matrices, and release workflow.
- Preserved historical `AUDIT_REPORT.md` and security plan.
- Build/test result: documentation-only phase relies on the preceding verified build; Markdown validation performed before commit.

## 2026-12-04 — iOS 27 Share loading

- Replaced deprecated Share Extension item loading with `loadObject(ofClass:)` async bridging.
- File: `QuietFeedShare/QuietFeedShare.swift`.
- Build passed. Commit: `bb3b0fd`.

## 2026-12-04 — Native iOS intelligence and UI-test configuration

- Added typed App Intents/entities, Spotlight and quick actions, Automation Center, supported Control Center surface, and routing tests.
- Configured the UI-test target application and made launch/stability checks deterministic.
- Commits: `90f201f`, `d4b2452`. UI checks: 2 passed, 0 failed.

## Earlier phases

Home, platform browser, control center, universal library, playback state, browser sessions, widgets, account management, and Share handoff landed in focused commits visible in Git history. Use `git log --oneline` and module docs; do not expand this file with conversation transcripts.
