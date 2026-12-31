# Test Status

## Resume label matches the video it opens (2026-12-31)

Full JS suite (`npm test` in Tests/js) passed 2495/2495, 0 skipped. The new `playback-metadata` test "Resume label: a lagging YouTube title or artwork is not saved under the next video" failed against the previous `PlaybackStatus.js` and passes with the fix. `native-ownership.test.js:561` now passes after its assertion was aligned with `request.window.isOpen()`. No Swift changed, so no Xcode build ran. Not verified in the app: whether live mobile YouTube's lag matches this cause, and whether Home's Resume now opens the labelled video after a relaunch.

## Dailymotion ad blocking verified in a WebView (2026-12-31)

RunCodeSnippet, non-persistent WKWebView attached to a window, muted, the same two `if-top-url` blocks written by hand (equal to what `AdBlocker` emits). Only player state and SDK event names were read.
- `xc97uz6`, no blocks: one ad played (`AD_START` → `AD_END`); content started after about 30 s. With the blocks: no ad events; content played from 14 s to 45 s, no player error.
- `xc9vn22` (60 min), no blocks: two pre-rolls, so content started after about 70 s. With the blocks: only `VIDEO_START`; content played 14 → 39 s; after a seek to 1900 s it played 1908 → 1942 s, with no mid-roll and no error.
- `xca0sf6` (21 min) with the blocks: no ad events; content played normally.

Not covered: the app's own page (`WebModel`), Continue Watching from `DailymotionPlayer.js` during real playback, and a mid-roll reached by playing rather than seeking.

## Dailymotion ad servers blocked (2026-12-31)

Xcode build for testing passed. `AdBlockerTests` (2, including the new `dailymotionAdServersAreBlockedOnlyOnDailymotionPages`) and `SkipAdButtonRuleTests` (3) passed 5/5; the console log confirms they ran. JS `rules*`, `search-media-bridge` and `provider-parity-doc` passed 922/922. RunCodeSnippet (offscreen, non-persistent WKWebView, with and without the two blocks): the player loaded in both (`videoDuration` 343, no `playerError`). It has no window, so playback and ads never started: ad removal is UNVERIFIED in the app.

## Portrait and landscape fullscreen alignment (2026-12-31)

659 passing Node tests across in-window-fullscreen, fullscreen-presentation and playback-metadata. New jsdom tests simulate rotation offsets, check drawer scope and verify owner handles. git diff --check passed. Swift tests, live provider and iPhone visuals remain unverified.

## Dailymotion playback bridge (2026-12-31)

`dailymotion-player.test.js` passed 7/7, with `bundled-scripts.test.js` passing alongside it (11 total). The related suites (search-media-bridge, playback-metadata, native-ownership, playback-continuity) passed 1483/1484. The one failure, `native-ownership.test.js:561` "queued fullscreen handoff requires its own committed navigation and active playback", also fails without this change: it expects `request.deadline > Date.now` in `restoreQueueFullscreen`, which `HEAD` does not contain (YouTube Up Next work). Xcode build for testing passed.

Live check (RunCodeSnippet, offscreen WKWebView): the shipped script attached to the watch page's player (`players: 1`). Earlier runs found two defects, now fixed: a visibility gate stopped scanning in hidden pages, and `getAllPlayers()` returns promises. The snippet has no window, so playback never started and no events were observed.

## Dailymotion player structure (2026-12-31)

RunCodeSnippet loaded `https://www.dailymotion.com/video/xc97uz6` in a non-persistent offscreen WKWebView. Only hosts, counts and API key names were read; no page text or account data. Xcode build for testing passed. The three capability and registration tests passed 3/3, and `provider-parity-doc.test.js` passed 4/4.

## Dailymotion Discover keeps its rows (2026-12-31)

Xcode build for testing passed. The Dailymotion Home, Search and Catalog suites passed 25/25, including the 2 new freshness tests, and the console log confirms they ran. No Simulator run.

## Dailymotion Simulator pass (2026-12-31)

iOS Simulator, signed out, run by a device-interaction subagent. Steps 1–8 passed:
- The sheet appeared automatically, and all rows loaded live content.
- Movies paged on swipe. Search for "news" worked: Most viewed reloaded and results paged.
- A recent search was added, then removed.
- A result opened its watch page. Page Actions → Discover reopened the sheet.
- Console: no QuietFeed errors.

After the fixes, the rerun confirmed `1:47:41` durations, even 79 pt search rows and no thumbnail reload. Image frames still show the fill size in the hierarchy (they are clipped and do not take touches). DailymotionHomeTests, DailymotionSearchTests and DailymotionCatalogTests passed 23/23. Not checked: Continue Watching, `dai.ly` sharing, accessibility text sizes, PiP, minimized player.

## Up Next and fullscreen scrubbing (2026-12-31)

656 Node tests passed across playback-metadata, in-window-fullscreen and fullscreen-presentation. Two new timeline press tests failed before the fix and passed after it. A third covers unrelated input. git diff --check passed. Native UI and isolated WebKit worlds remain unverified on iPhone.

## Cancel Up Next when playback changes (2026-12-31)

653 Node tests passed across playback-metadata, in-window-fullscreen and fullscreen-presentation. Ten new cases include seven reproduced failures, ignored preview events, a fresh completion and bridge failure. git diff --check passed. Native UI and live iPhone playback checks pending.

## Queue stalls and watch navigation (2026-12-31)

643 Node tests passed across playback-metadata, in-window-fullscreen and fullscreen-presentation. Six new tests cover stalled progress, source changes and returning to a previous watch URL. git diff --check passed. No Swift or iPhone run.

## Queue fullscreen timing during pre-roll (2026-12-31)

637 passing Node tests across playback-metadata, in-window-fullscreen and fullscreen-presentation. Simulated 45 seconds of pre-roll messages and nine exclusion cases. git diff --check passed. Three new Swift timing tests and iPhone playback checks have not run.

## Confirm queue playback before fullscreen return (2026-12-31)

627 Node tests passed across playback-metadata, in-window-fullscreen and fullscreen-presentation. Ten new cases cover readiness, changed media and secondary players. git diff --check passed. Swift and live iPhone playback remain unverified.

## Fullscreen queue cancellation (2026-12-31)

617 passing Node tests across playback-metadata, in-window-fullscreen and fullscreen-presentation. Eight new simulated regressions failed before the fix and passed after it. git diff --check passed. Native audio interruption handling and iPhone transitions remain unverified.

## YouTube comment availability (2026-12-31)

175 passing Node tests across youtube-comments, in-window-fullscreen and fullscreen-presentation. Disabled and invalidated controls failed before the fix. Same-page Refresh recovery passed in jsdom. git diff --check passed. SwiftUI and live YouTube checks pending.

## Load YouTube comments in the panel (2026-12-31)

172 passing Node tests across youtube-comments, in-window-fullscreen and fullscreen-presentation. Simulated delayed thread, preview and stale video covered. git diff --check passed. SwiftUI and live YouTube checks pending.

## Dailymotion native search (2026-12-30)

Xcode build for testing passed. 40/40 passed across DailymotionSearchTests (7, new), DailymotionHomeTests, DailymotionCatalogTests, PlatformSearchHistoryTests, CandidateSearchRouteTests and PlatformSearchRouteTests, and the console log confirms they ran. The stale-response test took 0.234 s, which shows its delayed request completed and was discarded. No Simulator or device run.

## Dailymotion native home (2026-12-30)

Xcode build for testing passed. `DailymotionHomeTests` (6) and `DailymotionCatalogTests` (10) passed 16/16, and the console log confirms they ran. The feed tests use a URL-routed stub transport. The sheet's layout, auto-presentation and artwork have not been seen in the Simulator or on a device.

## Dailymotion catalog client (2026-12-30)

Xcode build for testing passed. `DailymotionCatalogTests` passed 10/10 with a stubbed transport, and the console log confirms they ran. The same client then ran once against the live public API from RunCodeSnippet. Trending (news), search page 2, related, creator and 17 categories decoded, and a missing video returned `notFound`. No UI uses the client yet, and nothing was run in the Simulator or on a device.

## iPhone fullscreen queue (2026-12-30)

1,683 Node checks passed across YouTube, playback, fullscreen, bundled scripts, native source guards and search/media bridge. After adding listening-break cancellation and a source guard, all 51 native ownership checks passed again. Both modified scripts passed node --check. No Swift build or iPhone run.

## YouTube search and queue reliability (2026-12-30)

Two new regression cases failed before the fix. After the fix, 1,672 Node tests passed across YouTube, playback metadata and continuity, bundled scripts, fullscreen, search/media bridge and native ownership suites. Both modified scripts passed node --check. No Xcode or physical iPhone test was run.

## Dailymotion provider registration (2026-12-30)

Xcode build for testing passed. 54 Swift tests passed in LauncherLinkTests, WatchLaterLinkTests, PlatformSearchRouteTests, CandidateSearchRouteTests, MediaPlaybackEngineTests and PlatformCapabilitiesTests, including the new `dailymotionIsRegisteredAsOpenWebVideo`. The console log confirms they executed. The full Node suite passed 2416/2416. Base, search and `dai.ly` URLs answered from the command line. No simulator or device run.

## Fullscreen caption clearance (2026-12-30)

161 tests passed in the in-window-fullscreen and fullscreen-presentation Node suites. New jsdom tests use simulated caption geometry and pointer events. node --check and git diff --check passed. iOS visual and gesture verification pending.

## Fullscreen control insets (2026-12-30)

159 tests passed in the in-window-fullscreen and fullscreen-presentation Node suites. The new jsdom check inspects CSS rules and exit cleanup. git diff --check passed. No layout engine or iOS simulator verification.

## Portrait fullscreen header and footer (2026-12-30)

158 passing Node tests across in-window-fullscreen and fullscreen-presentation. git diff --check passed. CSS assertions cover inset rules and fullscreen progress colors. Native build and on-device visual checks pending.

## Comments leaves full screen (2026-12-30)

The Xcode build succeeded. No unit test covers this change.

iPhone 18 Pro Simulator, signed in, landscape YouTube full screen on a video with 8.6K comments:
- **Comments in the action bar:** tapped twice, once on each of two runs, with temporary logging. Each time, full screen exited and the comments sheet opened by itself on the inline portrait watch page. "Show comments on YouTube" was enabled. The logging was removed before the commit.
- **Show comments on YouTube:** pressing it left the sheet open and showed "YouTube's comment section isn't available here." Refresh returned it to the empty state, and no comment rows loaded. This happens inline in the panel's reveal script, separately from the fullscreen change. Not investigated.
- **Harness:** action bar taps register only when chained right after a reveal tap (`t 437 200 w 0.5 t 144 296`), because YouTube hides its controls before a separate tap arrives.
- **Other observations:** the action bar overlaps the left end of a caption line. Home's Resume opened a different video than its label after a relaunch. Neither was investigated.

## 16:9 fullscreen zoom (2026-12-30)

