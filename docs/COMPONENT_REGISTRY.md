# Component Registry

Check this registry before adding a type.

| Component | Path | Responsibility / interface | Used by / limitation |
|---|---|---|---|
| `StillfeedApp` | `QuietFeed/App/StillfeedApp.swift` | Model container and environment-service composition | App entry; fatal on unrecoverable store open |
| `RootView`, `MainTabs` | `QuietFeed/App/RootView.swift` | Lifecycle, routing, lock, platform overlay, five tabs | App root; owns `PlayerSession` |
| `IntentRouter` | `QuietFeed/App/AppIntents.swift` | Main-actor pending typed navigation | Intents and RootView; app must consume pending state |
| `PlayerSession` | `QuietFeed/Web/PlayerSession.swift` | Single active/cached WebModel owner, presentation, account/session cleanup | Root/Platform; do not create parallel session managers |
| `WebModel` | `QuietFeed/Web/WebModel.swift` | WKWebView, delegates, bridge, recovery, media/PiP events | `PlatformScreen`; main actor, large integration surface |
| `WebViewContainer` | `QuietFeed/Web/WebViewContainer.swift` | UIKit/AppKit representable for existing WebView | Platform presentation only |
| `BrowserSessionStateMachine` | `QuietFeed/Web/BrowserSessionEngine.swift` | Pure lifecycle generation checks and pool policy | PlayerSession/tests; no WebKit ownership |
| `PlaybackStateMachine` | `QuietFeed/Web/MediaPlaybackEngine.swift` | Generation-safe transport/presentation state | PlayerSession/tests; provider actions remain WebKit-dependent |
| `RuleStore` | `QuietFeed/Filtering/RuleStore.swift` | Loads bundled registry/rules and preference toggles | App/screens/WebModel |
| `NavigationGuard` | `QuietFeed/Filtering/NavigationGuard.swift` | Host/scheme/origin decisions | WebModel/tests |
| `FilterEngine.js` | `QuietFeed/Filtering/FilterEngine.js` | Event-coalesced DOM filtering | Injected by WebModel; selectors are provider-sensitive |
| `PlatformSetting`, `Account` | `QuietFeed/Models/Models.swift` | Enabled/favorite/order/start page and isolated accounts | SwiftData/UI/WebKit stores |
| Library models/logic | `QuietFeed/Models/SavedLibrary.swift` | History metadata, collections, memberships, smart views, dedupe | Home/library/search/widgets |
| `WatchLaterLinkValidator` | `QuietFeed/Models/WatchLater.swift` | Supported URL validation/canonical identity | Share/app save flows |
| `LauncherSnapshot` | `QuietFeed/Models/LauncherSnapshot.swift` | Typed deep links and sanitized widget snapshot publication | App/widgets; mirrored DTOs in extension |
| `ObsidianGlassSurface` | `QuietFeed/Theme/ObsidianGlass.swift` | Shared efficient glass treatment and provider accents | App UI |
| `PlatformBrandIcon` | `QuietFeed/Theme/ObsidianGlass.swift` | Central provider icon rendering | Home/control screens; some marks are drawn fallbacks |
| `HomeScreen` | `QuietFeed/Screens/HomeScreen.swift` | Home sections, favorites, search, routing | Main tab |
| `PlatformScreen` | `QuietFeed/Screens/PlatformScreen.swift` | Browser toolbar, overlays, mini-player/full-page presentation | Root overlay |
| `SavedLibraryScreen` | `QuietFeed/Screens/UniversalLibraryScreen.swift` | Universal library/search/filter/detail surfaces | Home/routes |
| `FiltersScreen` | `QuietFeed/Screens/FiltersScreen.swift` | Presets and per-platform rule controls | Main tab |
| `BlockingScreen`, `StatsScreen` | `QuietFeed/Screens/ControlCenterScreens.swift` | Local protection and analytics dashboards | Main tabs |
| `SettingsScreen` | `QuietFeed/Screens/StubScreens.swift` | Settings, accounts, cleanup, integrations | Main tab; file name is legacy |
| Widget types | `QuietFeedWidgets/*.swift` | Launcher/media/library/Lock Screen/control widgets | App Group snapshot only; no WebView |
| `ShareViewController` | `QuietFeedShare/QuietFeedShare.swift` | Validates and queues shared URLs | Share extension; no direct SwiftData access |
| `PlatformSearchSheet` | `QuietFeed/Screens/PlatformScreen.swift` | Platform search field, this platform's recent searches, and clear; routes through `PlatformSearchRoute` in the current session | Shown only where a search route is verified (YouTube, YouTube Music, Prime Video) |
| `WebModel.youTubeStyleSource` | `QuietFeed/Web/WebModel.swift` | Versioned YouTube feed styling adapter, injected for `youtube` only at document start | Feed and watch pages on `m.`/`www.youtube.com`; feed and player selectors measured in the simulator; playback controls not verified |
| `WebModel.youTubeMusicStyleSource` | `QuietFeed/Web/WebModel.swift` | Versioned YouTube Music home styling adapter, injected for `youtube_music` at document start | Home (`/`) on `music.youtube.com` only; measured selectors |
| `NowPlayingInfo`, `PlayerSession.nowPlaying` | `QuietFeed/Web/MediaPlaybackEngine.swift`, `QuietFeed/Web/PlayerSession.swift` | Ephemeral track metadata for the active page; never persisted; cleared on close or platform switch | YouTube Music only; populated from the progress path (QF-021) |
| `YouTubeMusicMiniPlayer`, `YouTubeMusicNowPlayingSheet` | `QuietFeed/Screens/PlatformScreen.swift` | Mini player above the capsule and expanded Now Playing; controls drive the existing page track actions | Shown only when `nowPlaying` exists (QF-021); previous only where the page defines it |
| `PlatformAccountSummary`, `PlatformAccountPanel` | `QuietFeed/Theme/Primitives.swift` | Account facts QuietFeed can state (local label, initial, status always unknown until verified) and the glass account panel (rows: Switch, Open in Safari, Sign Out…, Cancel) | Header avatar in `WebTopBar`; actions reuse the existing account screen and Open in Safari |
| `PlatformBrandRow`, `PlatformSwitcherSheet` | `QuietFeed/Screens/PlatformScreen.swift` | Brand row above the capsule and the platform list; selection goes through `IntentRouter.pendingPlatformID` | Hidden in immersive mode; count is an icon at accessibility sizes |
| `PlatformOverflowPanel`, `OverflowEntry` | `QuietFeed/Theme/Primitives.swift` | The platform's page-actions panel (Obsidian Glass): QuietFeed section and provider page section; replaces the system menu | Fed by `WebTopBar` entries filtered through `PlatformOverflowRules` |
| `PlatformOverflowRules` | `QuietFeed/Web/PlatformCapabilities.swift` | Which overflow items belong to which section, and which have a verified route (unverified items are never offered) | Pure; covered by `PlatformOverflowRulesTests` |
| `WebTopBar` search control | `QuietFeed/Theme/Primitives.swift` | Optional `onSearch` icon in the expanded platform header; toggles the inline search bar | Hidden when the platform has no verified route |
| `ProviderAuthStatus`, `ProviderAuthProbe` | `QuietFeed/Web/PlatformCapabilities.swift` | Read-only sign-in status from narrow page structure; resolver and host rule are pure | Checked once per main-frame load by `WebModel`; shown in the header avatar and account panel |
| `PlatformSearchBar` | `QuietFeed/Screens/PlatformScreen.swift` | Inline glass search beneath the header: field, clear, Cancel, recent searches | Replaces the former sheet; submit goes through `PlatformSearchRoute` |
| `PlatformNavigationBar` | `QuietFeed/Screens/PlatformScreen.swift` | Floating platform capsule (Home, Subscriptions/Explore, Library, Sessions); items supplied by the screen | YouTube and YouTube Music only; inset above the page |
