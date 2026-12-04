# Home

**Purpose:** Launch platforms and expose favorites, Continue Watching, Watch Later, library, recents, and optional local insights.

**Implementation:** `HomeScreen.swift` queries SwiftData settings/history/saved data and routes through the environment `PlayerSession`/`IntentRouter`. `HomeCards.swift`, `ObsidianGlass.swift`, `EditHomeScreen.swift`, and `SearchResults.swift` provide reusable cards, editing, and grouped local search. Home layout preferences persist without modifying media/accounts.

**Flow:** SwiftData queries → filtered/ordered view data → typed route or `PlayerSession.open` → `PlatformScreen`. Launcher changes publish a widget snapshot.

**Dependencies/interfaces:** `RuleStore`, `PlatformSetting`, library models, `UsageStore`, `FocusSessionStore`, `LauncherSnapshot`. Use existing favorite/order/edit logic; do not add a second launcher registry.

**Limits:** Metadata can be partial; no fake cards. Current screenshot/device fidelity is not reverified. Adaptive iPad behavior is pending.

**Tests:** favorite reordering/cancel/hide/widget order and search ranking/routing in `ReliabilityAndPrivacyTests.swift`; run relevant Swift tests plus UI visual checks.

**Pending:** QF-ADAPT-001, screenshot/accessibility recheck.
