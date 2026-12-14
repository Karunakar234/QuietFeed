# Project State

## QF-103 — Website search labels (2026-12-14)

On simulated aha, ETV Win, Sun NXT and ZEE5 pages, website search now opens controls named through referenced text and stops when a generic field changes to a profile label on focus. Live account and device behavior remains unverified.

## QF-102 — Referenced control labels (2026-12-14)

Simulated Hulu, HBO Max, Paramount+ and Peacock pages exposed missed library and subtitle shortcuts, list toggles offered as navigation and search handoff into a profile dialog. All twelve new cases pass after the fix. Live markup and account behavior remain unverified.

## QF-101 — Streaming shortcut selection (2026-12-14)

Netflix, Prime Video and Disney+ fixtures covered playback shortcut selection across episode changes and profile dialogs. Signed-in controls, provider playback and device transitions remain unverified.

## QF-100 — Social search and draft protection (2026-12-14)

X, Threads and LinkedIn fixtures covered draft protection, moved shortcut targets and website search. Search now rejects feed-local controls, offscreen duplicates and ambiguous dialogs. Signed-in provider markup and localized dialogs remain unverified.

## QF-099 — Social dialogs and navigation (2026-12-14)

Facebook, Instagram and TikTok prompt handling now preserves dialogs with editors or media and separates adjacent dialogs. Reddit rechecks header controls before navigation. Signed-in layouts, touch behavior and playback continuity remain pending on device.

## QF-098 — Video playback transitions (2026-12-14)

Playback reporting now ignores late events from another element while the current one plays. Mini-player commands recheck the selected session after asynchronous play. Background snapshots respect pinned video identity. Device transitions and live provider policies remain unverified.

## QF-097 — Music dock command stability (2026-12-14)

Music dock commands now require the latest observed player and track on the same document. Fixtures covered Spotify, Amazon Music, Pandora and YouTube Music. Account switching and real playback in WKWebView remain unverified.

## QF-096 — Phase 11 provider privacy (2026-12-14)

Website search, page shortcuts and the platform health check now share the same sensitive route and form exclusions. Synthetic checks covered all 28 registry hosts. Native validation, analyzer work and Phase 10 energy profiling remain pending.

## QF-095 — Phase 10 performance and battery (2026-12-14)

Phase 10 reduces repeated feed scans and shares a timer for fallback navigation checks. The nested jsdom fixture measured 55 then 5 subtree queries per batch and 8 then 6 idle callbacks over five seconds. See PERFORMANCE.md for scope and reproduction. Live WebKit and energy measurements remain pending.

## QF-094 — Phase 9 adaptive layout (2026-12-14)

The video mini-player now fits both window dimensions. The music dock, Home search scopes, provider search and navigation adapt to available space. Native compilation and visual validation remain pending under the no-build request.

## QF-093 — save-failure logging and self-hosted runner guard (2026-12-13)

- The 19 `try? context.save()` calls (saved library, favourites, filters, onboarding, platform state) now call `ModelContext.saveLoggingFailure()`: same behaviour, but a failed SwiftData save is logged (category `persistence`, file and line public, error text private) instead of vanishing. Other `try?` uses reviewed: encodes of plain values, decodes with an empty fallback, and best-effort cleanup deletes were left as they are.
- The repository is public, so the iOS CI job now refuses fork pull requests whenever `QUIETFEED_MACOS_RUNNER` points at a self-hosted runner; pushes, manual runs and same-repository pull requests still run.
- Validation: Swift not compiled here; pending owner ⌘U on a simulator together with QF-092.

## QF-092 — maintainability pass (2026-12-13)

