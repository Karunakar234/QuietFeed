# Filters

**Purpose:** Apply user-controlled, bundled per-platform content rules without breaking essential provider features.

**Implementation:** `rules.json` defines platforms/rules; `RuleSet.swift` validates structure/presets; `RuleStore.swift` loads preferences; `FiltersScreen.swift` renders summary, presets, platform cards, reset, and toggles; `FilterEngine.js` performs bounded DOM actions; `WebModel` installs state and supports temporary pause.

**Flow:** bundled rule → RuleStore effective toggle → WebModel document configuration → FilterEngine action → local insight count.

**Dependencies/interfaces:** PlatformSetting rule toggles, NavigationGuard, WeeklyInsightsStore.

**Limits:** selectors are provider-sensitive; unmatched selectors are inconclusive. Rules do not provide device-wide blocking or guaranteed ad removal. Some changes require page reload.

**Tests:** `NavigationGuardTests` release validation/presets/defaults; `Tests/js` synthetic YouTube/YouTube Music feed/search/player fixtures.

**Pending:** live provider compatibility checks and release-time JS suite.
