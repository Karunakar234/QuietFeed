# Browser

**Purpose:** Present provider websites with safe native navigation, filters, recovery, authentication persistence, and stable controls.

**Implementation:** `PlatformScreen.swift` presents one `WebModel` through `WebViewContainer.swift`. `WebModel.swift` owns WKWebView configuration/delegates, navigation, bridge/media events, temporary filter pause, recovery, and shutdown. `NavigationGuard.swift` validates schemes/hosts/origins; `RuleStore` supplies bundled rules.

**Flow:** Platform/account/session key → PlayerSession reuse/create → WebModel load → guarded navigation and versioned scripts → state events → SwiftUI overlay/history.

**Dependencies/interfaces:** `PlayerSession`, `Platform`, `Account`, `NavigationGuard`, `FilterEngine.js`, `ConnectivityMonitor`. WKWebView work remains main-actor.

**Limits:** Provider page changes can break selectors or playback. Live authentication and gestures require physical-device checks. Avoid polling, duplicate handlers, or WebView creation in views.

**Tests:** `NavigationGuardTests`, JS fixtures, browser session tests. Manually test sign-in, search, playback, back/forward, failure, filter pause.

**Latest change:** YouTube filtering no longer replaces global `JSON.parse`, `Response.json`, or `ytInitialPlayerResponse`. The broad recursive hook touched unrelated provider payloads and was removed; bounded DOM/player-state checks remain.

**Pending:** current Instruments/Web Inspector hang reproduction and provider matrix verification. Use [PLATFORM_ENHANCEMENTS](../PLATFORM_ENHANCEMENTS.md) rather than recreating provider services.