- 15 page scripts moved from Swift literals in `WebModel.swift` to `QuietFeed/Web/Scripts/*.js`, loaded by `BundledScript.source` (synced folder, so they ship as resources). Each file was checked byte-for-byte against the string Swift compiled before the move. `WebModel.swift` 4,392 → 3,397 lines. The two YouTube style sheets keep Swift interpolation and stay inline. JS tests now read the shipped files; `bundled-scripts.test.js` guards loading, unique names and parsing.
- `ReliabilityAndPrivacyTests.swift` (2,284 lines, 35 suites) split by area into five files plus `TestDefaults.swift`; suite code unchanged apart from the shared helper's name.
- `StubScreens.swift` renamed `SettingsScreens.swift` (it holds the real Accounts and Settings screens).
- Docs: entries through 2026-12-11 moved unchanged to `docs/archive/`; Phase dates corrected from 2026-12-14 to 2026-12-13 (commit dates, owner's time zone); AGENTS.md gains Git/CI rules (no `[skip ci]`, pull before, push after) and the page-script rule. One screenshot re-saved losslessly without its unused alpha channel (2.2 → 1.6 MB).
- CI: every push since at least QF-PROVIDER-080 failed before compiling: GitHub-hosted macOS images ship Xcode 26.6 at most and QuietFeed needs Xcode/iOS SDK 27.2. On hosted runners the iOS job now skips its Swift steps with a warning annotation (a self-hosted runner set in `QUIETFEED_MACOS_RUNNER` still fails hard if it lacks 27.2), so a red check means a real failure again. Swift is therefore not checked in CI until GitHub ships Xcode 27.2 or a self-hosted runner is registered.
- Validation: JS 368/368. Swift build and tests pending owner ⌘U on a simulator.

## QF-091 — Phase 8 platform health (2026-12-13)

Platform Health now offers a manual, read-only check for the current page across all registered providers. Its transient observations are excluded from diagnostic exports. Device validation is still required. The capability grid remains unchanged.

## QF-090 — Phase 7 provider filters (2026-12-13)

The 11 providers that previously had only global ad and app-prompt protection now offer two more filters. Banner filtering defaults on and Hide recommendation rows defaults off. The engine restores reused sections and tracks each hidden element once. Live validation remains pending.

## QF-089 — Phase 6 system playback (2026-12-13)

YouTube Music can request system Picture in Picture for eligible visible music videos. Twitch can keep the audio session active when its stream remains audible in the background. The registry still requires device validation. No system playback behavior is guaranteed.

## QF-088 — Phase 5 streaming mini-player (2026-12-13)

The streaming registry now reports conditional in-app video minimization for 16 services. A compatible main-document player must be active. Confirm on signed-in devices before marking individual services verified. System PiP, DRM and background policies are unchanged.

## QF-087 — Phase 4 music controls (2026-12-13)

Pandora and Amazon Music now share the compact music bar with Spotify and YouTube Music. Track changes, sign-in, skip availability, artwork and page destinations need signed-in iPhone checks. The existing system media control and background policies are unchanged.

## QF-086 — Phase 3 streaming and social controls (2026-12-13)

The shared header offers explicit website search for providers without an enabled results URL. Page Shortcuts scans the current page on demand for streaming and social destinations. Device checks are pending for signed-in pages, alternate hosts, localization and player overlays.

## QF-085 — Phase 2 playback and search (2026-12-13)

YouTube has speed controls and a manual Up Next list for the current session. YouTube Music and Spotify can keep a compact player above Home. Website search, queue, lyrics and library access depend on the controls available on each provider page. Signed-in iPhone checks remain pending.

## QF-084 — Phase 1 media identity and profile isolation (2026-12-13)

All 28 provider IDs now have explicit share hosts and media rules. The active QuietFeed profile supplies playback history. SwiftData migration, iOS Share and signed-in device checks are pending.

## QF-083 — Search privacy, library and playback (2026-12-13)

Home filters, local playlists, account-scoped recents, provider privacy controls and playback changes are implemented. Native validation and provider testing remain pending.

## QF-SEARCH-082 — Search and media controls (2026-12-13)

Home searches saved media and playback history. Settings → Search can hide and pause remembered searches or opt into candidate destinations. Home and platform bars offer on-device voice input on iOS. Website suggestions require a matching search control on the provider page. Media selection and background transitions have fixture coverage. Native build, permissions and signed-in behavior await device verification.

## QF-SEARCH-081 — Search from Home and local suggestions (2026-12-13)

Home uses enabled release routes. Provider search filters local history and supports individual removal. Focus blocks shortcut searches before navigation and history writes. Native validation is pending.

## QF-PROVIDER-080 — Platform switching and website controls (2026-12-13)

The switcher now searches provider names and aliases on device. Every registered platform has a dedicated mark. Immersive browsing exposes the same switcher from Close. Social and Spotify dismissals require promotion context, and scroll filters protect editing, playback and provider styling. See [provider coverage](PROVIDER_FEATURE_PARITY.md) and [test status](TEST_STATUS.md). Swift compilation and signed-in behavior remain unverified.

## QF-SEARCH-002 (part 2) — native validation of the merge (2026-12-12)

Owner ran Product › Test on `2001eff`. On the physical iPhone the build succeeded but 0 tests ran (free-profile 3-app limit blocked the UI test runner; the unit test bundle failed to load on device). On the iPhone 17 simulator: 276 tests, 0 failed, 1 skipped (the live YouTube probe `providerLoadsUnderObsidianAppearance`). This covers `CandidateSearchRouteTests` (4), `PlatformSearchRouteTests`, `everyPlatformInheritsTheLogoOnlyCapsule` and `expansionPlatformsAreRegisteredOnceOverHTTPS` (failing since QF-SOCIAL-055, now passing). Candidate search routes remain unverified on live sites.

## QF-SEARCH-002 (part 1) — merge, open-app store links, validation (2026-12-12)

Merged GitHub `main` (QF-SEARCH-001) into the owner's unpushed local `main` (QF-SOCIAL-036…074) as `5266acb`, keeping both; Reddit was already a verified search route locally (QF-SOCIAL-045), so it left the candidate list. The full JS suite on the merge was 263/283: the 20 `open-app-prompts` failures recorded as in-progress in QF-SOCIAL-055. Cause: on the 20 non-social providers, App/Play Store hand-off selectors were either missing or (Prime) inside the same rule as the "Open app" text pattern, and a rule's text pattern applies to all its selectors, so a store link labelled "Install" never matched. Each of those providers now has one selector-only hide rule (`itms-apps:`, `intent:`, `market:`) under its existing app-prompt key and title, so the Filters switch is unchanged; Prime's text rule drops the unreachable store selectors. `expansionPlatformsAreRegisteredOnceOverHTTPS` now expects the ad rule plus two app-prompt hide rules with one shared title. JS 283/283. Swift build and tests still pending (Xcode access here is click-only; owner to run ⌘U).

## QF-SEARCH-001 — candidate search routes and provider parity inventory (2026-12-12)

Full parity request (all providers, all phases). Work possible without Xcode, devices or provider accounts:
- **Search:** `PlatformSearchRoute` gains a candidate tier for 11 providers without a verified route (Facebook, X, Threads, TikTok, LinkedIn, Twitch, Netflix, Apple TV, Tubi, Crunchyroll, Amazon Music). Candidates are offered only in DEBUG builds launched with `-QFCandidateSearch` (same pattern as `-QFCandidateFooters`); release behavior, verified routes, the header and App Intent search are unchanged. Candidate searches are not stored in history. Path-style routes (Tubi, Amazon Music) escape `/ ? # ;` so a query stays one segment. Spotify, HBO Max, Disney+, Peacock, Hulu, Paramount+ and Instagram stay without search (earlier evidence); providers with unknown patterns are not guessed.
- **Parity inventory:** new `docs/PROVIDER_FEATURE_PARITY.md` covers all 28 registered providers with a status grid (counted: 168 applicable cells, 7 VERIFIED = 4.2%, 103 VERIFIED + IMPLEMENTED — VALIDATION PENDING = 61.3%) and per-provider gaps. New `Tests/js/provider-parity-doc.test.js` fails when a provider is added or removed without updating it, or when the stated totals drift.
- **Validation:** JS suite run locally (see TEST_STATUS). Swift changes and the new `CandidateSearchRouteTests` were not compiled: no Xcode or Swift toolchain in this environment. No simulator, device or signed-in check.
- **Not done in this pass (blocked, not attempted as fakes):** signed-in provider flows, playback/mini-player changes, TV targets review, performance measurement. Each needs Xcode, a device or accounts.

## QF-SOCIAL-073 — restore TikTok header over video (2026-12-12)

TikTok remains an edge-to-edge video surface but now keeps QuietFeed's shared header floating above it. The standalone video Back control is suppressed on TikTok to avoid duplication; other full-screen providers retain their existing Back-only chrome. Build and runtime validation are pending.

## QF-FILTER-069 — Hide Continue Watching (2026-12-12)

Settings → Home Screen now includes hide switches for every optional Home section: Continue Watching, Favorite Platforms, Saved Library, Recently Opened, Usage Insights, Focus Mode, Pick Up Where You Left Off and Recommended for a Quieter Feed. Each uses a persistent preference observed by Home; the first five stay synchronized with Edit Home. Hiding sections does not delete recovery state, playback history, Watch Later, saved content, favorites or usage data.

## QF-SOCIAL-065 — provider-owned Reel playback controls (2026-12-12)

Instagram Reels, Facebook Reels/video and TikTok video pages keep the provider's own play/pause, seeking and progress controls without a duplicate QuietFeed playback overlay. Edge-to-edge video and vertical navigation remain.

## QF-VIDEO-067 — full-screen layout for every video provider (2026-12-12)

Recognized Reel/watch routes still enter full screen immediately. Every registered video provider now enters the same edge-to-edge layout once its playback bridge reports ready, playing, paused, buffering, seeking, interrupted or completed media. Catalog/home pages do not hide navigation merely because the provider supports video, and music-only providers are excluded. Playback controls remain provider-owned to prevent duplicates. Build, tests and device interaction are pending.

Older entries (2026-12-11 and earlier) are in `docs/archive/PROJECT_STATE-through-2026-12-11.md`.
