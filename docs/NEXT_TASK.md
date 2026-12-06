# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A is built. Phase 27 is partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005B — Account management and account switcher

## Objective
Build the native account screen for YouTube and YouTube Music from the reference, using only facts QuietFeed can state: the local account label, the observed sign-in status, and the approved actions.

## Relevant Files
`QuietFeed/Theme/Primitives.swift` (`PlatformAccountPanel`, `WebTopBar` avatar), `QuietFeed/Screens/StubScreens.swift` (`AccountsScreen`, sign-out alert), `QuietFeed/Web/PlatformCapabilities.swift` (`ProviderAuthStatus`, `ProviderAuthProbe`), `QuietFeed/Web/PlayerSession.swift` (session and account reuse).

## Required Changes
1. Account screen (SwiftUI, Obsidian Glass): local avatar initial, local label, observed status, "Active" marker, and rows for Switch Account, Sign In or Re-authenticate (only when the status calls for it), Open in Official App (the provider's own page, in Safari), and Sign Out…. Show "Manage Account", "Your Channel", and "Profile" only when a verified provider URL exists; otherwise leave them out and say so in the report.
2. Account switcher: list the locally configured accounts for the platform with their labels and the active checkmark, plus "Add Another Account" and "Manage Accounts". Reuse the existing account store; do not add a second one. Show no email unless a masked email is stored locally.
3. Destructive actions (Sign Out…) keep their confirmation alert, which already has Cancel.
4. Do not read names, emails, cookies, or tokens from the provider.

## Acceptance Criteria
Screens reuse existing stores and sessions. Only verified actions appear. Sign Out still asks first. Screenshots for the account screen and switcher under `artifacts/screenshots/obsidian-glass/native-media-v2/`.

## Required Tests
Swift tests for any new pure helper (for example, which actions a platform offers). Build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. The simulator is logged out, so signed-in views need a device run. Obsidian Glass is the only appearance. The reference's names and emails are not to be hardcoded.

## Previous Task Results
- QF-NATIVE-005A (2026-12-06, uncommitted): QuietFeed brand row removed from platform screens; "Switch Platform" moved into the title menu; the observed sign-in status sits under the title. 10 Swift tests pass. Simulator verified.
- QF-HEADER-007 (`40e6794`): Shrink hidden on YouTube Music (resolves QF-022).
- QF-HEADER-006 (`a0b404e`): Shrink and expanded Now Playing checked on YouTube Music.
- QF-HEADER-005 (`ae76d26`): Sign Out confirmation is an alert with Cancel.
- QF-NATIVE-HEADER-003 (`6768f2e`): read-only provider sign-in status (YouTube Music signed-out verified).

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- Provider's own header rows under the capsule on YouTube Music when signed out (QF-HEADER-008 candidate).
- Remaining Phase 28 sub-tasks: 005C through 005J (see ROADMAP). Provider catalogs (video feed, library counts, queue, lyrics) need verified surfaces before they are built.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005B (this task), 005C–005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005B as above.
