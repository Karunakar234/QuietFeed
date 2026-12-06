# Next Task

## Current Phase
Phase 27 and 28 (partial), Phase 29 (ad handling, partial). Platform overflow: Provider Settings and Language and Region are offered for YouTube Music. The provider ⋮ icon cannot be removed yet.

## Task ID
QF-HEADER-013 — Signed-in check of the provider Settings and the player menu (blocked on a signed-in session)

## Blocker
Manage Account, playback settings, and audio and video quality were not found in the signed-out Settings sheet. They are most likely in signed-in views or the player's own menu. A signed-in session on your device is needed to check them, and it's the same session QF-AUTH-001 needs. Please run a debug build signed in with your own account, open YouTube Music's ⋮ menu and Settings, and send the row titles only (no names, emails, or values).

## Objective (once unblocked)
Verify routes for Manage Account, playback, and quality through the bridge. Offer each only after it works on the simulator or device. Remove the provider ⋮ icon only when every provider-only item is native; restore it automatically otherwise.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`openProviderSettingsRow(labelled:)`, extend the fixed list), `QuietFeed/Web/PlatformCapabilities.swift` (`PlatformOverflowRules.isOffered`), `QuietFeed/Theme/Primitives.swift` (provider entries). Docs: `docs/modules/BROWSER.md`.

## Known Constraints
Simulator results are not device results. Do not read link targets, cookies, tokens, names, or emails, and do not record page values. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-HEADER-012 (2026-12-06, audit only): signed-out Settings checked by hand. General: Restricted Mode only. Downloads: Clear downloads only (not exposed). Privacy & data: history controls only. No playback, quality, or account route found.
- QF-HEADER-011 (`5f850bc`, partial): Language and Region offered for YouTube Music.
- QF-HEADER-010 (`01f8ce9`, partial): Provider Settings offered for YouTube Music.
- QF-HEADER-009 (`7c1d74a`): native overflow panel; provider ⋮ kept.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) and QF-HEADER-013 need the same signed-in session.
- QF-AD-002 (device logs and QF-024 decision) needs your device.
- Report an Issue: its label overstates the action (it shows the Platform Health sheet and does not send). Decision needed: rename, or add a share of the sanitized summary.
- Fullscreen hiding of platform bars: not checked.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks, QF-AD-002, QF-AUTH-001, QF-HEADER-013.

## Not Yet Started (in dependency order)
QF-HEADER-013 (blocked on signed-in session), QF-AD-002 (blocked), QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-HEADER-013 once the signed-in session is available.