The Xcode build succeeded. `GestureCoordinatorTests` and `FullscreenInfoTests` passed 15 of 15, including the new `zoomStaysInsideTheVideosOwnShape`. The JS in-window and bundled-script suites passed 126 of 126. 
iPhone 18 Pro Simulator, landscape YouTube full screen with a 16:9 video (874 × 402 pt screen; synthesized pinches don't reach the recognizers, so the zoom was applied through the page's `setZoom` from lldb):
- **1×:** the picture spans x 80–793 over the full height (aspect 1.776), with pure black 80 pt bars at both sides and nothing cropped.
- **3× at the centre:** the clip maps to x 79.67–794.33, y 0–402, exactly the 16:9 box. The bars stay black, the picture isn't stretched, and the zoom held during playback.
- **Left-most pan (x −159.33, the Swift clamp's limit):** the picture's left edge sits on the box's left edge, with no gap inside the box.
- **Reset:** back to the 1× layout, and every inline style is removed.
- **Portrait:** not reachable. A 16:9 video always presents full screen in landscape, so the portrait bars and portrait zoom weren't checked. Captions weren't checked (the video had none).

## Comments search and panel close button (2026-12-30)

The Xcode build succeeded, and `YouTubeDiscussionTests` and `FullscreenInfoTests` passed 8 of 8.

iPhone Simulator in landscape:
- **Comments search:** the field sits at (78, 78, 718 × 44) inside the navigation bar. The spinner row, and the notice that replaces it, sit at y 370 with no overlap. The notice is cut off at the screen's bottom edge.
- **Panel accessibility:** "Playback" and "Close playback settings" (identifier `fullscreen-tools-close`, frame 572, 20, 44 × 44) are now in the accessibility tree, and tapping the button closes the panel. Lock Screen, Rotate and the other rows are still listed. The panel container now reports as an Alert.

VoiceOver itself was not run.

## Continuous fullscreen zoom (2026-12-30)

The Xcode build succeeded. GestureCoordinator, FullscreenInfo, PlayerStateMachine and RotationPolicy tests passed 23 of 23, including new zoom tests for the anchor point, the 1×–8× limits and edge clamping. The JS suites (in-window, bundled, presentation) passed 162 tests, including video-only transforms, restoring the page's own transform, surviving style rewrites and the reported zoom.

iPhone Simulator, 874 × 402: a temporary launch hook, since removed, drove the zoom. At 2.5×:
- Only the picture was magnified. YouTube's controls, the header and the action bar stayed at normal size and position.
- Panning stopped at the top-left edge with offset (0, 0) and no empty space.
- The zoom held for 60 s after the style-rewrite fix. Before the fix, it vanished mid-play.
- Reset Zoom returned the picture to fit. Reset Zoom has since moved to the panel's top row, because the lower rows needed a scroll.

Synthesized simulator pinches did not drive `UIPinchGestureRecognizer`: they reported 0 touches, or the handler never ran. Synthesized one-finger swipes also did not start the pan recognizer, including the existing swipe to exit. Real pinch, pan and the percentage label need a physical iPhone.

## Fullscreen action bar (2026-12-30)

The Xcode build succeeded. `FullscreenInfoTests` passed 7 of 7, including the signed-in gate, and the JS fullscreen suites passed 124 tests, including action discovery, label-free save matching and confirmed like presses.

iPhone Simulator, 874 × 402 landscape:
- The bar sat at (30, 272, 272 × 46) with Like, Dislike, Comments, Save, Share and •••. It did not overlap YouTube's time, seek bar or centre controls.
- Like, Dislike and Save appeared because the page reported `LOGGED_IN` true. The simulator apparently has a saved YouTube session. Like, Dislike and Save were not pressed, to avoid changing a real account.
- Comments opened the discussion sheet over full screen, and Done returned to full screen. It loaded no comments, the same as outside full screen, where YouTube's comments must be opened first. In landscape, its search field overlaps the loading and error row.
- Share opened the system sheet with the youtube.com link.
- ••• still opens the Playback panel. That panel's close button has no accessibility element.

Not checked: Save's sheet after leaving full screen, a signed-out page, a physical device and VoiceOver.

## YouTube-style fullscreen header (2026-12-30)

The Xcode build succeeded. `FullscreenInfoTests` and `PrecisionScrubbingTests` passed 7 of 7, and the JS fullscreen suites passed 121 tests. iPhone Simulator (874 × 402, landscape, video playing):
- The title and channel line ("Melody Munchkins") are centred at y 24 with YouTube's Autoplay, CC and Settings row.
- The title truncates before Autoplay (x 706), and the leading edge is x 30, the same as the seek bar.
- There is no rotate button, and only YouTube's time readout shows.
- ••• sits at (30, 274) and clears YouTube's time and seek bar.
- ••• opened the Playback panel, with Lock Screen and Rotate at the top. Lock Screen showed Tap to Unlock, and unlocking worked. Rotate switched the UI to portrait and the panel fit without clipping.

In landscape, the panel's Fit, Fill and Speed row needs a scroll. Single taps sent by the test tool often arrived after YouTube's roughly 5-second auto-hide, which hides the overlay. A touch log showed those taps reaching the web view while the controls were hidden. Taps sent as one quick sequence worked. Not checked: a physical device, VoiceOver, and portrait fullscreen entered upright.

## Screen-reader-only controls ignored in fullscreen layout (2026-12-30)

iPhone Simulator (874 × 402 landscape), YouTube watch page, video stuck loading at 0:00. Before the fix, YouTube's 12 pt "Hide player controls" button at (0, 0) made the page report the top-row edge and margin as 0. QuietFeed's row then sat below YouTube's (centre y 78 vs 24), the rotate button sat 55 pt before CC, and the left inset fell to 8 pt. After the fix, QuietFeed's row is centred at y 24 with YouTube's, the rotate button sits 12 pt before CC, the first button starts at x 30 like the seek bar, and only YouTube's time readout shows. Landscape left and right matched. Fullscreen entered while upright also renders in landscape. The JS suites passed 121 tests. Playback, auto-hide and a physical device were not checked.

## Rotate gap and shared margin in fullscreen (2026-12-30)

`node --test in-window-fullscreen.test.js bundled-scripts.test.js` passed 121 tests. In Xcode, `FullscreenInfoTests` passed 6 of 6, including the new rotate and margin case. No simulator or device checks ran.

## Landscape fullscreen controls (2026-12-30)

Both focused Node suites passed 153 tests, including a new case measuring visible controls and ignoring the lower timeline. Node syntax and whitespace checks passed. Added Swift layout tests. Native execution and visual checks remain pending.

## Shared autoplay deadline (2026-12-30)

Both focused Node suites passed 152 tests. Five new regression cases failed on the prior revision. The successful busy-player fixture now assigns a source to its replacement. Node syntax and whitespace checks passed. No native builds or device tests ran.

## Reused fullscreen video elements (2026-12-30)

Both focused Node fullscreen suites passed 145 tests. Four new regression cases failed on the prior commit. Node syntax and whitespace checks passed. No native builds or device tests ran.

## Bounded autoplay recovery (2026-12-30)

Ran node --test Tests/js/fullscreen-presentation.test.js Tests/js/in-window-fullscreen.test.js. All 133 tests passed. Eight new cases exercise simulated timing, loading, ambiguous videos, presentation changes and duplicate events. Node syntax and whitespace checks passed. No native or network timing measurements.

## Fullscreen autoplay recovery (2026-12-30)

Ran node --test Tests/js/fullscreen-presentation.test.js Tests/js/in-window-fullscreen.test.js. All 125 tests passed. Five of the initial six new cases failed on the previous commit. Syntax and whitespace checks passed. No native build or device run.

## Fullscreen panel lifetime (2026-12-30)

Both focused Node fullscreen suites passed 116 tests, including ten new cases. Eight stale-panel cases failed on the prior commit. Node syntax and whitespace checks passed. Native builds and device tests remain pending.

## Fullscreen playback changes during gestures (2026-12-30)

Ran node --test Tests/js/fullscreen-presentation.test.js Tests/js/in-window-fullscreen.test.js. All 106 tests passed after the 15 new cases reproduced the issues on the previous revision. Node syntax and whitespace checks passed. Native device and Swift checks remain pending.

## Fullscreen seek and hold recovery (2026-12-30)

Ran node --test Tests/js/fullscreen-presentation.test.js Tests/js/in-window-fullscreen.test.js with normal process exit. All 91 passed, including 12 new cases. Node syntax and whitespace checks passed. No Xcode or physical device run.

## Local movies and compatible web player gestures (2026-12-30)

Ran node --test --test-force-exit Tests/js/fullscreen-presentation.test.js Tests/js/in-window-fullscreen.test.js. All 79 tests passed. Both shipped scripts passed node --check. git diff --check passed. No native builds, Swift test execution, CI invocation or device measurements in this pass.

## Fullscreen playback tools (2026-12-30)

Ran both focused Node suites with --test-force-exit. All 60 tests passed, including 50 simulated fullscreen cycles. git diff --check passed. Swift tests, builds, CI and physical devices were not run in this session.

## YouTube comments and sharing (2026-12-30)

61 focused Node checks passed. The broader Node run with --test-force-exit reported 1,575 passes. The new Swift share-link tests, live comment layouts and on-device share sheet remain unverified.

## YouTube full screen undo seek and screen lock (2026-12-30)

Xcode build-for-testing passed; player and fullscreen Swift suites passed 28/28. Node with --test-force-exit passed 52/52, including the new jump and undo test. The lock overlay and the undo chip are not covered by tests and were not run on a simulator or device.

## YouTube full screen labels (2026-12-30)

Xcode: FullscreenInfoTests and the player rule suites passed 28/28 (console log confirms execution). Node with --test-force-exit: in-window-fullscreen, bundled-scripts and fullscreen-presentation passed 51/51. No simulator UI or device testing; band placement against live YouTube is unverified.

## Unit suite backlog (2026-12-30)

At `da33421` in Xcode: all 71 QuietFeedTests suites passed, 458/458, and the console log confirms execution. This covers the previously unrun YouTubePlaylist, YouTubeResultFilter, YouTubeCreator, YouTubeMoment, LocalSearch, LoadFailurePolicy, MediaPlaybackEngine, UnifiedFooterMetrics, NavigationGuard and SapphireCategoryScene suites. The six earlier Sapphire Home failures did not recur. UI tests (QuietFeedUITests, 5) and device checks were not run.

## Shape-aware YouTube full screen (2026-12-30)

Xcode build-for-testing passed. Swift: VideoShapeTests, PlayerStateMachineTests, RotationPolicyTests, GestureCoordinatorTests and FullscreenPresentationTests passed 25/25 (console log confirms execution). Node with --test-force-exit: in-window-fullscreen, bundled-scripts and fullscreen-presentation passed 50/50. No simulator UI, rotation, gesture or physical-device testing was run.

## YouTube playlists and repeat (2026-12-30)

27 focused replay and queue checks passed. The wider Node run with --test-force-exit reported 1,562 passes. Swift playlist order and storage tests, existing-store migration and device playback remain unverified.

## YouTube result filters (2026-12-30)

59 focused Node checks passed. The broader run with --test-force-exit reported 1,560 passes including search extraction, ownership, YouTube, playback and Sapphire suites. Swift filter tests and live iPhone behavior remain unverified.

## YouTube Creators (2026-12-30)

64 focused Node checks passed. The broader run with --test-force-exit reported 1,504 passes, including creator discovery, identity, route validation and account source guards. Swift tests, existing-store migration and device rendering remain unverified.

## Sapphire preview consistency (2026-12-30)

The wider Node run with --test-force-exit reported 1,544 passes. Both Sapphire suites passed all 56 checks without force exit after final preview changes. Six obsolete assertions were updated to check current scene routing, shared motion eligibility, clipping and branch-specific lighting. Swift tests and on-device rendering remain unverified.

## My Moments (2026-12-30)

Node reported 1,463 passes and six failures across native source guards, Sapphire Home, search and media, playback metadata, YouTube and bundled scripts. The same six Sapphire Home failures reproduced on unchanged f1bbc72. All 46 native ownership source checks passed independently. SwiftData tests and device playback remain unverified.

## YouTube chapters and bookmarks (2026-12-30)

1,490 Node tests passed with --test-force-exit across the media bridge, fullscreen, playback metadata, YouTube, native source checks and bundled scripts. SwiftData tests, existing-store migration and device behavior remain unverified.

## YouTube Speed & Seek (2026-12-30)

1,485 Node checks passed with --test-force-exit across the search and media bridge, fullscreen, ownership source checks, bundled scripts, playback metadata and YouTube suites. No Xcode build or device test ran.

## YouTube Shorts transitions (2026-12-30)

424 playback metadata and 1,046 other Node tests passed. A separate three-test filter run included one new case for swipes with Hide Shorts disabled, bringing the total to 1,471 distinct checks. Native layout and navigation tests await Xcode.

## YouTube For You picks (2026-12-30)

The Node playback, YouTube, bundled script, fullscreen and ownership run reported 599 passes with --test-force-exit. A separate native-ownership run passed all 43 checks including the For You source guard. Swift ranking tests and device playback remain pending.

## YouTube queue autoplay (2026-12-30)

599 Node checks passed with --test-force-exit across playback metadata, native ownership source checks, YouTube, bundled scripts, continuity and fullscreen. The first run stayed open. Xcode build and device playback remain unverified.

## YouTube My Videos search (2026-12-30)

887 search and media bridge checks and 139 YouTube, native ownership, bundled script and playback continuity checks passed. The new JS guards inspect source wiring. git diff --check passed. Swift ranking, account isolation and live device tests remain unrun.

## Continue Watching (2026-12-30)

181 focused JS checks passed across YouTube, native ownership, bundled scripts, continuity and fullscreen. Two additional Sapphire Home resume checks passed. git diff --check passed. The Swift shelf selection test, Xcode build and live iPhone tests remain unrun.

## YouTube mini-player controls (2026-12-30)

1,054 focused checks passed across search and media bridge, native ownership, fullscreen, YouTube, playback continuity and bundled scripts. Includes 15 new checks. All 37 native ownership source checks passed again after the hide timer change. git diff --check passed. No native build or device check ran.

## YouTube fullscreen gestures (2026-12-30)

166 checks passed across fullscreen, YouTube, native ownership, playback continuity and bundled scripts. Simulated gestures covered provider seeks, boundaries, rotation, cancellation, changed media, PiP, controls and mobile slider targets. No native build or live device check ran.

## YouTube feed cards (2026-12-30)

122 checks passed across YouTube, native ownership, playback continuity and bundled scripts. Five new DOM tests cover route changes, three card variants and RTL metadata. git diff --check passed. The Chromium executable was missing, so rendered layout, live YouTube and iOS checks remain unverified.

## YouTube Up Next (2026-12-30)

77 checks passed across YouTube queue, native ownership, bundled scripts and playback continuity. Nine fixture tests exercise the shipped reader. The Sapphire Home suite passed 33 of 39 with the same six failures reproduced separately on unmodified f71666a. No Xcode, device or live provider verification.

## Dropped page connections (2026-12-30)

67 checks passed across native ownership, playback continuity and bundled scripts. Source checks cover model attachment, retry cancellation and path checks after backoff. git diff --check passed. The added Swift policy cases and iPhone network scenarios remain unrun.

## Foreground mini-video recovery (2026-12-30)

938 checks passed across native ownership, search and media bridge, playback continuity and bundled scripts. The new tests cover native source guards and simulated PiP return on the same video with no transport commands. git diff --check passed. Xcode and device tests remain pending.

## Instagram feed card containment (2026-12-29)

Full Node suite on macOS at working changes based on `33311f0`: 2136/2136 passed. The new `instagram-cards.test.js` covers card and frame styling, frame detection, pixel-width fitting without a loop, overflow resets, exclusions, dynamic insertion and the bounds audit. jsdom has no layout, so rects are stubbed. No Xcode build, simulator or device run.

## Stalled interruption recovery (2026-12-29)

All 2,137 JavaScript tests passed with no skips via npm test in Tests/js. The 103 focused checks also passed, including six new tests covering unresolved play promises, stale players and timer cleanup. git diff --check passed. Swift assertions and iPhone scenarios remain unrun.

## Interruption retries (2026-12-29)

97 checks passed across playback continuity, native ownership, bundled scripts and Sapphire Home. Eight new script tests exercise replacement, navigation, invalid retries and successful recovery. No iOS build or device test ran.

## Music dock restoration (2026-12-29)

89 checks passed across native ownership, playback continuity, Sapphire Home and bundled scripts. Source checks cover task independence, controls and session guards. The Swift timing assertions and device scenarios remain unrun.

## Stalled music skips (2026-12-29)

Linux working changes based on `2cddda7`. All 88 Node checks passed with zero skips across native-ownership, playback-continuity, sapphire-home and bundled-scripts. The timer checks inspect Swift source. Xcode and device timing checks remain pending.

## Music dock refresh after skips (2026-12-29)

Linux working changes based on `ce67b2c`. Node ran search-media-bridge, native-ownership, playback-continuity and bundled-scripts. All 919 passed with zero skips. Swift checks inspect source. Native execution and live playback remain pending.

## Seeking across track changes (2026-12-29)

Linux, working changes based on `00b6a26`. Both stale seek fixtures failed before the fix and passed afterward. Node ran search-media-bridge, native-ownership, playback-continuity and bundled-scripts with 918 passed, zero failed or skipped. Swift coverage is source-only. Live iPhone testing is pending.

## Compact music controls (2026-12-29)

Linux working changes based on `24c0499`. All 84 Node checks across native-ownership, sapphire-home, playback-continuity and bundled-scripts passed, with no skips. Dock checks inspect source. Swift boundary tests and device checks remain pending.

## Mini-player navigation clearance (2026-12-29)

Linux working changes based on `4223899`. All 82 Node checks in native-ownership, sapphire-home, playback-continuity and bundled-scripts passed with zero failures or skips. Layout checks inspect source. Swift geometry tests and iPad visual checks are pending.

## Expansion focus (2026-12-29)

Linux working changes based on `48b0e33`. Node ran native-ownership, sapphire-home, playback-continuity and bundled-scripts. All 81 passed with zero failures or skips. Focus checks inspect Swift source. Xcode and live VoiceOver checks remain pending.

## Accessible restored music focus (2026-12-29)

Linux, working changes based on `3e57b34`. The native-ownership, playback-continuity and bundled-scripts Node suites passed 40/40 with zero failures or skips. The dock checks inspect Swift source. Native compilation and VoiceOver recovery remain pending.

## Accessible immersive corner state (2026-12-29)

The edge-to-edge Close control now announces its current semantic corner in addition to exposing the “Move to next corner” action. Source-level coverage added; native VoiceOver execution remains pending.

## QF-247 background media eligibility recheck (2026-12-29)

Background resume now rechecks that the retained media element is still connected to the current document and is not hidden, inert, preview-marked, or ad-marked before resuming. Added source-level coverage; physical background/provider testing remains pending.

## QF-247 background navigation ownership (2026-12-29)

The background resume completion is now bound to the page URL captured at background entry. If navigation occurs while the page-side handoff is resolving, QuietFeed does not activate audio or unpause the replacement page. Source-level coverage added; physical background/navigation testing remains pending.

## QF-247 single-owner background handoff (2026-12-29)

Background playback now resumes only one validated media owner. If multiple retained media elements survive the background snapshot, the handoff fails closed instead of restarting competing or hidden players. Added source-level coverage; physical background/audio-route testing remains pending.

## Accessible footer unread counts (2026-12-29)

Unified footer buttons now announce visible notification badges as “N unread” (or “99 or more unread”) while keeping the badge artwork hidden from the accessibility tree to avoid duplicate announcements. The native-ownership JavaScript suite covers the source contract; native VoiceOver execution remains pending.

## RTL footer badge placement (2026-12-29)

Unified footer badges now mirror to semantic top-leading in RTL while retaining top-trailing in LTR. Added metric and source-level coverage; native RTL visual verification remains pending.

## Shared footer label policy (2026-12-29)

Footer rendering and PlatformScreen mini-player/layout reservations now use the same label-visibility policy for accessibility text size and compact-height windows. Added native metric coverage; native simulator/Split View visual verification remains pending.

## Accessible immersive navigation repositioning (2026-12-29)

The edge-to-edge Close control now exposes the same “Move to next corner” accessibility action as the mini-player, so VoiceOver and Switch Control can reposition immersive navigation without relying on drag or a context menu. The native-ownership JavaScript suite covers the source contract; device accessibility execution remains pending.

## RTL immersive navigation controls (2026-12-29)

Edge-to-edge Close/Back controls now map semantic leading/trailing positions to the correct physical side in RTL, including drag snapping and persisted corners. Added native geometry coverage and a source-level ownership assertion; device RTL verification remains pending.

## RTL semantic mini-player corners (2026-12-29)

Persisted mini-player corners now interpret leading/trailing according to the current layout direction. RTL placement and drag selection use the trailing physical side for “leading,” while LTR behavior is unchanged. The native-ownership JavaScript suite covers the source contract; RTL device verification remains pending.

## Persistent accessible mini-player position (2026-12-29)

Mini-player corner changes now persist per provider and restore on the next visit, for both drag and the VoiceOver “Move to next corner” action. The native-ownership JavaScript suite covers the persistence contract; native lifecycle and accessibility execution remain pending.

## Accessible music seek time (2026-12-29)

The music dock seek control now reports the current position and total duration as a spoken range while preserving the existing token-validated seek command. The native-ownership JavaScript suite covers the source contract; native VoiceOver/device execution remains pending.

## QF-247 final failure ownership guard (2026-12-29)

Interruption recovery now rechecks parking, active-tab handoff, interruption state, generation and URL before publishing the final resume failure/paused state. The native-ownership JavaScript suite covers both the post-play and final-failure guards; physical interruption testing remains pending.

## Accessible music transport state (2026-12-29)

The music dock Play/Pause control now reports Playing or Paused and gives the matching activation hint to assistive technologies. The native-ownership JavaScript suite covers the source contract; native VoiceOver execution remains pending.

## Accessible mini-player corner control (2026-12-29)

The floating video mini-player now exposes its current corner and a VoiceOver action to move clockwise through all four corners, preserving the existing drag behavior for touch users. The native-ownership JavaScript suite passed 14/14. Native UI execution and VoiceOver device verification remain pending.

## QF-247 post-play tab-handoff guard (2026-12-29)

Added a build-free native ownership regression asserting that asynchronous interruption recovery rechecks parking, active-tab handoff, a new interruption, generation and URL after page-side play returns. The native-ownership JavaScript suite passed 13/13. Native Swift/device execution remains pending.

## RTL sidebar mini-player geometry (2026-12-29)

Added source-level coverage for the iPad/sidebar mini-player in both reading directions. RTL now keeps the mini-player inside the trailing content column instead of mirroring it across the sidebar. The new native test is not executed in this Linux workspace; git diff --check passed.

## QF-249 live public YouTube Music structure (2026-12-29)

In a signed-out public browser session, a playing YouTube Music track exposed `ytmusic-player-bar` with one visible `.title`, one `.byline`, `#play-pause-button`, `.previous-button` and `.next-button`. A sanitized fixture matching that observed structure now passes the actual `PlayerAction.js` bridge: inspection returns title, artist, playing state and a token, and toggle accepts that token. This is evidence for the public desktop DOM only; it does not prove the iOS WKWebView structure, signed-in behavior or restored mini-player flow. QF-249 remains open for a signed-in iPhone capture and restore checklist.

## Adaptive Sapphire Home (2026-12-27)

Ran `node --test Tests/js/sapphire-home.test.js` with pinned assets. The initial run passed 33 of 38 checks. Updated stale assertions for the active-tab scene gate, shared header controls, integrated header treatment, unified navigation and Library. The revised suite passed 39 of 39 checks. `git diff --check` passed. Native tests and simulator checks remain pending.

## YouTube fullscreen rotate button (2026-12-27)

- **Build:** the app built.
- **JS:** `in-window-fullscreen.test.js` + `bundled-scripts.test.js` passed 16/16 (two new controls-visibility tests).
- **Simulator (iPhone, live YouTube):** in both orientations the button showed and hid with YouTube's controls; it rotated to landscape (portrait, after moving it below the status bar) and to portrait (landscape). One unexplained "user requested portrait" after a centre tap in the first run, with the device orientation "Unknown"; not reproduced in 3 retries.
- **Fullscreen fill (Simulator, live 16:9 video):** landscape picture went from {{101,0},{672,378}} plus a 24 pt black strip to {{80,0},{714,402}}; controls on top and responsive; exit restored the inline player ({{0,118},{402,226}}). Portrait fill measured on the first pass of the fix ({{0,324},{402,226}}, centred), not re-measured after the clip fix.
- **Not run:** Swift unit tests, device, VoiceOver.

## TV remote control pass (2026-12-27)

Both apps were driven with simulated remote keys (desktop stand-in for Android's views; desktop Chromium for Samsung and `TvNav.js` paging). Not run on a TV.

## Layout audit, first pass (2026-12-27)

- **Build:** the app and test targets built after the `UnifiedFooterTests` import fix (before the fix the test target had 174 errors).
- **Swift (full suite, `RunAllTests`):** 394 tests: 393 passed, 0 failed, 1 skipped (the live YouTube probe). The console log has no "Failed to establish communication" and reports "Test run with 367 tests in 62 suites passed".
- **New:** `ProviderChromeLayoutTests`, 6 tests, all passed.
- **JS:** `bundled-scripts.test.js` passed 4/4. The full `npm test` run did not finish within 5 minutes in this session; it is deferred, and no scripts changed.
- **Not run:** simulator, device, VoiceOver, iPad.

## Samsung TV app (2026-12-27)

The app and module were driven with remote keys in desktop Chromium with a stand-in for Samsung's API and for YouTube's page. No Tizen emulator, TV, TizenBrew or live YouTube run.

## Fire TV Sapphire app (2026-12-27)

`Tests/js/firetv-history.test.js` passed 9/9. The Kotlin source compiled against the Android 6 framework plus declared newer signatures, and a signed APK was assembled and verified without Gradle (Google's Maven was unreachable). The compiled screens were drawn and driven by simulated remote keys on a desktop stand-in for Android's views. The Gradle build, an emulator and a real Fire TV were not run.

## Facebook shared header correction (2026-12-27)

- **App build:** passed in Xcode.
- **Static diagnostics:** `Primitives.swift` has no issues; `PlatformScreen.swift` retains only its two pre-existing provider-suggestion Sendable warnings.
- **Structural audit:** no provider assigns the floating header treatment and Facebook's runtime header path uses `browserTopBar`.
- **Build for testing:** blocked by pre-existing missing `CoreFoundation` imports in `UnifiedFooterTests.swift`; no test result is claimed.
- **Not run:** simulator, physical device, VoiceOver and provider sign-in flows.

## Unified footer architecture (2026-12-27)

- **Static diagnostics:** no issues in the four new footer files, `RootView.swift` or `MediaPlaybackEngine.swift`. `PlatformScreen.swift` retains two pre-existing provider-suggestion Sendable warnings.
- **Regression coverage added:** exact heights/radii, widths, safe-area bottom distances, 3–6 item geometry and mini-player clearance in `UnifiedFooterTests`.
- **Structural check:** no Swift references remain to `ObsidianFloatingTabBar`, `PlatformNavigationBar`, `floatingTabBarMaxWidth` or `floatingTabBarClearance`.
- **Not run by owner instruction:** builds, Swift tests, JS tests, simulator, device, VoiceOver and CI monitoring.

## Unified integrated provider header (2026-12-27)

- **Build:** Xcode project build passed.
- **Swift:** `PlatformTabsTests/sapphireHeaderTreatmentsAreIntegrated()` passed 1/1.
- **Diagnostics:** no issues in `PlatformCapabilities.swift` or `PlatformBehaviorTests.swift`.
- **Not run:** simulator, VoiceOver, JS suite (no scripts changed).


## Unified footer (2026-12-27)

- **Build:** app and test targets built.
- **Swift:** `PlatformTabsTests` and `PlatformOverflowRulesTests` passed 29/29, including the new `appsWithoutProviderTabsGetQuietFeedFooterActions`; the console log shows a real run.
- **Not run:** simulator, VoiceOver, JS suite (no scripts changed).

## Back button removal (2026-12-27)

- **Build:** app and test targets built.
- **Swift:** `PlatformTabsTests` and `PlatformOverflowRulesTests` passed 28/28; the console log shows a real run ("Test run with 28 tests in 2 suites passed").
- **Not run:** simulator, VoiceOver, JS suite (no scripts changed).

## YouTube Music skin v16 (2026-12-27)

- **JS:** `youtube-music-style-adapter` and `bundled-scripts` passed 18/18.
- **Build:** the Xcode build passed.
- **Simulator:** iPhone 18 Pro, signed out, `--obsidian-demo`.
  - The "We'll create an experience just for you" line reads slate-blue (fixed in v15).
  - The song-row ⋮ "Action menu" buttons are dark slate-blue. In v15 they were still near-white.
  - The ⋮ buttons over card artwork stay white.
- **Not checked:** the hidden-header status bar and the Close accessibility check. The header never slid away on the full player, so neither could be tested.
- **Not run:** signed-in pages, VoiceOver, landscape.

## Debounce tests poll instead of sleeping (2026-12-27)

The two `ProviderSuggestionTests` debounce tests now wait up to 5 s for the loader to leave `.loading` instead of a fixed 700 ms sleep. `ProviderSuggestionTests` passed 8/8 alone. The full suite (`RunAllTests`) gave 377 passed, 0 failed, 1 skipped (378). The console log has no "Failed to establish communication".

## Full Swift suite after the Xcode restart (2026-12-27)

- **Runner check:** the console log has no "Failed to establish communication", so these are real runs.
- **`SapphireHeroQualityTests`:** 15/15 passed, including the two rim tests that had never run.
- **Full suite (`RunAllTests`):** 375 passed, 2 failed, 1 skipped (378). Both failures were `ProviderSuggestionTests` debounce timing (`loaderDebouncesAndKeepsOnlyTheLatestQuery`, `emptyOrUnavailableSuggestionsDoNotInvalidateDirectSearch`: phase still `.loading`). That suite passed 8/8 when rerun alone, so they look timing-sensitive under full-suite load; the loader was not changed this session.
- **JS:** the full `npm test` run was stopped by the owner; CI runs it on push.
- **Supersedes:** the "13 passed" entries recorded below on 2026-12-26 from cached runs.

## YouTube Music card text contrast (2026-12-27)

- **JS:** `node --test Tests/js/youtube-music-style-adapter.test.js` passed 14/14.
- **Simulator (signed out, `--obsidian-demo`):** card subtitles and song-row secondary text are now slate grey and readable. Header and dock slide away on long scrolls and return cleanly, with no stuck backdrop (this closes the earlier unverified item).

## Provider search panel and status strip (2026-12-27)

- **Swift tests:** still blocked; Xcode was not restarted (same stale `testmanagerd` path).
- **Simulator (iPhone 18 Pro, `--obsidian-demo`, signed out):** YouTube search now opens a pearl panel with no black band, typing "ocean" shows YouTube suggestions in a readable scrolling panel, and Cancel restores the page. The status-bar strip is pearl on YouTube, YouTube Music and HBO Max. Netflix's floating pill is unchanged. Header slide-away while scrolling was not observed on the pages tried (it did not hide before either in this pass), so it remains unverified.

## Provider header simulator pass (2026-12-27)

- **Swift tests:** still not runnable. Xcode's `RunSomeTests` uses a stale `testmanagerd` socket path, and command-line `xcodebuild test` fails with "Pseudo Terminal Setup Error… Operation not permitted". Needs an Xcode or Mac restart.
- **Simulator (iPhone 18 Pro, `--obsidian-demo`, signed out, owner-approved):** YouTube, YouTube Music, Spotify, Netflix, Prime Video, Instagram, Disney+, Hulu and HBO Max open, show the pearl native header (full-width bar or floating pill) with Close last, and Close returns to Home. Facebook, Paramount+, Peacock and Tubi were not in All apps in this demo state.
- **Fixed and rechecked:** header Search, provider-account and Close buttons were 14×14 pt to VoiceOver (crystal styling sat outside the Button). They are now 44×44, look unchanged, and taps near the circle edge work on YouTube and Netflix.

## Sapphire simulator pass and test-runner correction (2026-12-26/27)

- **Correction:** from 22:48 on 2026-12-26, every `RunSomeTests` run failed to reach the test runner (`testmanagerd` socket missing on the Mac), and Xcode reported earlier results as "Passed". Treat the "13 `SapphireHeroQualityTests` passed" entries below as unconfirmed. The two rim tests have never run. Restart Xcode (or the Mac) and run ⌘U.
- **Simulator (iPhone 18 Pro, `--obsidian-demo`, owner-approved):**
  - Six-tab dock: all six tabs open their own screens, with no UIKit "More" list. Library as a tab has no Done button; from Profile → Saved Library it opens as a sheet with Done. Filters keeps its scroll position across tab switches. Pass.
  - Hidden tabs leaked into the accessibility hierarchy (other tabs' bars, Form rows and Home's Resume button). Fixed with `inactiveTabAccessibilityGate()`; after the fix, Stats, Settings and Home each expose only their own content and the dock, and Settings rows still work. Pass.
  - Live hero: the cloud-city islands show, and the progress track and pearl run along the platform rim, with Play at the rim's right end. Pass.
  - Long featured titles were truncated ("A SHORT VIDEO TO CONT…"). They now step down in size and wrap to two lines, with one accessibility element. Pass.
- **Not checked:** real VoiceOver, waterfalls (not seen at phone size), the dock pill's 1–2 s highlight lag (seen once), and the provider headers.

## Hero progress on the platform rim (2026-12-26)

- **Build:** app and test targets succeeded.
- **Swift:** the 13 existing `SapphireHeroQualityTests` passed. The two new rim tests (`rimArcRunsLeftToRightInsideTheLowerHero`, `rimDragMapsBackToTheSamePosition`) reported "No result": Xcode kept running a cached test bundle without them. Their assertions were run as a code snippet instead and held (round-trip error at most 0.011). Run them with ⌘U next session.
- **Offscreen render:** the projected arc lies on the platform's front rim, and the SwiftUI track and pearl composite onto it at 62%.

## Cloud-city islands and six-tab dock (2026-12-26)

- **Build:** app and test targets succeeded.
- **Swift:** all 13 `SapphireHeroQualityTests` passed.
- **Offscreen render:** the full whale scene at 852×700, before and after; islands now show green crowns, trees, spired towers and waterfalls. Not yet seen in the running app.

## Sapphire provider header simulator audit (2026-12-26)

- **Before fix:** signed-out screenshots captured YouTube, YouTube Music, Spotify, Netflix, Prime Video and Instagram. Instagram's header and dock were clean; the other discrepancies are recorded in PROJECT_STATE.
- **Build:** succeeded after the shared pearl-header correction.
- **Swift:** three `PlatformTabsTests` header configuration tests passed.
- **Diagnostics:** `Primitives.swift` and `ObsidianGlass.swift` reported no issues.
- **Post-fix simulator:** blocked. The rebuilt app launched, but the system volume ran out of space while Xcode wrote the next interaction log, so no corrected provider screenshot exists.
- **Music dock:** unverified; signed-out YouTube Music never reached active playback and correctly reported “Mini-player unavailable.”

## Sapphire provider music dock (2026-12-26)

- **Build:** succeeded in Xcode after extracting the optical shell into a dedicated view modifier.
- **Swift:** four `MediaPlaybackEngineTests` mini-player layout tests passed.
- **Not run:** live provider playback, simulator/device visual comparison, VoiceOver and Reduce Transparency.

## Prime Video ads JS file (2026-12-26)

`node --test Tests/js/prime-video-ads.test.js` ran on its own with a 10-minute timeout, at fa04c8d. It passed 153 of 153 in 9 min 8 s. CPU use was about 1%, so nearly all the time goes on real timers rather than computation. With the other 41 files (1,905 tests at the same commit), the whole JS suite now passes: 2,058 tests.

## Switch Control controls (2026-12-26)

- **Build:** succeeded.
- **Swift:** PlatformSwitcher, PlatformTabs and PlatformCapabilities, 29 of 29 passed.
- **JS:** 1,905 of 1,905 passed across 41 of 42 files. `prime-video-ads.test.js` was not run.
- **Not run:** Switch Control was not tried on a simulator or device.

## Home tap targets (2026-12-26)

- **Build:** succeeded. The first attempt failed on a `String` passed where `LocalizedStringKey` was expected; that is fixed.
- **Swift:** HomeDashboard and SavedLibrary, 22 of 22 passed.
- **JS:** 1,904 of 1,904 passed across 41 of 42 files. `prime-video-ads.test.js` was not run.
- **Not run:** a simulator or device check of the new tap areas.
- **Browser Back and Close:** the 8×15 and 14×14 pt sizes in the simulator hierarchy are the glyph images. Both helpers already give the buttons a 44 pt frame and content shape, so they were left unchanged.

## Platform glass (2026-12-26)

- **Build:** succeeded.
- **Swift:** SapphireHeroQuality and HomeDashboard, 35 of 35 passed.
- **JS:** 1,903 of 1,903 passed across 41 of 42 files. `prime-video-ads.test.js` was not run.

**Offscreen SceneKit renders** (RunCodeSnippet, `SCNRenderer.snapshot`, full quality):
- Hiding all platform glass removed the white band.
- Hiding any single part (wall, floor, bevel or rings) did not.
- These made no difference:
  - roughness;
  - removing emission;
  - the shader alone;
  - unlit lighting alone;
  - lower opacity alone.
- Unlit glass with the clear blue premultiplied tint gave a thin, clear rim, both in the whale scene and in the headphones scene.

Not yet viewed in the running app on the simulator.

## Headphones model and platform rim (2026-12-26)

- **Build:** succeeded.
- **Swift:** SapphireHeroQuality and HomeDashboard, 35 of 35 passed.
- **JS:** 1,902 of 1,902 passed across 41 of 42 files. `prime-video-ads.test.js` was not run.

**Simulator** (owner-approved, iPhone 18 Pro, signed out):
- **Headphones:** the headband is a smooth arc in the hero and while rotating in 3D Preview, and both cups are solid. The yokes soften the band-to-slider join, but a small step remains on the right.
- **Platform rim:** still a thick, bright white band. Premultiplying the glass shader with a bluer tint and lower emission, then halving the wall thickness, made no visible difference. Both were reverted.
- The whale 3D Preview and the hero animation are unchanged.

## Live hero rectangle (2026-12-26)

- **Build:** succeeded.
- **Swift:** SapphireHeroQuality and HomeDashboard, 35 of 35 passed.
- **JS:** 1,901 of 1,901 passed across 41 of 42 files, including the new QF-UI-028 check. `prime-video-ads.test.js` was not run.

**Simulator** (owner-approved, iPhone 18 Pro, signed out, no reinstall):
- **Home, For you:** no rectangle. The sky, soft clouds, faint sun shafts and the orbit ring are visible, the whale is lit properly, and the scene animates.
- **3D Preview:** the whale shows colour and shading.
- **Watch:** the hero is clean.
- **Found:** the Listen headphones model has an angular headband and ring-shaped ear cups, and the portal pedestal is a bright, flat white (QF-UI-029).

## Sapphire Home simulator pass (2026-12-26)

**Build and tests (after merging origin/main):**
- The app build succeeded.
- Swift: SavedLibrary, HomeDashboard and SapphireHeroQuality, 35 of 35 passed.
- JS: 1,900 of 1,900 passed across 41 of 42 files, including the new frozen-hero check. `prime-video-ads.test.js` was not run because it exceeds the time limit.

Simulator: owner-approved, iPhone 18 Pro, iOS 27.2, fresh install, signed out.

**Pass:**
- Onboarding: two pages, hero corners rounded, platform selection works.
- The app icon.
- The Home wordmark sits inline.
- Channel taps, the 3D Preview sheet, the Live 3D switch, and collapse and expand.
- QF-UI-026: three taps each on "All apps" and "Close" never selected Social.
- At AX3, the Stats x-axis has no overlap (Week 20/22/24/26, Month 6/13/20).
- At AX3, Library titles align at x 92.3 after the fix.
- Watch Later opens with Done and closes.
- The Tabs sheet with two tabs shows the selected row, a swipe Close action and Close All.
- Under Reduce Motion, the Blocking shield is still.
- Under Reduce Motion, the hero after the fix: 0.00% pixel change over 3 s, after scrolling and across channel changes. The animation resumes with Reduce Motion off.

**Found:**
- Before the fix, the whale moved under Reduce Motion (8–10% of the hero changed).
- The live hero shows a hard-edged white rectangle (QF-UI-028).

**Not run:** VoiceOver. The VoiceOver row in the simulator's Settings did not open.

## iPhone YouTube in-window fullscreen (2026-12-26)

`node --test Tests/js/in-window-fullscreen.test.js Tests/js/fullscreen-presentation.test.js Tests/js/bundled-scripts.test.js`: 29 of 29 passed. Xcode `BuildProject` succeeded.

Debug build on the owner's iPhone, YouTube, signed-in state not recorded. Each step was verified from screenshots, `[QF-FULLSCREEN]` console geometry, and the owner's reports:
- AVKit's player moved while scrubbing (before the change).
- In-window fullscreen then filled the screen with YouTube's controls.
- The action row no longer covered the seek bar.
- YouTube's button exits.
- The rotate button works.
- The owner reported "all good".

Not run: Swift unit tests, UI tests, other providers, PiP, background, VoiceOver, iPad.

## Fullscreen displacement in the simulator (2026-12-26)

Xcode `RunSomeTests` on the iPhone 18 Pro simulator, scheme MyApp, offline `-QFTestFullscreen` fixture in WebKit element fullscreen. FullscreenGestureTests: `testDiagonalSeekDoesNotMovePlayer`, `testDownwardDriftingSeekKeepsPlayerStillAndPresented` and `testFastLeftwardSeekKeepsPlayerStill` passed, 3 of 3. Each reported "Stable seek" with fullscreen still presented, so neither the page check nor the native probe saw movement.

The first run of the third test started off the thumb and reported "No seek". It was rewritten to start on the thumb, not counted as a pass. Not run: physical iPhone, real providers, rotation and the 40 device cases.

## Fullscreen seeking (2026-12-26)

18 focused Node checks passed in a source subset, including 14 fullscreen cases and four bundle checks. The full repository suite was not run. Local Chromium lacked its executable. Xcode, UI tests and live playback remain pending.

## Sapphire accessibility pass (2026-12-26)

- **Build:** the app build succeeded, before and after merging e275588.
- **Swift:** SavedLibrary and HomeDashboard, 22 of 22 passed.
- **JS:** 1,871 of 1,871 passed across 41 of 42 files after the merge, including the new accessibility-size check. `prime-video-ads.test.js` was not run (it exceeds the time limit).

Simulator (owner-approved, iPhone 18 Pro, iOS 27.2, signed out):
- **Increase Contrast + AX3:**
  - Before the fixes, Filters names broke mid-word and Stats and Library text was hyphenated, with an uneven Library grid.
  - After the fixes, all of these were re-checked and are fixed.
  - The Stats x-axis labels overlapped. The day-only fix is checked only by the build and the source test.
- **Dark mode:** the app stays in its light Sapphire appearance and is legible.
- **Reduce Visual Effects:**
  - Before the fix, the Home scroll view was 535pt wide on a 402pt screen, so the page was clipped on both sides.
  - After the fix, it measures `{0,0,402,874}` and nothing is clipped, both before and after scrolling.
  - With the setting off again, Home looks normal.
- **Reduce Motion:** not tested. Writing the setting with `defaults` did not take effect, and resetting it was blocked by the sandbox.
- **VoiceOver:** not run.

## Cinematic Home (2026-12-26)

Six focused node:test checks in sapphire-home.test.js passed for Home defaults, layout, preview actions, scene lifecycle, crystal tiles and compact navigation. No simulator or Swift build in this run.

## Five-tab bar (2026-12-26)

App build succeeded. HomeDashboard, SavedLibrary and NativeIntegration: 28 of 28 Swift tests passed. JS: 1,869 of 1,869 passed across 41 of 42 files, including the new five-tab check. `prime-video-ads.test.js` was not run because it exceeds the time limit.

Simulator (owner-approved, iPhone 18 Pro, iOS 27.2):
- the bar shows Home, Filters, Blocking, Stats and Settings;
- each tab opens its own screen, and Settings shows directly with no More button;
- Profile → Saved Library opens Library as a sheet, and its new Done returns to Home.

Found: QF-UI-027 (suspected Selected trait on "Completed").

## Sapphire simulator validation pass (2026-12-26)

Simulator UI run (owner-approved), iPhone 18 Pro simulator, iOS 27.2, signed out, by automated interaction.

**First walk:**
- Home, All Platforms, Profile, Notifications, Edit Home, Focus, Blocking, Stats, Automation and Search rendered without layout breaks.
- Issues found: teal leftovers, the Filters search field showing content through, Automation title truncation, no Done on Focus and Automation, the hourly Stats axis, "1 sessions", the More-tab navigation (QF-UI-025) and suspected stray Social taps (QF-UI-026).
- Not reached: onboarding (already completed on this simulator).
- Not tested: accessibility settings, dark mode and VoiceOver.
- Side effect: one stray tap briefly opened Spotify signed out, which may have added a recent entry or usage session on this simulator.

**Re-check after fixes:** Home colours, Focus Done, the Filters edge, the Stats day axis, the "1 session" row, Automation's inline title with Done, and Search platform logos all passed. Two notes remain:
- The frosted bar above Filters' search still shows faint blurred content; this is the system bar material.
- Week Usage shows 0:00 for about 11 s of use, because the formatter shows hours and minutes.

**Automated tests:**
- App build succeeded.
- HomeDashboard and ObsidianGlassWebToken: 13 of 13 Swift tests passed.
- JS: 1,868 of 1,868 passed across 41 of 42 files. `prime-video-ads.test.js` was not run (it exceeds the time limit).

## Sapphire sheets (2026-12-26)

App build succeeded. HomeDashboard: 9 of 9 Swift tests passed. JS: 1,868 of 1,868 passed across 41 of 42 files, including the new sheets check. `prime-video-ads.test.js` (unchanged) was not run because it exceeds the tool's time limit. The new "Sapphire profile sheet" and "Sapphire notifications sheet" Xcode previews rendered on the iPhone 18 Pro simulator. Not verified: Focus quick start, Facebook More, Automation & Shortcuts, VoiceOver, large text and device.

## Sapphire Onboarding and Browser tabs (2026-12-26)

App build succeeded. BrowserSessionEngine: 9 of 9 Swift tests passed. JS: 1,867 of 1,867 passed across 41 of 42 files, including the new Onboarding/Tabs check. That check failed once, on its own too-short regex window, and passed after the fix. `prime-video-ads.test.js` (unchanged) was not run because it exceeds the tool's time limit. The Welcome and Pick Platforms Xcode previews rendered on the iPhone 18 Pro simulator. Not verified: the Tabs sheet (no preview), the tab error panel, VoiceOver, large text and device.

## Sapphire All Platforms and Edit Home (2026-12-26)

App build succeeded. HomeLayoutDraft and HomeDashboard: 13 of 13 Swift tests passed. JS: 1,866 of 1,866 passed across 41 of 42 files, including the new All Platforms/Edit Home check. `prime-video-ads.test.js` (unchanged) was not run because it exceeds the tool's time limit. The new "Sapphire Edit Home" and "Sapphire app tiles" Xcode previews rendered on the iPhone 18 Pro simulator. Not verified: All Platforms inside Home with "All apps" open, drag reordering, the detailed layout inside glass groups, VoiceOver, large text and device.

## Sapphire Search and Library (2026-12-26)

App build succeeded. SavedLibrary, MusicLibraryCounts and WatchLaterLink: 19 of 19 Swift tests passed. JS: 1,865 of 1,865 passed across 41 of 42 files, including the new Search/Library check. `prime-video-ads.test.js` (unchanged) again ran longer than the tool's time limit and was not completed. The new "Sapphire Library" Xcode preview, with sample data, rendered crystal shortcut tiles and tilted Recently Added cards on the iPhone 18 Pro simulator. Not verified: Search results (no preview), real thumbnails, shelf rows, VoiceOver, large text and device.

## Sapphire app screens (2026-12-26)

App build succeeded. SapphireHeroQuality and ObsidianGlassWebToken: 7 of 7 Swift tests passed. JS: 1,864 of 1,864 passed across 41 of 42 files, including the new Blocking/Stats check. `prime-video-ads.test.js` (129 slow tests, unchanged here) did not finish within the tool's time limit: 25 tests had passed, with no failures, when it was stopped. Xcode previews rendered Blocking, Stats (empty state) and Settings on the iPhone 18 Pro simulator. Not verified: the Stats chart with recorded data, an active Focus session's spinning rings, VoiceOver, large text and device.

## Sapphire provider docks (2026-12-26)

App build succeeded. PlatformTabs and ObsidianGlassWebToken: 27 of 27 Swift tests passed. Five palette expectations that had been stale since 59f4814 were updated to the Sapphire palette: the border token, the base tokens, Reduce Transparency, Increase Contrast and the SwiftUI colours. Full JS suite: 2,016 of 2,016 passed. An Xcode preview rendered the Hulu labeled dock and the Instagram icon-only dock. Not verified: live provider pages, landscape, large text and VoiceOver.

## Sapphire provider headers (2026-12-26)

App build succeeded. PlatformTabs, CandidateSearchRoute, PlatformHeaderMenuRules and PlatformOverflowRules: 32 of 33 Swift tests passed, including the new `sapphireHeaderTreatmentsFollowTheReferenceBoards`. The failure is `borderTokenIsTheGlassSurfaceEdge`, which predates this change: it still expects the old cyan border token `rgba(0, 223, 255, …)`, while the Sapphire palette from 59f4814 produces `rgba(24, 69, 217, …)`. Full JS suite: 2,015 of 2,015 passed. An Xcode preview rendered the Netflix, Hulu and YouTube headers. Not verified: live provider pages, scrolled content under the integrated fade, landscape, large text and VoiceOver.

## Sapphire waveform, crystal tiles and spatial cards (2026-12-26)

App build succeeded. 38 Swift tests passed: SapphireHeroQuality, HomeDashboard, MediaPlaybackEngine (including dock layout) and PlayerSessionRecovery. Full JS suite: 2,014 of 2,014 passed, with two new Sapphire checks. Xcode previews rendered the waveform and Home (iPhone 18 Pro simulator). Not verified: the dock with live music, legibility of the waveform behind text, VoiceOver, scroll performance, and the tilted cards' hit areas on device.

## Sapphire live Home hero (2026-12-26)

App build succeeded with no warnings in the new file. 3 Swift `SapphireHeroQualityTests` passed. Full JS suite: 2,012 of 2,012 passed, including a new Sapphire Home check. Xcode previews rendered the scene alone and on Home (iPhone 18 Pro simulator). Not verified: device rendering, frame rate, thermal behaviour, motion parallax, tap ripples on touch, VoiceOver and screenshot comparison.

## Sapphire 3D preview (2026-12-26)

64 targeted Node checks passed across the Sapphire Home, Sapphire glass, rounded content and YouTube adapter suites. Five Home checks passed after the final viewport sizing change. Standalone canvas mesh test covered rendering, drag, left rotation, reset and animation controls. No iPhone build or SceneKit device rendering verified.

## Sapphire Home composition (2026-12-26)

62 targeted Node checks passed for sapphire-home, sapphire-glass, rounded-content and youtube-style-adapter. The three Home checks verify source structure, preference wiring and JPEG resources. Xcode, screenshot comparison and VoiceOver remain pending.

## V6.16 D11 user pause on iPhone (2026-12-26)

Debug build at 669aca8, `ad-mode mode=standard`, engine bytes=135295.
- `ad-start countdown=105s position=pre-roll`, `media=untouched`.
- User pause during the ad (`pause ad=yes t=18s`), then the user's play resumed at the same position (`playing ad=yes t=18s`). `ad-end lasted=161s`, about 56 s longer than the countdown, so playback stayed paused until the user pressed play.
- User pause in content (`pause ad=no t=111s`) with no later `playing` event, and the user reported no automatic restart. No engine resume or press was logged apart from `stay_in_quietfeed` at t=0.

**D11: pass** (Standard). The Strict "late Watch ad" part is not applicable, because no native caller selects Strict.

## V6.16 D01 acceleration, run 8 (2026-12-26)

Debug build at 9188c15 with `-QFPrimeExperimentalAcceleration` (local scheme edit, reverted afterwards). Engine bytes=135295. The log shows `ad-mode mode=accelerate`.
- Playback resumed at t=26s with no ad. The user then seeked to t=2513s.
- `ad-start countdown=15s position=mid-roll`, then `acceleration-requested` once. Prime then reset the rate: `acceleration-restored reason=rate-reset rate=ok audio=ok` and `acceleration-reverted reason=rate-reset`.
- `handling-end mode=accelerate reason=ad-ended outcome=not-removed`, then `ad-end lasted=16s content=playing`.
- A second seek to t=3513s reached the episode end and Prime's next-episode page. No engine press or seek was logged.

**D01 (acceleration): pass as a rollback.** One request, original audio and rate restored, no retry. Prime enforces real-time ads in the web player, so acceleration does not shorten them.

## V6.16 D01 acceleration attempt, runs 6–7 (2026-12-26)

Run 6 (Standard): `ad-start countdown=135s position=pre-roll`, `media=untouched`, then `ad-end lasted=135s content=playing` and a user pause at t=147s. Same result as run 5.

Run 7: the MyApp scheme was edited locally to pass `-QFPrimeExperimentalAcceleration` (not committed). The log shows `ad-start countdown=40s`, then `ad-end lasted=40s content=playing`, with no acceleration events. The ad ran at real time and was untouched. The engine had no mode log, so it is unknown whether the argument reached the app. `event=ad-mode mode=<enum>` was then added; `npm test` passed 1990/1990. The D01 acceleration result is **not yet observed**.

## Sapphire glass (2026-12-25)

59 tests passed across the YouTube adapter and provider suites. The initial push exposed an active chip contrast contract failure, corrected by restoring the foreground and background roles. The Prime file exceeded the 360 second runner limit with over 409 seconds of explicit fixture waits. The runner limit is now 720 seconds without changing any assertions. Of the 59, 40 tests passed in the targeted rounded-content and sapphire-glass Node suites. Registry lifecycle fixtures cover 28 providers. Chromium was unavailable and the iOS build, signed-in WebKit and device screenshots remain unverified.

## V6.16 D01 on iPhone, run 5 (2026-12-25)

Debug build at 0614f26, Standard mode, engine bytes=135165 (sha256 0cbc5a00…, matching the local file).
- First open: `rule-click rule=stay_in_quietfeed t=0s`, then `playing t=160s`, so Prime resumed a saved position.
- Started over: `rule-click` at t=0s, `playing t=0s`, then `ad-start … countdown=37s position=pre-roll` and `ad=yes media=untouched attempted=no`. Next came `stalled ad=yes t=9s ready=4 buffered=326s` (no `deadlock-suspect`, so no "Playback stuck" banner), then `ad-end lasted=37s content=playing`, and a user pause at t=52s.
- No seek, skip or fast-forward by the engine.

User report: "first ad came and stop at 10 seconds". That matches the `stalled` event at t=9s, but whether the picture froze and for how long is not yet confirmed. Follow-up from the user: the entire ad was watched, and the show then played. **D01 (Standard): pass.** The ad was detected, nothing was pressed or written to the media, and content followed. Acceleration (`-QFPrimeExperimentalAcceleration`) was not run.

## Facebook feed dialogs clear card clipping (2026-12-25)

The new native-dialog fixture failed on the baseline because the fixed card still reported clipped overflow. After the fix, `node --test Tests/js/rounded-content.test.js` passed 24/24 and `node --check QuietFeed/Web/Scripts/RoundedContent.js` passed. No iOS build or device test ran for this change.

## V6.16 D01 on iPhone, run 4 after the overlay fix (2026-12-25)

Debug build at 0839878 on Karunakar's iPhone, Standard mode, engine bytes=134819 (sha256 e499d3fc…, matching the local file). Detection: **pass**. The log shows `ad-start signal=player skip=none countdown=90s t=1016s position=mid-roll` and `[QF-AD] ad=yes kind=provider-enforced media=untouched attempted=no`. The ad label, the ad timer and the overlay's `skip_w_##_w` control were all reported `player=inside`, and the control was not pressed. The buy-box badges stayed `player=outside`. End of break, read once the console had flushed: `ad-end lasted=91s content=playing`, followed later by a user pause at t=1155s. User report: "first ad skipped, looks like forwarded till second ad". The log shows playback at t=52–67s with `ad=no`, then `waiting t=1016s seeking=yes`. No engine skip, fast-forward or seek was logged. The one unlogged engine press (the `stay_in_quietfeed` click rule) now logs `event=rule-click rule=<key>` on Prime. The cause of the jump is **unproven**, and D01 stays open.

## V6.16 D01 on iPhone, run 3 and overlay fix (2026-12-25)

Run 3 (f0587a0, engine bytes=133705): `probe-player` was `div.dv-player-fullscreen<body`. The ad label, the ad timer and the overlay controls met it at `up=0` (`known=yes`) but were nested under an inner match. The buy-box "w ad w" badges met at `body` (`known=no`). The fix (216d860) was reproduced first: the live-layout test failed before it and passes after. Four new D01 tests were added, and the first ownership attempt broke two existing guards, which pass with the ordered-nesting rule. `npm test` passed 1987/1987 with 0 skipped. The device re-check is pending.

## V6.16 D01 on iPhone, run 2 with the probe (2026-12-25)

Debug build at 7a7d444 on Karunakar's iPhone, Standard mode, ad diagnostics on, engine bytes=132567. D01: **fail (detection)**. A preroll played and was left untouched, as Standard mode should do, but the engine never reported an ad. The probe found the live markers visible and `player=outside`: a text label `ad` and `span.atvwebplayersdk-ad-timer-remaining-time` (`#:##`). The probe was then extended with `probe-player`, and with `up`, `meet` and `known` showing where a label meets the player. `prime-video-ads.test.js` and `bundled-scripts.test.js` passed 151/151. No detection fix yet.

## V6 validation and rounded-content triage (2026-12-25)

Xcode RunAllTests (scheme MyApp) at e4b37ec: 356 tests, 355 passed, 0 failed, 1 skipped (YouTubeObsidianAppearanceProbe, a live-network probe). Bisecting RoundedContent.js history placed the stale fixtures at b87a000 (Reels and TikTok), 2e3ae2e (LinkedIn) and 39ad918 (Facebook fitting, with jsdom `document.hidden` true). The fixtures were updated and a QF-218 hidden-document regression test was added. `npm test` in Tests/js passed 1980/1980 with 0 skipped.

## V6 final native validation (2026-12-25)

Xcode BuildProject (build for testing, scheme MyApp) succeeded at 1684b76. RunSomeTests passed 13/13: PrimeUILeaseTests 3/3 and PlaybackContinuityTests 10/10, with 0 failed and 0 skipped. The full Swift suite was not run in this session.

## V6.17 Fire TV audit and V6.18 provider adapters (2026-12-25)

Tests/js/provider-adapters.test.js passed 12/12 on illustrative markup, not captured provider pages. It was green before and after, as a guard. Two new Spotify fixtures failed against 995d83a (unmute re-muted, newer mute overwritten) and pass now. The full `npm test` passed 1973 of 1979. The 6 failures are the known rounded-content baseline. No Fire TV build (no Java runtime) and no provider device tests.

## V6.16 Prime device validation suite (2026-12-25)

Tests/js/prime-device-plan.test.js passed 2/2. It checks that the checklist covers all twelve V6.16 acceptance scenarios, says "prepared, not run", and leaves V6.16 at `device`. No device test was executed.

## V6.15 Prime testing laboratory (2026-12-25)

`node --test Tests/js/prime-lab.test.js` passed 4/4 with 0 skipped. It covers 7 faults × 5 policies × seeds 1–12, all with zero violations and zero false actions. A reconstructed uncontained engine reproduced `uncaught-exception` under `ready-throw`. The minimizer is deterministic, and the differential accepts an identical candidate and flags a regressing one. `node Tests/js/twin/prime-lab.js a73e773 12`: total 480, pass 480, fail 0, skip 0. The full `npm test` passed 1957 of 1963. The 6 failures are the known rounded-content baseline.

## V6.14 Prime bounded model check (2026-12-25)

Model check results: depth 3 was clean in `node --test Tests/js/prime-model.test.js` (3/3, including 8 retained sequences). Depth 4 was clean (Strict 6,561 and Conceal 4,096 sequences) and depth 5 was clean (Strict 59,049 and Conceal 32,768), both via the CLI. Before the fix, Strict depth 3 produced 4 counterexamples (`ad → resume → gap`, `ad → user-play → gap`, `ad → gap → user-play` and `ad → resume-twice → gap`: pauses 2 ≠ 1). All four were reproduced on an e82a490 worktree. The first two driver runs also flagged "stale" commands, which were a driver error (the current token used as stale) and were corrected. After the fix, the Prime suites, twin and model passed 161/161.

## V6.13 Prime failure quarantine (2026-12-25)

Five new quarantine fixtures were added. Four failed against 499613f: mute throws, mute ignored, mute freeze and Strict pause throws. The user-override and fresh-document guard passed on the baseline. One new fixture first failed because the test itself was frozen (jsdom media never advanced); it was corrected to advance content between breaks. After the fix, prime-video-ads, prime-settings-bridge and prime-twin passed 158/158.

## V6.12 Prime digital twin (2026-12-25)

Tests/js/prime-twin.test.js passed 6/6. It checks sanitized scenarios, identical traces for the same seed under all five policies, zero commands for observe-only, zero violations and zero false actions for every policy over seeds 1–12, and that shadow candidates are gated. A negative control, an engine patched to skip the Conceal mute restore, was caught as `muted-after-ad`. These are simulated results only.

## V6.11 Prime adaptive strategy (2026-12-25)

Four new "Prime strategy" fixtures were added. "Rejection survives a player gap" failed against 2086e57: two rate requests in one break. The inert-16x, Skip-preferred and handling-off fixtures passed on the baseline and are kept as guards. After the fix, prime-video-ads plus prime-settings-bridge passed 147/147.

## V6.10 Prime ad classification (2026-12-25)

Eighteen new "Prime classify" fixtures were added. Twelve failed against a36877f before the change: ten localized labels, the localized Skip Ad and Skip Intro test, and the segment test. Six false-positive guards passed on the baseline and still pass. Afterwards the full `npm test` passed 1935 of 1941. The 6 failures are the known rounded-content baseline failures. No live localized Prime page was tested.

## V6.09 Native watchdog (2026-12-25)

Three new "Prime watchdog" JS fixtures failed against 3d05792 before the fix: player closed while stuck, pagehide while stuck, and the stall-renewal lease. After the fix, prime-video-ads plus prime-settings-bridge passed 125/125. Three `PrimeUILeaseTests` were added to QuietFeedTests/PlaybackReliabilityTests.swift. They are not executed yet; Xcode live diagnostics showed no new issues in either Swift file.

## V6.08 Prime monitoring (2026-12-25)

Five new "Prime monitor" fixtures failed against 0a411af before the change: the twelve-signal snapshot with missing and throwing APIs, a hidden page, a frozen picture during acceleration, a frozen picture under Conceal, and a background gap. After the change, prime-video-ads plus prime-settings-bridge passed 122/122 and `node --check` passed. No device or WKWebView check of the frame counter.

## V6.07 Prime transactions and compensation (2026-12-25)

Five new "Prime compensation" fixtures were added to Tests/js/prime-video-ads.test.js. Three failed against 0a91f0c before the fix: Conceal unmute then mute between checks, the same during acceleration, and a user rate change during acceleration. Two passed on the baseline and are kept as guards: a throwing rate restore still restores audio, and one throwing element does not block the other. After the fix, `node --check` passed and prime-video-ads plus prime-settings-bridge passed 117/117. No Xcode build or device run.

## V6.06 Prime session fencing and user intent (2026-12-25)

Four new regressions in Tests/js/prime-video-ads.test.js ("Prime fence: …") failed against 7f411e3 before the fix: stale Show player, play-then-pause followed by a late Watch ad, title switch with a pending stop, and Show player carried to another title. After the fix, `node --check QuietFeed/Filtering/FilterEngine.js` passed, and prime-video-ads plus prime-settings-bridge passed 112/112 under Node with jsdom. The full `npm test` run in Tests/js passed 1904 of 1910. The 6 failures are all in rounded-content.test.js, and the same 6 fail on unmodified 7f411e3 in a separate worktree. No Xcode build or device run.

## V6.05 Prime settings delivery (2026-12-25)

Based on 1a1163d0. Six bridge regressions failed on baseline. Node 24 and jsdom passed all eight prime-settings-bridge cases including the exact JavaScript bodies embedded in WebModel. The first parallel Prime fixture run passed 98 of 100. Two timing-sensitive concealment checks failed. Both affected groups passed unchanged at lower concurrency (7/7 and 14/14), yielding 100 distinct passing Prime fixtures. Both phase selector tests passed. FilterEngine passed node --check and tree-sitter-swift parsed WebModel without syntax errors. No Swift type check, Xcode build, full provider suite or live device run.

## V6.04 Prime action validation (2026-12-25)

Baseline 04b63b29. Six new regressions failed against the baseline. The final Node 24 / jsdom run of Tests/js/prime-video-ads.test.js passed 100 cases in disjoint name groups, including nine new action-validation fixtures. Both v6-plan.test.js cases passed and the selector printed V6.05. Zero failed or skipped. FilterEngine.js passed node --check. No full cross-provider suite, Xcode build or signed-in device validation.

## Reddit menu recovery after comments close (2026-12-25)

Both fading-dialog regressions failed on the baseline. The final run of `node --test --test-force-exit Tests/js/reel-app-prompts.test.js` passed 43/43 on Node 24.24.0. The preceding run had one intermittent TikTok backdrop fixture failure that passed on rerun. The separate baseline run of `rounded-content.test.js` passed 16/22. Reddit script syntax passed `node --check`. iOS build, signed-in playback and VoiceOver checks remain pending.

## V6.03 Prime break coordination (2026-12-25)

Baseline 51775a8. Three new coordinator cases failed on the baseline. Node 24 with jsdom passed 90 Prime cases in disjoint groups. A fourth regression exposed synchronous teardown during resume. After adjusting cleanup, reran all nine coordinator and Strict cases including that regression. In total 91 distinct Prime cases and two phase-selector tests passed, zero skipped or failed in the final checks. Syntax check passed. No native build, full cross-provider run or signed-in device testing.

## Prime Video V6 plan and acceleration isolation (2026-12-25)

Baseline 1fa69d1, Node 24 and jsdom. All three new quarantine cases failed before the change. Afterward, 87 Prime fixture tests passed in disjoint name groups and both phase selector tests passed. Zero failed or skipped. FilterEngine.js passed node --check. No Xcode build, full cross-provider run or signed-in device verification.

## Prime Video playback safeguards (2026-12-25)

Based on 3c3f66cd, Node 24 / jsdom, Tests/js/prime-video-ads.test.js in disjoint groups: 74 existing and 10 new tests passed, zero failed or skipped in the final runs. The first five new cases reproduced failures on the original engine. Corrected the deadline fixture to install its clock before boot. Both changed JavaScript files passed node --check. No Xcode build, signed-in Prime playback, or full cross-provider suite run.

## QF-250 — Episode shortcuts with duplicate player controls (2026-12-25)

The seven long-form provider fixtures failed on the baseline and passed with the fix. Each checks that a pending player action expires, a fresh action scrolls to the Episodes heading, and neither duplicate player control receives a click. The search and media bridge suite passed 865/865 on Node 24.24.0 using `node --test --test-force-exit --test-timeout=360000 Tests/js/search-media-bridge.test.js`. iOS builds and live provider checks were deferred.

## QF-248 — Continuity simulator subset (2026-12-25)

iPhone 17 simulator, iOS 27.2, YouTube Music signed out, driven through Xcode device interaction:

| Step | Result | Evidence |
|---|---|---|
| Settings toggles shown, on by default, persisted | PASS | Turned off, left, returned: still off; turned back on |
| YouTube Music plays | PASS | Pause shown; 0:05 → 0:18 |
| Close Instagram → music restored and resumed | PASS (after fix) | 0:11 before → 0:41 after; full page opened ~3 s later |
| Setting off → not restored | PASS | No mini-player or page after close |
| Background 28 s | PASS | 2:15 → 2:43, Pause still shown |
| Tab bar after restore | FAIL → fixed | Taps were blocked by the docked web view; after the fix the tab bar works |
| Diagnostics show the new entries | NOT OBSERVABLE | No real interruption is possible in the simulator |
| Dock controls after restore | NOT OBSERVABLE | `inspect` returns no track on live YouTube Music (open defect) |

Xcode build-for-testing passed. Swift 21/21 (`PlaybackContinuityTests`, `PlayerSessionRecoveryTests`). Not run: the physical-device steps (calls, FaceTime, Siri, alarm, other apps, AirPods, Bluetooth, CarPlay, Lock Screen), a simulator re-check of the invisible-while-waiting change, and a live probe of `PlayerAction` (headless Chrome would not start in this environment).

## QF-247 — Playback continuity after interruptions (2026-12-24)

Xcode build-for-testing passed. Swift 32/32: `PlaybackContinuityTests` (10 new: call ends with and without a resume signal, manual pause before the call, setting off, unsupported providers, navigation/parking, app versus system deactivation, bounded attempts, settings defaults, tap-to-resume hint), `PlayerSessionRecoveryTests`, `PlaybackRecoveryDiagnosticsTests`, `MediaErrorDiagnosticsTests`. JS: `playback-continuity.test.js` 4/4 (the shipped resume script: verified resume, already playing, rejected play(), and no guessing between players, ended, muted, preview or sourceless media); `search-media-bridge` + `bundled-scripts` 862/862. Not run: simulator UI or any physical-device scenario in the PLAYBACK.md checklist (calls, FaceTime, Siri, other apps' audio, AirPods/Bluetooth/CarPlay routes, lock screen, background).

## QF-246 — Suggestions with QuietFeed's hidden YouTube header (2026-12-21)

Headless Chrome on live m.youtube.com (iPhone user agent, signed out) with the app's `display:none` header rule: before the fix, "Telugu" returned `empty`; after it, "Telugu" and "हिंदी" returned live suggestions. YouTube Music with its app hiding rule returned live suggestions without changes. JS: 11/11 passed (`provider-suggestions` including a new hidden-header and cancel-restore regression, `bundled-scripts`). Xcode build-for-testing passed; Swift `ProviderSuggestionTests` 6/6 passed. Not run: the app in WKWebView, signed in.

## QF-245 — Live suggestion selectors fixed (2026-12-21)

The shipped `ProviderSuggestions.js` ran against live m.youtube.com and music.youtube.com in headless Chrome (iPhone user agent, signed out). It returned 12 live suggestions on YouTube for "Telugu", "Telugu songs" and "हिंदी गाने"; on YouTube Music it returned 11 for "Telugu" and 10 for "తెలుగు పాటలు". The `cancelProviderSuggestions` cleanup closed both boxes and cleared both fields. JS: 868/868 passed (`provider-suggestions`, `bundled-scripts`, `search-media-bridge`; fixtures rebuilt from the live markup). Xcode build-for-testing passed; Swift 10/10 passed (`ProviderSuggestionTests`, `PlatformSearchRouteTests`). Not run: the app in WKWebView, a signed-in session, VoiceOver, landscape.

## QF-244 — Live YouTube and YouTube Music search suggestions (2026-12-21)

Xcode build-for-testing passed with no warnings in the changed files. 20/20 Swift tests passed: `ProviderSuggestionTests` (6 new: parsing, de-duplication, 12-row cap, Telugu/Hindi highlighting, 300 ms debounce, stale-reply and offline handling), `PlatformSearchRouteTests` and `LocalSearchTests`. JS: `provider-suggestions.test.js` (6 new) and `bundled-scripts.test.js` passed (10/10). The full JS suite gave 1846/1853 on Node 24.15.0. The 7 failures (`rounded-content.test.js` ×6, `reel-app-prompts.test.js` Reddit fading sheet ×1) reproduce on unmodified `bd3a00e` in a clean worktree, so they predate this change. Not run: live signed-in YouTube/YouTube Music suggestion markup, simulator UI, VoiceOver, landscape, device voice search.

## QF-243 — Unambiguous music track metadata (2026-12-21)

858/858 passed: `node --test --test-force-exit --test-timeout=360000 search-media-bridge.test.js` from `Tests/js` (Node 24.24.0). Four new fixtures cover Spotify, Amazon Music, Pandora and YouTube Music. All four failed on baseline by returning the first visible stale title, then pass after the fix by withholding dock state during ambiguity and recovering the current title after the stale row is hidden. No iOS build, Swift/Xcode test, live account/provider, accessibility, background/PiP or CarPlay validation was performed.

## QF-242 — Hidden social draft visibility (2026-12-21)

854/854 passed: `node --test --test-force-exit --test-timeout=360000 search-media-bridge.test.js` from `Tests/js` (Node 24.24.0). Seven new fixtures cover Facebook, Instagram, X, Threads, Reddit, TikTok and LinkedIn. All seven failed on the baseline hidden-wrapper case and pass after the fix; each confirms that transparent retained drafts do not block navigation, that making the composer visible invalidates the pending shortcut, and that draft text is neither cleared nor submitted. No iOS build, Swift/Xcode test, live account/provider, accessibility, background/PiP or CarPlay validation was performed.

## QF-241 — Stable global guide shortcut priority (2026-12-21)

847/847 passed: `node --test --test-force-exit --test-timeout=360000 search-media-bridge.test.js` from `Tests/js` (Node 24.24.0). Two new Tubi/Pluto regressions cover a player-local Live TV control preceding the global guide and verify that discovery is passive and selection activates only the global navigation. The complete shared search/navigation/media bridge suite passed. No iOS build, Swift/Xcode test, live provider/account, accessibility, background/PiP or CarPlay validation was performed.

## QF-240 — Restorable automatic WebView eviction (2026-12-21)

12/12 passed: `node --test Tests/js/native-ownership.test.js` (Node 24.24.0). Both new source-boundary regressions failed on baseline and pass after the fix, covering memory/cache-limit preservation, restoration preference/private-key gating, explicit-close nonpreservation, evicted-card consumption and forced fresh presentation. Git diff checks passed. Swift/Xcode tests were not executed because builds and native execution were prohibited. No iOS build, real memory warning/relaunch, live provider/account, accessibility, background/PiP or CarPlay testing.

## QF-239 — Immediate browser cache-limit enforcement (2026-12-21)

10/10 passed: `node --test Tests/js/native-ownership.test.js` (Node 24.24.0). The new source-boundary regression failed on baseline and passes after the fix, covering picker propagation, explicit new-limit use, repeated policy eviction and shutdown through the existing eviction path. Existing policy tests already cover LRU selection plus pinned/playing protection, but Swift tests were not executed because iOS builds and native test execution were prohibited. Git diff checks passed. No iOS build, real WebKit cache/memory-pressure, live provider/account deletion, accessibility, background/PiP or CarPlay testing.

## QF-238 — Restoration opt-out and metadata privacy (2026-12-21)

9/9 passed: `node --test Tests/js/native-ownership.test.js` (Node 24.24.0). All three new source-boundary regressions failed on baseline and pass after the fix, covering immediate toggle propagation, removal of persisted restart metadata, prevention of later opt-out rewrites and URL credential/query/fragment stripping before persistence. Added three Swift Testing cases for URL/title sanitization and restart-card removal; they were not executed because iOS builds and native test execution were prohibited. Git diff checks passed. No iOS build, native relaunch, live WebView/account/provider, accessibility, background/PiP or CarPlay testing.

## QF-237 — Account-bound browser session restoration (2026-12-21)

6/6 passed: `node --test Tests/js/native-ownership.test.js` (Node 24.24.0). All three new source-boundary regressions failed on baseline and pass after the fix, covering exact platform/account resolution, persistence before open, orphan cleanup and forced same-platform nil-URL visits. Added a Swift Testing case for exact AccountSelection resolution; it was not executed because iOS builds and native test execution were prohibited. Git diff checks passed. No iOS build, live provider/account, actual WebView cache reuse, accessibility, background/PiP or CarPlay testing.

## QF-236 — Async saved-page and playback owner validation (2026-12-20)

1251/1251 passed: `node --test Tests/js/native-ownership.test.js Tests/js/bundled-scripts.test.js Tests/js/search-media-bridge.test.js Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). The three new source-boundary regressions all failed on baseline and pass after the fix, covering post-await page ownership, presented model/account ownership and playback-message WebView ownership. Bundled script parsing, shared search/media bridge and playback metadata compatibility also passed. An attempted all-JavaScript run from the temporary partial checkout was not accepted as validation because that checkout omitted the Share extension source and its highly concurrent rounded-content timing fixtures failed; neither group exercises these changes. Git diff checks passed. No iOS build, Swift execution, live provider/account, native history, accessibility or CarPlay testing.

## QF-235 — Unambiguous provider search handoff (2026-12-20)

845/845 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). 85 of 86 added fixtures failed on baseline; all 86 passed after the fix. Every registered provider covers duplicate global fields, focus-time duplication and duplicate launchers, including recovery after retirement. Two additional tests cover delayed field mounting and valid dialog scope. JavaScript syntax check passed when wrapped in its async function context; git diff checks passed. No iOS build, native Swift execution, live provider/account validation, playback history, accessibility or CarPlay testing.

## QF-234 — YouTube retained player and panel ownership (2026-12-20)

759/759 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). All eight new fixtures failed on baseline and passed after the fix. Coverage includes simultaneous watch players, hidden first root, feed exclusion, duplicate queue/lyrics buttons and tabs, no fallthrough on ambiguity, recovery after retirement and selected-control no-ops. `node --check QuietFeed/Web/Scripts/PlayerAction.js` and git diff checks passed. No iOS build, Swift execution, live signed-in provider, native fullscreen/PiP, playback history, accessibility or CarPlay testing.

## QF-233 — Social composer ellipsis draft protection (2026-12-20)

751/751 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Twenty-eight of 34 new fixtures failed on baseline; all 34 pass with the fix. Seven social providers cover pre-focus handoff, draft navigation protection, focus retargeting and passive search status; six compatibility cases cover existing action prompts and Message search. `node --check QuietFeed/Web/Scripts/PageDraft.js` and git diff checks passed. No iOS build, native Swift execution, live provider/account validation, native history, accessibility or CarPlay testing.

## QF-232 — Retained player accessibility and failure-state ownership (2026-12-20)

399/399 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Twenty of 22 new fixtures failed on baseline; all 22 pass after the fix. Nine regional/free/creator providers cover hidden contenders, progress recovery, retained current ownership, delayed failure events and failed replacements; Instagram, valid pin and sole hidden startup cases also covered. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No iOS build, native Swift execution, real provider signed-in validation, native history, accessibility or CarPlay testing.

## QF-231 — Unambiguous streaming player shortcuts (2026-12-20)

717/717 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Sixteen of 23 new fixtures failed on baseline; all 23 pass after the fix. Seven long-form providers cover retained duplicate owners, duplicate aliases within one player and ineligible duplicates; added shared episode/caption panel and global guide cases. `node --check QuietFeed/Web/Scripts/SiteShortcut.js` and git diff checks passed. No iOS build, native Swift execution, real provider/account validation, native history, accessibility or CarPlay testing.

## QF-230 — Unambiguous music transport ownership (2026-12-20)

694/694 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Sixteen of 18 new fixtures failed on baseline; all 18 pass with the fix. Covered all four music providers, concurrent identical bars, duplicate toggles, previews, open shadow controls, nested aliases, ambiguous skip controls, form-associated and ad transports. `node --check QuietFeed/Web/Scripts/PlayerAction.js` and git diff checks passed. No native Swift execution, iOS build, signed-in device, actual transport transitions, history, accessibility or CarPlay validation.

## QF-229 — Music catalog metadata and preview ownership (2026-12-20)

377/377 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Ten of 17 new fixtures failed on baseline; all passed after the fix. Added 17 fixtures for catalog identity, ambiguous reference compatibility, retained music progress, preview takeover and recycled pinned owner. Updated the Spotify failure fixture to distinguish the AirPlay reset from programme failure messages. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and diff checks passed. No iOS build, native Swift execution, live provider/sign-in, persisted history, background/PiP, accessibility or CarPlay validation.

## QF-228 — YouTube video aliases and terminal identity (2026-12-20)

360/360 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Nine of fifteen new fixtures failed on baseline; all fifteen pass after changes, including YouTube/Music alias contradictions, known-ID terminal changes, same-ID compatibility and cross-provider/sensitive/malformed references. Existing 28-provider playback completion/startup fixture coverage remains green. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No iOS build, native Swift execution, actual persisted history, live provider/auto-advance, VoiceOver or CarPlay tests performed.

## QF-227 — Final playback position and completion reporting (2026-12-20)

345/345 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Thirty of the first 31 completion fixtures failed on baseline; all 32 final new fixtures pass, including all 28 registered provider base URLs, measured end position, throttle bypass, replay/reload, stale route/owner and transient delivery retry. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No iOS build, native Swift execution, persisted history verification, live provider, VoiceOver or CarPlay tests performed.

## QF-226 — Playback failure ownership and terminal event accuracy (2026-12-20)

313/313 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Of 43 initial fixtures, 37 failed on baseline; two additional terminal-event fixtures failed before their guard was added. All 45 final new fixtures pass, including all 28 provider base URLs and existing source/route/pin/metadata continuity coverage. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No native Swift execution, iOS build, live provider, VoiceOver or CarPlay tests performed.

## QF-225 — Explicit passive video state and isolated PiP evidence (2026-12-20)

676/676 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Eleven initial fixtures failed against baseline; all twelve final fixtures pass, including explicit media state across all 28 provider base URLs and native schema/source consistency. `node --check QuietFeed/Web/Scripts/PageCheck.js` and git diff checks passed. Added native PlatformBehaviorTests coverage for all labels and contradictory payloads; Swift/Xcode unavailable so these native tests were not executed. No iOS build, real WebKit isolation or presentation tests, signed-in provider, VoiceOver or CarPlay tests performed.

## QF-224 — Passive PiP and handoff eligibility (2026-12-20)

664/664 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Eleven of the first twelve new fixtures failed on the baseline; all fifteen final fixtures pass, including standard API fallback, malformed pin and wrong music origin. Existing YouTube Music positive health fixture now uses the actual music origin, consistent with the handoff contract. The suite executes the actual composed page-check and Swift-embedded handoff scripts, including the 28-provider boolean contract. Both modified bundled scripts pass `node --check`; git diff checks passed. No native Swift execution, iOS build, real WebKit presentation, signed-in provider, VoiceOver or CarPlay tests performed.

## QF-223 — Passive filter evidence accuracy (2026-12-20)

649/649 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3), including eight new filter evidence fixtures and the 28-provider fixed-boolean contract. Five of the initial six fixtures failed against the baseline; all eight final fixtures pass. One intermediate fixture mocked CSSOM in a way that broke jsdom computed-style internals; changed it to mock the stylesheet accessor instead. `node --check QuietFeed/Web/Scripts/PageCheck.js` and git diff checks passed. No iOS build, native Swift execution, live provider, device, VoiceOver or CarPlay tests performed.

## QF-222 — Passive provider health search and audio accuracy (2026-12-20)

641/641 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Seventeen of the initial 18 QF-222 fixtures failed on baseline, then passed after changes; the final 20 include a privacy/read-only fixture and native source composition assertion. An intermediate suite run had a source-wiring assertion expecting the old direct ClosedDialog concatenation; updated it to verify the shared pageNavigationSource route. Three composed script function bodies parse; git diff checks passed. No iOS build, native Swift execution, live provider, device, VoiceOver or CarPlay tests performed.

## QF-221 — Secure provider metadata identity evidence (2026-12-20)

268/268 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3), including the existing 20 QF-166/167 regional/remaining streaming fixtures. Fifteen QF-221 cases failed on latest baseline and passed after fixes; ten compatibility fixtures ensure definite mismatches still suppress descriptions and non-explicit references remain inconclusive. All 25 new tests passed. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No iOS build, live provider, native, VoiceOver or CarPlay tests performed.

## QF-165 — On-demand episode metadata ownership (2026-12-20)

223/223 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Ten new cases failed on baseline and passed after fixes; twelve compatibility cases cover different identities, hidden contenders, affiliate and different-kind metadata, invalid paths and authentication references. All 22 new cases passed. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay testing performed.

## QF-164 — Streaming metadata ownership and music continuity (2026-12-20)

201/201 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Twelve new cases failed on baseline and passed after the fix; ten compatibility cases protect catalog/parent changes and inconclusive OG references, including different media kinds. All 22 new cases passed. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay testing performed.

## QF-163 — Coherent music dock metadata (2026-12-19)

621/621 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Twenty new regressions failed on baseline and passed after fixes; four compatibility fixtures confirm unchanged full DOM metadata and transport token continuity while browsing. All 24 new cases passed, covering Spotify, Pandora, Amazon Music and YouTube Music. The bundled PlayerAction function body parses with ClosedDialog; git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-162 — Social post aliases and metadata ownership (2026-12-19)

179/179 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Fourteen new regressions failed on baseline and passed after the fix; two compatibility fixtures retain Reddit comment-route and TikTok same-video continuity. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-161 — Social content identity and metadata ownership (2026-12-19)

163/163 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Eleven new regressions failed on baseline and passed after fixes; four compatibility cases cover same-ID Instagram alias and unrelated/unresolved OG identity. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-160 — Coherent playback metadata snapshots (2026-12-19)

148/148 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24.0, jsdom 24.1.3). Seven new fixture regressions failed on baseline and passed after changes; one compatibility fixture confirms same watch ID across host and tracking differences. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-159 — Discussion search and parked shortcut ownership (2026-12-19)

597/597 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Twelve new regressions failed on baseline and passed after changes across both registered primary hosts; one compatibility fixture preserves vertically scrolled navigation and headings. Three changed bridge function bodies parse with dependencies; git diff checks passed. First full run lacked an unchanged bundled resource in the partial local checkout, resolved by fetching its exact baseline version before the successful rerun. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-158 — Named guide and language search scopes (2026-12-19)

584/584 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Fourteen new fixture regressions failed on baseline and passed after fixes across three registered primary hosts. Both changed bundled function bodies parse with their dependencies; git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-157 — Regional catalog search readiness (2026-12-19)

570/570 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Twenty new fixture regressions failed on baseline and passed after the changes across four registered primary hosts, including localized label compatibility and read-only checks after focus. Both changed bridge function bodies parse with shared dependencies; git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-156 — Streaming panel ownership and page health (2026-12-19)

550/550 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Twenty new fixture regressions failed on baseline and passed after the fixes across four registered primary hosts. Shared-script wiring assertion, both changed bridge function-body syntax checks and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-155 — Streaming search launchers and shortcut media ownership (2026-12-19)

530/530 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Twelve new fixture regressions failed on baseline and passed after the fix across Netflix, Prime Video and Disney+ hosts; three compatibility tests confirm that empty referenced control names remain rejected. Both changed bridge function bodies parse with shared dependencies; git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-154 — Music search scope and dock visibility (2026-12-19)

515/515 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Sixteen new fixture regressions failed on baseline and passed after the fixes, covering three music hosts and an open shadow transport. Both changed bridge function bodies parse with shared dependencies; git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-153 — Social provider search scope and shortcut ownership (2026-12-19)

499/499 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24.0, jsdom 24.1.3). Twenty new focused regressions failed on baseline and passed after the fixes across five registered social provider hosts; five compatibility fixtures passed before and after for ordinary global people search. Both shipped bridge function bodies parse with shared dependencies; git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-152 — Search and shortcut ownership (2026-12-19)

474/474 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24, jsdom 24.1.3). All 18 new focused regressions failed on the baseline and passed with the fixes, covering four registered provider hosts, retained invisible candidates, mismatched-host handoffs, restricted-page header cleanup and stale shortcut taps. Both shipped bridge function bodies parse with their shared dependencies; git diff checks passed. No iOS build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-151 — Twitch live, VOD and clip playback ownership (2026-12-19)

140/140 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24, jsdom 24.1.3). Seven new fixtures failed on baseline and passed after the fix; four compatibility fixtures cover same-clip identity, chat/tracking and hidden owner continuity, reused channel player and detached startup diagnostics. PlaybackStatus syntax and git diff checks passed. No native build, live provider, device, background audio, VoiceOver or CarPlay testing performed.

## QF-150 — Apple TV, ZEE5 and Crunchyroll playback ownership (2026-12-19)

129/129 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24, jsdom 24.1.3). Thirteen new fixture regressions failed on baseline and passed after the fix; eight compatibility fixtures preserve reused players, tracking/fragment changes, detached startup diagnostics, Crunchyroll same-ID slug changes and other Apple host behavior. Existing Tubi/Pluto guide checks pass after parser extraction. PlaybackStatus syntax and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay testing performed.

## QF-149 — Regional on-demand playback ownership (2026-12-19)

108/108 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24, jsdom 24.1.3). Twelve regression fixtures failed on baseline and passed after the fix; six compatibility fixtures cover reused players, same-route tracking/fragment/trailing-slash changes and detached-player startup diagnostics. PlaybackStatus syntax and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-148 — Live guide and on-demand playback ownership (2026-12-19)

90/90 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24, jsdom 24.1.3). Nine new regressions failed on baseline and passed after the fix; three compatibility fixtures cover continuous Tubi guide playback, same-ID slug changes and Pluto detached-player startup diagnostics. The Pluto guide regression also verifies ongoing progress and AirPlay status while the guide is open. PlaybackStatus syntax and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay tests performed.

## QF-147 — Streaming preview and pin recovery (2026-12-19)

78/78 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24, jsdom 24.1.3). Sixteen new regressions failed against baseline and passed after the fixes; five compatibility fixtures preserve fragment/tracking changes and detached-player diagnostics. The regression fixtures also check valid pins and owner status behind a subtitle dialog. PlaybackStatus syntax and git diff checks passed. No native build, live provider, device, VoiceOver or CarPlay checks performed.

## QF-146 — Streaming episode playback ownership (2026-12-19)

57/57 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24, jsdom 24.1.3). Eleven new regressions failed against baseline and passed after the changes; five compatibility cases verify tracking/fragment changes, detached replacement errors, continued hidden owner and sole hidden startup. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` and git diff checks passed. No iOS build, signed-in playback, device or CarPlay tests performed.

## QF-145 — YouTube and Music retained-player ownership (2026-12-19)

497/497 passed: `node --test Tests/js/search-media-bridge.test.js Tests/js/playback-metadata.test.js` (Node 24.24, jsdom 24.1.3). Nine new regressions failed on baseline and passed after the changes; one compatibility fixture verifies sole hidden audio-mode video seeking. The status fixtures also preserve valid pin ownership. PlaybackStatus syntax and PlayerAction function-body parsing passed. No iOS build, signed-in playback, device, accessibility or CarPlay checks performed.

## QF-144 — Facebook Reels transition ownership (2026-12-19)

68/68 passed: `node --test Tests/js/facebook-reels.test.js`; 37/37 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24, jsdom 24.1.3). Ten new regressions failed against baseline and passed after the fixes; one compatibility test confirms the current visible reel can still fall back to muted playback. Both shipped scripts passed `node --check`. No iOS build, live sign-in, device, VoiceOver or CarPlay checks performed.

## QF-143 — Social post playback ownership (2026-12-19)

35/35 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24.24, jsdom 24.1.3). Six new provider regression fixtures failed before the fix and passed afterward; four compatibility fixtures cover reused players, fragment navigation and YouTube URL continuity. `node --check QuietFeed/Web/Scripts/PlaybackStatus.js` passed. No iOS build, live sign-in, device or accessibility checks performed.

## QF-142 — Feed playback status ownership (2026-12-19)

25/25 passed: `node --test Tests/js/playback-metadata.test.js` (Node 24, jsdom 24.1.3). Nine new regression fixtures failed before the fix and passed afterward for Instagram, TikTok and Reddit. Two compatibility cases check sole-player startup errors and initial paused seek. Existing metadata, pin and routed-video fixtures pass. Native build, live sign-in and device checks not run.

## QF-141 — Music dock and background audio ownership (2026-12-19)

450/450 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24, jsdom 24.1.3). All nine new provider fixtures failed against the latest baseline and passed after the fix. Native build, signed-in playback, background audio sessions and device checks not run.

## QF-140 — Retained players and PiP recovery (2026-12-18)

441/441 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24, jsdom 24.1.3). Six new regression cases failed against the previous implementation and passed after the fix. Coverage includes Twitch and Crunchyroll transparent retained media, Twitch PiP activation, delayed close, selection and foreground cleanup. Native build, signed-in provider playback and device checks not run.

