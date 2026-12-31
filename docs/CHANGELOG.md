# Development Changelog

## Resume label matches the video it opens (2026-12-31)

`PlaybackStatus.js` no longer saves the previous YouTube video's title or artwork under the next video when YouTube changes the URL before updating those details. Each field is withheld until the page replaces it, then sent normally. This is the likely cause of Home's Resume showing one title and opening another (Simulator observation, 2026-12-30). Also aligned the stale `native-ownership` assertion with the bounded queue window from `1f96a14`.

## Dailymotion ad blocking verified in a WebView (2026-12-31)

Verified in a windowed WebView on three videos: the blocks remove Dailymotion pre-rolls, content still plays, seeking works and no mid-roll appeared.

## Dailymotion ad servers blocked (2026-12-31)

On owner request ("still ads are coming"), added `provider_network_blocks` to rules.json (`ProviderNetworkBlock` in `RuleSet`). `AdBlocker` emits these blocks with `if-top-url` set to the provider's own allowed hosts. For Dailymotion it now blocks `dmxleo.dailymotion.com` (its ad server) and `imasdk.googleapis.com` (Google IMA), but only on Dailymotion pages, so other providers keep IMA. Validation now also covers scoped blocks.

## Portrait and landscape fullscreen alignment (2026-12-31)

Adjusted YouTube fullscreen margins, action sizes, title width and timeline spacing from portrait and landscape references. Added queue autoplay and supported AirPlay controls. Hide the fullscreen recommendation strip.

## Dailymotion playback bridge (2026-12-31)

Added `DailymotionPlayer.js`, installed by `WebModel` for Dailymotion. It maps SDK events to `playbackStatus` (playing, paused, ended, error, throttled progress) and suppresses ad time. It attaches to players created later, including while the page is hidden. Added `Tests/js/dailymotion-player.test.js` (7 tests).

## Dailymotion PiP claim withdrawn (2026-12-31)

Removed Dailymotion from the QuietFeed PiP providers: its video plays in a cross-origin player frame. Updated the parity grid (153 IVP, 1 M) and the capability tests.

## Dailymotion Discover keeps its rows (2026-12-31)

Added `DailymotionHomeFeed.loadedAt`, `freshness` (600 s) and `needsReload(at:)`. `DailymotionHomeScreen` now takes the feed from `PlatformScreen`. Added 2 tests.

## Dailymotion Simulator fixes (2026-12-31)

`DailymotionHomeScreen.formattedDuration` (h:mm:ss from an hour). The search row's artwork sits in a fixed 16:9 box, and `DailymotionArtwork` lays its image out in an overlay with hit testing off. `SearchThumbnail` cache raised to 160 images / 48 MB.

## Up Next and fullscreen scrubbing (2026-12-31)

Cancel YouTube Up Next at the start of a fullscreen timeline drag and guard against a completion arriving mid-drag.

## Cancel Up Next when playback changes (2026-12-31)

Cancel an old Up Next countdown on playback intent before the next video finishes buffering. Match cancellation to its original token.

## Queue stalls and watch navigation (2026-12-31)

Stop duplicate or stalled playback events from prolonging a queue wait. Cancel stale countdowns and fullscreen returns across same-document video changes.

## Queue fullscreen timing during pre-roll (2026-12-31)

Keep the one-shot queue fullscreen return available through active marked YouTube pre-rolls. Preserve the normal 15-second timeout and cap the total wait at 90 seconds.

## Confirm queue playback before fullscreen return (2026-12-31)

Keep progress and preview events from consuming the fullscreen return attempt. Reject queue completion for a reloaded or replaced source until playback is confirmed.

## Fullscreen queue cancellation (2026-12-31)

Prevent delayed queue requests from reopening fullscreen after manual exit, PiP or a page change. Cancel pending queue actions during system audio interruptions.

## YouTube comment availability (2026-12-31)

Show an unavailable message for disabled comments and prevent taps on busy, replaced or stale comment controls.

