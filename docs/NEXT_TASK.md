# Next Task

## Resume label after a relaunch (2026-12-31)

In the Simulator or on iPhone, signed in to YouTube, play video A, then open video B from its related list and let it play for a few seconds. Relaunch QuietFeed. Home's Resume and Continue Watching must show B's title and artwork and open B. Repeat with autoplay advancing to B, and with the queue's Play Now. If a mismatch remains, record the history row's title and URL (no account data) before changing anything else.

## Dailymotion ad servers blocked (2026-12-31)

Ad removal is verified in a windowed WebView (TEST_STATUS). In the app (Simulator or iPhone), play a Dailymotion video for a minute. Confirm it starts without an ad, black screen or stall, and that Home's Continue Watching shows it at the content position. If an ad still plays, list the player frame's hosts and add only ad hosts to the Dailymotion `provider_network_blocks`. Never add `geo.dailymotion.com` or the `dmcdn.net` content hosts.

## Portrait and landscape fullscreen alignment (2026-12-31)

Compare iPhone portrait and landscape against the Dec 31 references. Confirm centered picture and transport, seek hit area above the capsule, no recommendations, correct channel handle and header controls, rotation and pinch. Check the Swift header anchor test. Prior device checks remain outstanding.

## Up Next and fullscreen scrubbing (2026-12-31)

On iPhone, press and hold the fullscreen timeline during the last second of Up Next. Check that the countdown disappears, the drag stays with the player, and a later genuine completion starts a fresh countdown. Verify the case where playback ends during an existing drag. Earlier timing, comments and layout checks remain open.

## Cancel Up Next when playback changes (2026-12-31)

On iPhone, start a two-item fullscreen queue with provider autoplay enabled. Check that Up Next disappears promptly when YouTube starts another video, when replaying and when dragging the timeline. Verify a later completion still offers the next item. Earlier timing, comments and layout checks remain open.

## Queue stalls and watch navigation (2026-12-31)

On iPhone, check a stalled pre-roll, switching videos during the countdown, and returning through Back. Confirm normal long pre-roll playback still restores once. Run QueueFullscreenWindowTests on an Apple toolchain. Earlier device checks for comments and layout remain open.

## Queue fullscreen timing during pre-roll (2026-12-31)

Run QueueFullscreenWindowTests on an Apple toolchain and verify a queued video with a 45-second pre-roll on iPhone. Check manual exit, PiP, interruptions and a stalled pre-roll. Earlier device checks for comments and layout remain open.

## Confirm queue playback before fullscreen return (2026-12-31)

On iPhone, verify a queued video with pre-roll returns to fullscreen on content playback within the existing 15-second window. Test source replacement and repeat. Keep the earlier device checks for manual exit, interruption, PiP, comments and layout open.

## Fullscreen queue cancellation (2026-12-31)

On iPhone, play a two-video queue. Check uninterrupted automatic fullscreen return, cancel, repeat and manual exit. Interrupt the countdown with a call or PiP, then verify the earlier request stays cancelled. Earlier comments and layout checks remain pending.

## YouTube comment availability (2026-12-31)

Check Comments on an iPhone from fullscreen for both available and unavailable videos. Verify Refresh, a video change during loading and no repeated tap when YouTube opens a modal. The previous fullscreen device checks remain open.

## Load YouTube comments in the panel (2026-12-31)

On iPhone, open Comments from fullscreen, tap Load comments and verify searchable rows appear without reopening the panel. Check Refresh, Show comments on YouTube, a disabled thread and a video change while loading. Earlier device tasks remain pending.

## Dailymotion bridge: verify, then controls (2026-12-31)

With the owner's OK, run the Simulator. Play a Dailymotion video past a few seconds, then confirm it appears in Discover's Continue Watching and on Home with the right position. If an ad plays, confirm the saved position excludes it. Then add controls through the same SDK: play/pause, seek ±10 s, mute, speed, quality and subtitles. Route them through `WebModel.playerAction` and the mini-player's controls, because `checkMiniVideo` finds no main-frame video for Dailymotion. System PiP and fullscreen gestures stay out of scope (cross-origin frame).

