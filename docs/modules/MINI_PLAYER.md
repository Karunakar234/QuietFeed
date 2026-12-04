# Mini Player

**Purpose:** Keep eligible active video visible inside QuietFeed while navigating, using the same playback session.

**Implementation:** `PlayerSession.isMinimized` and `webViewPresentation` drive `PlatformScreen` layout. `WebModel` applies/removes video-only styling. `MiniPlayerLayout` clamps sizes/positions; expand and close remain accessible.

**Flow:** eligibility check → `PlayerSession.minimize` → same WebView moves to floating presentation → tap/VoiceOver expand → styling cleared → full page restored.

**Dependencies/interfaces:** `PlayerSession.minimize/expand/close`, `PlatformScreen`, playback state machine, safe-area/tab-bar geometry.

**Limits:** no eligible media means full page stays open. Outside-app playback is native PiP only. Physical-device drag, rotation, foreground/PiP return remain UNVERIFIED.

**Tests:** mini-player expand/reopen/ineligible/foreground tests in `ReliabilityAndPrivacyTests`; geometry tests in `MediaPlaybackEngineTests`.

**Pending:** adaptive iPad placement and physical-device continuity.