## Load YouTube comments in the panel (2026-12-31)

Added in-panel YouTube comment loading. Ignore preview rows and empty placeholders when deciding whether a thread is open.

## Dailymotion native search (2026-12-30)

Added `DailymotionSearchFeed` and a search panel in `DailymotionHomeScreen`. `PlatformSearchHistory.isStorable` accepts Dailymotion queries the native catalog accepts. The website's candidate search still never records. Added 7 tests.

## Dailymotion native home (2026-12-30)

Added `Screens/DailymotionHome.swift` (`DailymotionHomeFeed` and `DailymotionHomeScreen`), a Discover entry and sheet in `PlatformScreen`, and `DailymotionCatalogClient.shared`. `SearchThumbnail` gains an optional `maxPixelSize`, which is part of its cache key. Added 6 tests.

## Dailymotion catalog client (2026-12-30)

Added `Web/DailymotionCatalog.swift`, a native Data API client for Dailymotion. It uses validated request building, lossy page decoding, thumbnails limited to dmcdn.net, retry and backoff, a circuit breaker and cancellation. Added 10 Swift tests.

## iPhone fullscreen queue (2026-12-30)

Added fullscreen queue countdown support, presentation ownership checks and a one-time fullscreen return for the next playing YouTube watch page.

## YouTube search and queue reliability (2026-12-30)

Fixed empty filtered results and stalled queue completion caused by hidden YouTube sheets. Added regression tests for hidden, visible and reopened sheets.

## Dailymotion provider registration (2026-12-30)

Added Dailymotion to the provider registry with banner, recommendation and app-prompt filters. Also added a `/search/<query>/videos` candidate route, video-ID keys for share and Watch Later, a `dmcdn.net` thumbnail allowlist, PiP and mini-player capability entries, and a brand mark.

## Fullscreen caption clearance (2026-12-30)

Lift overlapping YouTube caption windows while controls show and release them on fade, replacement or exit. Added regression coverage for seeking after rotation with the picture zoomed.

## Fullscreen control insets (2026-12-30)

Inset the containing block for absolutely positioned YouTube controls so they respect the fullscreen header and footer space.

## Portrait fullscreen header and footer (2026-12-30)

Lowered the portrait YouTube header, removed the duplicate time and chapter overlay and placed the dark action capsule below the red seek bar. Share is in More in portrait.

## Comments leaves full screen (2026-12-30)

The fullscreen action bar's Comments button now leaves full screen first, the way Save does, and opens the comments panel once the inline watch page is back. Over full screen the panel's "Show comments on YouTube" was disabled. Save and Comments share `FullscreenPlayerCoordinator.leaveFullscreen(then:)`, and the panel only opens if the page is still the same video.

## 16:9 fullscreen zoom (2026-12-30)

Landscape full screen now opens on the whole picture in its own shape (16:9 for most videos) with black bars at the sides, instead of filling the screen. Pinch zoom stays inside that box: the video element is clipped to the picture's 1× frame, so the visible shape never changes, the bars stay black and panning stops at the frame's edges. Fill remains a choice in the Playback panel under a new preference key, so a Fill saved by the old pinch gesture no longer overrides the default.

## Comments search and panel close button (2026-12-30)

The comments sheet's search field is pinned under its title, so in landscape it no longer covers the loading and notice rows. The fullscreen Playback panel stays an accessibility container, so VoiceOver now reaches its "Playback" title and Close button, which has the identifier `fullscreen-tools-close`.

## Continuous fullscreen zoom (2026-12-30)

Phase 3 of the reference-style fullscreen. Pinch now zooms the YouTube picture continuously from 1× to 8× around the midpoint between the fingers, and keeps the zoom on release. While zoomed, one finger pans, and the picture never shows empty space past its edges. A percentage appears briefly. Reset Zoom sits at the top of the ••• panel. Only the video element is transformed, and the page re-applies the zoom whenever YouTube rewrites the element's style. The zoom resets on exit, on a new picture and on rotation.

