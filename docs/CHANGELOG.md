# Development Changelog

## QF-119 — Picture in Picture handoff (2026-12-17)

Picture in Picture now stays with the pinned video and declines stale players, marked previews and overlapping WebKit presentations.

## YouTube video panel no longer slides sideways (2026-12-16)

On YouTube watch and Shorts pages the web view now snaps any sideways offset back (`PlatformTabs.locksSidewaysPanning`). Vertical scrolling and bounce are unchanged, keeping YouTube's Dec 11 page behaviour. While a video uses QuietFeed's in-window full screen, the page behind it can't scroll and any zoom is reset; the web view is never left frozen when the container goes away. On the iPhone 17 simulator, three sideways swipes inline and two swipes in full screen did not move the video, and vertical scrolling worked. YouTube's full screen on iPhone is WebKit's native player. Leaving it took three Close taps and restarted the video at 0:01, which is being looked into separately.

## YouTube chips no longer cover a tall video (2026-12-16)

On a portrait video the watch page's "All · Related · For you" row was pinned at the bottom of `.player-container`, which is shorter than the player, so it covered the lower half of the video and its full-screen button (owner's iPhone screenshot). The row is now pinned at the lowest edge of `.player-container`, `#movie_player`, `.html5-video-player` and the video. Only rows sitting lower than the player are moved, as before. jsdom covers the tall-video case. The simulator account shows no chip row, so the check is on the owner's iPhone.

## Picture in Picture when leaving the app (2026-12-15)

Leaving QuietFeed (Home, app switcher) while a video plays now asks for Picture in Picture through the existing `startPictureInPicture`, while the app is still inactive, because iOS refuses once it is in the background. It applies only to video providers that allow PiP and to a playing, visible video; music apps keep their background audio. Returning puts the video back in the page. The iPhone 17 simulator cannot confirm this: its WebKit reports `pictureInPictureEnabled=false`, and the existing PiP button fails there the same way. Device check pending.

## Reels simulator check and green build after QF-118 (2026-12-14)

⌘B and ⌘U pass (301 of 302 Swift tests, 1 probe skipped) and the full JS suite passes (581). On the iPhone 17 simulator, Reels passed all five checks: header, no line, comments, swiping and Back. The comment-page spinner and the restart on swipe-back are Facebook's own behaviour. No code changes.

## Facebook Reels: full-height viewer and tap-to-show header (2026-12-14)

Facebook sizes its reel viewer once, while QuietFeed's feed bars cover the page (frame 694 pt, reels 644 pt on an 874 pt screen), and never measures again. That left a black band of about 140 pt. `FacebookReels.js` now overrides those fixed heights to the screen height with one stylesheet; its marks are re-applied after Facebook re-renders. While the fit is active, Facebook's own Reels title bar and the top shade on each reel are hidden. QuietFeed's Reels header is now hidden on reels; a single tap on the reel reports `tapped`, which shows it for 3 s. With VoiceOver it always shows. Simulator (iPhone 17): the reel fills 0–874, Facebook's bar is gone, and swipes land on one whole reel at a time and play. Tap-to-show is not yet checked on the simulator.

## QF-118 — One closed-dialog rule (2026-12-14)

The five `shownModal()` copies were replaced by `Scripts/ClosedDialog.js`, which is prepended or interpolated where they lived. A test enforces one definition and checks that every caller loads it.

## QF-117 — Closed-dialog contract (2026-12-14)

Added contract tests: the five `shownModal()` copies must match textually, and shortcuts, mini mode, Picture in Picture and the music dock must agree on eleven open and closed dialog cases.

## QF-116 — Reels sheets that close without leaving (2026-12-14)

Facebook Reels uses the shared closed-dialog rule (hidden, inert or aria-hidden; faded and untappable; offscreen; visibility outside mini mode) and observes sheet-related class, style and hiding changes.

## QF-115 — Search after sheets close (2026-12-14)

Website search and Page Check ignore elements under a display:none or faded, untappable ancestor, so closed comment and chat sheets no longer block search or hide the live search field.

## QF-114 — Music controls after closing panels (2026-12-14)

