# Adaptive Layout

## Compact music controls (2026-12-29)

Compact music docks use five buttons at 220 pt or wider. From 132 to 219 pt, hold Play/Pause or use accessibility actions to skip. Below 132 pt, open Music controls. Only supported skips are offered in menus.

The floating video reserves the sidebar on the physical left in LTR and right in RTL. Drag snapping uses the midpoint between the two inset edges. Footer clearance follows the same vertical size class and Dynamic Type as UnifiedFooter, including wide regular-height windows.

**Purpose:** Keep QuietFeed usable on iPhone, iPad, configured Mac/vision variants, rotation, keyboard, Dynamic Type, and resizable windows.

**Current implementation:** system SwiftUI layout, safe-area inset floating tab bar, lazy stacks/grids, Dynamic Type roles, and platform-specific WebView representables exist. `Layout` defines readable content and floating-bar widths. The tab bar is centered and width-bounded on regular-width windows; the library uses a centered maximum content width and an adaptive quick-access grid. Mini-player geometry derives from the live container and can shrink and center safely in constrained windows without replacing the active WebView.

**Important files:** `RootView.swift`, all major screens, `PlatformScreen.swift`, `HomeCards.swift`, `Theme.swift`, `WebViewContainer.swift`.

**Flow/dependencies:** geometry/safe areas/size classes → screen layout → mini-player and floating controls. Active WebView identity must not change during resizing.

**Known limits:** build and pure geometry coverage are verified, but portrait, landscape, Split View/live-resize, keyboard, and accessibility-size visual checks remain pending on an iPad simulator or device. Do not claim physical-device readiness from target settings alone.

**Testing:** portrait/landscape, compact/regular and live resize, keyboard, split views, accessibility sizes, mini-player/tab/safe-area overlap.

**Pending:** complete the recorded simulator/device matrix during release verification; Phase 10 performance profiling is the next implementation task.

## QF-GLOBAL-SKIPPER-017 — simulator re-check of recent UI fixes (2026-12-10)

Owner-approved iPad Air 11-inch (M4) simulator runs, signed out. PASS: Platforms sheet toolbar Done is visible without scrolling and closes the sheet; mini-player Close closes on the first tap 12 pt off the glyph when reveal and tap are chained (an earlier failure came from the 3 s auto-hide expiring between slow automation steps). UNRESOLVED: under a full-screen platform page the tab-bar buttons and Home content still appear in the automation hierarchy, even after moving `accessibilityHidden` onto each tab page and the floating bar inside `MainTabs` (`isCovered`); the hierarchy may include elements VoiceOver skips, so this needs Accessibility Inspector or VoiceOver. SKIPPED: keyboard checks; no on-screen keyboard appeared even after setting the global Simulator `ConnectHardwareKeyboard` to false and relaunching (setting restored to unset afterwards). Native suite 250/251 (1 skipped live YouTube probe).

## QF-GLOBAL-SKIPPER-015 — iPad runtime layout audit (QF-003, 2026-12-10)

Owner-approved iPad Air 11-inch (M4) simulator run (iOS 27.2), signed out, portrait and landscape. Found the floating tab bar covering content and search results: tab content never received the bar's inset (only Home padded itself by 88 pt). Fixed: shared `Layout.floatingTabBarClearance` (88 pt) used by Home, Filters, `GlassScreen` (Blocking, Stats and other glass screens) and the Settings form. Re-run in landscape: every tab now ends 22–44 pt above the bar; Stats "Export usage as CSV" was fully hidden and is now tappable. Also: the tab bar steps aside while the software keyboard is shown (landscape search results were under bar + keyboard), and opening a platform from Home dismisses the search keyboard. Those two keyboard changes are unverified: the simulator used a hardware keyboard, so no software keyboard appeared. Native suite 250/251 (1 skipped live YouTube probe). Findings not fixed are listed in KNOWN_ISSUES (QF-UI-020..024).

## QF-GLOBAL-SKIPPER-011 — adaptive layout static audit (QF-003, 2026-12-10)

Source audit for resizable windows: no `UIScreen.main`, idiom, orientation or key-window layout decisions on iOS (one macOS-only `NSApplication.keyWindow`). Content screens cap at 720 pt; tab and Prime strips use size classes. Fixed: the Home Watch Later card was a fixed 350×92 pt, wider than a 320 pt window and clipped under large Dynamic Type; it now takes `min(350, 88%)` of the carousel width and a 92 pt minimum height, stacks the thumbnail above the title (up to 4 lines) at accessibility sizes, and caps the duration badge at xLarge. Continue Watching (232 pt) and library cards (≤ 210 pt) fit all supported widths. Validated 2026-12-10 (QF-GLOBAL-SKIPPER-012): build passed; new `#Preview` rendered at 320 pt width at default size and AX3 — card fits with the next card peeking, title readable when stacked. No simulator UI run. Keyboard avoidance, landscape and split-width runtime checks remain.

## Provider pages in landscape (2026-12-28)

`PlatformScreen` ignores the horizontal safe area while expanded and not minimized (`.all` with floating chrome, `[.bottom, .horizontal]` otherwise). The web view spans the screen, and the page's own safe-area padding keeps content off the Dynamic Island. The centred header (ProviderChromeLayout) and `UnifiedFooter` (max 640 pt) are unchanged. The mini-player still lays out inside the safe area. iPhone 18 Pro simulator: YouTube feed and Instagram are 874 pt wide in both landscape orientations with no side strips, and portrait is unchanged. YouTube watch page in landscape (`PlatformTabs.isYouTubeWatchPage`): no footer, and the web view is narrowed to `youTubeLandscapeWatchWidth` (16:9 of the height below the header, minus 24 pt on playlists so the player ends where YouTube's fixed Next bar starts). The skin still never resizes YouTube's player (youtube-style-adapter test). On a landscape playlist, `WebModel.collapseYouTubePlaylistPanel` runs `Scripts/YouTubePlaylistPanel.js` once per URL. It presses YouTube's own "Hide playlist videos" button if the panel opened expanded, and leaves it alone if already collapsed, so a panel the person reopens stays open. Back (`LandscapeWatchBackButton`) is centred in the free side area below the header, and the side areas use `ObsidianGlass.background`. Simulator: for a Mix and a single video, the seek bar and full-screen button are on screen. On a Mix the panel was collapsed without a tap, and a reopened panel stayed open. Back returns to the previous page with the footer. Full screen and portrait are unchanged. YouTube's Next bar is translucent, so page text scrolled beneath it shows faintly, as in portrait.

## Shared music row regression coverage (2026-12-28)

Added MediaPlaybackEngineTests cases for six 44 pt footer targets and the music-dock gap at 640–852 pt widths in both layout directions, plus narrow-window, keyboard and accessibility fallbacks. These native tests are not executed on the Linux host. Source review found the existing SapphireViewport already rejects widths below 640 pt and accessibility sizes; no speculative layout rewrite was made. YouTubePlaylistPanel now binds its delayed request to the initial URL so it cannot collapse another watch page or playlist after navigation.
