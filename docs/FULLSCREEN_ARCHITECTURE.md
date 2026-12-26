# Fullscreen playback on iPhone and iPad

The main player previously omitted the page freeze argument. Browser swipes remained enabled. Correcting the horizontal offset after movement did not prevent the initial drag. These are confirmed competing paths. Device tracing is still needed to identify the reported displacement.

## Ownership

1. WebModel observes WKWebView fullscreen transitions and reads the main document through a named WKContentWorld. The isolated script reports changes without passing page data. HTTPS origin, frame and view checks precede a read. A monotonically increasing revision rejects delayed responses.
2. FullscreenPresentation keeps the system signal independent of the live document mode and the observed drag. Both must clear for inline presentation. PlayerSession retains its existing PiP priority and audio recovery. It rejects minimization during fullscreen.
3. PlatformScreen removes app controls, recovery overlays, rounded mini-player styling and video page padding during presentation. SwiftUI recomputes bounds on rotation. RootView requests hidden status and system overlays. The OS retains control over visibility.
4. WebViewContainer holds the outer scroll view through FullscreenScrollLock. Release restores the captured settings. The host continues to own content insets. It recalculates them from visible bars on exit. The lock leaves playback time, content offset and zoom scale untouched.
5. Navigation commit, process termination, shutdown and parking invalidate reads. Foregrounding and unpark perform a fresh read. Dismantling releases the lock on a reused view.

## Playback boundaries

The same player retains aspect ratio, captions, zoom, playback intent, audio route and presentation controls. No new media URLs, downloads, second player or forced rotation. Mac retains its in-window implementation. See [gestures](FULLSCREEN_GESTURES.md), [providers](FULLSCREEN_PROVIDER_MATRIX.md), [tests](FULLSCREEN_TEST_PLAN.md) and [limits](FULLSCREEN_KNOWN_LIMITATIONS.md).