## iPhone fullscreen queue (2026-12-30)

Verify iPhone fullscreen queue transitions on device. Check Cancel, Play now, expiry, repeat, provider autoplay, screen lock, interruption and PiP. Confirm the new playing video returns to fullscreen once and never reopens after manual exit. Inspect caption clearance and scrubbing after rotation.

## YouTube search and queue reliability (2026-12-30)

On iPhone, open and dismiss a YouTube sheet, then verify Filter Results and a two-video queue on the watch page. Reopen a sheet during the countdown and confirm the next video does not start. Next, add a cancellable fullscreen queue countdown with the same ownership checks. Keep the fullscreen device checks below outstanding until verified.

## Fullscreen caption clearance (2026-12-30)

On iPhone, check selectable captions with the controls open and closed. Rotate, zoom again and drag the seek bar. Verify header placement, caption clearance, and a stationary picture during scrubbing. Device checks remain open.

## Fullscreen control insets (2026-12-30)

On iPhone, check that the title sits below the provider controls and the action capsule clears both the track and captions. Test scrubbing after rotation with zoom active. Record any remaining overlap before adjusting offsets.

## Portrait fullscreen header and footer (2026-12-30)

Check the portrait reference on iPhone with controls visible. Verify one clock, red playhead, action capsule below the track, Share in More, safe dragging and rotation. Check landscape and zoom with controls hidden and shown.

## Comment section unavailable (2026-12-30)

In the Simulator (signed in, "iPhone 18 Pro Review", 8.6K comments), the comments panel's "Show comments on YouTube" reported "YouTube's comment section isn't available here." Refresh loaded no rows. Find out why `YouTubeComments.js` can't find or open the mobile watch page's comment section, using sanitized structure only, then fix the selectors. Also seen: the fullscreen action bar overlaps the left end of a caption line, and Home's Resume opened a different video than its label after a relaunch.

## 16:9 zoom on a device (2026-12-30)

Landscape passed in the Simulator (1×, 3×, the left-most pan and reset; see TEST_STATUS.md). On a physical iPhone, pinch a 16:9 YouTube video in landscape full screen: the picture must stay inside the 16:9 box with black side bars, and panning must stop at the box's edges. Try a vertical video, which presents in portrait, so its bars are at the sides of a 9:16 box. Try Fill from the Playback panel, then zoom. The device checks below still apply.

## Device check: reference-style fullscreen (2026-12-30)

On a physical iPhone with YouTube in landscape and portrait full screen:
- Pinch out to about 8× and back to fit. Check that the zoom follows the fingers' midpoint, that two-finger movement pans, and that a release keeps the zoom.
- While zoomed, one-finger drags should pan with no empty edges. At fit, swipe down should still exit. Watch for the percentage label.
- Check the header and ••• action bar against YouTube's controls (timing and auto-hide), and that captions stay readable while zoomed.
- On a signed-in account, check Like, Dislike and Save.
- In the Simulator, synthesized gestures did not start QuietFeed's pan or pinch recognizers, so all of these need the device.

## Continuous fullscreen zoom (2026-12-30, Phase 3 of 3, done)

Replace pinch fit and fill with continuous zoom from 1× to 8× around the pinch midpoint. Allow panning when zoomed, without empty space beyond the picture edges. Show the zoom percentage briefly and add Reset Zoom to the ••• panel. Only the video picture scales; the header, action bar, YouTube's controls and the web view stay fixed. Keep playback running and support portrait and landscape.

Follow-ups from Phase 2:
- On a signed-in device, check Like and Dislike toggling and Save's playlist sheet.
- Check that the bar hides Like, Dislike and Save when signed out.
- Done 2026-12-30: the action bar's Comments now leaves full screen first, the way Save does.

## Fullscreen action bar (2026-12-30, Phase 2 of 3, done)

