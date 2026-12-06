# Next Task

## Current Phase
Phase 27 — Platform Header (QF-NATIVE-HEADER-003, partial). Read-only provider sign-in status is in for YouTube Music (signed-out only). Signed-in indicators are not yet verified.

## Task ID
QF-AUTH-001

## Objective
Verify a signed-in indicator for YouTube Music and YouTube, so the status check can report signed in. Until then, a signed-in user may see "Signed out" on YouTube Music.

## Relevant Files
`QuietFeed/Web/PlatformCapabilities.swift` (`ProviderAuthProbe.indicators(for:)`), `QuietFeed/Web/WebModel.swift` (`checkProviderAuthStatus`). Tests: `ProviderAuthStatusTests` in `QuietFeedTests/ReliabilityAndPrivacyTests.swift`.

## Required Changes
1. On a device or simulator signed in to YouTube Music with the user's own account, run a debug build. Read the `AUTH-STATUS youtube_music` line. Do not record or share account names, emails, or page text.
2. Identify a structural element that appears only when signed in (presence only, no text or attributes). Check it on the signed-out page too, to confirm it is absent there.
3. Add it to `signedIn` for `youtube_music`. Repeat for YouTube if a reliable element exists on `m.youtube.com`.
4. Verify the header dot and panel status for signed-in, signed-out, and unknown states. Save screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
A signed-in YouTube Music session reports `signedIn`. The signed-out result is unchanged. Tests pass for the new indicator. No text, attributes, cookies, or tokens are read.

## Required Tests
`ProviderAuthStatusTests` (run with RunSomeTests). Add a test that the new selector is structural. Simulator and device checks are manual.

## Known Constraints
Simulator results are not device results. The simulator session is logged out, so the signed-in marker needs a device run by the user or a signed-in simulator session. Do not reach into the provider's page beyond the one check. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-HEADER-003 (2026-12-06, uncommitted, partial): provider sign-in status (read-only). YouTube Music signed-out verified (`AUTH-STATUS youtube_music signedOut`); the header dot and account panel show it, and Sign In opens the provider page. 11 Swift tests pass.
- QF-NATIVE-HEADER-003 (2026-12-06, `b5471ab`, partial): inline glass search bar.
- QF-NATIVE-HEADER-004 (2026-12-06, `d0e0206`, partial): glass account panel.
- QF-HEADER-004 (2026-12-06, `de49c0b`): brand row and platform switcher.

## Found But Not Yet Fixed
- Signed-in marker not verified for any platform (this task).
- Sign-out path not exercised on the simulator (QF-HEADER-005).
- YouTube Music header title truncates to "YouTube…" (QF-HEADER-005).
- Provider duplicate header rows still show under the capsule on YouTube.
- Manage Account, Profile, and Open in Official App need verified provider URLs.
- Capsule icons grow past the bar at accessibility XXXL (`WebTopBar`, pre-existing).
- Expanded Now Playing sheet not checked on the simulator.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-AUTH-001 (this task), QF-HEADER-005, then the remaining QF-NATIVE-HEADER-003 items, QF-NATIVE-UI-001E, QF-NATIVE-UI-001F. Also QF-MEDIA-001 and QF-RELEASE-001.

## Next Recommended Task
QF-AUTH-001 as above. It needs a signed-in session, so the user's device is the practical place.
