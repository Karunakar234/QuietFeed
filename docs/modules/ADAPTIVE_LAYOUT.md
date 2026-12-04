# Adaptive Layout

**Purpose:** Keep QuietFeed usable on iPhone, iPad, configured Mac/vision variants, rotation, keyboard, Dynamic Type, and resizable windows.

**Current implementation:** system SwiftUI layout, safe-area inset floating tab bar, lazy stacks/grids, Dynamic Type roles, and platform-specific WebView representables exist. `Layout` defines readable width/tap/bar tokens. The project targets iPhone/iPad and configured desktop/spatial platforms.

**Important files:** `RootView.swift`, all major screens, `PlatformScreen.swift`, `HomeCards.swift`, `Theme.swift`, `WebViewContainer.swift`.

**Flow/dependencies:** geometry/safe areas/size classes → screen layout → mini-player and floating controls. Active WebView identity must not change during resizing.

**Known limits:** a systematic iPad/resizable audit is not recorded; hard-coded media widths and overlay placement may need correction. Do not claim foldable/iPad readiness from target settings alone.

**Testing:** portrait/landscape, compact/regular and live resize, keyboard, split views, accessibility sizes, mini-player/tab/safe-area overlap.

**Pending:** QF-ADAPT-001 is the next task.