## QF-139 — Mini-player ownership during media reloads (2026-12-18)

435/435 passed: `node --test Tests/js/search-media-bridge.test.js` (Node 24.24, jsdom 24.1.3). Four new regressions failed before the fix and passed afterward: Apple TV and ZEE5 reloads, pending mini-player play, and background snapshot expiry. Native build and signed-in provider/vehicle checks not run.

## QF-CARPLAY-003 — Imported audio voice actions (2026-12-18)

7/7 passed: `python3 -B Tests/static/test_carplay_configuration.py -v` (six configuration checks and one new static intent/shortcut-capacity guard). Added two native policy tests for title matching, ambiguity, invalid input and command identifiers; not run. No iOS build, Siri, signed device or vehicle checks.

## YouTube card polish (2026-12-18)

55/55 passed with Node and jsdom across both YouTube skin adapters and rounded-content. git diff --check passed. Chromium executable unavailable. Xcode and live iPhone checks pending.

## Facebook feed rows and search (2026-12-18)

152/152 passed in facebook-chrome, rounded-content and bundled-scripts with Node and jsdom. Coverage includes fixed and flexible rows, scroll styling, tap handlers and recycled Stories. Native build skipped and device checks pending.

## YouTube and Music graphite surfaces (2026-12-18)

52/52 passed locally with Node 24 and jsdom 24.1.3 across youtube-style-adapter, youtube-music-style-adapter and rounded-content. Swift build and device checks pending.