## Fullscreen action bar (2026-12-30)

Phase 2 of the reference-style fullscreen. A floating translucent action bar now holds Like, Dislike, Comments, Save, Share and •••. Like, Dislike and Save press YouTube's own fullscreen action row and appear only on a signed-in YouTube page. Comments opens QuietFeed's discussion panel, and Share opens the system share sheet with the clean watch link.

## YouTube-style fullscreen header (2026-12-30)

Phase 1 of the reference-style fullscreen. The header is now a plain bold title with the channel underneath, centred on YouTube's top row, with no capsule. The separate back, lock, adjustment and rotate buttons are gone. A translucent ••• capsule above the timeline opens the Playback panel, which now starts with Lock Screen and Rotate. The channel falls back to the page's media session when the owner row is absent.

## Screen-reader-only controls ignored in fullscreen layout (2026-12-30)

The page no longer measures YouTube's hidden 12 pt accessibility button, which had pulled the top-row edge and margin to zero. In the Simulator, QuietFeed's landscape row now sits in YouTube's top row with a 12 pt rotate gap and a shared 30 pt margin.

## Rotate gap and shared margin in fullscreen (2026-12-30)

In landscape, the rotate button now keeps a 12 pt gap before YouTube's autoplay, CC and settings row instead of sitting at a fixed 172 pt. QuietFeed's rows use YouTube's left margin instead of a fixed 48 pt.

## Landscape fullscreen controls (2026-12-30)

Removed the duplicate landscape clock and aligned QuietFeed controls with the provider where space permits. Kept the remaining-time toggle in the playback panel and portrait overlay.

## Shared autoplay deadline (2026-12-30)

Unified fullscreen autoplay deadlines across source and element replacement. Empty placeholders no longer cancel or extend the deadline. Added seven regression cases.

## Reused fullscreen video elements (2026-12-30)

Isolated active playback from background media resets, guarded transport while the video has no source and added cleanup for an abandoned video element. Added 12 tests.

## Bounded autoplay recovery (2026-12-30)

Bounded autoplay recovery when multiple videos remain. Allowed explicitly busy players more time and kept duplicate fullscreen notifications from restarting or disabling the timers.

## Fullscreen autoplay recovery (2026-12-30)

Rebound fullscreen sizing and controls during autoplay, released stale gestures and restored the feed after player removal. Added nine regression cases.

## Fullscreen panel lifetime (2026-12-30)

Prevented stale fullscreen seek and track actions after reload or changes in media availability. History traversal also resets delayed gestures, speed holds and Undo Seek.

## Fullscreen playback changes during gestures (2026-12-30)

Preserved fractional horizontal seek adjustments and prevented stale fullscreen requests from overriding newer playback actions. Added 15 regression cases.

## Fullscreen seek and hold recovery (2026-12-30)

Restricted Undo Seek to the active jump and fixed temporary speed restoration after lost pointer capture. Closed simulated windows after each test so the focused suites exit normally.

## Local movies and compatible web player gestures (2026-12-30)

Added Library movie inspection with delayed, cancellable previews, capability-based frame stepping and file access cleanup. Added opt-in gestures for other exposed web videos and validated YouTube chapter, caption and audio choices against the active media.

## Fullscreen playback tools (2026-12-30)

Guard native gestures during provider interactions, add iPhone YouTube playback settings and precision seeking, and extend fullscreen regression coverage.

## YouTube comments and sharing (2026-12-30)

Added local search across rendered YouTube comments, guarded timestamp jumps, author channel navigation and video links containing only the video ID and optional time.

## Player feature triage (2026-12-30)

Recorded the sleep timer audio fade as not possible (iOS page media volume is read-only). Deferred speed per channel until the watch page's channel reader is verified on a live page. No code changes.

## YouTube full screen undo seek and screen lock (2026-12-30)

