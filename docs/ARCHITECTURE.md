# Architecture

## Runtime structure

```mermaid
flowchart TD
    App[StillfeedApp] --> Data[SwiftData ModelContainer]
    App --> Stores[RuleStore / Usage / Focus / AppLock / Connectivity]
    App --> Root[RootView]
    Root --> Tabs[Home / Filters / Blocking / Stats / Settings]
    Root --> Router[IntentRouter + QuietFeedDeepLink]
    Root --> Player[PlayerSession]
    Player --> Pool[Bounded browser-session pool]
    Pool --> Model[WebModel]
    Model --> Web[WKWebView + persistent account data store]
    Model --> Bridge[Versioned JS/filter/media bridge]
    Data --> Library[Watch Later / History / Collections / Accounts]
    Library --> Snapshot[Sanitized App Group snapshot]
    Snapshot --> Widgets[WidgetKit extension]
    Share[Share extension] --> Inbox[Durable App Group inbox]
    Inbox --> Library
```

## Application lifecycle and navigation

`StillfeedApp` (`QuietFeed/App/StillfeedApp.swift`) opens a migration-compatible SwiftData container and injects Observation services. `RootView` (`QuietFeed/App/RootView.swift`) loads rules, seeds platform settings, imports Share inbox entries, publishes widget/Spotlight state, handles lifecycle privacy, and presents `MainTabs`. A single `PlayerSession` overlay retains the active `PlatformScreen` across full-page and mini-player presentations.

Typed routes live in `LauncherSnapshot.swift`; App Intents write to `IntentRouter`; `RootView` consumes routes after onboarding and applies Focus/app-lock constraints.

## Browser and playback

`PlayerSession` (`Web/PlayerSession.swift`) is the authoritative main-actor owner for active/cached WebModels, account-store identity, session restoration summaries, LRU eviction, cleanup exclusion, and playback presentation. `BrowserSessionEngine.swift` contains pure lifecycle/pool policy types. `WebModel.swift` owns WKWebView delegates, scripts, navigation state, media events, recovery, PiP requests, and shutdown. `PlatformScreen.swift` is presentation only.

`MediaPlaybackEngine.swift` provides generation-checked playback state and capability policy. Progress becomes SwiftData `PlaybackHistoryItem`; stale events are rejected. Provider capabilities remain site-dependent where WebKit cannot guarantee behavior.

## Persistence and extensions

SwiftData models: `PlatformSetting`, `Account`, `WatchLaterItem`, `PlaybackHistoryItem`, `SavedCollection`, and `SavedCollectionMembership`. UserDefaults stores small settings and sanitized recovery metadata. Accounts use UUID-backed persistent `WKWebsiteDataStore`; private sessions use nonpersistent stores.

`LauncherSnapshot.swift` publishes versioned, privacy-filtered App Group data mirrored by `QuietFeedWidgets/LauncherShared.swift`. `QuietFeedShare` queues validated URLs through `QuietFeedShared/WatchLaterHandoff.swift`; the app acknowledges only saved/duplicate imports.

## Concurrency

UI and WebKit ownership are `@MainActor`. Pure state machines and value snapshots are `Sendable`. Async cleanup, provider loading, App Intents, and notification sequences cross actors explicitly. Do not move WKWebView work off the main actor.

## Platform adapters

`rules.json` is the platform registry and filter source. `RuleStore`, `NavigationGuard`, `FilterEngine.js`, `PlatformCapabilities`, `PlatformPlaybackCapabilities`, `TrackButtons`, and URL validators adapt behavior without duplicating the registry.
