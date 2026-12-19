# Mini Player

**Purpose:** Keep eligible active video visible inside QuietFeed while navigating, using the same playback session.

**Implementation:** `PlayerSession.isMinimized` and `webViewPresentation` drive `PlatformScreen` layout. `WebModel` applies/removes video-only styling. `MiniPlayerLayout` clamps sizes/positions; expand and close remain accessible.

**Flow:** eligibility check → `PlayerSession.minimize` → same WebView moves to floating presentation → tap/VoiceOver expand → styling cleared → full page restored.

**Dependencies/interfaces:** `PlayerSession.minimize/expand/close`, `PlatformScreen`, playback state machine, safe-area/tab-bar geometry.

**Limits:** no eligible media means full page stays open. Outside-app playback is native PiP only. Physical-device drag, rotation, foreground/PiP return remain UNVERIFIED.

**Tests:** mini-player expand/reopen/ineligible/foreground tests in `PlaybackReliabilityTests` (PlayerSessionRecoveryTests); geometry tests in `MediaPlaybackEngineTests`.

**Pending:** adaptive iPad placement and physical-device continuity.

## QF-GLOBAL-SKIPPER-016 — mini-player hit areas, covered tab bar, Platforms Done (2026-12-10)

QF-UI-020: mini-player Play/Pause, Expand and Close had 44 pt frames but no content shape, so only the glyph was tappable and near misses fell through to the reveal-controls layer; they now hit-test the full 44 pt square. The platform header's Back/Close already had 44 pt content shapes (the audit's small frames were the glyphs). QF-UI-021: `MainTabs` is hidden from accessibility while a full-screen platform covers it; the mini-player keeps the tabs accessible. QF-UI-022: the Platforms sheet's Done button moved from the end of the list to the toolbar. Build passed; native suite 250/251 (1 skipped live YouTube probe). Runtime hit testing and VoiceOver behavior not re-checked in the simulator.


## QF-139 — Mini-player ownership during media reloads (2026-12-18)

A reused video element may load a different episode under the same source URL. The selected video gets pin-scoped loadstart and emptied listeners. Its pin stays invalidated until mini-player mode is cleared or explicitly established again; other videos cannot invalidate it. The existing mini status check rejects stale transport (including pending play completions), and PiP and background resume reject the invalidated pin. Listener ownership ends when mini mode is cleared or a new pin is established. Four new fixture regressions pass; actual ZEE5 and Apple TV WebKit timing remains unverified.
