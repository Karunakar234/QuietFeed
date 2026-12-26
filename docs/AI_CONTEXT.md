# AI Context

QuietFeed is a SwiftUI/SwiftData personal media hub. It embeds permitted provider websites through WKWebView, applies bundled local content filters, and stores app-owned favorites, accounts, Watch Later, collections, and playback history.

- **Targets:** iOS/iPadOS plus configured macOS/visionOS variants; project deployment is currently iOS 27.2. Widgets and Share Extension are separate targets.
- **Entry:** `QuietFeed/App/StillfeedApp.swift` creates the SwiftData container and environment services. `RootView.swift` handles onboarding, typed routes, app lock, tabs, and one `PlayerSession`.
- **Architecture:** Observation-based environment stores; SwiftData models; one main-actor `PlayerSession` owning a bounded WebView/session pool; `WebModel` owns one WKWebView and bridge lifecycle.
- **Navigation:** six tabs (Home, Filters, Blocking, Stats, Library, Settings), typed `QuietFeedDeepLink`, App Intents, widgets, quick actions, and Share inbox.
- **Storage:** SwiftData for user data; UserDefaults for small preferences/recovery state; UUID-backed WebKit stores per account; App Group for sanitized widget/share payloads.
- **Playback:** WebKit media coordinated by `PlayerSession`, `PlaybackStateMachine`, progress/history, mini-player, and provider-dependent PiP.
- **Appearance:** Sapphire glass using the shared ObsidianGlass API, pearl surfaces, blue accents, Dynamic Type and accessibility adaptations.
- **Constraints:** preserve sessions/data; public APIs only; no DRM or auth bypass (ad removal on YouTube and YouTube Music is an owner decision, 2026-12-06, QF-024; see modules/AD_HANDLING.md); no invented metadata or measurements.

Current phase: native integrations are implemented; adaptive-layout, profiling, security verification, and physical-device coverage remain.

Latest verified source commit at context creation: `bb3b0fd`. Latest verified build: Xcode build passed 2026-12-04; two launch UI smoke tests passed at `d4b2452`.

Read next: [PROJECT_STATE](PROJECT_STATE.md), [NEXT_TASK](NEXT_TASK.md), [FILE_INDEX](FILE_INDEX.md), and the relevant [module](modules/).
