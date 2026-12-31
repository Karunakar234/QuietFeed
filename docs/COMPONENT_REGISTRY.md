# Component Registry

Check this registry before adding a type.

| Component | Path | Responsibility / interface | Used by / limitation |
|---|---|---|---|
| `StillfeedApp` | `QuietFeed/App/StillfeedApp.swift` | Model container and environment-service composition | App entry; fatal on unrecoverable store open |
| `QuietFeedCarPlaySceneDelegate`, `QuietFeedCarPlayServices` | `QuietFeed/App/CarPlayIntegration.swift` | Audio list, local/voice search, owned remote commands and system video presentation | Existing OfflineAudioLibrary and phone PlayerSessions; video entitlement opt-in; no provider catalog or custom video UI |
| `RootView`, `MainTabs` | `QuietFeed/App/RootView.swift` | Lifecycle, routing, lock, platform overlay, six tabs (custom page host on iOS) | App root; owns `PlayerSession` |
| `IntentRouter` | `QuietFeed/App/AppIntents.swift` | Main-actor pending typed navigation | Intents and RootView; app must consume pending state |
| `PlayerSession` | `QuietFeed/Web/PlayerSession.swift` | Single active/cached WebModel owner, presentation, account/session cleanup | Root/Platform; do not create parallel session managers |
| `WebModel` | `QuietFeed/Web/WebModel.swift` | WKWebView, delegates, bridge, recovery, media/PiP events | `PlatformScreen`; main actor, large integration surface |
| `FullscreenPresentation`, `FullscreenScrollLock` | `Web/FullscreenPresentation.swift` and `Web/Scripts/FullscreenPresentation.js` | WebModel presentation signals and reversible outer scroll policy | WebViewContainer and PlatformScreen |
| `WebViewContainer` | `QuietFeed/Web/WebViewContainer.swift` | UIKit/AppKit representable for existing WebView | Platform presentation only |
| `BrowserSessionStateMachine` | `QuietFeed/Web/BrowserSessionEngine.swift` | Pure lifecycle generation checks and pool policy | PlayerSession/tests; no WebKit ownership |
| `MusicDock` | `QuietFeed/Screens/PlatformScreen.swift` | Compact music transport and progress | YouTube Music, Spotify, Pandora and Amazon Music via `PlatformPlaybackCapabilities.musicDockIDs` |
| `WebModel.playerAction` | `QuietFeed/Web/WebModel.swift` | Provider page controls and track state | Website availability varies |
| `PlaybackStateMachine` | `QuietFeed/Web/MediaPlaybackEngine.swift` | Generation-safe transport/presentation state | PlayerSession/tests; provider actions remain WebKit-dependent |
| `RuleStore` | `QuietFeed/Filtering/RuleStore.swift` | Loads bundled registry/rules and preference toggles | App/screens/WebModel |
| `NavigationGuard` | `QuietFeed/Filtering/NavigationGuard.swift` | Host/scheme/origin decisions | WebModel/tests |
| `FilterEngine.js` | `QuietFeed/Filtering/FilterEngine.js` | Event-coalesced DOM filtering with reversible banner and recommendation markers | Injected by WebModel; selectors are provider-sensitive |
| `PlatformSetting`, `Account` | `QuietFeed/Models/Models.swift` | Enabled/favorite/order/start page and isolated accounts | SwiftData/UI/WebKit stores |
| Library models/logic | `QuietFeed/Models/SavedLibrary.swift` | History metadata, collections, memberships, smart views, dedupe | Home/library/search/widgets |
| `SharedWatchLaterValidator` | `QuietFeedShared/WatchLaterHandoff.swift` | Content host registry and provider-specific identifiers | App and Share extension |
| `MediaIdentityRepair` | `QuietFeed/Models/SavedLibrary.swift` | Reconcile legacy media and membership keys | RootView startup |
| `WatchLaterLinkValidator` | `QuietFeed/Models/WatchLater.swift` | Supported URL validation/canonical identity | Share/app save flows |
| `LauncherSnapshot` | `QuietFeed/Models/LauncherSnapshot.swift` | Typed deep links and sanitized widget snapshot publication | App/widgets; mirrored DTOs in extension |
| `ObsidianGlassSurface` | `QuietFeed/Theme/ObsidianGlass.swift` | Shared efficient glass treatment and provider accents | App UI |
| `SapphireHeroScene`, `SapphireHeroQuality` | `QuietFeed/Screens/SapphireHeroScene.swift` | Live SceneKit Home hero with quality tiers and lifecycle pausing | Home hero on iOS; decorative; static `SapphireHero` fallback |
| `HolographicWaveform` | `QuietFeed/Theme/HolographicWaveform.swift` | Procedural playback-responsive ribbon motif | `MusicDock`; not audio analysis |
| `CrystalTile`, `CrystalPressStyle`, `SpatialCard` | `QuietFeed/Theme/SapphireDimensional.swift` | Drawn crystal app tiles, press response and open-book card perspective | Home My apps, Continue and Explore; no live blur
| `SapphireShieldHero`, `SapphireCheckLabelStyle`, `SapphireChart` | `QuietFeed/Theme/SapphireDimensional.swift` | Focus-state shield hero, sapphire list checks and recorded-usage chart fill | Blocking and Stats; hero animates only while active
| `CrystalEdge` (`crystalEdge`), `CrystalSymbol` | `QuietFeed/Theme/SapphireDimensional.swift` | Static spectral edge for row artwork; symbol on a crystal tile | Search thumbnails; Library shortcuts and `GlassEmptyState`
| `PlatformBrandIcon` | `QuietFeed/Theme/ObsidianGlass.swift` | Central provider icon rendering | Home/control screens; some marks are drawn fallbacks |
| `HomeScreen` | `QuietFeed/Screens/HomeScreen.swift` | Home sections, favorites, search, routing | Main tab |
| `WebModel.startPictureInPicture` | `QuietFeed/Web/WebModel.swift` | Request-scoped system presentation, inline return and background close | Supported video services and eligible YouTube Music videos |
| `PlatformPageCheck` | `QuietFeed/Web/PlaybackDiagnostics.swift` | Transient results from WebModel.checkCurrentPage | Platform Health only. No persistence or export. |
| `WebModel.checkMiniVideo` | `QuietFeed/Web/WebModel.swift` | Validates the minimized video before playback commands and foreground recovery | PlatformScreen monitors only while minimized and active |
| `PlatformScreen` | `QuietFeed/Screens/PlatformScreen.swift` | Browser toolbar, overlays, mini-player/full-page presentation | Root overlay |
| `SavedLibraryScreen` | `QuietFeed/Screens/UniversalLibraryScreen.swift` | Universal library/search/filter/detail surfaces | Home/routes |
| `FiltersScreen` | `QuietFeed/Screens/FiltersScreen.swift` | Presets and per-platform rule controls | Main tab |
| `BlockingScreen`, `StatsScreen` | `QuietFeed/Screens/ControlCenterScreens.swift` | Local protection and analytics dashboards | Main tabs |
| `SettingsScreen` | `QuietFeed/Screens/SettingsScreens.swift` | Settings, accounts, cleanup, integrations | Main tab; file name is legacy |
| Widget types | `QuietFeedWidgets/*.swift` | Launcher/media/library/Lock Screen/control widgets | App Group snapshot only; no WebView |
| `ShareViewController` | `QuietFeedShare/QuietFeedShare.swift` | Validates and queues shared URLs | Share extension; no direct SwiftData access |
| `WebModel.youTubeStyleSource` | `QuietFeed/Web/WebModel.swift` | Versioned YouTube skin (v5): maps YouTube theme variables to `--qf-*` tokens and restyles original components; visual only | All `m.`/`www.youtube.com` pages except sign-in, account, and consent; see `modules/PLATFORM_SKIN.md` |
| `WebModel.youTubeMusicStyleSource` | `QuietFeed/Web/WebModel.swift` | Versioned YouTube Music skin (v4), including the provider mini player surface; visual only | All `music.youtube.com` pages |
| `WebTopBar` + `PlatformHeaderStyle`, `ProviderHeaderControl`, `ProviderHeaderButtons` | `QuietFeed/Theme/Primitives.swift`, `QuietFeed/Web/PlatformCapabilities.swift`, `WebModel.pressProviderHeaderControl` | One integrated header for every platform. Per-platform controls: logo only, inline Search, provider profile, and stable-identity live provider controls. Page Actions lives in the logo/name menu | YouTube/YouTube Music use captured hidden-bar controls; Reddit adds hamburger/Search; Instagram adds account chevron/Create/Activity. A provider website row is hidden only after its replacement set is detected |
| `UnifiedFooter`, `UnifiedFooterItem`, `UnifiedFooterMetrics`, `UnifiedFooterStyle` | `QuietFeed/Theme/UnifiedFooter*.swift` | The only QuietFeed footer renderer, item model, geometry policy, Sapphire surface and placement mechanism for Home, native tabs and every provider | Provider destinations remain in `PlatformTabs`; providers without verified destinations automatically receive Home, Search, Save and Filters |
| `PlatformTabs` | `QuietFeed/Web/PlatformCapabilities.swift`, `QuietFeed/Screens/PlatformScreen.swift` | Provider route and selected-state policy for the shared `UnifiedFooter` | Pure rules covered by `PlatformTabsTests`; provider-owned navigation is hidden only after its replacement is verified |
| `ObsidianGlassPalette`, `ObsidianGlassWeb`, `WebModel.obsidianTokensSource` | `QuietFeed/Theme/ObsidianGlass.swift`, `QuietFeed/Web/WebModel.swift` | One palette for SwiftUI colours and the web `--qf-*` tokens; tokens injected once per document | YouTube and YouTube Music; Reduce Transparency and Increase Contrast read at page load |
| `NowPlayingInfo`, `PlayerSession.nowPlaying` | `QuietFeed/Web/MediaPlaybackEngine.swift`, `QuietFeed/Web/PlayerSession.swift` | Ephemeral track metadata for the active page; never persisted; cleared on close or platform switch | YouTube Music only; populated from the progress path (QF-021) |
| `PlatformAccountSummary`, `PlatformAccountPanel` | `QuietFeed/Theme/Primitives.swift` | Account facts QuietFeed can state (local label, initial, status always unknown until verified) and the glass account panel (rows: Switch, Open in Safari, Sign Out…, Cancel) | Header avatar in `WebTopBar`; actions reuse the existing account screen and Open in Safari |
| `PlatformBrandRow`, `PlatformSwitcherSheet` | `QuietFeed/Screens/PlatformScreen.swift` | Brand row above the capsule and the platform list; selection goes through `IntentRouter.pendingPlatformID` | Hidden in immersive mode; count is an icon at accessibility sizes |
| `PlatformOverflowPanel`, `OverflowEntry` | `QuietFeed/Theme/Primitives.swift` | The platform's page-actions panel (Obsidian Glass): QuietFeed section and provider page section; replaces the system menu | Fed by `WebTopBar` entries filtered through `PlatformOverflowRules` |
| `PlatformOverflowRules` | `QuietFeed/Web/PlatformCapabilities.swift` | Which overflow items belong to which section, and which have a verified route (unverified items are never offered) | Pure; covered by `PlatformOverflowRulesTests` |
| `WebTopBar` search control | `QuietFeed/Theme/Primitives.swift` | `onSearch` toggles the inline search bar; shown in the capsule when `showsInlineSearch`, otherwise in page actions | Website field handoff when no enabled URL route exists |
| `ProviderAuthStatus`, `ProviderAuthProbe` | `QuietFeed/Web/PlatformCapabilities.swift` | Read-only sign-in status from narrow page structure; resolver and host rule are pure | Checked once per main-frame load by `WebModel`; shown in the header avatar and account panel |
| `WebModel.SiteShortcut` | `QuietFeed/Web/WebModel.swift` | Finds supported page controls and headings on demand | PlatformScreen validates the session. The bridge rechecks the element and location before each action. |
| `PlatformSearchBar` | `QuietFeed/Screens/PlatformScreen.swift` | Account-scoped recents and cancellable website search | Standard routes plus opt-in candidates |
| `LibraryShelfScreen` | `QuietFeed/Screens/UniversalLibraryScreen.swift` | Favorites, resume and manual playlists | Uses saved collections |
| `PlaybackSleepTimerSection` | `QuietFeed/Theme/ObsidianGlass.swift` | Shared timer controls | PlayerSession owns the timer |
| `FacebookReels`, `Scripts/FacebookReels.js` | `QuietFeed/Web/PlatformCapabilities.swift`, `QuietFeed/Web/Scripts/FacebookReels.js` | Reel-page detection, validated state-only reports, Facebook Reels playback coordinator (one playing reel, sheet position, confirmed double-tap Like, Retry) | `WebModel.facebookReels` / `retryFacebookReel`, `PlatformScreen` Reels header mode and `FacebookReelNotice`; Facebook's player and controls stay the provider's; device validation pending |
| `PlayerStateMachine`, `RotationPolicy`, `GestureCoordinator`, `PlayerEngine` | `QuietFeed/Web/PlayerPresentation.swift` | Pure player modes, rotation and gesture rules; engine protocol with capability flags | FullscreenPlayerCoordinator/tests; no WebKit ownership |
| `OrientationManager` | `QuietFeed/Web/OrientationManager.swift` | The only interface-orientation owner (app delegate mask, geometry requests) | iPhone only; iPad never forced |
| `DailymotionCatalogClient`, `DailymotionRequest`, `DailymotionRetryPolicy`, `DailymotionCircuitBreaker` | `QuietFeed/Web/DailymotionCatalog.swift` | Public Data API lists (trending, category, search, related, creator, playlists) with validated requests, deduplicated paging, backoff, Retry-After, breaker and cancellation | `DailymotionHomeFeed` via `.shared`; no credentials; playlist search needs sign-in and is not offered |
| `DailymotionHomeFeed`, `DailymotionSearchFeed`, `DailymotionHomeScreen` | `QuietFeed/Screens/DailymotionHome.swift` | Native Dailymotion Discover sheet: trending carousel, category rows with paging, Continue Watching, debounced native search with account-scoped recents (`PlatformSearchHistory`); opens videos in the existing web session | `PlatformScreen` (Page Actions → Discover, once automatically at the start page) |
| `FullscreenPlayerCoordinator`, `InWindowVideoEngine`, `FullscreenGestureBridge`, `FullscreenPlayerEvents` | `QuietFeed/Web/FullscreenPlayerCoordinator.swift` | iPhone YouTube shape-aware full screen, auto-rotation, swipe exit, pinch fit/fill | PlatformScreen; YouTube's in-page controls remain the player UI |
