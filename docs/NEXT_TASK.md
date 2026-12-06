# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A is built; 005B is partial. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005C — YouTube Home and video cards

## Objective
Tighten the YouTube Home feed presentation with scoped CSS on the provider's page: compact chips, consistent margins, and less website spacing. Leave the provider's content, playback, and links as they are.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`youTubeStyleSource`, `youTubeStyleVersion`), `Tests/js/youtube-style-adapter.test.js`, `QuietFeed/Filtering/FilterEngine.js` (Shorts preferences, unchanged). Docs: `docs/DESIGN_SYSTEM.md`.

## Required Changes
1. Capture the current feed's structure with a temporary probe (element names and counts only). Remove the probe before commit.
2. Extend the YouTube style adapter: rounded thumbnails, consistent horizontal margins, compact chips, and reduced section gaps. Do not change titles, channels, view counts, or dates; they come from the page.
3. Bump `youTubeStyleVersion` and extend the fixture test.
4. Not in this task: duration badge redesign, channel avatars as native views, native context menus, and "Save to QuietFeed" on cards. Those need their own sub-tasks.
5. Simulator screenshots of the Home feed before and after under `artifacts/screenshots/obsidian-glass/native-media-v2/`.

## Acceptance Criteria
Feed spacing and thumbnails are tighter, with no clipped titles or hidden controls. Filters (including Shorts preferences), playback, and navigation are unchanged. `npm test` and the build pass.

## Required Tests
`npm test` in `Tests/js` for the adapter. Build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. The simulator is logged out, so the feed may differ from a signed-in one. Do not extract stream URLs or protected media. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005B (2026-12-06, uncommitted, partial): Active profile card, Actions (Sign In or Re-authenticate when needed, Open in Safari, Sign Out… for YouTube), and Cancel on the removal and switch confirmations (now alerts). Manage Account, Profile, and Official App not built.
- QF-NATIVE-005A (`4efe396`): QuietFeed brand row removed; platform switching in the title menu; status under the title.
- QF-HEADER-007 (`40e6794`): Shrink hidden on YouTube Music (QF-022 resolved).
- QF-HEADER-005 (`ae76d26`): Sign Out confirmation is an alert with Cancel.
- QF-NATIVE-HEADER-003 (`6768f2e`): read-only provider sign-in status (YouTube Music signed-out verified).

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- The "Delete weekly insight data?" and "Delete everything…?" dialogs in StubScreens may hide Cancel the same way; not checked.
- Provider's own header rows under the capsule on YouTube Music when signed out (QF-HEADER-008 candidate).
- Phase 28 sub-tasks 005D through 005J (see ROADMAP). Provider catalogs (queue, lyrics, library counts) need verified surfaces first.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005C (this task), 005D–005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005C as above.