Grow the ••• capsule into the reference's floating action bar: Like, Dislike, Comments, Save, Share and •••. Each button presses the matching control on the YouTube watch page and only appears when the page has that control. Like, Dislike and Save need a signed-in account. Comments opens QuietFeed's existing YouTube discussion panel, and Share uses the system share sheet. Phase 3 is continuous pinch zoom from 1× to 8× with panning, applied to the video picture only, with Reset Zoom in the ••• panel. On device, check that the new header and ••• track YouTube's controls without lag.

## Rotate gap and shared margin in fullscreen (2026-12-30)

On iPhone in landscape YouTube full screen, check that the rotate button has a clear gap before autoplay and that QuietFeed's top and bottom rows line up with the left edge of YouTube's seek bar. Repeat after rotating to the other landscape side, where the Dynamic Island moves.

## Landscape fullscreen controls (2026-12-30)

Compare iPhone YouTube landscape with the reported duplicate timer. Verify a single clock, top alignment on both rotations, title truncation and access to Rotate, captions and settings. Test large text, the fallback row and time toggling inside Playback. Run PlayerPresentationTests.

## Shared autoplay deadline (2026-12-30)

On iPhone test slow autoplay where the existing source clears, the video is replaced and the next source arrives late. Verify one exit if the new source never arrives and continued fullscreen if it arrives in time. Run the remaining native tests below.

## Reused fullscreen video elements (2026-12-30)

On iPhone test YouTube autoplay that reuses the same video, ordinary network stalls and abandoned playback. Check that a background preview loading during a scrub leaves the gesture intact. Run pending native checks below.

## Bounded autoplay recovery (2026-12-30)

On iPhone test autoplay on slow Wi-Fi and cellular. Check whether the presenting container reports aria-busy during real gaps. Confirm that vanished players restore the feed, short gaps stay fullscreen and unresolved ambiguity releases the display by five seconds. Run the pending native checks below.

## Fullscreen autoplay recovery (2026-12-30)

On iPhone test autoplay from a wide to a vertical video, remove the player by navigating away, and check whether the 1.5-second replacement window is sufficient on a slow connection. Confirm that the feed scrolls after exit. Continue the native checks below.

## Fullscreen panel lifetime (2026-12-30)

On iPhone, check precision seeking and track selection across reloads and Back navigation. Test a live window that advances while dragging and a separate DVR interval after a stream change. Run PlayerPresentationTests and continue the device checks below.

## Fullscreen playback changes during gestures (2026-12-30)

Use a physical iPhone to seek while the provider pauses or changes position, adjust a horizontal seek by less than half a second and change speed during a hold. Confirm the newest action wins. Continue with the native checks below.

## Fullscreen seek and hold recovery (2026-12-30)

On iPhone test Undo Seek after autoplay, navigation, a second seek, PiP and a source swap. Interrupt a 2× hold with another touch and check normal double taps after release. Run PlayerPresentationTests and the remaining device checks below in Xcode.

## Local movies and compatible web player gestures (2026-12-30)

On a Mac run PlayerPresentationTests, then verify the iOS Library movie workflow, the fullscreen device matrix and the new controls with real providers. Record actual results in TEST_STATUS.md. Check file access cleanup, interruption safety, navigation after exit and memory over 50 cycles.

## Fullscreen playback tools (2026-12-30)

Run PlayerPresentationTests and the fullscreen suites in Xcode. On an iPhone, verify timeline stability and the Playback panel using docs/FULLSCREEN_TEST_PLAN.md. Confirm route changes preserve pause intent and never duplicate audio.

## YouTube comments and sharing (2026-12-30)

Run YouTubeDiscussionTests in Xcode. On iPhone verify loaded comments, expanding the YouTube discussion, replies, author links, timestamp jumps, sharing, switching videos and limited or disabled comments.

## Unit suite backlog (2026-12-30)

Done: all 71 QuietFeedTests suites (458 tests) passed in Xcode at `da33421`, so the "run in Xcode" steps below were removed. The 5 UI tests (including FullscreenGestureTests) and every device check remain.

## Shape-aware YouTube full screen (2026-12-30)

