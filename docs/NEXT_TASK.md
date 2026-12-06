# Next Task

## Current Phase
Phase 28 — Compact Native Media Experience (QF-NATIVE-EXPERIENCE-005). 005A built; 005B to 005E partial. Phase 27 remains partial; its signed-in verification (QF-AUTH-001) is blocked on a device log.

## Task ID
QF-NATIVE-005F — YouTube Music Home

## Objective
Audit the YouTube Music home against the 005F list, then tighten the parts the existing adapter can style verifiably: section spacing, artwork corners, and chip treatment. Leave the provider's content and playback alone.

## Relevant Files
`QuietFeed/Web/WebModel.swift` (`youTubeMusicStyleSource`, `youTubeMusicStyleVersion`), `Tests/js/youtube-music-style-adapter.test.js`, `QuietFeed/Screens/PlatformScreen.swift` (mini player, unchanged). Docs: `docs/DESIGN_SYSTEM.md`.

## Required Changes
1. Audit with a temporary probe that logs counts and sizes only (no text): the home's chip, shelf, and two-row item elements, and any spacing wrappers. Compare with the reference: mood chips, Listen Again, Recently Played, albums, artists, community playlists, favorites, podcasts, and saved collections. Record which sections the provider shows (signed out may hide some). Remove the probe before commit.
2. Extend the YouTube Music style adapter only where the probe confirms the element: artwork corner radius, shelf spacing, chip padding. Bump `youTubeMusicStyleVersion`.
3. Do not create sections, counts, or favorites that the provider page does not show.
4. Update the JavaScript fixture test; run `npm test`.
5. Simulator screenshots before and after under `artifacts/screenshots/obsidian-glass/native-media-v2/`, taken with the same content where possible.

## Acceptance Criteria
Audit recorded. Only probe-confirmed selectors changed. JavaScript suite and build pass. Playback, mini player, and sign-in are unchanged.

## Required Tests
`npm test` in `Tests/js`. Build-for-testing. Simulator checks are manual.

## Known Constraints
Simulator results are not device results. The simulator is logged out, so some sections may not appear. Do not extract stream URLs or protected media. Obsidian Glass is the only appearance.

## Previous Task Results
- QF-NATIVE-005E (2026-12-06, uncommitted, partial): audit recorded; "Recent searches" label added and verified on the simulator. Categories, suggestions, and provider library routes not built (need verification).
- QF-NATIVE-005D (`37c1de9`, partial): mini player shows temporary play or pause, Expand, and Close on tap.
- QF-NATIVE-005C (`6c92c83`, partial): feed spacing in adapter v3.
- QF-NATIVE-005B (`e2f6631`, partial): active-profile card and verified actions.
- QF-NATIVE-005A (`4efe396`): QuietFeed brand row removed.

## Found But Not Yet Fixed
- QF-AUTH-001 (signed-in indicator) is blocked on a device log: a debug build's `AUTH-STATUS youtube_music` line.
- YouTube categories (All, Videos, Channels, Playlists) need the provider's filter parameters, verified from its results page chips.
- YouTube library routes (Liked Videos, Playlists, History, Your Videos) need verification on a signed-in device.
- The "Delete weekly insight data?" and "Delete everything…?" dialogs may hide Cancel the same way as the account dialogs; not checked.
- Video mini player drag and corner snapping not re-verified after 005D.
- YouTube feed chips not compacted; no measured target yet.
- Phase 28 sub-tasks 005G to 005J (see ROADMAP). Provider catalogs need verified surfaces first.
- QF-018, QF-019, QF-020 (see KNOWN_ISSUES).

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-NATIVE-005F (this task), 005G–005J, QF-AUTH-001 (blocked), QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-NATIVE-005F as above.