The music dock ignores controls under a display:none or faded, untappable ancestor and requires controls to be on screen. Video lookups for YouTube speed keep their previous rule.

## QF-113 — Panels closed with visibility (2026-12-14)

Outside mini mode, the open-modal guard treats a visibility:hidden dialog as closed. In mini mode it does so only for dialogs that were hidden, with the same class and style, when mini mode began. The snapshot is cleared when mini mode ends.

## QF-112 — Faded sheets after closing (2026-12-14)

The open-modal guard and streaming shortcut checks treat a dialog as closed when it or an ancestor has opacity 0 together with pointer-events none. A transparent sheet that still takes taps (fading in) stays open.

## QF-111 — Offscreen drawers after closing (2026-12-14)

The open-modal guard and streaming shortcut dialog check treat a dialog moved entirely outside the viewport as closed, so slide-out episode and audio drawers no longer block shortcuts, the mini-player, Picture in Picture or music dock commands.

## QF-110 — Streaming panels after closing (2026-12-14)

Streaming playback shortcuts ignore videos and dialogs under a display:none container, so a closed episode panel left in the player no longer hides Next Episode, Skip Intro or Audio & Subtitles.

## QF-109 — Social drafts and dialog return (2026-12-14)

On X, Threads and LinkedIn, Page Shortcuts are hidden while a visible editor has text, and website search does not follow a search link away from a draft. Mini-player, Picture in Picture, music dock and shortcut guards now ignore dialogs that are hidden, inert, aria-hidden or inside a display:none container.

## QF-108 — Facebook Reels gestures and comments (2026-12-14)

Facebook Reels rejects swipes and taps across different videos for double-tap Like. Closing comments no longer restores the previous position to a changed or offscreen Reel.

## QF-107 — Search and navigation recovery (2026-12-14)

Cancel delayed website searches on history traversal and page hide. Prefer the YouTube watch player for speed changes and keep Reddit header actions out of visible dialogs.

## QF-106 — Chat and playback transitions (2026-12-14)

Website search and page shortcuts ignore controls inside chat logs. Streaming playback shortcuts and Twitch background checks now respect both supported ad markers.

## QF-FB-REELS-002 — prevent between-Reel stops (2026-12-14)

- Fixed Facebook's full-height fit using the actual direct scroll-snap items rather than the viewer's different inline height.
- Each Reel is one viewport tall with `scroll-snap-align: start` and `scroll-snap-stop: always`.
- The active item is realigned only after a fit/layout change, so normal swipes are not overridden.
- Focused Facebook Reels fixtures pass 13/13, including the reported 694/644-point mismatch.

## QF-105 — Music dock controls (2026-12-14)

The music dock rejects stale commands after track links or skip controls change and clears pending commands on sensitive account pages and forms.

## QF-104 — Mini-player transitions (2026-12-14)

Mini mode waits for fullscreen or Picture in Picture to end. Streaming controls recheck loop and provider ad markers before acting and after asynchronous play.

## QF-FB-REELS-001 — Facebook Reels experience (2026-12-14)

- **Page coordinator** (`Scripts/FacebookReels.js`, Facebook `/reel` and `/reels` only):
  - Keeps one reel playing, pauses off-screen and stray videos, and resumes after a swipe, a comment sheet or the background (never over your own pause).
  - Carries your sound choice to the next reel and replays a reel that ended without advancing.
  - Restores a position a comment sheet reset.
  - A double tap presses Facebook's own Like only when the reel isn't liked yet, and is reported only after Facebook marks it.
  - Reports stalled, error and offline. Event driven, idempotent, and fully removed on leaving Reels.