On a physical iPhone, with rotation lock off and then on, test 16:9, 21:9, 9:16, 1:1 and a live stream. Check YouTube's fullscreen button, the rotate button, turning sideways on a watch page and turning upright to exit. Test swipe-to-exit, including a slow drag that springs back, a fast flick, a second touch during the spring and a rotation mid-drag. Pinch fit and fill. Autoplay from wide to vertical. Close the provider while in landscape and confirm the app returns to portrait. Toggle full screen 50 times and watch memory in Instruments. Phase 4 is decided (native extras only). Check that the collapse button, title and channel, time and chapter labels never overlap YouTube's controls, in portrait and landscape and with large text. Check that they hide with YouTube's controls, that a tap on the time toggles remaining time, and that VoiceOver reads them. Note whether the channel and chapter appear on live pages. Drag YouTube's seek bar more than a minute and use Undo Seek. If the channel label shows the right creator after navigating between videos from different channels, speed per channel (stored per account, like creator pins) can be built next. Lock the screen and confirm taps, swipes, pinches and rotation do nothing until Tap to Unlock, including with VoiceOver.

## YouTube playlists and repeat (2026-12-30)

Upgrade an existing installation. Check saved order, account switching, shuffle, repeat modes, countdown cancellation, sleep timer expiry and provider autoplay on iPhone and iPad.

## YouTube result filters (2026-12-30)

Verify Filter Results on live mobile YouTube with different languages, missing metadata, Hide Shorts, long scrolls, VoiceOver, Back, queue changes and account switching.

## YouTube Creators (2026-12-30)

Upgrade an existing installation, verify account isolation and pin persistence, then check live channel links, subscription navigation, international handles and For You on iPhone and iPad.

## Sapphire preview consistency (2026-12-30)

On iPhone and iPad, compare Watch with live scenes on and off. Check portrait artwork, VoiceOver, Reduce Motion, power changes and preview restoration after a memory warning.

## My Moments (2026-12-30)

Verify legacy bookmark upgrades, label editing across relaunch, switching accounts during search, offline use and playback from Library.

## YouTube chapters and bookmarks (2026-12-30)

Upgrade an existing installation and verify accounts and history survive, then save a timestamp, relaunch, switch accounts, seek to a chapter and remove a bookmark. Check an ordinary video without chapters and VoiceOver.

## YouTube Speed & Seek (2026-12-30)

On iPhone and iPad verify Speed & Seek on a paused and playing watch video. Check one-second edits, rate readback, VoiceOver, landscape, replacing the player, and double-tap feedback at the seekable edges.

## YouTube Shorts transitions (2026-12-30)

On iPhone, turn off Hide Shorts and test fast vertical swipes, comments, scrubbing, rotation, fullscreen exit and Back. Verify the footer returns on Home. Re-enable Hide Shorts and confirm redirects.

## YouTube For You picks (2026-12-30)

Try Up Next on iPhone with two accounts. Verify Page order, For You, disabled history, empty matches, VoiceOver, Play next and the countdown after the current video ends.

## YouTube queue autoplay (2026-12-30)

On iPhone and iPad, queue two watch videos and verify opt-in, Play now, Cancel, replay, timer expiry, switching accounts, fullscreen and PiP. Try YouTube autoplay both on and off. Check whether the next page needs a tap.

## YouTube My Videos search (2026-12-30)

On iPhone, switch YouTube search between My Videos and YouTube while typing and dictating. Verify the separate drafts, keyboard focus, active-account switching, Watch Later only with history disabled, offline browsing, and opening a resume match.

## Continue Watching (2026-12-30)

On iPhone, switch between two accounts with the same video. Try saved time, a custom time, and restart after parking a page. Verify late loading, ads, and manual takeover. Then review YouTube search suggestions and discovery.

## YouTube mini-player controls (2026-12-30)

On iPhone and iPad, minimize a YouTube watch video and test both skips while playing and paused. Check progress, drag to each corner, try compact multitasking, VoiceOver and PiP return. Delay a command for four seconds and verify a single expansion with no replay. Then review Continue Watching selection and resume accuracy.

## YouTube fullscreen gestures (2026-12-30)

