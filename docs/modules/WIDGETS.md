# Widgets

**Purpose:** Provide favorite/recent platform launchers, Continue Watching, library shortcuts, Lock Screen widgets, Live Activity, and supported Control Center controls.

**Implementation:** widget declarations are in `QuietFeedWidgets/LauncherWidgets.swift`, `InteractiveWidgets.swift`, `QuietFeedWidgets.swift`, `FocusLiveActivity.swift`, and `ControlCenterWidget.swift`. Shared DTO/rendering live in `LauncherShared.swift`; app-side publisher/router live in `Models/LauncherSnapshot.swift`.

**Flow:** SwiftData/preferences → privacy-filtered versioned snapshot in App Group → lightweight timeline → typed quietfeed deep link/App Intent → RootView route → existing PlayerSession.

**Dependencies/interfaces:** App Group `FocusSurfaces.appGroup`, WidgetCenter reloads, platform registry, typed routes.

**Limits:** no WebView or live playback in extensions; progress is last saved, refresh is budgeted. Focus widgets still exist from earlier work although new productivity widgets are out of current scope.

**Tests:** `WidgetSystemTests` serialization, routes, defaults, progress. Physical add/edit/tint/offline/deep-link checks remain UNVERIFIED.

**Pending:** device validation and extension memory/timeline profiling.