- **App:**
  - The compact glass header gains a Reels mode (Back, Reels, Search, Menu, Close and page actions) in place of the Back-only overlay; the bottom navigation stays hidden until you leave Reels.
  - `FacebookReels.report` accepts state words only.
  - A notice explains stalled, failed and offline reels, with Retry (the reel's own video, no page reload).
  - A heart appears only for a Like Facebook confirmed; VoiceOver announces it.
- **Tests:** jsdom 12 new (453/453 overall); Swift build passed; FacebookReelsTests 4 new, with PlatformTabsTests and NavigationGuardTests 42/42.
- **Not verified:** nothing was run against real signed-in Facebook Reels. See PROVIDER_FEATURE_PARITY.md (facebook) for what needs a device and what Facebook's website restricts.

## QF-103 — Website search labels (2026-12-14)

Website search checks referenced button and text field labels before handing off a query. Added coverage for stale, incomplete and localized labels.

## QF-102 — Referenced control labels (2026-12-14)

Page Shortcuts and website search dialogs now honor referenced text labels. List toggles stay out of navigation shortcuts.

## QF-101 — Streaming shortcut selection (2026-12-14)

Bound playback shortcuts to their original player and available media. Excluded marked previews and offscreen controls, blocked stale selections behind streaming dialogs and added eleven regression tests.

## QF-100 — Social search and draft protection (2026-12-14)

Scoped website search to visible controls outside feeds and editors. Rechecked dialog context after focus and prevented shortcuts from using draft links or operating behind an open editor. Added 13 regression cases.

## QF-099 — Social dialogs and navigation (2026-12-14)

Stopped TikTok from clicking unlabeled controls based on size. Protected media, forms and adjacent social dialogs, restored repurposed Facebook and Instagram layers and revalidated Reddit navigation. Added eleven regression cases.

## QF-098 — Video playback transitions (2026-12-14)

Prevented a previous player from reporting stale status over active video. Rechecked pending play requests and pinned background snapshots. Excluded Twitch previews during background entry. Added eight regression tests.

## QF-097 — Music dock command stability (2026-12-14)

Replaced metadata-only dock command tokens with document-local playback snapshots. Added ten regression cases for replacement players, page changes, repeated songs, blocked screens and seeking.

## QF-096 — Phase 11 provider privacy (2026-12-14)

Aligned website search, shortcut and health checks on account, billing, OAuth and verification screens. Discarded stale shortcut targets on restricted pages. Added four regression cases.

## QF-095 — Phase 10 performance and battery (2026-12-14)

Deduplicated feed scans across observer deliveries, skipped detached elements and shared the navigation fallback timer with player checks. Added nested rendering benchmarks and tests for incremental rendering, moved cards, large deliveries and filter toggles.

## QF-094 — Phase 9 adaptive layout (2026-12-14)

Constrained the mini-player to the available window, added stacked and compact music controls, bounded the provider bars and made search details scroll independently. Added Swift geometry tests. All 110 selected JavaScript regressions passed.

## QF-093 — save-failure logging and runner guard (2026-12-13)

SwiftData save failures are logged instead of silently dropped (19 call sites, one helper). The iOS CI job never runs fork pull requests on a self-hosted runner.

## QF-092 — maintainability pass (2026-12-13)

Page scripts moved out of `WebModel.swift` into `Web/Scripts/*.js` (byte-identical, tested from the shipped files); big reliability test file split by area; `StubScreens.swift` renamed; older docs archived; Git/CI rules added to AGENTS.md. JS 368/368.

## QF-091 — Phase 8 platform health (2026-12-13)

Added Check current page in Platform Health and recovery guidance for recent network, decoding, sign-in and playback failures. Removed exact playback position from the shareable summary. Added navigation and account invalidation for transient results.

## QF-090 — Phase 7 provider filters (2026-12-13)

Added Block ad banners and Hide recommendation rows across 11 services in rules version 17. Updated guards for interactive content, focus changes, dynamically labeled sections and navigation. Playback ad policies remain unchanged.

## QF-089 — Phase 6 system playback (2026-12-13)

Added a YouTube Music Picture in Picture action for compatible video and provider-controlled Twitch audio continuity. Streaming controls now expose PiP alongside shrink on supported services. A PiP close in the background checks the original request, player, URL and source before pausing.

## QF-088 — Phase 5 streaming mini-player (2026-12-13)

Added a shrink button beside Page Shortcuts during streaming playback, live Twitch channel eligibility and automatic expansion after the selected video is lost. A stale command cannot target the first video on the page. VoiceOver keeps revealed mini-player controls available.

## QF-087 — Phase 4 music controls (2026-12-13)

Added conditional music mini-players for Pandora and Amazon Music. Added My Collection and Stations for Pandora and Queue, Library and Playlists for Amazon Music. Player commands check the current track and playback state. Destination controls must be present on the website.

## QF-086 — Phase 3 streaming and social controls (2026-12-13)

Added website search fallback, provider navigation shortcuts and player actions. Page Shortcuts lists recognized visible controls or sections. Selecting a shortcut rechecks the original page and target. No change to Home search routes or provider subscriptions.

## QF-085 — Phase 2 playback and search (2026-12-13)

Updated YouTube search and fullscreen handling, added playback speed and a reorderable session queue, and added music mini-players with artwork and transport controls. YouTube Music supports seeking on seekable tracks. Spotify shows read-only progress and can open website search and playlists. Added bridge fixtures and Swift regression cases.

## QF-084 — Phase 1 media identity and profile isolation (2026-12-13)

- Use one content host registry for Share, app saves and shortcuts. Resolve the longest matching host and use hbo_max consistently.
- Match recognized media paths and keep other bookmarks out of new playback history. Recheck the inbox on foreground and refresh the saved-key cache after deletion.
- Offer separate local profiles on each platform. Switching clears the previous page, timer and playback position. Removing a profile also removes its local searches and history after confirmation.
- Keep saved titles and playlists shared. Restrict resume positions, exports, widgets, Spotlight and Home search to active profiles.

## QF-083 — Search privacy, library and playback (2026-12-13)

- Filter Home results, expand sections and search saved tags, collections and imported tracks.
- Resume unfinished media, favorite titles across services and pin a local playlist to Home.
- Separate recent queries by account and platform. Cancel pending website suggestions when the user leaves or edits search.
- Preserve failed destinations for Retry and add provider, connectivity and search status to diagnostics.
- Add a sleep timer, headphone disconnect handling and conditional Picture in Picture controls for Tubi, Pluto TV and Twitch.

## QF-SEARCH-082 — Search and media controls (2026-12-13)

- Search Home by creator, saved title and playback history. Resume with the original account and playback position.
- Dictate editable search text on supported iOS devices. Use the website’s search field for its own suggestions by explicit request.
- Settings → Search controls remembered searches and 11 experimental destinations.
- Reject stale background and mini-player callbacks. Support ongoing provider-managed music sessions without forcing playback.

## QF-SEARCH-081 — Search from Home (2026-12-13)

- Choose an enabled search provider directly from Home. Added YouTube Music, Prime Video and Reddit alongside YouTube.
- Filter recent searches while typing inside a platform and remove a single entry. Platform search deep links now honor Focus.

## QF-PROVIDER-080 — Find a platform and keep website controls usable (2026-12-13)

- Search Switch Platform by name or alias, including from the immersive Close menu. Give HBO Max, Disney+, Hulu, Paramount+ and Peacock distinct marks.
- Leave unrelated social and Spotify dialogs alone. Preserve website styles and reveal focused controls during scroll filtering.

## QF-SOCIAL-079 — YouTube watch page: chips row sits right under the player (2026-12-13)

- **Problem:** while a video played, YouTube's pinned "All · Related · For you" row kept the offset for YouTube's own 48 px bar, which QuietFeed hides. Related videos showed through the gap between the player and the row (owner screenshot, signed in).
- **Fix:** `youTubeStyleSource` now pins any row that holds chips and sits below the player at the player's bottom edge (`alignUnderPlayer`). It runs on load, scroll and resize, only on `/watch`, and never moves the player or rows that are already aligned.
- **YouTube Music:** a signed-out live probe with the QuietFeed skin showed its chips row is not pinned and has no gap. Its Now Playing "Up next" panel is pinned at 64 px; that was not checked while open.
- **Tests:** `youtube-style-adapter.test.js` 15/15 (2 new); build passed. The signed-out live probe could not show the chips row (it appears only for signed-in accounts), so the fix is not yet checked on the device.

## QF-SOCIAL-078 — Revert YouTube and YouTube Music chrome to Dec 11 (2026-12-13)

- **Behaviour:** at the owner's request, YouTube and YouTube Music again behave as at `ad6a156` (Dec 11).
  - The header and footer hide while scrolling, as before.
  - There is no full-screen video mode, Back-only view or touch reveal, and no swipe lock on watch or Shorts pages.
  - Restored sizes: 48 pt header, 52 pt footer tabs with 20 pt icons, and the footer sits on the safe area.
  - Removed: QF-SOCIAL-076's touch reveal and QF-SOCIAL-077's fixed bars.
- **Regression fixed:** YouTube Music playback could have turned on the Back-only video mode. It is now detected by address only, like YouTube.
- **Scope:** other providers keep every later fix. The `youtube_music` store-link filter rule (QF-SEARCH-002) is kept.
- **Tests:** build passed; PlatformTabs and NavigationGuard tests 37/37 passed. Not checked on the simulator.

## QF-SOCIAL-077 — YouTube header and footer stay fixed on Home (2026-12-13)

- **Behaviour:** on YouTube Home and every other non-video page, the header and footer no longer hide while scrolling, and the page starts below the header (`PlatformScreen.keepsChromeFixed`). YouTube's player pages keep touch-to-reveal (QF-SOCIAL-076). Other providers keep scroll auto-hide.
- **Tests:** build passed.
- **Simulator** (iPhone 17, iOS 27.2, signed out):
  - Chips start at y=106, under the header (66–106).
  - The bars stayed through 3 scrolls, and the top row returns below the header.
  - The video page still shows only ‹ until touched. Facebook still auto-hides.
- **Open:** while scrolled, YouTube's sticky chips row pins at y=53, mostly behind the header. About 13 pt shows between the status bar and the capsule.

## QF-SOCIAL-076 — YouTube player: header and footer on touch (2026-12-13)

- **Touch to reveal:** on YouTube's watch and Shorts pages QuietFeed's header and footer stay hidden (only ‹) until the screen is touched. They then show for 4 s, like YouTube's player controls. The tap still reaches YouTube (`WebViewContainer.onTouch`, a simultaneous observer). VoiceOver keeps them shown. Other providers' reels are unchanged: Back only.
- **Regression fixed:** after leaving a video, YouTube keeps playing in its mini player, so the playback rule kept YouTube Home in video mode with no bars. YouTube now joins Facebook, Instagram and TikTok in address-only detection (`PlatformTabs.addressDetectedVideoProviders`).
- **Tests:** build passed; PlatformTabs 15/15.
- **Simulator** (iPhone 17, iOS 27.2, signed out):
  - /watch: only ‹ shows. A tap reveals the bars, which hide again after ~6 s.
  - Footer Home lands on YouTube Home with the bars kept and the page below the header. The next /watch page hides them again.
  - A Facebook reel tap does not reveal the bars.

## QF-SOCIAL-075 — Facebook feed no longer sticks in video mode; readable status bar on light pages (2026-12-13)

- **Regression fixed:** since `abd92aa`, any playing video counted as a full-screen video page. Social feeds autoplay inline, so after ‹ from a Facebook reel the feed kept no header or footer, a dead ‹, and stopped responding (simulator). Facebook, Instagram and TikTok are now video pages by address only. Streaming providers keep the playback rule.
- **Status bar on light pages:** QuietFeed is dark-only, so the clock is white and was invisible on Facebook's white feed. A new page-tone bridge (`WebModel.pageToneSource`) reports only light or dark for the page behind the status bar; a page with no background of its own counts as the white canvas. Light pages get a soft gradient scrim behind the clock (`PlatformScreen`), which is not tappable and hidden from VoiceOver.
- **Tests:** JS `page-tone.test.js` 5/5, `reel-app-prompts` 8/8, full suite 283/283 before this batch; Swift PlatformTabs + NavigationGuard 37/37; build passed.
- **Simulator** (iPhone 17, iOS 27.2, signed out):
  - Facebook feed: scrim shown, clock readable, header Search works.
  - Reel: a long swipe advanced; ‹ returned to the feed with header, footer and scrolling restored.
  - YouTube (dark): no scrim.
