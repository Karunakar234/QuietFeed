# Fullscreen playback on iPhone and iPad

Root cause, confirmed on the owner's iPhone on 2026-12-26: YouTube on iPhone entered WebKit's native video fullscreen (`webkitbeginfullscreen`; the console showed AVKit's `WebAVMediaSelectionOption`). That is AVKit's player, whose interactive swipe-to-dismiss followed the finger while scrubbing and snapped back. No public API turns it off, and the app must not touch system recognizers. The app's own containers were not moving: the scroll lock was held and the DEBUG probe saw no web-view displacement.

## iPhone YouTube in-window fullscreen

On iPhone, YouTube only, `InWindowFullscreen.js` (the Mac in-window script) is injected with `window.__qfInWindowVideo = true`, so fullscreen stays in the web view and never opens AVKit:

- `requestFullscreen` and `webkitEnterFullscreen` on a video present the nearest ancestor holding a seek control (`#player-container-id`), so YouTube's controls come along. The page still reads back the element it asked for, so its own toggle logic stays consistent.
- The wrappers between that ancestor and the video are stretched (`quietfeed-in-window-fill`, padding removed), and the ancestor becomes a column with bottom padding clear of the home indicator. YouTube's fullscreen action row (like, dislike, share, save, More videos), which covered the seek bar, is hidden in this fullscreen only. The seek bar stays on top.
- YouTube's own fullscreen button exits; the app handles that tap, because YouTube expects AVKit to leave fullscreen.
- `FullscreenPresentation.js` recognises the in-window class as `html` mode, so the existing scroll lock and seek tracking apply. PlatformScreen requests landscape on entry and portrait on exit through `requestGeometryUpdate`, defers the bottom system gesture, and shows a rotate button in YouTube's top row.

iPad, Mac and every other provider keep their previous paths.

## Ownership

1. WebModel observes WKWebView fullscreen transitions and reads the main document through a named WKContentWorld. The isolated script reports changes without passing page data. HTTPS origin, frame and view checks precede a read. A monotonically increasing revision rejects delayed responses.
2. FullscreenPresentation keeps the system signal independent of the live document mode and the observed drag. Both must clear for inline presentation. PlayerSession retains its existing PiP priority and audio recovery. It rejects minimization during fullscreen.
3. PlatformScreen removes app controls, recovery overlays, rounded mini-player styling and video page padding during presentation. SwiftUI recomputes bounds on rotation. RootView requests hidden status and system overlays. The OS retains control over visibility.
4. WebViewContainer holds the outer scroll view through FullscreenScrollLock. Release restores the captured settings. The host continues to own content insets. It recalculates them from visible bars on exit. The lock leaves playback time, content offset and zoom scale untouched.
5. Navigation commit, process termination, shutdown and parking invalidate reads. Foregrounding and unpark perform a fresh read. Dismantling releases the lock on a reused view.

## Playback boundaries

The same player retains aspect ratio, captions, zoom, playback intent, audio route and presentation controls. No new media URLs, downloads or second player. iPhone YouTube rotates to landscape on entry and offers a rotate button; other providers leave rotation to the OS. Mac retains its in-window implementation. See [gestures](FULLSCREEN_GESTURES.md), [providers](FULLSCREEN_PROVIDER_MATRIX.md), [tests](FULLSCREEN_TEST_PLAN.md) and [limits](FULLSCREEN_KNOWN_LIMITATIONS.md).
