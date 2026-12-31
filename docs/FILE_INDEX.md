# File Index

## Prime Video V6 plan and acceleration isolation (2026-12-25)

[V6 architecture and implementation prompt](prompts/QUIETFEED_V6.md) covers all 18 phases. Run `node Tests/js/v6-plan.js` to print the full prompt with the first unfinished phase selected.

CarPlay audio: [CARPLAY](modules/CARPLAY.md), `QuietFeed/App/CarPlayIntegration.swift`, `Configuration/QuietFeedCarPlayAudio.entitlements`.

## App and navigation

- `QuietFeed/App/StillfeedApp.swift` — entry, SwiftData schema, services, demo data.
- `QuietFeed/App/RootView.swift` — lifecycle, routing, tab navigation, active browser overlay.
- `QuietFeed/App/AppIntents.swift` — entities, intents, shortcuts, intent router.
- `QuietFeed/App/NativeIntegrations.swift` — Spotlight, app quick actions, app delegate.

## UI

- `Screens/HomeScreen.swift`, `HomeCards.swift`, `EditHomeScreen.swift`, `SearchResults.swift` — Home and local search.
- `Screens/PlatformScreen.swift` — browser/player chrome and recovery UI.
- `Screens/UniversalLibraryScreen.swift`, `SavedLibraryScreen.swift` — current and legacy library views.
- `Screens/FiltersScreen.swift`, `ControlCenterScreens.swift`, `SettingsScreens.swift` — Filters, Blocking, Stats, Settings/accounts.
- `Screens/BrowserSessionScreens.swift`, `AutomationCenterScreen.swift`, `OnboardingFlow.swift` — session, native integration, onboarding.
- `Theme/ObsidianGlass.swift`, `Theme.swift`, `Primitives.swift` — design tokens and general components.
- `Theme/UnifiedFooter.swift`, `UnifiedFooterItem.swift`, `UnifiedFooterMetrics.swift`, `UnifiedFooterStyle.swift` — the only footer renderer, item model, geometry and Sapphire placement/style shared by native tabs and providers.

## Browser, playback, filters

- `Web/PlayerSession.swift` — authoritative browser/playback owner.
- `Web/WebModel.swift`, `WebViewContainer.swift` — WKWebView lifecycle and bridge.
- `Web/Scripts/*.js`, `Web/BundledScript.swift` — page scripts shipped as bundle resources (loaded with `BundledScript.source`).
- `Web/BrowserSessionEngine.swift`, `MediaPlaybackEngine.swift` — pure state/policy.
- `Web/DailymotionCatalog.swift`, `Screens/DailymotionHome.swift` — Dailymotion public Data API client and native Discover sheet.
- `Web/PlatformCapabilities.swift`, `PlaybackDiagnostics.swift`, `ConnectivityMonitor.swift` — capability, diagnostics, recovery support.
- `Filtering/rules.json`, `RuleStore.swift`, `RuleSet.swift`, `NavigationGuard.swift`, `FilterEngine.js` — registry and content controls.

## Models and storage

- `Models/Models.swift` — platform settings and accounts.
- `Models/WatchLater.swift`, `SavedLibrary.swift`, `LibraryArchive.swift` — media persistence and import/export.
- `Models/AppActivityStores.swift`, `WeeklyInsightsStore.swift`, `AppLock.swift` — focus, usage, statistics, privacy lock.
- `Models/LauncherSnapshot.swift` — widget/deep-link DTOs and App Group publishing.

## Extensions and tests

- `QuietFeedWidgets/` — WidgetKit/App Intent extension.
- `QuietFeedShare/`, `QuietFeedShared/WatchLaterHandoff.swift` — share UI and durable inbox.
- `QuietFeedTests/` — Swift Testing plus XCTest performance tests. Former `ReliabilityAndPrivacyTests.swift` is split by area: `PlaybackReliabilityTests`, `AccountPrivacyTests`, `SearchTests`, `PlatformBehaviorTests`, `LibraryTests` (shared `TestDefaults.swift`).
- `QuietFeedUITests/QuietFeedUITests.swift` — launch/stability smoke tests.
- `Tests/js/` — Node fixture tests for rules/filter engine; `provider-parity-doc.test.js` keeps `docs/PROVIDER_FEATURE_PARITY.md` in step with `rules.json`.
- `docs/PROVIDER_FEATURE_PARITY.md` — per-provider capability inventory and status grid.
- `QuietFeed.xcodeproj/project.xcproj`, `xcshareddata/xcschemes/` — targets, settings, schemes.
