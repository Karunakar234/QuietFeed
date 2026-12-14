# Project State — archive for 2026-12-12

Moved from `docs/PROJECT_STATE.md` on 2026-12-14 (only the last two days stay in the main file). Entry text is unchanged.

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