On iPhone, double-tap both sides of a YouTube video in fullscreen with controls visible and hidden. Check for a single jump, especially on slow provider responses. Drag the progress bar diagonally, rotate mid-drag and exit. Verify menus, subtitles and page scrolling. Then review mini-player transport controls.

## YouTube feed cards (2026-12-30)

Check YouTube Home and Subscriptions on iPhone and iPad with large text and RTL. Test long titles, menu taps, inline previews and fullscreen transitions. Then verify the fullscreen seek gesture against page movement.

## YouTube Up Next (2026-12-30)

On iPhone, open YouTube Up Next on Home, Search, Subscriptions and Watch. Compare returned cards with the current scroll position. Add several while playing, reorder, remove and open one. Verify VoiceOver, large text, remote artwork off and account switching. Check the live mobile selectors if a list is empty.

## Accessible 3D Preview controls (2026-12-30)

On iPhone and iPad, use the largest text size and a narrow window. Check Artwork selection and all preview controls. With VoiceOver, adjust rotation and use the tilt and reset actions.

## 3D Preview gestures (2026-12-30)

On iPhone and iPad, scroll vertically over 3D Preview and confirm motion continues. Rotate horizontally, tilt with the buttons, switch Artwork and Model, and reset one view. Check VoiceOver.

## 3D Preview visibility and cover art (2026-12-30)

On iPhone and iPad, open Watch 3D Preview from a resume card. Check the selected cover and Artwork picker, pause manually, scroll away and return, then toggle Low Power Mode and Reduce Motion. Verify manual rotation.

## Dropped page connections (2026-12-30)

On iPhone, drop a provider page request while Wi-Fi remains connected. Verify retries after two and six seconds, then manual recovery. Repeat with airplane mode during backoff and confirm one reload on reconnect. Navigate away during the delay and verify the new page stays put.

## Home scene lifecycle (2026-12-30)

On iPhone and iPad, enable Reduce Motion, open a provider, rotate and return. Check artwork, repeated taps and app backgrounding. Compare glass lighting to the design grid.

## Home transitions and frozen artwork (2026-12-30)

Rapidly switch Home categories on iPhone, interrupt a fade by opening a provider and return. Check Watch artwork with Reduce Motion and Low Power Mode. Inspect glass lighting on device.

## Foreground mini-video recovery (2026-12-30)

On iPhone, minimize a playing video, lock and unlock, and repeat with Control Center and Picture in Picture. Verify the same video stays minimized when it returns inline. Remove the video and confirm two consecutive misses expand the page. Switch sessions during a check and confirm the replacement stays untouched.

## Cinematic glass (2026-12-30)

On iPhone, compare all four live scenes and their frozen versions with the grid. Inspect the whale rim, Watch cover changes, headphone lenses and bubble highlights for clipping or white glare.

## Home resume controls (2026-12-30)

On iPhone and iPad, scrub to the end of a Home resume card in narrow and wide windows, including right-to-left layouts. Confirm dragging never launches the app and tapping Play opens the selected position. Compare each category against the design grid.

## Sapphire Home framing (2026-12-30)

Compare all four Home categories with the design grid at phone and tablet widths. Verify launch on tap, options on hold, and scrubber alignment on resume cards.

## Instagram feed cards (2026-12-29)

On iPhone (portrait and landscape) and iPad (both orientations and Split View), open the Instagram home feed signed in. In Web Inspector run `__quietfeedInstagramCards.audit()` after scrolling through single photos, portrait, landscape and square images, carousels, inline video, suggested and sponsored posts. Expect `[]`. Check carousel swipe, double-tap like, video play and fullscreen, the post menu, comments, share and save. Check that the last post scrolls fully above the footer and there is no horizontal scrolling. If the frame lands on the wrong element or a carousel scales wrongly, capture the sanitized post structure (no URLs or names) and adjust `frameFor`. Record results in TEST_STATUS.md.

## Home category holograms (2026-12-29)

Verify Home on iPhone and iPad. Switch categories rapidly, open each 3D preview, rotate, toggle Reduce Motion and Low Power Mode, then launch a provider and return. Check artwork, scrolling, frame pacing and memory.

## Stalled interruption recovery (2026-12-29)

