# Development Changelog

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

## QF-SEARCH-002 (part 2) — native validation (2026-12-12)

Native suite on the merge passes on the iPhone 17 simulator: 276 tests, 0 failed, 1 skipped (live YouTube probe).

## QF-SEARCH-002 (part 1) — merge and store-link prompt fix (2026-12-12)

Merged local QF-SOCIAL-036…074 with QF-SEARCH-001. Fixed the in-progress open-app rule gap: App/Play Store hand-off links are now hidden on all 20 non-social providers through a separate selector-only rule under the existing Stay in QuietFeed switch. JS 283/283 (was 263/283).

## QF-SEARCH-001 — candidate search routes and parity inventory (2026-12-12)

Added DEBUG-only candidate search routes (`-QFCandidateSearch`) for 11 providers (Reddit since verified in QF-SOCIAL-045) so each can be checked signed in before promotion; release search is unchanged. Added `docs/PROVIDER_FEATURE_PARITY.md`, a capability inventory for all 28 providers, guarded by a JS test. JS suite passes locally; Swift not compiled (no toolchain here).

## QF-SOCIAL-073 — TikTok header restored (2026-12-12)

- TikTok full-screen video now keeps QuietFeed's shared header visible.
- Removed the separate full-screen Back overlay on TikTok so Back is not duplicated.
- Other full-screen video providers remain unchanged.
- Build and runtime validation are pending.

## QF-FILTER-069 — Hide Continue Watching filter (2026-12-12)

- Added Hide Continue Watching under Settings → Home Screen.
- It controls QuietFeed Home's existing persistent section preference, shared with Edit Home.
- Playback history, saved content and Watch Later remain unchanged; no provider website content is filtered.
- Xcode diagnostics pending; build and runtime validation were not run.

## QF-HOME-071 — hide every optional Home section from Settings (2026-12-12)

- Settings → Home Screen now offers hide switches for Continue Watching, Favorite Platforms, Saved Library, Recently Opened, Usage Insights, Focus Mode, Pick Up Where You Left Off and Recommended for a Quieter Feed.
- Switches reuse Home's existing persistent preferences and do not delete underlying data.
- Continue Watching, Favorites, Saved Library, Recently Opened and Usage Insights remain synchronized with Edit Home.
- Build and runtime validation are pending.

## QF-VIDEO-067 — all videos use the full screen (2026-12-12)

- Every registered video provider switches to the edge-to-edge video layout when its playback bridge reports actual media.
- Known Instagram/Facebook/TikTok Reel routes and YouTube watch/Shorts routes still switch immediately.
- Video home/catalog pages retain their navigation until media is detected; music-only services are excluded.
- Playback controls remain provider-owned on every full-screen video surface, avoiding duplicate play/pause, seeking and progress UI.
- Build, tests and simulator/device validation were not run.

## QF-SOCIAL-065 — provider-owned Reel controls (2026-12-12)

- Instagram, Facebook and TikTok video pages retain edge-to-edge provider playback and vertical swiping.
- Removed QuietFeed's playback overlay so each provider supplies the only play/pause, seeking and progress controls.
- Xcode live diagnostics report no issues in the two edited Swift files. Build, automated tests and simulator playback were not run.

## QF-SOCIAL-064 — Reels use the full screen (2026-12-12)

- **Reels, Shorts and TikTok:** they now run from the top edge, under the clock. Reels also run to the bottom edge. TikTok still ends above the home indicator so its tab bar stays on screen.
- **Instagram Reels:** full screen, with Instagram's own tab bar as in the app. The 45 pt gap is gone.
- **Facebook reels:** Facebook's mobile site sizes its reel viewer to a fixed 698 pt box with 648 pt reels, whatever the screen height (measured with a temporary DEBUG probe, since removed).
  - Forcing the box to full height broke Facebook's swiping: swipes were skipped, it jumped to the wrong reel, and the simulator hung. That approach was dropped.
  - The box is now centred on a black page instead. That removes the white band, and Facebook's top controls sit below QuietFeed's ‹.
- **‹ with no history** (a reel opened directly) now goes to the platform's feed instead of closing it.
- **Tests:** JS 21/21; PlatformTabs + NavigationGuard 36/36; build passed.
- **Simulator (iPhone 17, iOS 27.2, signed out):**
  - Facebook: the reel is centred on black, 2 of 2 swipes advanced, and ‹ returned to a normal feed.
  - Instagram: full screen with its tab bar; ‹ works.
  - TikTok: fine.
- **Open:**
  - The Facebook feed's status bar is invisible right after leaving Reels.
  - Facebook reels are letterboxed (648 pt) rather than full height.
  - In an earlier run, 1 of 3 Facebook swipes didn't advance.

## QF-SOCIAL-063 — Same-size bars everywhere; full-screen reels and videos with only Back (2026-12-12)

