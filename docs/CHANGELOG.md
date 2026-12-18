# Development Changelog

## QF-123 — Reddit and Threads dialog transitions (2026-12-17)

Website search, page shortcuts and the Reddit header now respect sign-in and comment sheets even while fading in or using a zero-height wrapper.

## QF-122 — App prompt dismissal (2026-12-17)

QuietFeed stops dismissing app prompts when the site changes the button or turns the dialog into a comment editor or labelled sign-in screen.

## QF-121 — Facebook Reels Like confirmation (2026-12-17)

Facebook Reels ignores repeated double taps while a Like is pending and checks that confirmation belongs to the same visible Reel.

## QF-120 — YouTube fullscreen exit (2026-12-17)

QuietFeed restores its bars when YouTube removes the fullscreen video or switches to inline playback or PiP without sending the usual exit event.

## QF-119 — Picture in Picture handoff (2026-12-17)

Picture in Picture now stays with the pinned video and declines stale players, marked previews and overlapping WebKit presentations.

## YouTube video panel no longer slides sideways (2026-12-16)

On YouTube watch and Shorts pages the web view now snaps any sideways offset back (`PlatformTabs.locksSidewaysPanning`). Vertical scrolling and bounce are unchanged, keeping YouTube's Dec 11 page behaviour. While a video uses QuietFeed's in-window full screen, the page behind it can't scroll and any zoom is reset; the web view is never left frozen when the container goes away. On the iPhone 17 simulator, three sideways swipes inline and two swipes in full screen did not move the video, and vertical scrolling worked. YouTube's full screen on iPhone is WebKit's native player. Leaving it took three Close taps and restarted the video at 0:01, which is being looked into separately.

## YouTube chips no longer cover a tall video (2026-12-16)

On a portrait video the watch page's "All · Related · For you" row was pinned at the bottom of `.player-container`, which is shorter than the player, so it covered the lower half of the video and its full-screen button (owner's iPhone screenshot). The row is now pinned at the lowest edge of `.player-container`, `#movie_player`, `.html5-video-player` and the video. Only rows sitting lower than the player are moved, as before. jsdom covers the tall-video case. The simulator account shows no chip row, so the check is on the owner's iPhone.
