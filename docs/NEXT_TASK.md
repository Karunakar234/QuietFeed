# Next Task

## Current Phase
Phase 23 — Universal Platform Search (partial). Accessibility follow-up before the next search step.

## Task ID
QF-016

## Objective
Fix Home and tab-bar layouts that break at accessibility XXL: tab labels wrap mid-word ("Hom e", "Bloc king", "Stat s"), "Resume YouTube" wraps to three lines, and the "QuietFeed" title truncates. Observed on the iPhone 18 Pro simulator on 2026-12-05.

## Relevant Files
`QuietFeed/App/RootView.swift` (tab bar), `QuietFeed/Screens/HomeScreen.swift` (title, Home actions), `QuietFeed/Screens/HomeCards.swift` (Continue/Resume card buttons), `QuietFeed/Theme/Primitives.swift` and `QuietFeed/Theme/ObsidianGlass.swift` (shared tokens, only if a shared frame is needed). Docs: `docs/KNOWN_ISSUES.md`, `docs/FEATURE_MATRIX.md`.

## Required Changes
1. Reproduce at accessibility XXL on the iPhone 18 Pro simulator, with screenshots of Home and each tab. Use `xcrun simctl ui <udid> content_size accessibility-extra-extra-large`, and restore `large` afterward.
2. Fix with scalable layouts (for example, labels that hide or stack at accessibility sizes, `lineLimit` with `minimumScaleFactor` only where it doesn't clip, and a stacked button layout for the resume card). Do not shrink text below the user's chosen size.
3. Keep Obsidian Glass styling and the existing tab order, routes, and actions unchanged.

## Acceptance Criteria
At accessibility XXL: no mid-word breaks, no truncated app title, the resume card buttons are fully readable, and tab labels are readable or intentionally icon-only with accessibility labels. Default-size layout is unchanged.

## Required Tests
Build-for-testing and the existing focused suites (`NativeIntegrationTests`, `WidgetSystemTests`, `PlatformSearchRouteTests`, `PlatformHealthReportTests`). Simulator screenshots are manual and must be recorded as manual.

## Known Constraints
Preserve sessions, authentication, filters, playback, routing, and user data. Do not change routing or App Intents.

## Previous Task Results
- Phase 23 partial (2026-12-05, commit pending): consolidated search routes into `PlatformSearchRoute`. Spotify and Prime Video enabled, YouTube kept. 25/25 focused tests passed. Route existence was checked with server-side fetches only, so in-browser confirmation is still open.
- QF-HEALTH-003 (2026-12-05, `1155c10`): Health sheet verified in the simulator; relaunch history and accessibility XXL checked.
- QF-HEALTH-002 and QF-HEALTH-001 (2026-12-05, `47e4bd7`, `6b2537f`): health report persisted across launches.
- QF-015 partial (2026-12-05, `d099065`): sign-in failure classification.
- QF-013 (2026-12-05, `122db3a`): scoped scans, 39/39 JavaScript fixtures.
- QF-YT-PERF-002 (2026-12-05, `0782566`): device launch worked; `xctrace` failed twice and the device-interaction tool offered only simulators. No trace exists.

## Device-Gated Items (not started)
QF-YT-PERF-002 measurement, QF-DEVICE-PLAY-001 (playback and PiP matrix), QF-014 (native media-control ownership), QF-RELEASE-001 device checks.

## Not Yet Started (in dependency order)
QF-SEARCH-002 (in-browser confirmation of Spotify and Prime Video search, plus search history), QF-YTM-001, QF-SPOTIFY-001, QF-IG-001, QF-010, QF-MEDIA-001, QF-RELEASE-001.

## Next Recommended Task
QF-016 as above, then QF-SEARCH-002.
