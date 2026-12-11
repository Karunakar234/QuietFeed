# Filters

**Purpose:** Apply user-controlled, bundled per-platform content rules without breaking essential provider features.

**Implementation:** `rules.json` defines platforms/rules; `RuleSet.swift` validates structure/presets; `RuleStore.swift` loads preferences; `FiltersScreen.swift` renders summary, presets, platform cards, reset, and toggles; `FilterEngine.js` performs bounded DOM actions; `WebModel` installs state and supports temporary pause.

**Flow:** bundled rule → RuleStore effective toggle → WebModel document configuration → FilterEngine action → local insight count.

**Dependencies/interfaces:** PlatformSetting rule toggles, NavigationGuard, WeeklyInsightsStore.

**Limits:** selectors are provider-sensitive; unmatched selectors are inconclusive. Rules do not provide device-wide blocking or guaranteed ad removal. Some changes require page reload.

**Tests:** `NavigationGuardTests` release validation/presets/defaults; `Tests/js` synthetic YouTube/YouTube Music feed/search/player fixtures.

**Pending:** live provider compatibility checks and release-time JS suite.

## QF-GLOBAL-SKIPPER-019 — remaining QF-UI-024 items (2026-12-10)

No simulator UI approval. Filters now sets a large navigation title like the other tabs (left automatic, it started inline and turned large after a search). Not changed, by decision rather than oversight: the Filters search field's width is the system `.searchable` navigation-bar drawer; the teal band is the shared Obsidian Glass surface's 20 pt, 24% bottom glow drawn behind text (changing it would restyle every card; owner design call). Build passed; title behavior not re-checked at runtime.

