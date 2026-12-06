# Next Task

## Current Phase
Phase 27 — Platform Header (QF-NATIVE-HEADER-003, partial). Read-only provider sign-in status is in for YouTube Music (signed-out only). Signed-in indicators are not verified.

## Task ID
QF-AUTH-001 (blocked on a signed-in device session)

## Objective
Find and verify a signed-in indicator for YouTube Music, so the status check can report signed in.

## Blocker
Needs a signed-in YouTube Music session. The simulator is logged out, and QuietFeed does not sign in for you. Please run a debug build on your device, signed in with your account, and send me the `AUTH-STATUS youtube_music` line (status word only; no account names, emails, or page text).

## Relevant Files
`QuietFeed/Web/PlatformCapabilities.swift` (`ProviderAuthProbe.indicators(for:)`), `QuietFeed/Web/WebModel.swift` (`checkProviderAuthStatus`), `ProviderAuthStatusTests` in `QuietFeedTests/ReliabilityAndPrivacyTests.swift`.

## Required Changes (once unblocked)
1. Identify one structural element present only when signed in (presence only; no text or attributes). Confirm it is absent on the signed-out page.
2. Add it to `signedIn` for `youtube_music`, and add a structural-selector test.
3. Verify the header dot and panel for signed-in, signed-out, and unknown. Save screenshots under `artifacts/screenshots/obsidian-glass/platform-header/`.

## Acceptance Criteria
A signed-in session reports `signedIn`. Signed-out still reports `signedOut`. Tests pass.

## Required Tests
`ProviderAuthStatusTests` via RunSomeTests.

## Known Constraints
Simulator results are not device results. Do not read cookies, tokens, or page text. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-HEADER-005 (2026-12-06, uncommitted, partial): Sign Out confirmation checked on the simulator (text is clear; no visible Cancel). Title fit improved from "Yo…" to "YouTube…", but "YouTube Music" still truncates at 402pt.
- QF-NATIVE-HEADER-003 (2026-12-06, `6768f2e`): read-only provider sign-in status (YouTube Music signed-out verified).
- QF-NATIVE-HEADER-003 (`b5471ab`): inline glass search bar.
- QF-NATIVE-HEADER-004 (`d0e0206`): glass account panel.
- QF-HEADER-004 (`de49c0b`): brand row and platform switcher.

## Found But Not Yet Fixed
- Capsule has no room for the full title at 402pt. Moving controls out of the capsule (for example, into the page-actions menu) is a design decision to confirm.
- Sign Out confirmation has no visible Cancel button.
- Provider's own header (menu, search, Sign in) shows under the capsule on YouTube Music when signed out. Hiding it needs adapter work per page.
- Manage Account, Profile, and Open in Official App need verified provider URLs.
- Capsule icons grow past the bar at accessibility XXXL (`WebTopBar`, pre-existing).
- Expanded Now Playing sheet not checked on the simulator.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Next Recommended Task
QF-AUTH-001 once you send the device log line. Until then, the next unblocked work is the title-fit decision above.
