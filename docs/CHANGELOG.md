# Development Changelog

## QF-FB-APP-007 — Facebook Search focus and return (2026-12-17)

Facebook Search reuses an existing field, ignores repeated taps during launch and cancels delayed focus after Back or dismissal. An unavailable results field no longer triggers an empty search fallback.

## QF-FB-APP-006 — Facebook section navigation (2026-12-17)

Tapping the selected Facebook tab returns from a nested item to its section and scrolls at the section root. Watch and Reels share the Video highlight.

## QF-FB-APP-005 — Facebook tab customization (2026-12-17)

Long-press a Facebook More card to add it or replace a chosen tab. Customize Tabs supports the same replacement flow. Pinned search results show their status.

## QF-125 — Music navigation during edits (2026-12-17)

Spotify, Amazon Music and Pandora navigation shortcuts now wait while a playlist editor or account dialog is open.

## QF-FB-APP-004 — Facebook draft protection (2026-12-17)

Facebook checks live tabs, Search and Create before acting. A visible draft, editor or dialog prevents fallback navigation. Replaced tabs are resolved again.

## QF-FB-APP-003 — Facebook shortcuts and Reel controls (2026-12-17)

Added a Create menu, searchable More cards, Discover header, semantic feed styling, translated tab labels and guards for Reels during swipes and dialogs.

## QF-FB-APP-002 — Facebook glass navigation and Reels controls (2026-12-17)

Refined Facebook with labelled Obsidian Glass tabs, a Friends/Groups Discover segment, a richer ordered More sheet, a one-time Facebook Dark mode hint, and bounded glass playback controls for the visible Reel. Focused validation passed: build-for-testing, 3 Swift tests and 38 Facebook Reels JS tests. Device validation is pending.

## QF-FB-APP-001 — Facebook app-style header, tabs and Menu (2026-12-17)

Facebook in QuietFeed now has an app-style header and tab bar.
- **Header:** "facebook" on Home, the page title elsewhere, Back except on Home, Create, Search, Messages, your profile picture and Close. Create presses Facebook's own composer, which is back in the feed.
- **Tab bar:** five tabs you choose (Home, Reels, Friends, Marketplace and Notifications by default), then Menu. Tabs show Facebook's own unread counts, and tapping the current tab again scrolls to the top.
- **Menu:** a native sheet with every other destination, Facebook's own Menu and Customize Tabs.
- **Fixes from a simulator audit:**
  - Profile used `/me/`, which Facebook rejects as a broken link.
  - Messages did nothing; Facebook's website offers only "Switch Over to Messenger", so it is now an explained Messenger handoff.
  - Video was really Reels, so it is no longer offered separately.
  - Reels had no way back to the tabs; they now return with the header.

Facebook's bar and tab-strip script moved to `Scripts/FacebookChrome.js`, with its first tests.

## QF-124 — Single-line message drafts (2026-12-17)

Website search skips recognized single-line message fields. Social shortcuts and search links wait while those fields contain an unsent draft.

## YouTube full screen exits cleanly and keeps playing (2026-12-17)

The page-behind freeze added on Dec 16 (`freezesPage`: scrolling off and a zoom reset during full screen) stopped WebKit's native full screen from closing cleanly and restarted the video, so `PlatformScreen` no longer passes it. iOS also pauses the video as its full-screen player closes. `YoutubePresentation.js` now resumes a video that was playing at exit, once, when that pause comes within about a second before or after the exit event. A pause chosen in full screen is kept. On the iPhone 17 simulator, swiping down to exit keeps a playing video playing (paused without the fix) and a paused one paused; the header and navigation return. The player's Close (X) button never responded to simulated taps, with or without the fix.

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
