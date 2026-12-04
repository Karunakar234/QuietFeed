# Adaptive Layout

**Purpose:** Keep QuietFeed usable on iPhone, iPad, configured Mac/vision variants, rotation, keyboard, Dynamic Type, and resizable windows.

**Current implementation:** system SwiftUI layout, safe-area inset floating tab bar, lazy stacks/grids, Dynamic Type roles, and platform-specific WebView representables exist. `Layout` defines readable content and floating-bar widths. The tab bar is centered and width-bounded on regular-width windows; the library uses a centered maximum content width and an adaptive quick-access grid. Mini-player geometry derives from the live container and can shrink and center safely in constrained windows without replacing the active WebView.

**Important files:** `RootView.swift`, all major screens, `PlatformScreen.swift`, `HomeCards.swift`, `Theme.swift`, `WebViewContainer.swift`.

**Flow/dependencies:** geometry/safe areas/size classes → screen layout → mini-player and floating controls. Active WebView identity must not change during resizing.

**Known limits:** build and pure geometry coverage are verified, but portrait, landscape, Split View/live-resize, keyboard, and accessibility-size visual checks remain pending on an iPad simulator or device. Do not claim physical-device readiness from target settings alone.

**Testing:** portrait/landscape, compact/regular and live resize, keyboard, split views, accessibility sizes, mini-player/tab/safe-area overlap.

**Pending:** complete the recorded simulator/device matrix during release verification; Phase 10 performance profiling is the next implementation task.