On iPhone, delay a play promise after a call. Verify one request, a manual Play fallback when paused, and no false pause while buffering. Repeat with the screen locked and after returning to the app. Check how long WebKit suspends the page timer.

## Interruption retries (2026-12-29)

On iPhone, interrupt YouTube Music with a call or another app. After a rejected resume, switch tracks before the next attempt and confirm the replacement stays under user control. Repeat without switching to check normal recovery.

## Music dock restoration (2026-12-29)

Close a second provider over minimized music on iPhone. Hold the first track response beyond four seconds and verify one expansion. Repeat with early recovery, manual Close, manual Expand, account switching and backgrounding. Check VoiceOver and narrow widths. A late response must never reopen a closed player.

## Stalled music skips (2026-12-29)

In Xcode, delay the skip response and then the first inspection independently. Check expansion after four foreground seconds, no duplicate skip, and no late expansion after recovery, account change, or manual expansion. Repeat after backgrounding.

## Music dock refresh after skips (2026-12-29)

On iPhone, skip in the music dock and immediately tap Pause or Next. Verify no duplicate action or stale alert, then check Pause after refresh. Expand during a skip and verify the next minimization works.

## Seeking across track changes (2026-12-29)

On iPhone, drag the YouTube Music seek slider and use another finger to press Next or Previous. Release the slider and check the replacement track keeps its position. After the dock refreshes, verify a new seek works.

## Compact music controls (2026-12-29)

Check compact music playback with the keyboard open and VoiceOver enabled. Verify the 132 and 220 pt transitions, unavailable skips, and rotating during a seek.

Drag video to both edges in LTR and RTL while resizing across 960 pt on iPad. Check sidebar clearance and the labeled footer in wide regular-height Split View.

On iPhone and iPad with VoiceOver, expand via the dock and by reopening the provider from Home. Check Close receives focus once in standard, Facebook and immersive layouts. Confirm that rotating or refreshing metadata leaves focus alone.

Verify music dock focus with VoiceOver on iPhone and iPad. Minimize manually and restore after closing another provider. Expect Play/Pause or the narrow Music controls menu. Move to Close and check that refreshes leave focus there. Switch providers during recovery and check that the new page stays in front.

## Verify the playback ownership fixes and current landscape release (2026-12-28)

1. Done 2026-12-28 at `d08b302`: the five native suites passed 68/68 on the Xcode host (see TEST_STATUS.md).
2. Simulator pass recorded 2026-12-28 at `57dd5f0` (TEST_STATUS.md); still needed on a physical iPhone with video playing. On iPhone, verify YouTube single-video and Mix/playlist landscape controls after a33a4e4 and d792427, including portrait return, fullscreen, Back and a panel the person reopens. During delayed panel load, navigate to another video/playlist and confirm the old request does not collapse the new panel.
3. QF-249 remains partially verified: the signed-out public desktop structure is captured and matches the current selectors, with a sanitized bridge fixture passing. Capture the corresponding iPhone WKWebView structure, signed out and signed in, then check minimize, restore after closing another provider, play/pause and expand. The ambiguous-title ownership fix and desktop fixture are not proof that the iOS live inspection now works.
4. Run the QF-247 physical-device checklist in modules/PLAYBACK.md: calls, Siri, alarms, headphones, background/locked playback, deliberate pause and settings. Verify superseded recovery does not report a failure or pause a replacement player.
5. Check shared music/footer geometry on iPhone landscape, both iPad orientations and Split View with keyboard, Dynamic Type, RTL, VoiceOver and Reduce Transparency. Keep the current native geometry tests and visual acceptance separate.
6. Measure LRA-101 on YouTube, Netflix and Reddit before changing WebView inset ownership. Continue unresolved YouTube Music contrast, provider-header parity, Search and Close acceptance. Preserve provider menus and account controls until replacements are verified.

Record commit, device and actual results in TEST_STATUS.md. Do not treat fixture or source checks as live provider or physical-device verification. The full prior backlog is preserved in [the previous task list](archive/NEXT_TASK-before-playback-review-2026-12-28.md).
