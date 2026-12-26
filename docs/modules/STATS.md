# Stats

**Purpose:** Present privacy-conscious local QuietFeed activity and filter insights.

**Implementation:** `StatsScreen` in `ControlCenterScreens.swift` reads `UsageStore`, `WeeklyInsightsStore`, and saved/history counts. `AppActivityStores.swift` persists usage sessions; `WeeklyInsightsStore.swift` keeps bounded weekly filter counts.

**Chart style:** the daily chart fills bars with `SapphireChart.barFill` (sapphire to violet). Each bar exposes its date as the accessibility label and its duration as the value. Axes use the secondary text colour and hairline grid.

**Flow:** platform open/session and filter events → batched local stores → selected range aggregation → charts/cards. Lifecycle flushes pending insight counts.

**Dependencies/interfaces:** platform registry for names/icons, library for saved/history counts.

**Limits:** not Screen Time and not provider account analytics. Only actual QuietFeed events are shown. Historical comparisons depend on recorded data.

**Tests:** `AppActivityStoresTests` and `WeeklyInsightsStoreTests`; manually verify empty and populated ranges.

**Pending:** aggregation profiling and accessible chart/device verification.