Only executed results are listed as passed.

| Suite | Command/tool | Date | Commit | Total | Passed | Failed | Skipped/Pending | Environment |
|---|---|---|---|---:|---:|---:|---:|---|
| QF-CARPLAY-002 route status | node --test Tests/js/playback-metadata.test.js | 2026-12-18 | QF-CARPLAY-002 | 14 | 14 | 0 | 0 | Node 24/jsdom; four new regressions failed on the previous script. No live provider or native tests. |
| QF-CARPLAY-002 configuration | python3 -B Tests/static/test_carplay_configuration.py -v | 2026-12-18 | QF-CARPLAY-002 | 6 | 6 | 0 | 0 | Python plist checks only; native policy/device tests deferred. |
| QF-CARPLAY-001 configuration | python3 -B Tests/static/test_carplay_configuration.py -v | 2026-12-18 | QF-CARPLAY-001 | 4 | 4 | 0 | 0 | Python plist checks; native policy and device tests deferred. |
| QF-138 Media reloads | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-138 | 435 | 435 | 0 | 0 | Node 24, jsdom, focused checkout. All 12 new cases failed before the fix. No native or live provider tests. |
| QF-137 Guide search | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-137 | 423 | 423 | 0 | 0 | Node 24, jsdom, focused checkout. Eight new regression cases. No native or live provider tests. |
| QF-136 Subtitle tabs | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-136 | 415 | 415 | 0 | 0 | Node 24, jsdom, focused checkout. All 16 new cases failed before the fix. No native or live provider tests. |
| QF-135 Shortcut navigation | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-135 | 399 | 399 | 0 | 0 | Node 24, jsdom, focused checkout. All nine new cases failed before the fix. No native or live provider tests. |
| QF-134 Search and music controls | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js rounded-content.test.js | 2026-12-18 | QF-134 | 412 | 412 | 0 | 0 | Node 24, jsdom, focused checkout. All eight new tests failed before the fix. No native or live provider tests. |
| Facebook fixed-width cards | node --test Tests/js/{rounded-content,bundled-scripts}.test.js | 2026-12-18 | this commit | 26 | 26 | 0 | Native build skipped | Simulated DOM and bundle checks. Real WebKit layout pending. |
| Rounded provider content | node --test Tests/js/{rounded-content,bundled-scripts}.test.js | 2026-12-18 | this commit | 24 | 24 | 0 | Native build skipped | 20 jsdom fixtures and four bundle checks in a focused checkout. Chromium executable missing. |
| Facebook regression | node --test --test-concurrency=1 Tests/js/{bundled-scripts,facebook-chrome,facebook-reels}.test.js | 2026-12-18 | this commit | 188 | 188 | 0 | Device testing pending | Includes the same four bundle checks. Facebook suites run independently of the new stylesheet. |
| QF-FB-REELS-002 Full-screen Facebook Reels | cd Tests/js && node --test facebook-reels.test.js; npm test; xcrun swiftc -parse on changed Swift files | 2026-12-18 | this commit | 59 Reels JS / 929 full suite | 59 / 929 | 0 | Native build and Swift tests skipped by request | Node, jsdom. 15 new cases; 8 fail against the previous FacebookReels.js. Swift: syntax parse only (Xcode diagnostics timed out). No simulator, device or signed-in run. |
| QF-HOME-201 Home visual refinement | Xcode BuildProject + RunProject; RunSomeTests HomeDashboardTests, ObsidianGlassWebTokenTests, PlatformTabsTests, HomeLayoutDraftTests, PlatformCategoryTests, WidgetSystemTests; simulator screenshots | 2026-12-18 | this commit | 47 Swift | 47 | 0 | JS suite not rerun (no script changes) | iPhone 17 simulator (iOS 27.2). Six new Swift tests. Visual check at Large, XXL and AX Large text; scrolled to the bottom through device interaction. No smaller-width, landscape or physical-device run. |
| QF-HOME-200 Obsidian Liquid Glass Home | Xcode BuildProject; RunSomeTests HomeDashboardTests, ObsidianGlassWebTokenTests, PlatformTabsTests, HomeLayoutDraftTests, PlatformCategoryTests; npm test (Tests/js); RenderPreview of Home | 2026-12-18 | this commit | 35 Swift / 902 JS | 35 / 902 | 0 | No simulator UI or device run | iPhone 17 simulator (iOS 27.2) test host; Node, jsdom. Three new Swift tests; palette expectations updated. Home checked in the Xcode canvas only. |
| QF-133 Messages | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-133 | 382 | 382 | 0 | 0 | Node 24, jsdom, focused checkout. All 12 new tests failed before the fix. No native or live provider tests. |
| QF-FB-APP-018b Facebook live markup | npm test (Tests/js); Xcode RunProject + simulator screenshots | 2026-12-18 | this commit | 902 JS | 902 | 0 | Simulator visual check of Home only | Node, jsdom. 3 new cases, all failed against the previous script. Signed-in iPhone 17 simulator (iOS 27.2) Home feed confirmed visually. No physical device. |
| QF-FB-APP-018 Facebook reference design | npm test (Tests/js); Xcode BuildProject (build for testing); RunSomeTests PlatformTabsTests | 2026-12-18 | this commit | 899 JS / 22 Swift | 899 / 22 | 0 | No simulator UI or device run | Node, jsdom; Xcode 27.2 iOS simulator SDK. 5 new JS cases and updated Swift expectations. |
| QF-FB-APP-017 Facebook Pages and Events | cd Tests/js && node --test facebook-chrome.test.js; npm test | 2026-12-18 | this commit | 117 / 894 | 117 / 894 | 0 | Native build skipped by request | Node, jsdom. 14 new cases; 6 failed against the previous script. Full JS suite passed. No native or live provider tests. |
| QF-132 Post search | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-132 | 370 | 370 | 0 | 0 | Node 24, jsdom, focused checkout. All 12 new cases failed before the fix. No native or live provider tests. |
| QF-FB-APP-016 Facebook Menu and Saved | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 147 | 147 | 0 | Native build skipped by request | Node 24, jsdom. Six new cases. Swift search and layout pending. |
| QF-FB-APP-015 Facebook Video | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 141 | 141 | 0 | Native build skipped by request | Node 24, jsdom. Nine new cases. Swift and iPhone fullscreen behavior pending. |
| QF-FB-APP-014 Marketplace | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 132 | 132 | 0 | Native build skipped by request | Node 24, jsdom. Eight new cases. Live Marketplace rendering pending. |
| Facebook Home styling | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 124 | 124 | 0 | Native build skipped by request | Node 24, jsdom. Three new cases. Signed-in markup and rendering pending. |
| Facebook screenshot review | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 121 | 121 | 0 | Native build skipped by request | Node 24, jsdom. Two new cases. Swift and actual video rendering unverified. |
| QF-FB-APP-013 Facebook Groups | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 119 | 119 | 0 | Native build skipped by request | Node 24, jsdom. Seven new cases, five reproduced failures. Device checks pending. |
| QF-FB-APP-012 Facebook Friends | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 112 | 112 | 0 | Native build skipped by request | Node 24, jsdom. Seven new cases reproduced failures. Device checks pending. |
| QF-FB-APP-011 Facebook Messages | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 105 | 105 | 0 | Native build skipped by request | Node 24, jsdom. Eight new cases, six reproduced failures. Device checks pending. |
| QF-FB-APP-010 Facebook notifications | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 97 | 97 | 0 | Native build skipped by request | Node 24, jsdom. Four new cases, three reproduced failures. Device checks pending. |
| QF-FB-APP-009 Facebook badges | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 93 | 93 | 0 | Native build skipped by request | Node 24, jsdom. Seven new cases. Six failures reproduced before the fix. Device checks pending. |
| QF-FB-APP-008 Create and Photo | node --test Tests/js/facebook-{chrome,reels}.test.js | 2026-12-18 | this commit | 86 | 86 | 0 | Native build skipped by request | Node 24, jsdom. 11 new cases. No account, upload or device tests. |
| QF-131 Music dock | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-131 | 358 | 358 | 0 | 0 | Node 24, jsdom, focused checkout. All 13 new tests failed on the previous revision. No native or live provider tests. |
| QF-130 Reused search fields | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-130 | 345 | 345 | 0 | 0 | Node 24, jsdom, focused checkout. Six failures before the fix. No native or live provider tests. |
| QF-129 Mini-player handoff | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-129 | 339 | 339 | 0 | 0 | Node 24, jsdom, focused checkout. All eight new cases failed before the fix. No native or live provider tests. |
| QF-128 Episode panels | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-128 | 331 | 331 | 0 | 0 | Node 24, jsdom, focused checkout. Reproduced 15 failures before fixing. 27 new tests. No native or live playback tests. |
| QF-127 Live TV guides | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-127 | 304 | 304 | 0 | 0 | Node 24, jsdom, focused checkout. Reproduced 14 failures before fixing. 20 new tests total. No native or live playback tests. |
| QF-126 and QF-FB-APP-008 | cd Tests/js && node --test --test-concurrency=1 facebook-chrome.test.js search-media-bridge.test.js bundled-scripts.test.js | 2026-12-18 | QF-126 | 320 | 320 | 0 | 0 | Node 24, jsdom, focused checkout. 20 failures reproduced before fixing, 21 new tests. No native or account tests. |
| QF-FB-APP-007 Facebook Search | node --test Tests/js/facebook-{chrome,reels}.test.js | 2026-12-17 | this commit | 68 | 68 | 0 | Native build skipped by request | Node 24, jsdom. Four initial failures reproduced. Eight new tests for focus and return. |
| QF-FB-APP-006 section navigation | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-17 | this commit | 60 | 60 | 0 | Swift and build deferred | Node 24, jsdom. Root reselect, nested links, protected drafts and reused item links. |
| QF-FB-APP-005 Facebook regression | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-17 | this commit | 57 | 57 | 0 | Swift tests and build deferred | JS regressions only. Separate source inspection confirmed 10 pinnable and 12 More destinations. |
| QF-125 Music navigation | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js | 2026-12-17 | QF-125 | 270 | 270 | 0 | 0 | Node 24, jsdom, focused checkout. 16 failures reproduced before fixing, 19 new tests. No native or account tests. |
| QF-FB-APP-004 Facebook draft protection | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-17 | this commit | 57 | 57 | 0 | Native build skipped by request | Node 24, jsdom. Drafts, sheets, stale links, search, static composer prompt and Reels. |
| QF-FB-APP-003 Facebook navigation and Reel controls | node --test --test-concurrency=1 Tests/js/facebook-{chrome,reels}.test.js | 2026-12-17 | this commit | 52 | 52 | 0 | Swift and device pending | Node 24, jsdom. Composer, dialog recovery, styling scope, translated labels and playback guards. |
| QF-FB-APP-002 Facebook glass navigation and Reels controls | Xcode build-for-testing; RunSomeTests 3 PlatformTabsTests; node --test Tests/js/facebook-reels.test.js | 2026-12-17 | this commit | 3 Swift + 38 JS | 3 + 38 | 0 | Device validation pending | Active iOS simulator build destination; Node/jsdom. Covers destination labels/order, configurable footer, Friends/Groups segments, snapshot validation, and visible-Reel playback commands. |
| QF-124 Single-line drafts | cd Tests/js && node --test search-media-bridge.test.js reel-app-prompts.test.js bundled-scripts.test.js | 2026-12-17 | QF-124 | 293 | 293 | 0 | 0 | Node 24, jsdom, focused checkout. 12 failures reproduced before fixing, 15 new tests. No native or account tests. |
| QF-FB-APP-001 Facebook header, tabs and Menu | cd Tests/js && node --test facebook-chrome facebook-reels reel-app-prompts bundled-scripts provider-parity-doc; Xcode build; RunSomeTests PlatformTabsTests; device interaction | 2026-12-17 | this commit | 95 JS + 18 Swift + 3 device rounds | 95 + 18 | 0 | Physical device, iPad, landscape, Dynamic Type and non-English pending | Node 24, jsdom; iPhone 17 simulator, iOS 27.2, Facebook signed in. Passed: Home header; composer in the feed; + opens Facebook's Create post (closed without posting); Reels, Friends, Marketplace and Notifications tabs with titles and highlighting; tapping the current tab scrolls to the top; Marketplace badge read from Facebook's label; Menu sheet (Groups, Messages, Profile, Facebook Menu); Customize Tabs remove, add and restore; Messenger alert (Cancel only); Profile opens and keeps its title after the redirect; Reels header and tabs on arrival and on tap; Home from the Reels tab bar. Not fixed: Facebook's refresh band on Groups and Profile, the gap above Menu, and a double bar on Create post (Facebook's own bar holds Post). No account actions taken. |
| YouTube full-screen exit and resume | cd Tests/js && node --test search-media-bridge.test.js bundled-scripts.test.js youtube-style-adapter.test.js; Xcode build; device interaction | 2026-12-17 | this commit | 246 JS + 3 device | 246 + 2 | 0 | 1 inconclusive (device) | Node, jsdom; iPhone 17 simulator, iOS 27.2. A swipe-down exit while playing kept playing (3:15 → 3:27); while paused it stayed paused; the header and navigation returned. The same exit on a build without the resume code came back paused. Close (X) did not exit with either build (6 taps), likely a simulator touch issue; check it on the iPhone. Swift tests not re-run; only an argument was removed. |
| QF-123 Dialog transitions | cd Tests/js && node --test search-media-bridge.test.js reel-app-prompts.test.js bundled-scripts.test.js | 2026-12-17 | QF-123 | 277 | 277 | 0 | 0 | Node 24, jsdom, focused checkout with all Web/Scripts and WebModel.swift. Seven failures reproduced before fixing. No native or account tests. |
| QF-122 Prompt dismissal | node --test Tests/js/reel-app-prompts.test.js | 2026-12-17 | QF-122 | 41 | 41 | 0 | 0 | Node 24, jsdom. 15 failures reproduced before fixing, 21 new cases total. No native or account tests. |
| QF-121 Facebook Reels | cd Tests/js && node --test facebook-reels.test.js reel-app-prompts.test.js | 2026-12-17 | QF-121 | 56 | 56 | 0 | 0 | Node 24, jsdom. Six failures reproduced before the fix. No native or account tests. |
| QF-120 YouTube fullscreen | cd Tests/js && node --test playback-metadata.test.js search-media-bridge.test.js | 2026-12-17 | QF-120 | 235 | 235 | 0 | 0 | Node 24, jsdom. Three of four new cases failed before the fix. No native run. |
| QF-119 Picture in Picture | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js facebook-reels.test.js | 2026-12-17 | QF-119 | 283 | 283 | 0 | 0 | Node 24, jsdom. Twelve failures reproduced before fixes. No native run. |
| YouTube panel sideways lock | Xcode build; RunSomeTests PlatformTabsTests; device interaction | 2026-12-16 | this commit | 16 + 6 | 16 + 5 | 1 | 0 | iPhone 17 simulator, iOS 27.2. Passed: 3 inline sideways swipes left x at 0 and kept playing; vertical scroll up and down; 2 swipes in native full screen did not move the video; scrolling worked after exit. Failed (likely pre-existing, not caused by this change): leaving WebKit's native full screen took 3 Close taps, and the video restarted at 0:01 with the page re-rendered. Full screen also showed the volume control at 0%. |
| YouTube chips under a tall player | node --test youtube-style-adapter; Xcode build | 2026-12-16 | this commit | 16 | 16 | 0 | 1 pending (device) | Node 22, jsdom; build passed. A new case has the video taller than .player-container, and the row lands at the video bottom. Not seen on a device yet: the simulator account shows no chip row. |
| Auto Picture in Picture on leaving | Xcode build; RunSomeTests MediaPlaybackEngineTests; device interaction | 2026-12-15 | this commit | 15 + 4 | 15 + 2 | 0 | 2 pending (device) | iPhone 17 simulator, iOS 27.2, YouTube. Leaving with a playing video calls the PiP request, which returns false: the simulator WebKit reports `pictureInPictureEnabled=false` and `webkitSupportsPresentationMode('picture-in-picture')=false`, and the existing manual PiP button fails the same way. The video keeps playing as background audio and is inline on return. A paused video plus Home starts nothing. Control Center showed no PiP flash. Whether PiP actually appears and returns needs a physical iPhone. Separately, after one return the related list below Comments was blank (not investigated). |
| Reels header second-tap hide | Xcode build; device interaction (workspace install) | 2026-12-14 | this commit | 3 | 3 | 0 | 0 | iPhone 17 simulator, iOS 27.2. The header was hidden on arrival; a tap shows it; a second tap 1 s later left it hidden at the next capture (captures lag several seconds, so the timer is not ruled out); a lone tap hides it on its own after 3 s. Each tap also pauses or resumes the reel (Facebook). A double-tap Like will briefly show and hide the header. |
| ⌘B + ⌘U, full JS suite after QF-118 and 31b1d15 | Xcode BuildProject + RunAllTests; cd Tests/js && npm test | 2026-12-14 | 051c73b | 302 Swift + 581 JS | 301 + 581 | 0 | 1 Swift skipped (YouTubeObsidianAppearanceProbe) | iPhone 17 simulator, iOS 27.2; Node 22, jsdom. The QF-118 WebModel.swift changes compile. |
| Reels header and gestures on simulator | Xcode device interaction (workspace install of 31b1d15) | 2026-12-14 | 31b1d15 | 5 | 5 | 0 | 0 | iPhone 17 simulator, iOS 27.2, signed-in Facebook. Header hidden on arrival; a tap shows it, then it hides; the reel fills 0–874 with no band or hard line; swipes move one reel at a time and play; tap and Back return to the feed with bottom navigation. Comment opens Facebook's full comments layer over the reel; the address stays /reel/<id>, as logged by a temporary debug probe that was then removed. On a second run, 4 of 6 comments loaded within 8 s; on the first, none had loaded after 5 s. Facebook's own "Loading comments…" spinner stays, which is provider behaviour, slow loading. Back returns to the reel, playing. Swiping back to a reel restarts it, which is Facebook's behaviour; the position is kept only across comments. A single tap also pauses (Facebook). |
| Reels tap-to-show header | node --test facebook-reels + bundled-scripts; Xcode build; RunSomeTests FacebookReelsTests | 2026-12-14 | this commit | 32 JS + 4 Swift | 36 | 0 | 0 | Node 22, jsdom; iPhone 17 simulator (iOS 27.2). The full-height fit (376ef16) was checked on the simulator earlier: reel 0–874, swipes one reel at a time and playing. Tap-to-show header not yet driven on the simulator; full `npm test` not run. |
| QF-118 single closed-dialog source | cd Tests/js && npm test | 2026-12-14 | QF-118 | 580 | 580 | 0 | 0 | Node 22, jsdom. The behaviour contract (eleven dialog cases across four callers) passed unchanged, and the copy-identity test was replaced by a one-source test. All 19 WebModel.swift multi-line literals pass the indentation check. No Xcode build of this commit yet. |
| Swift unit and performance tests (⌘U) | Xcode ⌘U, owner's Mac (log shared in chat) | 2026-12-14 | not shown in log; run 19:56, after 2bdfea4 (19:43) | 281 | 281 | 0 | 1 suite / 1 test skipped (YouTubeObsidianAppearanceProbe, a probe) | iOS 27.2 simulator, arm64. 278 Swift Testing tests in 51 suites plus 3 XCTest benchmarks: rules decode 2.2 ms (67.6 MB peak), local search 24 ms, navigation guard 9 ms. The app compiled, which covers the QF-109 and QF-111 to QF-113 WebModel.swift literals. WebContent preference-file and RBS assertion messages are simulator noise. Swift tests do not run the embedded page scripts; jsdom covers those. |
| QF-109 to QF-117 Swift check | CI run 49429134994 log + local text check | 2026-12-14 | cfcd0c4 | — | — | — | — | The iOS job's success on every push today was a skip: macos-26-arm64 has no Xcode 27.2 and QUIETFEED_MACOS_RUNNER is unset. Nothing was compiled. Locally, all 19 multi-line string literals in WebModel.swift passed an indentation check, and today's Swift diff adds no backslashes. No Swift toolchain is reachable here, so this is not a parse or type check. |
| QF-117 closed-dialog contract | cd Tests/js && npm test | 2026-12-14 | QF-117 | 580 | 580 | 0 | 0 | Node 22, jsdom. The copy-identity test was checked by temporarily changing one character in PlayerAction.js; it failed and named the file, then the file was restored. No app code changed; no Xcode build or native run. |
| QF-116 Reels sheets | cd Tests/js && npm test | 2026-12-14 | QF-116 | 578 | 578 | 0 | 0 | Node 22, jsdom. Four Reels closed-sheet cases failed before the fix; the fading-in case passed before and after. Six Facebook, Instagram and TikTok shared-rule cases passed without code changes. No Xcode build or native run. |
| QF-115 search after sheets | cd Tests/js && npm test | 2026-12-14 | QF-115 | 567 | 567 | 0 | 0 | Node 22, jsdom. Three search cases and one Page Check case failed before the fix; three shortcut and mini-player cases passed before and after (one fixture label corrected first). No Xcode build or native run. |
| QF-114 music panels | cd Tests/js && npm test | 2026-12-14 | QF-114 | 560 | 560 | 0 | 0 | Node 22, jsdom with stubbed offscreen positions. Five new cases failed before the fix. No Xcode build or native run. |
| QF-113 visibility panels | cd Tests/js && npm test | 2026-12-14 | QF-113 | 555 | 555 | 0 | 0 | Node 22, jsdom. Run against QF-112 in a temporary worktree: the four visibility cases failed and the four hidden, offscreen and faded cases passed. One test expectation corrected (re-closing to the same class is trusted). No Xcode build or native run. |
| QF-112 faded sheets | cd Tests/js && npm test | 2026-12-14 | QF-112 | 547 | 547 | 0 | 0 | Node 22, jsdom. Four new provider cases failed before the fix; the first fix covered sheet-level fades only, and the backdrop variant caught the shortcut check. No Xcode build or native run. |
| QF-111 offscreen drawers | cd Tests/js && npm test | 2026-12-14 | QF-111 | 543 | 543 | 0 | 0 | Node 22, jsdom with stubbed drawer positions. Four drawer cases failed before the fix; four zero-height wrapper cases passed before and after. No Xcode build or native run. |
| QF-110 streaming panels | cd Tests/js && npm test | 2026-12-14 | QF-110 | 535 | 535 | 0 | 0 | Node 22, jsdom. Three shortcut cases failed before the fix; three mini-player and Picture in Picture cases passed before and after as regression guards. No Xcode build or native run. |
| QF-109 social drafts and dialogs | cd Tests/js && npm test | 2026-12-14 | QF-109 | 529 | 529 | 0 | 0 | Node 22, jsdom. Seven new cases failed before the fix. One existing mini-player case caught a first fix that misread mini mode as a closed dialog. No Xcode build or native run (Linux cloud session). |
| QF-108 Reels | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js facebook-reels.test.js | 2026-12-14 | QF-108 | 212 | 212 | 0 | 0 | Node 24, jsdom. Seven failures reproduced before fixes, nine cases added. No native run. |
| QF-107 navigation | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js facebook-reels.test.js | 2026-12-14 | QF-107 | 203 | 203 | 0 | 0 | Node 24, jsdom. Nine failures reproduced before fixes. No native run. |
| QF-106 chat and playback | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js facebook-reels.test.js | 2026-12-14 | QF-106 | 194 | 194 | 0 | 0 | Node 24, jsdom. Ten failures reproduced before fixes. No native run. |
| Facebook Reels snap alignment (QF-FB-REELS-002) | `node --test facebook-reels.test.js` | 2026-12-14 | Working tree on `376ef16` | 13 | 13 | 0 | Signed-in visual recheck pending | jsdom fixture includes Facebook's observed 694 pt viewer / 644 pt Reel mismatch |
| QF-105 music dock | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js facebook-reels.test.js | 2026-12-14 | QF-105 | 183 | 183 | 0 | 0 | Node 24, jsdom. Twelve regression cases reproduced before their fixes. No native run. |
| QF-104 mini-player | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js facebook-reels.test.js | 2026-12-14 | QF-104 | 171 | 171 | 0 | 0 | Node 24, jsdom. Nine failures reproduced before the fix. No native run. |
| QF-FB-REELS-001 Facebook Reels (Swift) | Xcode `BuildProject` (build for testing); `RunSomeTests` FacebookReelsTests, PlatformTabsTests, NavigationGuardTests | 2026-12-14 | 4805a6b | 42 | 42 | 0 | Signed-in Facebook Reels on a device not run | iPhone 17 simulator, iOS 27.2 |
| QF-FB-REELS-001 Facebook Reels (JS) | `cd Tests/js && npm test` (includes 12 new facebook-reels tests) | 2026-12-14 | 9a1c518 + QF-103 | 453 | 453 | 0 | 0 | Node, jsdom with stubbed media and layout; no real Facebook page |
| QF-103 website search | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js facebook-reels.test.js | 2026-12-14 | QF-103 | 157 | 157 | 0 | 0 | Node 24, jsdom. Twelve failures reproduced before the fix. No native run. |
| QF-102 referenced labels | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js | 2026-12-14 | QF-102 | 131 | 131 | 0 | 0 | Node 24, jsdom. Twelve new failures reproduced before the fix. No native run. |
| QF-101 streaming shortcuts | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js | 2026-12-14 | QF-101 | 119 | 119 | 0 | 0 | Node 24, jsdom. Nine new cases failed before the fix. No native run. |
| QF-100 social search and navigation | cd Tests/js && node --test search-media-bridge.test.js provider-parity-doc.test.js playback-metadata.test.js reel-app-prompts.test.js | 2026-12-14 | QF-100 | 108 | 108 | 0 | 0 | Node 24, jsdom. No native run. |
| QF-099 social dialogs and navigation | cd Tests/js && node --test reel-app-prompts.test.js search-media-bridge.test.js playback-metadata.test.js provider-parity-doc.test.js | 2026-12-14 | QF-099 | 95 | 95 | 0 | 0 | Node 24, jsdom. Ten new cases reproduced issues before fixes. No native run. |
| QF-098 playback transitions and registry | cd Tests/js && node --test search-media-bridge.test.js playback-metadata.test.js provider-parity-doc.test.js | 2026-12-14 | QF-098 | 76 | 76 | 0 | 0 | Node 24, jsdom. Eight new cases failed before the respective fixes. No native run. |
| QF-097 dock, metadata and registry | cd Tests/js && node --test --test-force-exit search-media-bridge.test.js playback-metadata.test.js provider-parity-doc.test.js | 2026-12-14 | QF-097 | 68 | 68 | 0 | 0 | Linux Node 24, jsdom. Eight added cases reproduced stale actions before the fix. No native run. |
| QF-096 provider privacy | node --test --test-force-exit Tests/js/search-media-bridge.test.js Tests/js/provider-parity-doc.test.js | 2026-12-14 | QF-096 | 52 | 52 | 0 | 0 | Linux Node 24, jsdom fixtures. No native run. |
| QF-095 filter engine and provider regressions | cd Tests/js && node --test --test-force-exit --test-concurrency=6 *.test.js (26 files), then node --test bundled-scripts.test.js separately | 2026-12-14 | QF-095 | 372 | 372 | 0 | 0 | Linux Node 24.24.0, 368 + 4. See PERFORMANCE.md for synthetic benchmark results. |
| QF-094 provider regressions | cd Tests/js && node --test --test-force-exit --test-concurrency=4 scroll-chrome.test.js provider-parity-doc.test.js youtube*.test.js search-media-bridge.test.js instagram-header.test.js reel-app-prompts.test.js playback-metadata.test.js share-registry.test.js | 2026-12-14 | QF-094 | 110 | 110 | 0 | 0 | Linux, Node 24. Swift and visual resize checks pending. |
| QF-092 maintainability pass | `cd Tests/js && npm test` (Node 22, Linux) | 2026-12-13 | c3b799a + QF-092 | 368 | 368 | 0 | Swift not run | Baseline on c3b799a 364/364. New `bundled-scripts.test.js` (4). All 15 extracted scripts byte-identical to the compiled Swift literals (literal evaluator). Swift build/tests pending owner ⌘U |
| QF-091 platform health and provider regression fixtures | cd Tests/js && node --test --test-force-exit --test-concurrency=4 banner-safety.test.js rules.test.js filter*.test.js open-app-prompts.test.js social-sponsored.test.js global-ad-protection.test.js scroll-chrome.test.js provider-parity-doc.test.js youtube*.test.js search-media-bridge.test.js instagram-header.test.js reel-app-prompts.test.js global-skipper-regression.test.js playback-metadata.test.js share-registry.test.js | 2026-12-13 | QF-091 | 246 | 246 | 0 | 0 | Linux, Node 24, jsdom. Simulated pages for 28 provider origins. Swift and device checks pending. |
| QF-090 provider filter regression fixtures | cd Tests/js && node --test --test-force-exit --test-concurrency=4 banner-safety.test.js rules.test.js filter*.test.js open-app-prompts.test.js social-sponsored.test.js global-ad-protection.test.js scroll-chrome.test.js provider-parity-doc.test.js youtube*.test.js search-media-bridge.test.js instagram-header.test.js reel-app-prompts.test.js global-skipper-regression.test.js | 2026-12-13 | QF-090 | 233 | 233 | 0 | 0 | Linux, Node 24, jsdom. Swift and signed-in device checks pending. |
| QF-089 system playback and provider fixtures | cd Tests/js && node --test --test-force-exit search-media-bridge.test.js playback-metadata.test.js provider-parity-doc.test.js youtube*.test.js spotify*.test.js scroll-chrome.test.js share-registry.test.js | 2026-12-13 | QF-089 | 99 | 99 | 0 | 0 | Linux, Node 24, jsdom. Swift and device checks pending. |
| QF-088 video mini-player and provider regression fixtures | cd Tests/js && node --test --test-force-exit search-media-bridge.test.js playback-metadata.test.js provider-parity-doc.test.js youtube*.test.js scroll-chrome.test.js share-registry.test.js | 2026-12-13 | QF-088 | 84 | 84 | 0 | 0 | Linux, Node 24, jsdom. Swift and device tests pending. |
| QF-087 music controls and regression fixtures | cd Tests/js && node --test --test-force-exit search-media-bridge.test.js playback-metadata.test.js provider-parity-doc.test.js spotify*.test.js youtube*.test.js scroll-chrome.test.js share-registry.test.js | 2026-12-13 | QF-087 | 91 | 91 | 0 | 0 | Linux, Node 24, jsdom. Swift and device tests pending. |
| QF-086 full JavaScript regression suite | cd Tests/js && node --test --test-force-exit --test-concurrency=3 *.test.js | 2026-12-13 | QF-086 | 331 | 331 | 0 | 0 | Linux, Node 24, jsdom. Swift and live device checks pending. |
| QF-085 playback and provider fixtures | cd Tests/js && node --test --test-force-exit youtube*.test.js spotify*.test.js search-media-bridge.test.js playback-metadata.test.js scroll-chrome.test.js share-registry.test.js provider-parity-doc.test.js | 2026-12-13 | QF-085 | 79 | 79 | 0 | 0 | Linux, Node 24, jsdom. Swift and device tests pending. |
| QF-084 registry, parity and media fixtures | node --test Tests/js/{provider-parity-doc,search-media-bridge,share-registry}.test.js | 2026-12-13 | QF-084 | 19 | 19 | 0 | 0 | Linux, Node 24. Registry checks inspect source. Swift and device testing pending. |
| QF-083 regression suite before final PiP fixture | npm test | 2026-12-13 | QF-083 | 312 | 312 | 0 | 0 | Linux, Node 24, jsdom |
| QF-083 final search, media and inventory fixtures | node --test Tests/js/*.test.js (focused workspace) | 2026-12-13 | QF-083 | 16 | 16 | 0 | 0 | Linux, Node 24, jsdom. Overlaps full suite. No native build or Swift tests. |
| QF-SEARCH-082 website, media and inventory | node --test search-media-bridge.test.js provider-parity-doc.test.js | 2026-12-13 | Changes on 3bab591 | 14 | 14 | 0 | 0 | Node and jsdom. Swift suites and signed-in device testing pending. |
| Home search provider inventory (QF-SEARCH-081) | `node --test provider-parity-doc.test.js` | 2026-12-13 | Changes on `f0b9923` | 4 | 4 | 0 | 0 | Registry and documentation consistency only. New Swift tests await Xcode 27.2. |
| Platform switching and website controls (QF-PROVIDER-080) | `node --test --test-force-exit scroll-chrome.test.js open-app-prompts.test.js social-sponsored.test.js` plus `provider-parity-doc.test.js` | 2026-12-13 | Changes on `39629ab` | 58 | 58 | 0 | Swift, simulator and live site checks pending | Node 24, jsdom |
| YouTube watch chips row under the player (QF-SOCIAL-079) | `node --test youtube-style-adapter.test.js`; Xcode `BuildProject`; live probe (temporary, removed) | 2026-12-13 | Working tree on `b05985b` | 15 | 15 | 0 | Signed-in device check pending | Node; iPhone 17 simulator, iOS 27.2 (probe signed out: no chips row rendered) |
| YouTube/YouTube Music revert to Dec 11 chrome (QF-SOCIAL-078) | Xcode `BuildProject`; `RunSomeTests` (PlatformTabs, NavigationGuard) | 2026-12-13 | Working tree on `bdc5442` | 37 | 37 | 0 | Simulator UI not run | iPhone 17 simulator, iOS 27.2 |
| YouTube fixed bars on Home (QF-SOCIAL-077) | Xcode `BuildProject`; simulator device interaction | 2026-12-13 | Working tree on `4fcc055` | 5 flows | 5 | 0 | Sticky chips row pins at y=53 while scrolled | iPhone 17 simulator, iOS 27.2, signed out |
| YouTube touch-revealed bars (QF-SOCIAL-076) | Xcode `RunSomeTests` (PlatformTabs); simulator device interaction | 2026-12-13 | Working tree on `3d4db78` | 15 tests + 4 flows | 15 + 4 | 0 | — | iPhone 17 simulator, iOS 27.2, signed out |
| Feed video mode + status bar scrim (QF-SOCIAL-075) | `node --test page-tone.test.js reel-app-prompts.test.js`; Xcode `RunSomeTests` (PlatformTabs, NavigationGuard); simulator device interaction | 2026-12-13 | Working tree on `d2f4983` | 50 tests + 3 flows | 50 + 3 | 0 | Short reel swipes unreliable (Facebook) | iPhone 17 simulator, iOS 27.2, signed out |
| Native suite on merge (QF-SEARCH-002 part 2) | Xcode Product › Test, scheme MyApp (owner-run); results read from the .xcresult | 2026-12-12 | 2001eff | 276 | 275 | 0 | 1 skipped | iPhone 17 simulator, iOS 27.2: incl. CandidateSearchRouteTests 4/4 and expansionPlatformsAreRegisteredOnceOverHTTPS. Skip: live YouTube probe. Earlier attempt on the physical iPhone built but ran 0 tests (free-profile app limit; test bundle failed to load) |
| Merge + store-link prompt fix (QF-SEARCH-002 part 1) | `cd Tests/js && npm test` (Node 22, Linux) | 2026-12-12 | `5266acb` + fix | 283 | 283 | 0 | Swift not run | Before the fix, the same suite on merge `5266acb` was 263/283 (20 `open-app-prompts` store-link failures, already present on `669b3e8`: no engine, rule or test file differed). Swift build/tests pending owner ⌘U |
| Candidate search + parity inventory (QF-SEARCH-001) | `cd Tests/js && npm test` (Node 22, Linux) | 2026-12-12 | f5e9d60 + QF-SEARCH-001 | 237 | 237 | 0 | Swift not compiled | JS 233 existing + 4 new `provider-parity-doc` checks (mutation check: removing a section fails 2/4). Baseline before changes 233/233. No Xcode/Swift toolchain: `CandidateSearchRouteTests` and the Swift edits never compiled or ran. No simulator or device |
| Home section visibility diagnostics (QF-HOME-071) | Xcode `XcodeRefreshCodeIssuesInFile` | 2026-12-12 | Working tree on `ad6a156` | 2 files | 2 | 0 | Build and runtime pending | Home and Settings source reported no diagnostics; controls use persistent AppStorage keys |
| Hide Continue Watching diagnostics (QF-FILTER-069) | Xcode `XcodeRefreshCodeIssuesInFile` | 2026-12-12 | Working tree on `ad6a156` | 2 files | 2 | 0 | Build and runtime pending | Settings and Filters source report no diagnostics; Home already observes the shared AppStorage preference |
| Reel playback overlay diagnostics (QF-SOCIAL-065) | Xcode `XcodeRefreshCodeIssuesInFile` | 2026-12-12 | Working tree on `ad6a156` | 2 files | 2 | 0 | Build, tests and runtime pending | `PlatformScreen.swift` and `WebModel.swift` reported no diagnostics |
| Full-screen reels (QF-SOCIAL-064) | `node --test reel-app-prompts.test.js instagram-header.test.js scroll-chrome.test.js`; Xcode `RunSomeTests` (PlatformTabs, NavigationGuard); simulator device interaction | 2026-12-12 | Working tree on `ad6a156` | 57 tests + 3 apps | 57 tests; 3 apps | 0 | Facebook reels letterboxed by design; feed status bar invisible after Reels | iPhone 17 simulator, iOS 27.2, signed out |
| Full-screen video pages (QF-SOCIAL-063) | Xcode device interaction; `RunSomeTests` (PlatformTabs, NavigationGuard); `node --test instagram-header.test.js` | 2026-12-12 | Working tree on `ad6a156` | 4 pages + 46 tests | 46 tests; Back works on 4/4 | 3 layout issues (2 fixed after, not re-checked) | YouTube Shorts not reachable | iPhone 17 simulator, iOS 27.2, signed out |
| Header/footer placement (QF-SOCIAL-062) | Xcode device interaction (hierarchy + screenshots), `RunSomeTests` (PlatformTabs) | 2026-12-12 | Working tree on `ad6a156` | 11 screens + 14 tests | 14 tests | 0 | Fixes after the measurement not re-measured | iPhone 17 simulator, iOS 27.2, signed out. Footer 14 pt above the bottom on all app tabs; header 12 pt below the status bar on all platforms |
| Expansion platforms rule expectation (QF-SOCIAL-060) | Xcode `RunSomeTests` (LauncherLinkTests) | 2026-12-12 | Working tree on `ad6a156` | 12 | 12 | 0 | 0 | `expansionPlatformsAreRegisteredOnceOverHTTPS` now expects the ad rule plus the shared `stay_in_quietfeed` app-prompt rule per platform |
| Reels pop-ups, video pages, hold still (QF-SOCIAL-060) | `node --test reel-app-prompts.test.js instagram-header.test.js scroll-chrome.test.js`; Xcode `RunSomeTests` (PlatformTabs, NavigationGuard); simulator device interaction (partial) | 2026-12-12 | Working tree on `ad6a156` | 56 | 56 | 0 | Final simulator check pending (sessions dropped) | iOS 27.2 iPhone Duo simulator, signed out. Earlier build: TikTok layout pass, pop-up backdrop blocked swipes (fixed after, unverified) |
| Instagram avatar/Reels/Create/strays (QF-SOCIAL-056) | `node --test instagram-header.test.js`; Xcode `RunSomeTests` (PlatformTabs, NavigationGuard); simulator device interaction | 2026-12-11 | Working tree on `7dbbc47` | 44 | 44 | 0 | Open issues noted in CHANGELOG | iOS 27.2 simulator, signed in; 12 scroll captures without flashing rows |
| Instagram footer/header (QF-SOCIAL-055) | `node --test instagram-header.test.js`; Xcode `RunSomeTests` (PlatformTabs, NavigationGuard, LauncherLink); simulator device interaction | 2026-12-11 | Working tree on `7dbbc47` | 53 | 52 | 1 | Full JS suite 248/268 (20 failures in-progress open-app rules) | Failing Swift test `expansionPlatformsAreRegisteredOnceOverHTTPS` comes from in-progress all-provider prompt rules. Simulator iOS 27.2 signed in: feed bars hidden, full-screen scroll, footer tabs, Activity/Back/Close pass; Create via Instagram row |
| Open-app prompts hidden (QF-SOCIAL-040) | `npm test` (Tests/js); Xcode `RunSomeTests` (LauncherLinkTests, PlatformOverflowRulesTests, PlatformCapabilitiesTests, PlatformTabsTests) | 2026-12-11 | Working tree on `f12644a` | 272 | 272 | 0 | Live-page check pending | JS 241/241 incl. new open-app-prompts 8/8; Swift 31/31. No simulator UI or device run |
| Full screen while scrolling, simulator (QF-SOCIAL-039) | Xcode device interaction: InstallAndRun + screenshots/hierarchy (YouTube, YouTube Music, Facebook, Reddit) | 2026-12-11 | Working tree on `f12644a` | 4 platforms | 4 | 0 | YouTube bottom bar not present; chips frame moved (y 9–58 hidden, 113.8 shown) but YouTube hides chips on scroll-down | iOS 27.2 simulator, existing website data. Page fills screen while bars hidden; bars return full size; no content jump; no crash |
| Full screen while scrolling (QF-SOCIAL-039) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, NavigationGuardTests) | 2026-12-11 | Working tree on `f12644a` | 33 | 33 | 0 | Visual check pending | Build passed in 22.8 s. No simulator UI or device run |
| Full header after scrolling (QF-SOCIAL-038) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests) | 2026-12-11 | Working tree on `2d8856a` | 11 | 11 | 0 | Visual check pending | Build passed in 16.8 s. No simulator UI or device run |
| Floating chrome simulator run (QF-SOCIAL-036) | Xcode device interaction: InstallAndRun + screenshots/hierarchy (Facebook, YouTube, YouTube Music, Reddit) | 2026-12-11 | `92a28b5` | 9 checks × 4 | 25 | 7 | 4 n/a or partial | iOS 27.2 simulator, existing website data (Facebook already signed in). Failures: footer over home indicator (3), header returns collapsed (3), Reddit duplicate top bar (1). Facebook clock unreadable on white. No crash |
| YouTube header like YouTube Music (QF-SOCIAL-035) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, NavigationGuardTests) | 2026-12-11 | Working tree on `f5e9d60` | 33 | 33 | 0 | Visual/device check pending | Build passed in 41.0 s. No simulator UI or device run |
| Pages begin below header (QF-SOCIAL-034) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, NavigationGuardTests, MediaPlaybackEngineTests) | 2026-12-11 | Working tree on `f5e9d60` | 44 | 44 | 0 | Visual/device check pending | Build passed in 45.36 s. No simulator UI or device run |
| Full-screen floating chrome for all apps (QF-SOCIAL-033) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests, NavigationGuardTests, MediaPlaybackEngineTests) | 2026-12-11 | Working tree on `f5e9d60` | 47 | 47 | 0 | Visual/device check pending | Build passed in 36.03 s. No simulator UI or device run |
| See-through capsules (QF-SOCIAL-032) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests); `RenderPreview` (temporary) | 2026-12-11 | Working tree on `f5e9d60` | 14 | 14 | 0 | Device check pending | Preview: background visible through capsules; tint raised from 0.12 to 0.26 after white icons were weak on white content. No device run |
| Brand-border capsules (QF-SOCIAL-031) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests); `RenderPreview` (temporary capsule preview) | 2026-12-11 | Working tree on `f5e9d60` | 14 | 14 | 0 | Device check pending | Preview showed red/blue/white/green borders on clear glass; highlight band outside the capsule found and fixed. No device run |
| Per-app capsule colours (QF-SOCIAL-030) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests) | 2026-12-11 | Working tree on `f5e9d60` | 14 | 14 | 0 | Visual/device check pending | Build passed in 18.17 s. No simulator UI or device run |
| Facebook scroll-away bars + header below clock (QF-SOCIAL-029) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests) | 2026-12-11 | Working tree on `f5e9d60` | 14 | 14 | 0 | Visual/device check pending | Build passed in 18.12 s. No simulator UI or device run |
| Facebook one-line header (QF-SOCIAL-028) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests) | 2026-12-11 | Working tree on `f5e9d60` | 14 | 14 | 0 | Visual/device check pending | Build passed in 17.81 s. No simulator UI or device run |
| Facebook composer header (QF-SOCIAL-027) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests, `NavigationGuardTests/facebookReelsAndWatchOpenLikeTheApp`); `node --check` | 2026-12-11 | Working tree on `f5e9d60` | 15 | 15 | 0 | Visual/device check pending | Build passed in 18.15 s; avatar URL validation covered. No simulator UI or device run |
| Facebook top edge (QF-SOCIAL-026) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests) | 2026-12-11 | Working tree on `f5e9d60` | 14 | 14 | 0 | Visual/device check pending | Build passed in 20.82 s. No simulator UI or device run |
| Facebook floating header/footer (QF-SOCIAL-025) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests, `NavigationGuardTests/facebookReelsAndWatchOpenLikeTheApp`) | 2026-12-11 | Working tree on `f5e9d60` | 15 | 15 | 0 | Visual/device check pending | Build passed in 17.81 s. No simulator UI or device run |
| Facebook tab strip hidden (QF-SOCIAL-024) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, `NavigationGuardTests/facebookReelsAndWatchOpenLikeTheApp`); `node --check` | 2026-12-11 | Working tree on `f5e9d60` | 12 | 12 | 0 | Visual/device check pending | Build passed in 14.95 s; JS syntax OK. No simulator UI or device run |
| Facebook header capsule (QF-SOCIAL-023) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, EdgeControlsPlacementTests) | 2026-12-11 | Working tree on `f5e9d60` | 14 | 14 | 0 | Visual/device check pending | Build passed in 15.98 s. No simulator UI or device run |
| Facebook minimal header (QF-SOCIAL-022) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, `NavigationGuardTests/facebookReelsAndWatchOpenLikeTheApp`); `node --check` on the extracted Facebook script | 2026-12-11 | Working tree on `f5e9d60` | 12 | 12 | 0 | Visual/device check pending | Build passed in 14.38 s; JS syntax OK. No simulator UI or device run |
| Facebook capsule footer (QF-SOCIAL-021) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, `NavigationGuardTests/facebookReelsAndWatchOpenLikeTheApp`) | 2026-12-11 | Working tree on `f5e9d60` | 12 | 12 | 0 | Visual/device check pending | Build-for-testing passed in 16.971 s; includes the new footer-order expectation. No simulator UI or device run |
| Social chrome validation (QF-SOCIAL-017) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (PlatformTabsTests, LauncherLinkTests, NavigationGuardTests); device interaction | 2026-12-11 | Working tree on `6e23908` | 38 | 38 | 0 | Facebook runtime pending | Native selection passed 38/38 after correcting Facebook Hide header default. Simulator: TikTok loaded with no full-app promotion. Facebook inspection blocked by two unexpected exits; fresh follow-up exited before interaction, with no exception/signal/termination reason captured |
| Facebook app-style live navigation (QF-SOCIAL-016) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (`PlatformTabsTests/facebookLiveNavigationMatchesTheAppStyleDestinations`) | 2026-12-11 | Working tree on `6e23908` | 1 | 1 | 0 | Device visual re-check pending | Active Xcode destination; build-for-testing passed in 16.635 s; focused test 1/1 |
| TikTok full-app promotion (QF-SOCIAL-015) | Xcode `BuildProject`; live diagnostics for `WebModel.swift` | 2026-12-11 | Working tree on `6e23908` | — | — | 0 | Automated tests and updated device check not run | Active Xcode destination; build passed in 8.698 s and `WebModel.swift` reported no diagnostics; supplied screenshot established the target modal before implementation |
| Facebook Open app promotion (QF-SOCIAL-014) | Xcode `BuildProject`; live diagnostics for `WebModel.swift` | 2026-12-11 | Working tree on `6e23908` | — | — | 0 | Automated tests and updated device check not run | Active Xcode destination; project build passed in 5.518 s and `WebModel.swift` reported no diagnostics; supplied screenshot confirmed a fixed bottom Open app action before this revision |
| Facebook destination merge repair (QF-SOCIAL-013) | Xcode `BuildProject`; live diagnostics for `WebModel.swift` and `PlatformCapabilities.swift` | 2026-12-11 | Working tree on `6e23908` | — | — | 0 | Tests not run | Active Xcode destination; project build passed in 8.123 s, both files reported no diagnostics. No simulator UI or device run |
| Social continuity validation (QF-SOCIAL-009) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (NavigationGuardTests, LauncherLinkTests, AuthenticationRoutingTests); `cd Tests/js && npm test` | 2026-12-11 | 7d9d60a | 276 | 276 | 0 | 0 | Native 43/43 on the active iOS simulator incl. the three new QF-SOCIAL-008 tests; JS 233/233 incl. the nested-comment sponsored fixture. No device run |
| Facebook ads only + social ad-break fix (QF-SOCIAL-007) | `cd Tests/js && npm test`; Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` | 2026-12-11 | 06c4d64 + 007 changes | 492 | 491 | 0 | 1 skipped | JS 231/231; native 260/261 (skip: live YouTube probe). No live feed or device |
| Social Instagram-style look and filters (QF-SOCIAL-006) | Xcode `BuildProject(buildForTesting: true)`; `RunAllTests`; `node --test rules.test.js social-sponsored.test.js` | 2026-12-10 | d07973c + 006 changes | 280 | 279 | 0 | 1 skipped | Native 260/261 (skip: live YouTube probe); JS 19/19. No live feed or device |
| Platforms by category (QF-HOME-CATEGORIES-001) | Xcode `BuildProject(buildForTesting: true)`; `RunAllTests`; `RenderPreview` (Home) | 2026-12-10 | e5c4ea3 + categories | 258 | 257 | 0 | 1 skipped | Active iOS simulator; skip is the live YouTube probe. Preview checked the Home grid header; Platforms sheet not visually checked |
| Draggable edge controls (QF-SOCIAL-005) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (EdgeControlsPlacementTests, LauncherLinkTests, MediaPlaybackEngineTests); device interaction iPhone 17 simulator | 2026-12-10 | 051d8c6 + 005 changes | 24 | 24 | 0 | 0 | Simulator TikTok signed out: drag, snap, menu cycle, per-site memory, Close pass |
| Edge-to-edge social layout (QF-SOCIAL-004) | `npm test`; Xcode `BuildProject(buildForTesting: true)`; `RunAllTests`; device interaction iPhone 17 simulator | 2026-12-10 | b223d8a + 004 changes | 482 | 481 | 0 | 1 skipped | JS 229/229; native 252/253 (skip: live YouTube probe). Simulator TikTok signed out: layout, long-press menu, Close pass; control overlap, X-only dialog, fade open |
| Social sign-in and header rules (QF-SOCIAL-003) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (AuthenticationRoutingTests, LauncherLinkTests, NavigationGuardTests) | 2026-12-10 | 1e03ec6 + 003 changes | 40 | 40 | 0 | 0 | Active iOS simulator. No real sign-in |
| Sponsored-label probe (QF-SOCIAL-002) | `cd Tests/js && npm test` | 2026-12-10 | 816911f + probe | 227 | 227 | 0 | 0 | Local Node; 3 new synthetic probe fixtures. No live feed or device |
| Social platforms and sponsored labels (QF-SOCIAL-001) | `cd Tests/js && npm test`; Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` | 2026-12-10 | 2dc3867 + QF-SOCIAL-001 changes | 476 | 475 | 0 | 1 skipped | JS 224/224 local Node (6 new synthetic sponsored fixtures); native 251/252 on the active iOS simulator, skip is the live YouTube probe. No live feed, simulator UI or device check |
| Scroll-chrome rescan bound (QF-GLOBAL-SKIPPER-020) | `cd Tests/js && npm test` | 2026-12-10 | 6428256 + 020 changes | 218 | 218 | 0 | 0 | Local Node. New scroll-chrome fixtures: 40 events → 40 scans before, ≤2 after. No device timing |
| Home header centring preview (QF-GLOBAL-SKIPPER-018) | Xcode `RenderPreview` (ObsidianGlass.swift, iPad Air 11-inch (M4), iOS 27.2) | 2026-12-10 | 0eb9332 + 018 changes | 1 | 1 | 0 | 0 | Visual check at 320 and 680 pt with a centre guide; build succeeded as part of the preview. String changes not covered by tests |
| UI fix re-check (QF-GLOBAL-SKIPPER-017) | Device interaction on iPad Air 11-inch (M4) simulator, iOS 27.2; `RunAllTests` | 2026-12-10 | a1cc810 + `MainTabs(isCovered:)` | 251 | 250 | 0 | 1 skipped | Simulator: Platforms Done PASS, mini-player Close PASS, covered-tab accessibility hierarchy FAIL/unresolved, keyboard checks skipped (no on-screen keyboard). Native suite skip is the live YouTube probe |
| Mini-player hit areas, covered tabs, Platforms Done (QF-GLOBAL-SKIPPER-016) | Xcode `BuildProject`; `RunAllTests` | 2026-12-10 | 6edd776 + 016 changes | 251 | 250 | 0 | 1 skipped | Active iOS simulator. No runtime UI re-check of the changed controls; skipped test is the live YouTube probe |
| iPad layout audit and tab-bar clearance (QF-GLOBAL-SKIPPER-015) | Device interaction on iPad Air 11-inch (M4) simulator, iOS 27.2; `RunAllTests` | 2026-12-10 | b063b49 + clearance/keyboard changes | 251 | 250 | 0 | 1 skipped | Landscape scroll-to-end on Home, Filters, Blocking, Stats, Settings: all clear the tab bar. Software-keyboard changes not exercised (hardware keyboard attached). Native suite skip is the live YouTube probe. No device run |
| Media error capture (QF-GLOBAL-SKIPPER-014) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (MediaErrorDiagnosticsTests, PlatformHealthReportTests, PlatformHealthLedgerTests) | 2026-12-10 | 665b035 + QF-GLOBAL-SKIPPER-013 changes | 22 | 22 | 0 | 0 | Active iOS simulator (scheme MyApp). Bridge `errorCode` (inline JS in WebModel) not exercised by tests. No device run |
| Watch Later card narrow/Dynamic Type preview (QF-GLOBAL-SKIPPER-012) | Xcode `BuildProject`; `RenderPreview` (ObsidianGlass.swift, iPhone 18 Pro, iOS 27.2) | 2026-12-10 | 8a57256 + uncommitted card change | 1 | 1 | 0 | 0 | Visual check only: 320 pt width at default size and AX3. No simulator UI or device run |
| Pending Prime work validation (QF-GLOBAL-SKIPPER-010) | Xcode `BuildProject(buildForTesting: true)`; `RunAllTests`; `cd Tests/js && npm test` | 2026-12-10 | 29ef523 + uncommitted owner Prime changes, QF-PRIME-ADS-019 and QF-GLOBAL-SKIPPER-009 | 457 | 456 | 0 | 1 skipped | Native 241/242 on the active iOS simulator (scheme MyApp), skipped test is the live YouTube probe; JS 215/215 local Node. No device run |
| Prime stall recovery fixtures (QF-GLOBAL-SKIPPER-009) | `node --test --test-name-pattern="Prime stall\|deadlock\|Prime Conceal: a frozen" prime-video-ads.test.js` | 2026-12-10 | 29ef523 + uncommitted QF-PRIME-ADS-019 and 009 changes | 4 | 4 | 0 | 0 | Local Node, targeted fixtures only. No native build/test, simulator UI or device run |
| Auth probe lifecycle validation (QF-GLOBAL-SKIPPER-008) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (AuthenticationProbeLifecycleTests, AuthenticationTabSessionTests, AdBlockerTests); `cd Tests/js && npm test` | 2026-12-10 | 29ef523 + uncommitted QF-PRIME-ADS-019 `FilterEngine.js` | 226 | 226 | 0 | 0 | Native 12/12 on the active iOS simulator (scheme MyApp); JS 214/214 local Node. Full native suite not run. No device run |
| Prime frozen-ad cover release (QF-PRIME-ADS-019) | `cd Tests/js && npm test` | 2026-12-10 | fdc0cfe + uncommitted `FilterEngine.js` | 214 | 214 | 0 | 0 | Local Node only. No native build, simulator or device run |
| Consolidated Prime stall validation (QF-PRIME-STALL-VALIDATE, step 1) | `cd Tests/js && npm test`; Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` | 2026-12-09 | afcc142 + `PlatformScreen.swift` optional Safari action fix | 423 | 422 | 0 | 1 skipped | JS 186/186 local Node; native 236/237 on the active iOS simulator, skipped test is the live YouTube probe. Owner's simulator Prime playback stuck as previously recorded (simulator limit). No device run |
| Merged Prime branches (audio reliability, playback recovery QF-PRIME-ADS-015/016) | Xcode `BuildProject(buildForTesting: true)`; `RunAllTests`; `cd Tests/js && npm test` (182/182 after the later audio-branch merge; 179/179 before) | 2026-12-09 | merges of `qf-prime-playback-recovery` and `qf-prime-audio-reliability` into main | 418 | 417 | 0 | 1 skipped | iPhone 17 simulator, iOS 27.2; skipped test is the live YouTube probe. Merge fixed one compile error from the branch (async `evaluateJavaScript` in the cover-expiry task). No device run |
| Native suite (QF-PRIME-ADS-014) | Xcode `BuildProject`; `RunAllTests` | 2026-12-09 | a12141a + uncommitted `WebModel.swift` | 236 | 235 | 0 | 1 skipped | iPhone 17 simulator, iOS 27.2; skipped test is the live YouTube probe |
| JS fixtures (QF-PRIME-ADS-014) | `cd Tests/js && npm test` | 2026-12-09 | a12141a + uncommitted `WebModel.swift` | 174 | 174 | 0 | 0 | Local Node |
| Native suite on device (QF-PRIME-ADS-014) | Xcode `RunAllTests` | 2026-12-09 | a12141a | 236 | 0 | 0 | 236 not run | Karunakar's iPhone: free-profile app-install limit; test runner not installed, unit bundle not loaded |
| Prime reliability consolidated JS | npm test | 2026-12-09 | 9366d22 | 174 | 174 | 0 | 0 | GitHub Actions 48354344739; both reported JS jobs successful |
| Prime reliability native CI | GitHub Actions | 2026-12-09 | 9366d22 | — | — | — | Not executed | Both native jobs cancelled before recorded steps; logs unavailable |
| Consolidated JS retry | npm test | 2026-12-09 | aa31111 | 162 | 161 | 0 | 1 cancelled | GitHub Actions run 48339635932; Prime file timed out at 120 seconds |
| Consolidated JS CI | npm test | 2026-12-09 | 0eedc5e | 126 | 123 | 0 | 3 cancelled | GitHub Actions run 48335600337; file timeout and teardown observer errors; iOS job cancelled |
| Prime ad modes (QF-PRIME-ADS-003) | `cd Tests/js && npm test` (147/147); Xcode `BuildProject`; `RunProject` on Karunakar's iPhone (DEBUG) | 2026-12-09 | see CHANGELOG | 148 | 148 | 0 | 0 | Physical iPhone, signed in: Conceal cover and mute during a 90 s mid-roll (`conceal-start`, sound off per owner), undone on mode change; Strict paused once (`strict-stop held=yes`) and Leave closed the page. Pending on device: sound back after a natural ad end, Watch Ad, fullscreen, consecutive ads |
| Prime ad delivery on device (QF-PRIME-AD-003) | Xcode `RunProject` on Karunakar's iPhone (DEBUG), `GetConsoleOutput` | 2026-12-08 | `971ceba` | 1 | 1 | 0 | 0 | Physical iPhone, signed in: ad detected `kind=provider-enforced skip=none`; stitched HLS (`iad_2`) confirmed. Ad not removable |
| Strict mode notice, no pause (QF-ZERO-ADS-001) | `cd Tests/js && npm test` (127/127); Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (233 passed, 1 skipped) | 2026-12-08 | see CHANGELOG | 361 | 360 | 0 | 1 | Fixtures only. The new notice banner was not re-seen on the simulator and nothing was run on a physical iPhone |
| Strict hold on Prime, Spotify 100 transitions (QF-ZERO-ADS-001) | `cd Tests/js && npm test` (127/127); Xcode `BuildProject(buildForTesting: true)`; manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-08 | see CHANGELOG | 128 | 128 | 0 | 0 | Simulator, Prime free title, Strict on: `strict=paused held=yes`, then `strict=held` only; banner seen; Leave not tapped. Not a device check |
| Global ad protection, Strict mode (QF-ZERO-ADS-001) | `cd Tests/js && npm test` (126/126); Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (233 passed, 1 skipped); manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-08 | `3fb7933` | 360 | 359 | 0 | 1 | Simulator: Strict toggle in Filters; Prime free-title ad logged `strict=paused`. Pause holding not confirmed on screen; banner not captured. Not a device check |
| Logo-only capsule everywhere (QF-GLOBAL-SKIN-004) | Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (232 passed, 1 skipped); manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-08 | `cdafc12` | 233 | 232 | 0 | 1 | Simulator: Instagram (signed in) header and page actions with Account and Status; Prime Video with Search; ETV Win landscape. Other platforms by test only |
| 11 new platforms (QF-STREAMING-EXPANSION-001) | `curl` of each official URL; Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (232 passed, 1 skipped); manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-08 | `0d11cc0` | 233 | 232 | 0 | 1 | Simulator, signed out: all 11 home pages loaded in the app; Home cards and the Platforms list seen. The upgrade seeding change could not be seen on this simulator: an earlier build in this session had already created the rows switched off. No sign-in or playback checked |
| Prime ad check gate (QF-PRIME-AD-002) | `cd Tests/js && npm test` (119/119; 5 new fail on the previous engine); Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` RuleStore, decode, SkipAdButtonRule (11/11); manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-08 | `16720ab` | 130 | 130 | 0 | 0 | Simulator, signed out, free title: live ad detected `kind=provider-enforced skip=none`. Ad playback froze at 0:29 with and without filters, so it was a simulator limit. No Skip control seen. Not a device check |
| In-app sign-in and tabs (QF-AUTH-BROWSER-001, partial) | Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (231 passed, 1 skipped; 14 new in `AuthenticationBrowserTests.swift`); `cd Tests/js && npm test` (114/114); manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-08 | `e3c46cf` | 345 | 344 | 0 | 1 | Simulator, signed out: Netflix login method sheet, sign-in tab on Netflix's login page, closing it returns to the page. Not run: other providers' sign-in, signed-in persistence, iPad, landscape, memory pressure, physical device |
| Shared floating header (QF-UNIFIED-HEADER-010) | `cd Tests/js && npm test` (114/114); Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (217 passed, 1 skipped); manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-08 | `f4d7951` | 332 | 331 | 0 | 1 | Simulator, signed out: YouTube, YouTube Music, and Instagram headers in portrait and landscape; search; account panel from page actions; YouTube menu sheet; YouTube Music guide and profile sign-in; fullscreen entry and exit; mini player over Home. Not seen: signed-in avatars, iPad. Not a device check |
| Spotify long-session ads (QF-GLOBAL-AD-002) | `cd Tests/js && npm test` (114/114; `spotify-ads.test.js` 6/6, 3 fail on the previous engine); Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (215 passed, 1 skipped); `RunSomeTests` RuleStore and rule decode 8/8; manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-07 | `9a33b4b` | 338 | 337 | 0 | 1 | Simulator, Spotify session present: playback continued with the play() hook; DEBUG log `played=detached`. No ad played, so detection and muting are fixture-only |
| Prime Video ad audit (QF-PRIME-AD-001) | `cd Tests/js && npm test` (108/108; `prime-video-ads.test.js` 6/6, 4 of them fail on the previous engine); Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (215 passed, 1 skipped) | 2026-12-07 | `e5927d2` | 324 | 323 | 0 | 1 | Node jsdom fixtures with markup modelled on the engine's Prime selectors, not captured. No live Prime ad, simulator playback, or device run |
| Final media headers (QF-MEDIA-FINAL-001 part 1) | `cd Tests/js && npm test` (102/102); Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (215 passed, 1 skipped); manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-07 | `9162f2d` | 318 | 317 | 0 | 1 | Simulator, logged out: YouTube header logo/Search/Close portrait and landscape; Close long press and account panel with Sign In; YouTube Music guide without Open App; landscape rail. Upgrade not shown by the provider signed out. Not a device check |
| Skin pass 3: YouTube Music search rows and Explore tiles (QF-OBSIDIAN-SKIN-004) | `cd Tests/js && npm test` (100/100); Xcode `BuildProject(buildForTesting: true)`; `RunAllTests` (214 passed, 1 skipped); manual `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-07 | Working tree on `7bfe755` | 315 | 314 | 0 | 1 | Simulator, logged out: music search rows, album, Explore, YouTube fullscreen entry and exit seen. Screenshots in deep-skin-audit. Not a device check |
| Build | Xcode `BuildProject` | 2026-12-04 | `bb3b0fd` | 1 | 1 | 0 | 0 | Active Xcode destination |
| Adaptive build-for-testing | Xcode `BuildProject(buildForTesting: true)` | 2026-12-04 | Working tree on `8517284` | 1 | 1 | 0 | 0 | Active Xcode destination |
| Mini-player adaptive geometry | Xcode `RunSomeTests` | 2026-12-04 | `0399005` source | 2 | 2 | 0 | 0 | iOS simulator |
| Performance benchmarks | Xcode `RunSomeTests` | 2026-12-04 | `0399005` | 3 | 3 | 0 | 0 | iPhone 18 Pro simulator, iOS 27.2 |
| Security/navigation/privacy focus | Xcode `RunSomeTests` | 2026-12-04 | Working tree on `d596fad` | 40 | 40 | 0 | 0 | iOS simulator |
| Privacy manifests and shared storage | Xcode `BuildProject(buildForTesting: true)`, `plutil -lint`, `RunSomeTests` | 2026-12-04 | Working tree on `796b9cf` | 18 | 18 | 0 | 0 | Active iOS simulator; 1 build, 3 plist validations, 14 tests |
| Platform audit / YouTube filter regression | `cd Tests/js && npm test`, Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` | 2026-12-04 | Working tree on `3d24acb` | 71 | 71 | 0 | 0 | Node jsdom fixtures: 34; browser/playback/navigation tests: 36; simulator build: 1 |
| YouTube Music track metadata (QF-021) | `cd Tests/js && npm test` (54/54; 3 new `playback-metadata` tests); Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (`YouTubeMusicNowPlayingTests`, `PlatformAccountSummaryTests`, 8/8); temporary probe (reverted); manual simulator check on iPhone 18 Pro | 2026-12-06 | Working tree on `24316ff` | 54 JS, 8 Swift | 62 | 0 | 0 | Simulator: after the fix, the mini player shows artwork, "Quiet", "Feeder", the progress line, and play/pause above the capsule. Screenshot 001d-music-mini-player-fixed. Not a device check |
| Header account avatar and panel (QF-NATIVE-HEADER-003, partial) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (`PlatformAccountSummaryTests`, 3 tests; `YouTubeMusicNowPlayingTests`, 5 tests); manual simulator check on iPhone 18 Pro | 2026-12-06 | Working tree on `57f336b` | 8 | 8 | 0 | 0 | Manual: avatar opens the panel with local label, platform, status unknown, and three actions on an Obsidian panel background. Screenshots in artifacts/screenshots/obsidian-glass/platform-header/. Not built: the rest of the header spec. Not a device check |
| YouTube Music mini player and Now Playing (QF-NATIVE-UI-001D, partial) | Xcode `BuildProject(buildForTesting: true)`; `RunSomeTests` (`YouTubeMusicNowPlayingTests`, 5 tests); manual simulator runs with temporary DEBUG probes (reverted) | 2026-12-05 | Working tree on `3dcb1ff` | 5 | 5 | 0 | 0 | Build and unit tests pass. Simulator: track plays but the native mini player does not appear, because metadata maps to nil (QF-021). Device channel and shell hook instability interrupted probe runs. Not a device check |
| Reference-match pass: platform bottom navigation and YouTube adapter v2 (QF-NATIVE-UI-001 reference images) | `cd Tests/js && npm test` (51/51); Xcode `BuildProject(buildForTesting: true)`; manual `RunProject` and `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `87e8531` | 51 | 51 | 0 | 0 | Manual: YouTube and YouTube Music show the native bottom capsule; site bottom bar hidden on YouTube; header truncates on YouTube Music. Screenshots ref-youtube-nav-v1 and ref-music-nav-v1. Not a device check |
| YouTube Music home styling (QF-NATIVE-UI-001C) | `cd Tests/js && npm test`; Xcode `BuildProject`; temporary DEBUG probe (reverted); manual `RunProject`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `2d2bf28` | 51 JS (5 new) | 51 | 0 | 0 | Probe measured two-row cards (20), chips (11), shelves (5), artwork radius 0px. After: artwork and card corners visibly rounded in the carousel; top of page essentially unchanged. Playback and search on the page not verified. Screenshots 001c-youtube-music-home-before/after and 001c-youtube-music-carousel-after. Not a device check |
| YouTube watch-page player styling (QF-NATIVE-UI-001B2) | `cd Tests/js && npm test`; Xcode `BuildProject`; temporary DEBUG probe (reverted); manual `RunProject`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `e234167` | 46 JS | 46 | 0 | 0 | Probe measured `#player-container-id` (402x226), `video` 16:9 with site object-fit cover. After: player inset with rounded corners; ratio unchanged. Playback controls not verified. Screenshot 001b2-youtube-watch-after. Not a device check |
| YouTube feed styling adapter (QF-NATIVE-UI-001B) | `cd Tests/js && npm test`; Xcode `BuildProject` and `RunSomeTests` (`PlatformCapabilitiesTests`, `PlatformSearchRouteTests`); manual `RunProject`, `DeviceInteractionSynthesize` before/after on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `abb54f8` | 45 JS (5 new adapter scope tests) + 7 Swift | 52 | 0 | 0 | Manual: feed cards show inset margins and rounded corners (after v2); the watch page shows no visible player change (unverified). Screenshots 001b-youtube-feed-before/after(-v2) and 001b-youtube-watch-after. Not a device check |
| Native platform header search (QF-NATIVE-UI-001A) | Xcode `BuildProject` (build and build-for-testing), `RunProject`, `DeviceInteractionSynthesize`, `RunSomeTests` (`PlatformSearchRouteTests`, `PlatformSearchHistoryTests`, `PlatformCapabilitiesTests`) on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `28039b3` | 12 | 12 | 0 | 0 | Manual: header search icon appears on YouTube; sheet opens; query "quiet feed" applied in the current session. Screenshots in artifacts/screenshots/obsidian-glass/native-platforms/. Reference images not attached: fidelity unverified. Not a device check |
| Streaming provider checks (QF-010) | Manual: `RunProject`, `xcrun simctl openurl`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator (logged out) | 2026-12-05 | Working tree on `28039b3` | — | — | — | — | Manual: Netflix, Prime Video, Disney+, Paramount+, Peacock load (no login wall); HBO Max shows a legal "Agree" dialog (expected, not auto-accepted); Hulu shows a bundle promo modal not hidden (QF-020). Not a device check |
| Instagram check (QF-IG-001) | Manual: `RunProject`, `xcrun simctl openurl`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator (logged out) | 2026-12-05 | Working tree on `8082e3f` | — | — | — | — | Manual: logged-out landing ("Open Instagram", "Log in or sign up") loads; feed, Reels, Explore, and suggested-post rules not reachable without signing in. Not a device check |
| Spotify ad log check (QF-019) | Manual: debug `RunProject`, `xcrun simctl openurl`, `DeviceInteractionSynthesize`, `GetConsoleOutput` filtered to `QF-AD`, iPhone 18 Pro simulator (logged out) | 2026-12-05 | Working tree on `050c134` | — | — | — | — | Manual: about three minutes of playback; track changes logged; no ad observed or logged. Not a device check |
| YouTube Music Premium card (QF-YTM-002) | Temporary debug probe (uncommitted, reverted); manual `RunProject`, `xcrun simctl openurl`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `d71c4ae` | — | — | — | — | Card and its "No thanks" button not found in the DOM during two polling windows; the card appeared in an earlier session. Not reproduced; no rule change |
| Spotify Premium card (QF-SPOTIFY-002) | Temporary debug probe (uncommitted, reverted); manual `RunProject`, `xcrun simctl openurl`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator; `cd Tests/js && npm test` | 2026-12-05 | Working tree on `6f7c8c1` | 40 | 40 | 0 | 0 | Fixture from captured markup failed before the rule change and passed after; simulator: card hidden, other home content kept. JS suite 40/40 |
| Spotify check (QF-SPOTIFY-001) | Manual: `RunProject`, `xcrun simctl openurl`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator; `cd Tests/js && npm test` | 2026-12-05 | Working tree on `e909a2b` | 39 | 39 | 0 | 0 | Manual: load and play (no sign-in) passed; Premium card not hidden (QF-017); minimize shows "Mini-player unavailable" for audio-only playback. Temporary rule change and fixture reverted; JS suite 39/39 |
| YouTube Music check (QF-YTM-001) | Manual: `RunProject`, `xcrun simctl openurl`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator; Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformSearchRouteTests`, `PlatformCapabilitiesTests`) | 2026-12-05 | Working tree on `3e321c7` | 7 | 7 | 0 | 0 | Manual: load, in-page search, mini-player, next, pause passed; deep-link search route applied the query and was enabled. No previous control; Premium "No thanks" not dismissed; sign-in not tested. Automated tests 7/7 |
| Search history in the running app (QF-SEARCH-004) | Manual: `RunProject` with debugger, `xcrun simctl openurl`, LLDB `expr` on `UserDefaults`, Settings tap on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `0ec96b7` | — | — | — | — | Manual: YouTube and Prime Video each stored one entry; disabled Spotify stored nothing; Settings > Clear Search History (confirmed) emptied both keys. Note: the first `openurl` timed out while the debugger was attached; a retry succeeded |
| Platform search history (QF-SEARCH-003) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformSearchHistoryTests`, `PlatformSearchRouteTests`, `NativeIntegrationTests`, `WidgetSystemTests`) | 2026-12-05 | Working tree on `4512b28` | 21 | 21 | 0 | 0 | Build passed; store and routing tests only. Settings control and recording in the running app not checked |
| Search routes in-browser (QF-SEARCH-002) | Manual `RunProject`, `xcrun simctl openurl`, `DeviceInteractionSynthesize` on iPhone 18 Pro simulator; plus Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformSearchRouteTests`, `NativeIntegrationTests`, `WidgetSystemTests`) | 2026-12-05 | Working tree on `b520e8a` | 16 | 16 | 0 | 0 | Manual in-browser: YouTube results applied, Prime Video results shown, Spotify query not applied (disabled). Automated tests 16/16 |
| Home accessibility layout (QF-016) | Xcode `BuildProject(buildForTesting: true)`; manual `RunProject` and `DeviceInteractionSynthesize` on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `f1c3079` | — | — | — | — | Manual: at accessibility XXL the title sits on its own line, the tab bar is icon-only, and the resume card stacks; default size unchanged; text size restored to large |
| Platform search routes (QF-SEARCH-001) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformSearchRouteTests`, `PlatformHealthReportTests`, `PlatformCapabilitiesTests`, `NativeIntegrationTests`, `WidgetSystemTests`) | 2026-12-05 | Working tree on `1155c10` | 25 | 25 | 0 | 0 | iPhone 18 Pro simulator; build passed; route existence checked with server-side WebFetch only (manual, not in-browser) |
| Health sheet manual simulator check (QF-HEALTH-003) | Xcode `RunProject` plus manual `DeviceInteractionSynthesize` steps and `xcrun simctl ui content_size` on iPhone 18 Pro simulator | 2026-12-05 | Working tree on `47e4bd7` | — | — | — | — | Manual: relaunch shows "Page loaded ... in an earlier launch"; Obsidian Glass backdrop applied; accessibility XXL readable after inline title; text size restored to large. Home XXL issues logged as QF-016 |
| Platform health ledger and report (QF-HEALTH-002) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformHealthLedgerTests`, `PlatformHealthReportTests`, `PlaybackRecoveryDiagnosticsTests`, `LoadFailureSourceTests`, `LoadFailurePolicyTests`, `PlatformCapabilitiesTests`) | 2026-12-05 | Working tree on `6b2537f` | 28 | 28 | 0 | 0 | iPhone 18 Pro simulator; build passed; ledger tests use an isolated defaults suite; no real app relaunch; sheet not visually checked |
| Platform health report (QF-HEALTH-001) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformHealthReportTests`, `PlaybackRecoveryDiagnosticsTests`, `LoadFailureSourceTests`, `LoadFailurePolicyTests`, `PlatformCapabilitiesTests`) | 2026-12-05 | Working tree on `d099065` | 21 | 21 | 0 | 0 | iPhone 18 Pro simulator; build passed; sheet not visually checked |
| Sign-in failure classification (QF-015) | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`LoadFailureSourceTests`, `LoadFailurePolicyTests`, `PlatformCapabilitiesTests`) | 2026-12-05 | Working tree on `122db3a` | 13 | 13 | 0 | 0 | iPhone 18 Pro simulator; build passed |
| Scan query-count fixtures (QF-013) | `cd Tests/js && npm test` | 2026-12-05 | Working tree on `c788d40` | 39 | 39 | 0 | 0 | Local Node/jsdom; 5 new `filter-scan` tests; old engine fails 2 query-count tests |
| JavaScript fixtures rerun | `cd Tests/js && npm test` | 2026-12-05 | `0782566` | 34 | 34 | 0 | 0 | Local Node/jsdom; not live-provider verification |
| Capability PiP claim regression | Xcode `BuildProject(buildForTesting: true)`, `RunSomeTests` (`PlatformCapabilitiesTests`) | 2026-12-05 | Working tree on `f7e0bfe` | 3 | 3 | 0 | 0 | Active iOS simulator; build passed; 3 suite tests including new PiP-claim test |
| Static analysis | `xcodebuild analyze` | 2026-12-04 | Working tree on `d596fad` | 1 | 0 | 1 | 0 | BLOCKED: WidgetKit preview macro plugin failed under command-line sandbox |
| UI launch/stability | Xcode `RunSomeTests` | 2026-12-04 | `d4b2452` | 2 | 2 | 0 | 0 | iOS simulator |
| Swift unit/integration | `QuietFeedTests` | Not recorded for latest commit | — | — | — | — | PENDING | Test declarations exist |
| JavaScript fixtures | `cd Tests/js && npm test` | 2026-12-04 | Working tree on `3d24acb` | 34 | 34 | 0 | 0 | Local Node/jsdom; not live-provider verification |
| Live provider tests | Manual | — | — | — | — | — | PENDING | Physical iPhone required |
| Accessibility/device | Manual/UI automation | — | — | — | — | — | PENDING | Physical iPhone/iPad required |
| iPad adaptive visual matrix | Manual/UI automation | — | — | — | — | — | PENDING | Portrait, landscape, Split View/live resize |
| Instruments | `xcrun xctrace record` | 2026-12-04 | `0399005` | 0 | 0 | 0 | BLOCKED | CLI could not connect to CoreSimulatorService; no trace produced |
| Unit (Swift Testing) `PlatformSwitcherTests` | `BuildProject` + `RunSomeTests` | 2026-12-06 | `1cba66f` + brand row | 2 | 0 | 0 | PASS | Count wording and registry listing |
| Unit (Swift Testing) `PlatformSwitcherTests`, `PlatformAccountSummaryTests` | `RunSomeTests` | 2026-12-06 | `d0e0206` + search bar | 5 | 0 | 0 | PASS | Switcher wording and listing; account label and status rules |
| Unit (Swift Testing) `SkipAdButtonRuleTests`, `NavigationGuardTests` | `RunSomeTests` | 2026-12-06 | uncommitted (QF-023) | 21 | 0 | 0 | PASS | Skip-button rule validation; navigation guard cases |
| JavaScript fixtures (`Tests/js`, `npm test`) | `npm test` | 2026-12-06 | uncommitted (QF-023) | 69 | 0 | 0 | PASS | Includes 11 skip-button fixtures (`ad-skip-button.test.js`); live providers not tested |
| Unit (Swift Testing) full suite | `RunAllTests` | 2026-12-06 | `8a40f6b` + uncommitted QF-NATIVE-005J check | 201 | 0 | 1 | PASS | 200 passed; 1 skipped by design (`YouTubeAppearanceProbe`). Functional only: no timing measurements |
| JavaScript fixtures (`Tests/js`, `npm test`) | `npm test` | 2026-12-06 | `8a40f6b` | 70 | 0 | 0 | PASS | Includes skip-button, album, playback metadata, and YouTube/YouTube Music adapter fixtures; live providers not tested |
| JavaScript fixtures (`Tests/js`, `npm test`), QF-024 | `npm test` | 2026-12-06 | uncommitted (QF-024) | 71 | 0 | 0 | PASS | YouTube and YouTube Music on skip-button mode; live providers not tested |
| JavaScript fixtures (`Tests/js`, `npm test`), QF-024 fallback | `npm test` | 2026-12-06 | uncommitted (QF-024 fallback) | 71 | 0 | 0 | PASS | Fast-forward fallback and restore on YouTube fixtures; live providers not tested |
| JavaScript fixtures (`Tests/js`, `npm test`), QF-024 visual hiding | `npm test` | 2026-12-06 | uncommitted (QF-024 visual hiding) | 72 | 0 | 0 | PASS | Ad video and overlay hidden with visibility only during an ad; live providers not tested |
| Unit (Swift Testing) full suite, deep skin pass 2 | `RunAllTests` | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-004) | 215 | 214 | 0 | 1 | 1 skipped by design; JS 99/99 |
| Simulator, deep skin pass 2 | `DeviceInteractionInstallAndRun`, deep links, rotation, taps | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-004) | — | — | — | — | Search cards inset; landscape bar shorter; rail-hiding regression found (☰ drawer) and reverted |
| Unit (Swift Testing) full suite, deep skin pass | `RunAllTests` | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-004) | 215 | 214 | 0 | 1 | 1 skipped by design; JS 98/98 |
| Simulator, deep skin pass | `DeviceInteractionInstallAndRun`, search deep links, taps, rotation | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-004) | — | — | — | — | Logged out: YouTube search, sheet, watch page, landscape home; YouTube Music search. Two regressions found and fixed |
| Unit (Swift Testing) full suite, premium refinement | `RunAllTests` | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-005) | 214 | 213 | 0 | 1 | 1 skipped by design; then `PlatformTabsTests` 4/4 with the new sign-in route test; JS 97/97 |
| Simulator, premium refinement | `DeviceInteractionInstallAndRun`, deep links, taps, long press | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-005) | — | — | — | — | Logged out, portrait: symbol-only headers, seamless background, Sign In opens Google sign-in, Close long press opens the account panel |
| Unit (Swift Testing) full suite, integrated header | `RunAllTests` | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-003 phase 3) | 214 | 213 | 0 | 1 | 1 skipped by design; JS 96/96 |
| Simulator, integrated header | `DeviceInteractionInstallAndRun`, deep links, taps | 2026-12-07 | uncommitted (phase 3) | — | — | — | — | Logged out: one header row on both platforms; account panel, Page Actions, and Close used |
| Unit (Swift Testing) full suite, QF-OBSIDIAN-SKIN-003 | `RunAllTests` | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-003) | 214 | 213 | 0 | 1 | 1 skipped by design; adds `PlatformTabsTests` (3) |
| JavaScript fixtures, QF-OBSIDIAN-SKIN-003 | `npm test` | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-003) | 96 | 96 | 0 | 0 | Layout allowlist audit, chips, cards, mini player geometry kept |
| Simulator, QF-OBSIDIAN-SKIN-003 | `DeviceInteractionInstallAndRun`, deep links, taps, `simctl io screenshot` | 2026-12-07 | uncommitted (QF-OBSIDIAN-SKIN-003) | — | — | — | — | YouTube home, YouTube Music home and Now Playing; song played. Found and fixed: card overflow, Now Playing blank from mini player inset |
| Unit (Swift Testing) full suite, provider skin | `RunAllTests` | 2026-12-07 | uncommitted (QF-PLATFORM-SKIN-002) | 211 | 210 | 0 | 1 | 1 skipped by design (`YouTubeAppearanceProbe`); includes 4 new `ObsidianGlassWebTokenTests` |
| JavaScript fixtures (`Tests/js`, `npm test`), provider skin | `npm test` | 2026-12-07 | uncommitted (QF-PLATFORM-SKIN-002) | 93 | 93 | 0 | 0 | Skin tests rewritten: scope, visual-only rule audit, restored header/nav/search, mini player properties, tokens only |
| Simulator provider skin | `DeviceInteractionInstallAndRun`, deep links, taps, `simctl io screenshot` | 2026-12-07 | uncommitted (QF-PLATFORM-SKIN-002) | — | — | — | — | Logged out: YouTube home and watch, YouTube Music home, Now Playing, and mini player; video and song played. See `modules/PLATFORM_SKIN.md` |
| JavaScript fixtures (`Tests/js`, `npm test`), ad probe | `npm test` | 2026-12-06 | uncommitted (ad probe) | 88 | 0 | 0 | PASS | 8 new `ad-probe` fixtures incl. privacy checks |
| Simulator Spotify probe smoke | `DeviceInteractionInstallAndRun`, deep link, `GetConsoleOutput` | 2026-12-06 | uncommitted (ad probe) | — | — | — | — | Logged out; 26 sanitized `mode=probe` lines; no ad played |
| Build and Swift tests (ad probe) | `BuildProject(buildForTesting: true)`, `RunSomeTests` (`SkipAdButtonRuleTests/youTubeAdFieldsReachTheEngine`, `RuleStoreTests` ×2, `NavigationGuardTests/platformPagesLoadInTheApp`) | 2026-12-06 | uncommitted (ad probe) | 4 | 4 | 0 | 0 | Build passed; full suite not rerun |
| JavaScript fixtures (`Tests/js`, `npm test`), QF-024 get_watch | `npm test` | 2026-12-06 | uncommitted (QF-024 get_watch) | 80 | 0 | 0 | PASS | XHR, get_watch list, endpoint matching |
| Simulator YouTube watch page (QF-024 get_watch) | `DeviceInteractionInstallAndRun`, deep link, tap, `GetConsoleOutput` | 2026-12-06 | uncommitted (QF-024 get_watch) | — | — | — | — | Logged out, iPhone 18 Pro simulator: `get_watch` `removed=3`, no ad followed, video played. One watch page only |
| Build and Swift tests (QF-024 get_watch) | `BuildProject(buildForTesting: true)`, `RunSomeTests` (`SkipAdButtonRuleTests` ×2, `RuleStoreTests` ×2, `NavigationGuardTests/platformPagesLoadInTheApp`) | 2026-12-06 | uncommitted (QF-024 get_watch) | 5 | 5 | 0 | 0 | Build passed; full suite not rerun |
| JavaScript fixtures (`Tests/js`, `npm test`), QF-024 schedule removal | `npm test` | 2026-12-06 | uncommitted (QF-024 schedule) | 77 | 0 | 0 | PASS | 5 new `ad-response-prune` fixtures; live providers not tested |
| Build and Swift tests (QF-024 schedule) | `BuildProject(buildForTesting: true)`, `RunSomeTests` (`SkipAdButtonRuleTests` ×3 incl. `youTubeAdFieldsReachTheEngine`, `RuleStoreTests` ×2, `NavigationGuardTests/platformPagesLoadInTheApp`) | 2026-12-06 | uncommitted (QF-024 schedule) | 6 | 6 | 0 | 0 | Build passed; full suite not rerun; simulator not used |
| JavaScript fixtures (`Tests/js`, `npm test`), QF-024 marker-based hiding | `npm test` | 2026-12-06 | uncommitted (QF-024 marker) | 72 | 0 | 0 | PASS | Marker stays on during detected ads; video hidden only under the marker; live providers not tested |
| Build and bundled-rule tests (QF-024 marker) | `BuildProject(buildForTesting: true)`, `RunSomeTests` (`RuleStoreTests` ×2, `SkipAdButtonRuleTests`, `NavigationGuardTests/platformPagesLoadInTheApp`) | 2026-12-06 | uncommitted (QF-024 marker) | 4 | 4 | 0 | 0 | Build passed; simulator ad frame not captured |
| Build and bundled-rule tests (QF-024 visual hiding) | `BuildProject(buildForTesting: true)`, `RunSomeTests` (`RuleStoreTests` ×2, `SkipAdButtonRuleTests` ×2, `NavigationGuardTests/platformPagesLoadInTheApp`, `PerformanceBenchmarks/testBundledRulesDecode`) | 2026-12-06 | uncommitted (QF-024 visual hiding) | 6 | 6 | 0 | 0 | Build passed; full suite not rerun; simulator not used |
| Build and bundled-rule tests (QF-024 fallback) | `BuildProject(buildForTesting: true)`, `RunSomeTests` (`RuleStoreTests` ×2, `SkipAdButtonRuleTests`, `NavigationGuardTests/platformPagesLoadInTheApp`) | 2026-12-06 | uncommitted (QF-024 fallback) | 4 | 4 | 0 | 0 | Build passed; full suite not rerun; simulator not used |
| Build and bundled-rule tests (QF-024) | `BuildProject(buildForTesting: true)`, `RunSomeTests` (`RuleStoreTests`, `SkipAdButtonRuleTests`, `NavigationGuardTests/platformPagesLoadInTheApp`, `PerformanceBenchmarks/testBundledRulesDecode`) | 2026-12-06 | uncommitted (QF-024) | 6 | 6 | 0 | 0 | Build passed; full suite not rerun; simulator not used for this change
| Unit (Swift Testing) `PlatformOverflowRulesTests`, `PlatformHeaderMenuRulesTests` | `RunSomeTests` | 2026-12-06 | uncommitted (QF-HEADER-011) | 5 | 0 | 0 | PASS | Unverified actions never offered; Provider Settings only for YouTube Music; section split; minimize follows the mini-player rule |
| Instruments, physical iPhone | `xcrun xctrace record --device <UDID> --attach` (name and PID) | 2026-12-05 | `0782566` | 2 | 0 | 0 | BLOCKED | Device online and app running; both attempts stopped at `XRAugmentationManager` assertion `_coreForNextRun != core`; no trace produced |

The UI tests are target-bound through `TEST_TARGET_NAME = QuietFeed`; they intentionally perform deterministic launch/stability smoke checks rather than flaky XCTest metric iterations. Memory is not measured by `testMemoryAfterLaunch`; use Instruments.

When updating this file include exact totals, commit, destination, failures, and skipped tests. Do not convert the number of declared tests into an execution result.