InWindowFullscreen.js reports jumps of more than 60 s (times only) and adds `undoSeek`, which does not report itself. FullscreenPlayerCoordinator holds the undo target and lock state. FullscreenInfoOverlay adds Lock and Undo Seek; FullscreenLockOverlay holds touches until Tap to Unlock.

## YouTube full screen labels (2026-12-30)

Added `FullscreenInfo` and `FullscreenInfoOverlay` (`Web/FullscreenPlayerCoordinator.swift`) plus `info()` in InWindowFullscreen.js. Phase 4 was decided as native extras only; YouTube's controls are not replaced.

## Shape-aware YouTube full screen (2026-12-30)

Added PlayerStateMachine, RotationPolicy, GestureCoordinator and PlayerEngine (`Web/PlayerPresentation.swift`), OrientationManager as the only orientation owner, and FullscreenPlayerCoordinator with the in-window engine and gesture bridge. InWindowFullscreen.js reports picture size and exposes enter, exit, fill and transport entry points. Replaced PlatformScreen's direct geometry requests. Fixed a pre-existing `UIColor.indigo` compile error in SapphireCategorySceneTests.

## YouTube playlists and repeat (2026-12-30)

Added local playlist creation, queue additions, rename, reorder, removal and delete. Play and Shuffle start foreground autoplay with optional repeat. Replacing a nonempty queue requires confirmation.

## YouTube result filters (2026-12-30)

Added local YouTube result filtering, refresh after scrolling, direct opening and Up Next actions. Hidden Shorts remain excluded.

## YouTube Creators (2026-12-30)

Added creator search, pins, Videos and Playlists shortcuts, subscriptions access and channel-page support in Up Next. Pinning leaves provider subscriptions unchanged.

## Sapphire preview consistency (2026-12-30)

Aligned Watch still artwork and cover cropping with the live cinema scene. Deferred unnecessary thumbnail loads and released hidden preview artwork on memory warnings. Updated six obsolete source checks for category scenes, lighting and motion.

## My Moments (2026-12-30)

Added My Moments, custom labels and timestamp search. Older timestamp-only bookmarks remain readable. Label changes appear in Speed & Seek.

## YouTube chapters and bookmarks (2026-12-30)

Added chapter jumps and local timestamp bookmarks to YouTube watch controls. Saving reads a fresh position from the inspected video.

## YouTube Speed & Seek (2026-12-30)

Added a YouTube watch panel for speed and precise jumps. Refresh the player after edits and show the landing time beside fullscreen skip feedback.

## YouTube Shorts transitions (2026-12-30)

Kept the Shorts player below the header, removed outer bounce and footer overlap, and guarded playback updates and fullscreen recovery across clip changes.

## YouTube For You picks (2026-12-30)

Added on-device channel and title matches with reasons and a Play next action in YouTube Up Next.

## YouTube queue autoplay (2026-12-30)

Added Play now and Cancel to the YouTube queue countdown. Recheck the current video and queue before opening the next watch page. Cancel on timeout and preserve the queued video.

## YouTube My Videos search (2026-12-30)

Added YouTube My Videos with separate local text and voice input, ranked title, creator and tag matches, duplicate removal and resume times.

## Continue Watching (2026-12-30)

Fixed missing Continue Watching cards and saved positions lost during page startup. Cards distinguish remaining time from the resume timestamp. Added a VoiceOver restart action and a guarded YouTube watch restore.

## YouTube mini-player controls (2026-12-30)

Added YouTube mini-player rewind and forward, progress, adaptive controls and a timeout for unresponsive mini-video commands. Switching players or leaving the foreground invalidates pending UI responses.

## YouTube fullscreen gestures (2026-12-30)

Added bounded forward and rewind gestures with brief feedback for iPhone YouTube. Extended scrub protection, followed dynamic viewport dimensions on rotation and stopped overriding provider inline backgrounds and overflow.

## YouTube feed cards (2026-12-30)

Updated the YouTube skin to v15. Long titles can wrap, card menus have a minimum 44 × 44 CSS pixel target, and modern previews share rounded top corners. Added focus outlines and stronger metadata contrast when requested.

