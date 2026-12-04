# App Intents and Native Integrations

**Purpose:** Expose safe platform, library, search, filter, statistics, session, widget, Spotlight, and app quick-action entry points.

**Implementation:** `AppIntents.swift` defines `IntentRouter`, platform/media/collection entities and queries, filter preset enum, intents, and `QuietFeedShortcuts`. `NativeIntegrations.swift` implements Spotlight indexing, dynamic quick actions, and app delegate delivery. `AutomationCenterScreen.swift` shows truthful setup/availability guidance.

**Flow:** system intent/quick action/index result → validated typed route → main-actor IntentRouter → RootView → existing business/navigation service.

**Dependencies/interfaces:** RuleStore platform registry, LauncherSnapshot/deep links, SwiftData library, filter preferences, RootView lifecycle.

**Limits:** entity queries use bounded shared/local summaries; private browsing is excluded. Siri phrases, Spotlight discovery, Action Button, Back Tap, and Control Center require system/device verification.

**Tests:** `NativeIntegrationTests` query encoding, route round-trip, entity resolution, preset stability, injection rejection.

**Pending:** physical-device discovery/execution and privacy review of indexed attributes.