- Every app's header capsule is 40 pt (Facebook was 38 pt). Every footer is the same ~48 pt capsule.
- Video pages (`PlatformTabs.holdsVideoStill`: TikTok, Facebook/Instagram reels and single Facebook videos, YouTube watch/Shorts) hide QuietFeed's header and footer, as Facebook's own reel viewer does.
  - Reels and TikTok run from the top edge, under the clock, to the home indicator.
  - YouTube's watch page stays below the clock so the Dynamic Island doesn't cover its player.
  - The only control is a plain white floating ‹ at top-left. It goes back, or closes the platform when there is no history.
- Build passed; PlatformTabs + NavigationGuard 36/36.
- Simulator (iPhone 17, iOS 27.2, signed out):
  - TikTok, YouTube /watch, Facebook reels and Instagram Reels: QuietFeed's bars are hidden, the ‹ is present and one tap goes back with the bars restored.
  - Problems found: on Facebook the ‹ covered the "Reels" title and the unmute pill. Facebook's reel ended at y 648 with a black and white band below it. Instagram's reels were 45 pt short, so the next reel peeked in.
  - YouTube Shorts were not reachable.
- Follow-up fixes:
  - Facebook video pages start below a 44 pt Back row.
  - On /reels, Instagram keeps its own tab bar, as in the app, which fills that gap.
  - JS 10/10; build passed.
  - Not re-checked: the simulator connection dropped.
- Open: Facebook's black and white band below the reel; the cause is unknown.

## QF-SOCIAL-062 — Header and footer placement across the app (2026-12-12)

- Simulator measurement (iPhone 17, iOS 27.2, signed out). Home, Filters, Blocking, Stats and Settings: the footer sits 14 pt above the screen bottom and content clears it. YouTube, YouTube Music, Facebook, Instagram, Reddit and TikTok: the header starts 12 pt below the status bar.
- Platform footers now stop 14 pt above the screen bottom, like Home's (before: 4 pt, over the home indicator).
- QuietFeed's tab bar is no longer built under a full-screen platform page. Before, its buttons stayed tappable and reachable by VoiceOver over the provider's bottom bar.
- Video pages (TikTok, reels) end above the home indicator, so TikTok's own bottom bar no longer runs off the screen.
- The labelled footer (YouTube, YouTube Music) matches the capsule footer height (~48 pt, was ~58 pt).
- Build passed; PlatformTabs 14/14. The last three fixes are not re-measured on the simulator.
- Open:
  - The Facebook status bar is invisible on its white page.
  - Reddit has no QuietFeed footer, and its own top bar and search repeat the header. TikTok's own top bar repeats the header.
  - The Filters search field and the YouTube Music footer glass let text show through.

## QF-SOCIAL-061 — Smaller header and footer capsules (2026-12-12)

Header capsule 48 → 40 pt (Facebook 44 → 38 pt; landscape 40 → 36 pt); Facebook header controls 38 pt with a 28 pt composer avatar. Capsule footer ~62 → ~48 pt (40 pt tabs, 19 pt icons, 24 pt profile picture); labelled footer 52 → 44 pt tabs. At accessibility text sizes footer tabs keep 44 pt. Build passed; PlatformTabs 14/14. Not yet checked on the simulator.

Home's tab bar now matches the platform capsule footer: icon-only 40 pt tabs (19 pt icons, 44 pt at accessibility sizes) with the white selected pill, the same tinted capsule glass, and titles kept as VoiceOver labels (was 56 pt icon-over-label tabs). It now sits down at the bottom, 14 pt above the screen edge (inside the home-indicator area) instead of above it. Build passed; not yet checked on the simulator.

## QF-SOCIAL-060 — Reels/TikTok watchable: pop-ups closed, full-height video, video holds still (2026-12-12)

- **Pop-ups:** TikTok's and Facebook/Instagram's "Get the full (app) experience" pop-ups are closed with the site's own Close / Not now (full pointer/mouse press). If there is no dismiss control (Facebook's reel Log in sheet) or the press is ignored for 1.5 s, the pop-up's whole fixed layer (backdrop and X included) is hidden, never a wrapper holding the video.
- **Video pages** (`PlatformTabs.isVideoPage`: TikTok, Facebook/Instagram reels, Facebook single videos): page starts below the header at full height, no QuietFeed footer, no auto-hide.
- **Holds still** (`PlatformTabs.holdsVideoStill`, adds YouTube watch/Shorts): the web view never pans sideways or bounces.
- **Tests:** JS `reel-app-prompts.test.js` 7/7 (+ instagram-header, scroll-chrome: 20/20); Swift PlatformTabs + NavigationGuard 36/36; build passed.
- **Simulator** (signed out, earlier builds): TikTok layout passed (below header, no footer), but its tab bar sits ~13 pt past the bottom edge; the TikTok pop-up's backdrop/X stayed and blocked swipes. The layer fix that followed, the Facebook sheet fix and hold-still are not yet verified on the simulator: device sessions kept dropping (host unreachable). Instagram wasn't reachable without changing settings.

Older entries (2026-12-11 and earlier) are in `docs/archive/CHANGELOG-through-2026-12-11.md`.