## YouTube Up Next (2026-12-30)

Added YouTube Up Next choices from Home, Watch, Search and Subscriptions with optional artwork, channel and duration, a queue count, pull to refresh and Move to top.

## Accessible 3D Preview controls (2026-12-30)

Added adaptive controls, VoiceOver orientation values and actions, and regression tests for rotation wrapping and tilt limits.

## 3D Preview gestures (2026-12-30)

Separated preview rotation and scrolling, added tilt buttons, and preserved separate artwork and model angles. Added gesture and tilt regression cases.

## 3D Preview visibility and cover art (2026-12-30)

Paused offscreen 3D previews, preserved manual rotation under motion restrictions and applied selected Watch artwork to the preview screen.

## Dropped page connections (2026-12-30)

Added automatic page recovery for a dropped connection while online. New navigation cancels delayed retries, and replacement players receive the current connectivity status.

## Home scene lifecycle (2026-12-30)

Avoided hidden frozen renders and stale camera resets. Added snapshot sizing and visibility test cases.

## Home transitions and frozen artwork (2026-12-30)

Removed the gap between category fades, settled paused transitions and shared Watch artwork between animated and frozen scenes.

## Foreground mini-video recovery (2026-12-30)

Removed the duplicate foreground video check. Monitoring restarts for a new player or session and pauses during PiP, fullscreen and tab handoffs.

## Cinematic glass (2026-12-30)

Deepened sapphire shading, refined glass highlights on all four models and added a category material regression test.

## Home resume controls (2026-12-30)

Separated the Home scrubber from Play at compact widths and made dragging continuous between projected rim samples.

## Sapphire Home framing (2026-12-30)

Adjusted hero framing, launch controls, capsule colors, equalizer heights and speech bubble rims. Replaced the Watch tube with an open film mesh and bundled a sunset texture.

## Instagram feed card containment (2026-12-29)

Instagram feed posts are now one clipped card: 12px gutters, 22px corners, 14px spacing, a sapphire hairline and a pearl surface on light pages. The post's media frame is found by geometry and inset 8px with 16px corners. Media that Instagram laid out at a wider pixel width is scaled to the frame with CSS zoom instead of bleeding or cropping. The generic card, tile and artwork rules no longer stack inside these posts, and `__quietfeedInstagramCards.audit()` reports card and media bounds.

## Home category holograms (2026-12-29)

Kept the SceneKit environment mounted across Home category switches and matched the 3D preview to the selected sculpture. Added scene selection and interruption tests.

## Stalled interruption recovery (2026-12-29)

Added a four-second deadline to each interruption play attempt. An unresolved request cannot trigger a duplicate automatic retry.

## Interruption retries (2026-12-29)

Bound post-interruption retries to one recovery ID and consecutive attempts on the same media element. The final rejection clears the retry marker.

## Music dock restoration (2026-12-29)

Added visible recovery controls and a separate deadline for stalled track requests. Both tasks check the active player and playback generation before updating the UI.

## Stalled music skips (2026-12-29)

Open the provider page if a music skip or its first refresh hangs. QuietFeed does not repeat the skip.

## Music dock refresh after skips (2026-12-29)

Refresh the dock after Previous or Next and discard taps received during the skip transition.

## Seeking across track changes (2026-12-29)

Discard unfinished YouTube Music seeks when Previous or Next is pressed, even while the old track details remain visible.

## Compact music controls (2026-12-29)

Added track skipping to short and narrow music docks. Hold Play/Pause for skip actions when only three buttons fit.

## Adaptive mini-player (2026-12-29)

Keep floating video clear of the iPad sidebar and match footer clearance to rendered label visibility.

## Expanded provider navigation (2026-12-29)

Target Close when returning from the mini-player through Home or the player controls, including immersive layouts.

## Music dock recovery (2026-12-29)

Bound accessibility focus to the visible music controls and discarded stale restoration results after a session switch.
