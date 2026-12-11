# Home

**Purpose:** Launch platforms and expose favorites, Continue Watching, Watch Later, library, recents, and optional local insights.

**Implementation:** `HomeScreen.swift` queries SwiftData settings/history/saved data and routes through the environment `PlayerSession`/`IntentRouter`. `HomeCards.swift`, `ObsidianGlass.swift`, `EditHomeScreen.swift`, and `SearchResults.swift` provide reusable cards, editing, and grouped local search. Home layout preferences persist without modifying media/accounts.

**Flow:** SwiftData queries → filtered/ordered view data → typed route or `PlayerSession.open` → `PlatformScreen`. Launcher changes publish a widget snapshot.

**Dependencies/interfaces:** `RuleStore`, `PlatformSetting`, library models, `UsageStore`, `FocusSessionStore`, `LauncherSnapshot`. Use existing favorite/order/edit logic; do not add a second launcher registry.

**Limits:** Metadata can be partial; no fake cards. Current screenshot/device fidelity is not reverified. Adaptive iPad behavior is pending.

**Tests:** favorite reordering/cancel/hide/widget order and search ranking/routing in `ReliabilityAndPrivacyTests.swift`; run relevant Swift tests plus UI visual checks.

**Pending:** QF-ADAPT-001, screenshot/accessibility recheck.

## QF-GLOBAL-SKIPPER-018 — QF-UI-024 polish (2026-12-10)

No simulator UI run approved, so preview-verifiable polish only. Home header: the title sat 29 pt left of centre because the avatar side (42 pt) was narrower than the two trailing buttons (100 pt); the header now balances both sides when the full title fits and falls back to the compact row otherwise (`ViewThatFits`). Preview at 680 pt: title on the centre line; at 320 pt: compact row, no truncation. Weekly counts say "item" for exactly one (Home insights card, its VoiceOver label, Stats). Home empty-search text mentions the YouTube action only when that button is shown. Build passed via preview; no tests cover these strings. VoiceOver over covered tabs, keyboard checks and the landscape Platforms sheet still need a simulator run.

