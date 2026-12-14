# Development Changelog

## QF-091 — Phase 8 platform health (2026-12-14)

Added Check current page in Platform Health and recovery guidance for recent network, decoding, sign-in and playback failures. Removed exact playback position from the shareable summary. Added navigation and account invalidation for transient results.

## QF-090 — Phase 7 provider filters (2026-12-14)

Added Block ad banners and Hide recommendation rows across 11 services in rules version 17. Updated guards for interactive content, focus changes, dynamically labeled sections and navigation. Playback ad policies remain unchanged.

## QF-089 — Phase 6 system playback (2026-12-14)

Added a YouTube Music Picture in Picture action for compatible video and provider-controlled Twitch audio continuity. Streaming controls now expose PiP alongside shrink on supported services. A PiP close in the background checks the original request, player, URL and source before pausing.

## QF-088 — Phase 5 streaming mini-player (2026-12-14)

Added a shrink button beside Page Shortcuts during streaming playback, live Twitch channel eligibility and automatic expansion after the selected video is lost. A stale command cannot target the first video on the page. VoiceOver keeps revealed mini-player controls available.

## QF-087 — Phase 4 music controls (2026-12-14)

Added conditional music mini-players for Pandora and Amazon Music. Added My Collection and Stations for Pandora and Queue, Library and Playlists for Amazon Music. Player commands check the current track and playback state. Destination controls must be present on the website.

## QF-086 — Phase 3 streaming and social controls (2026-12-14)

Added website search fallback, provider navigation shortcuts and player actions. Page Shortcuts lists recognized visible controls or sections. Selecting a shortcut rechecks the original page and target. No change to Home search routes or provider subscriptions.

## QF-085 — Phase 2 playback and search (2026-12-14)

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

## QF-SOCIAL-059 — restore Instagram Reels playback defaults (2026-12-11)

Instagram Reels now open and swipe like the app by default, matching Facebook's existing Reels behavior. Hide Reels and One reel at a time changed from default-on to opt-in; saved overrides remain effective. Native and JavaScript regression expectations were updated but not run for this change.

## QF-SOCIAL-057 — Instagram + opens its menu without showing Instagram's row (2026-12-11)

With Instagram's top row removed (`display:none`), its + had no position, so Instagram's create menu (anchored to the +) opened with zero height and the fallback re-showed Instagram's row. The row now collapses to zero height and turns invisible instead, so the + keeps its place and the Post / Story menu opens just below QuietFeed's header. Simulator (signed in), tested twice: the menu has Post and Story, Instagram's row stays hidden, the feed doesn't move, and tapping outside closes the menu. JS 10/10; build passed.

## QF-SOCIAL-056 — Instagram: profile picture, Reels tab, Create menu, no flashing rows (2026-12-11)

- **Footer:** the account tab shows the person's profile picture (`WebModel.instagramAvatarURL`, Instagram/Facebook CDN over HTTPS only, never stored or logged). Reels is always offered; while Hide Reels is on, tapping it explains the filter and offers Filters instead of opening. The selected pill and avatar ring now show over white pages.
- **No duplicate rows:** copies of Instagram's top row or tab bar that Instagram re-draws are hidden on the next frame. For the app-style layouts (Facebook, Instagram), the page's visible area is no longer resized while the bars are away, because that made Instagram re-show its header ~1 s after scrolling (content jumped ~48 pt).
- **Create:** QuietFeed's + presses Instagram's own + with a touch-style event sequence, so Instagram's create menu (Post / Story; Instagram's website has no Reel option) opens just below the header. If no menu appears, Instagram's row is shown for 8 s so a real tap reaches its +.
- **Tests:** JS `instagram-header.test.js` 10/10; Swift PlatformTabs + NavigationGuard 34/34.
- **Simulator** (signed in): 12 scroll captures had no flashing row; the Reels alert, profile picture, highlights and footer tabs work, and + opens the Post / Story menu.
  - Open: Instagram's top row shows while that menu is open. The profile page's top is clipped ~16 pt under Instagram's profile header row. The feed rendered blank once after a long scroll (not reproduced).

## QF-SOCIAL-055 — Instagram app-style footer and working header (2026-12-11)

- **Root cause fixed:** the Reddit and Instagram unified-header scripts were installed only in `updateRules` (after a filter change), so on a normal launch neither ran. Both now install in `installScripts`.
- **Instagram capsule footer** (`PlatformTabs.instagramDestinations`): Home, Search, Reels (follows Hide Reels), Messages and Profile press Instagram's own tab links; fixed routes fall back to their URLs. Profile is taken only from inside Instagram's tab bar (feed suggestions also link to profiles); its path stays in the page so Profile works where Instagram draws no tab bar, and the page reports only whether it is on the person's own profile. Instagram's bottom bar is hidden, including its fixed box (no empty strip).
- **Header:** the account chevron is optional (it appears only with several accounts); only controls the page has are shown. Create opens a photo picker that iOS allows only from a real tap, so QuietFeed's + shows Instagram's own row for 8 s and the next tap reaches its +.
- **Efficiency:** one query per change for both rows, rows already found are not rescanned, at most one full scan every 250 ms while a row is missing, and controls inside hidden rows still count as present (no re-show loop).
- **Tests:** JS `instagram-header.test.js` 7/7; Swift PlatformTabs/NavigationGuard/LauncherLink 45/46; the one failure (`expansionPlatformsAreRegisteredOnceOverHTTPS`) and 20 JS `open-app-prompts` failures come from the in-progress all-provider prompt rules, not this change.
- **Simulator** (iOS 27.2, signed in, existing data):
  - Feed: Instagram's top row and bottom bar are gone, and the page uses the whole screen while scrolling. Both capsules return at full size.
  - Footer: Home, Search, Messages and Profile navigate and highlight. Profile is the person's own profile and stays on Messages.
  - Activity, Back and Close work. Create → Instagram's Post/Story menu.
  - Open: Instagram's own sub-page headers (Notifications, Messages, Profile) still show under the capsule. One unexplained jump to Search after dismissing the Create menu was seen once and not reproduced.

## QF-SOCIAL-054 — Instagram header controls found reliably (2026-12-11)

QF-SOCIAL-049's bridge looked only inside `<header>`/`<nav>` and read only the first nested label, so Instagram's chevron (labelled next to the "Instagram" logo) was missed and the duplicate website row stayed. It now checks every top-of-page control (top < 180pt, ≤ 80pt tall) and every accessible name inside it (`aria-label`, `title`, SVG `<title>`, text). New `Tests/js/instagram-header.test.js` 2/2: the row is hidden and chevron/+/heart press Instagram's own controls; a missing control leaves the row visible. Build-for-testing passed; PlatformTabs 11/11. Not checked on a live signed-in page.

## QF-SOCIAL-053 — Facebook Back moves into the header (2026-12-11)

Removed Facebook's floating Back circle above the footer (`FacebookFloatingBack`). Back is now the first button in `FacebookHeader`, shown only when there is history or the page is a single shared item ("Back to chat"). Build-for-testing passed; PlatformTabs 11/11. Not checked on screen.

## QF-SOCIAL-052 — no floating Back/Close on Instagram (2026-12-11)

Instagram's app-style layout (QF-SOCIAL-051) keeps Back and Close in its header capsule, so the movable floating Back/Close pair is no longer drawn over it (same as Facebook; `!usesProviderAppStyle`). Build-for-testing passed; PlatformTabs 11/11. Not checked on screen.

## QF-SOCIAL-051 — Instagram app-style full-screen scrolling (2026-12-11)

Instagram now defaults to app-style full-screen chrome like Facebook while honoring stored Show Header/Immersive choices. Its unified QuietFeed header remains available, and Instagram's own bottom navigation now scrolls away by default so the feed can use the whole screen. The provider footer remains live rather than being replaced by unverified routes. Build/tests/device not run under the current validation rule.

## QF-SOCIAL-049 — unify Instagram's duplicate header (2026-12-11)

Moved Instagram's account chevron, Create (+), and Activity (heart) into QuietFeed's shared provider capsule. The website row is hidden only when all three live controls are found in the same compact header; otherwise it remains as a safe fallback. Provider buttons now use a reusable SwiftUI section with stable control identities. Build/tests/device not run under the current validation rule.

## QF-SCROLL-047 — reduce scrolling churn (2026-12-11)

Replaced per-offset Swift task cancellation/allocation with one idle monitor per active scroll, and replaced per-event nested-feed timeout recreation with one timer following a moving deadline. Existing 500 ms/1.2 s chrome settle timing and hide/show thresholds remain. Build/tests/runtime profiling not run under the current validation rule.

## QF-SOCIAL-045 — unify Reddit's duplicate header (2026-12-11)

Moved Reddit's live hamburger and Search into QuietFeed's shared provider capsule. Reddit's website top bar is hidden only when both replacement controls are detected; missing or changed markup leaves the original header visible. The hamburger opens Reddit's own drawer and Search uses the existing native search field with Reddit's search route. Other unverified provider headers are unchanged. Build/tests/device not run under the current validation rule.

## QF-SOCIAL-043 — remove provider-header ellipsis (2026-12-11)

Removed the circular three-dot Page Actions button from the shared header for every provider. Page Actions moved into the platform logo/name menu, preserving the same actions without a dedicated ellipsis control. Facebook's three-line navigation Menu is unchanged. Build/tests/device not run under the current validation rule.

## QF-SOCIAL-041 — remove open/install-app promotions on every provider (2026-12-11)

Stay in QuietFeed now ships default-on for all 27 registered providers. Exact Open/Get/Use/Download/Install/Switch/View/Continue/Watch/Listen/Play/Try app controls are hidden from visible text and accessibility labels/titles/values, while ordinary links and posts that merely mention an app remain. Existing provider-specific prompt dismissal is preserved. Added fixture coverage for all providers and label-only controls; tests were not run under the current validation rule.

## QF-SOCIAL-040 — hide "Open app" prompts everywhere (2026-12-11)

Stay in QuietFeed used to press only the provider's "Not now" in pop-ups. It now also hides buttons and links whose whole label is an app hand-off ("Open app", "Open in app", "Get the app", "Use the … app", "Get the full app experience", …) on YouTube (new default-on `hide_open_app_prompt` toggle), Facebook, Instagram, X, Reddit, Threads, TikTok and LinkedIn. It also hides app-scheme, `itms-apps:` and `intent:` links, plus Reddit's `xpromo` app banners (selector names unverified). Posts that merely mention an app are kept. JS 241/241 (new `open-app-prompts.test.js` 8/8); Swift rule/registry suites 31/31. Not checked on live pages.

## QF-SOCIAL-039 — every app uses the entire screen while scrolling (2026-12-11)

On YouTube, pinned site bars (chips row, bottom bar) stayed where QuietFeed's capsules had been after the capsules slid away, so the page did not fill the screen as on Facebook and YouTube Music. While the bars are hidden, `WebModel.setOverlayInsets(…, chromeHidden: true)` now shrinks only `obscuredContentInsets` to the status bar (scroll insets unchanged, so no jump); the full insets return with the bars. Build-for-testing passed; PlatformTabs + NavigationGuard 33/33. Simulator check: all four apps fill the screen while the bars are hidden and return full size without jumping; YouTube's pinned chips row moves up with the bars.

## QF-SOCIAL-038 — header no longer shrinks after scrolling (2026-12-11)

On YouTube, YouTube Music, Reddit and other shared-capsule apps, the header came back after scrolling as the small "Show … browser controls" pill. With floating chrome the capsule already slides fully away while scrolling, so `WebTopBar` is no longer made compact there and always returns full size. Build-for-testing passed; PlatformTabs 11/11. Not checked on screen.

## QF-SOCIAL-036 — floating chrome checked on the simulator (2026-12-11)

First on-screen check of QF-SOCIAL-021…035 on the iOS 27.2 simulator (Facebook, YouTube, YouTube Music, Reddit). Working: full-screen pages, header below the clock, brand-colour glass borders, content below the header, bars hiding on scroll, Close, Facebook's own bars hidden, no crash. Found: footer overlaps the home indicator, clock unreadable on Facebook's white feed, shared header returns collapsed after scrolling, small hit targets, Reddit's own top bar duplicated. Fixes are QF-SOCIAL-037.

## QF-SOCIAL-035 — YouTube header matches YouTube Music (2026-12-11)

The YouTube capsule now uses the same layout as YouTube Music: the brand symbol, Search, a provider profile button and Close. The separate ⋮ provider menu was removed. The profile button opens YouTube's own account/sign-in control. Build-for-testing passed; 33/33 (PlatformTabs, NavigationGuard). Not checked on screen.

## QF-SOCIAL-034 — pages begin below the header (2026-12-11)

At home or a new page, content started under the floating header because `obscuredContentInsets` alone only adjusts pinned site elements. `setOverlayInsets` now also sets the scroll view's content insets (page begins below the header and ends above the footer), and a new page is moved to just below the header on commit and finish when it sits at its unadjusted top. Build-for-testing passed; 44/44 (PlatformTabs, NavigationGuard, MediaPlaybackEngine). Not checked on screen.

## QF-SOCIAL-033 — full-screen pages with floating bars for every app (2026-12-11)

Every app now uses the Facebook layout: the page fills the entire screen (under the status bar), and the app's header capsule (below the clock) and bottom navigation float over it, sliding away while scrolling down and returning when the scroll settles or reverses. Page insets now use WebKit's `obscuredContentInsets`, so the page starts below the header, ends above the footer, and pinned site headers stay clear of the capsule. Facebook keeps its own header and floating Back; other providers' opt-in immersive layout is unchanged. Build-for-testing passed; 47/47 (PlatformTabs, EdgeControlsPlacement, NavigationGuard, MediaPlaybackEngine). Not checked on screen.

## QF-SOCIAL-032 — see-through capsules (2026-12-11)

Platform capsules (shared header, bottom navigation, Facebook header/Back, floating Back/Close) now use clear Liquid Glass (`.glassEffect(.clear)` with a light black tint for icon legibility) so the page behind stays lightly visible; the brand-coloured border stays. Checked with temporary preview renders over a bright striped background (removed). Build-for-testing passed; 14/14 focused tests. Not checked on device.

## QF-SOCIAL-031 — clear glass capsules with brand-coloured borders (2026-12-11)

Per the owner's direction, platform capsules are now clear glass (light material) with a 1.5 pt border in the app's own colour (YouTube red, Facebook blue, …) and a soft matching glow, instead of a brand-tinted fill. Applies to the shared header capsule, bottom navigation, Facebook header/Back and floating Back/Close; the old header underline is replaced by the border. Fixed a top-highlight band drawn outside the capsule. Build-for-testing passed; 14/14 focused tests; capsules checked in a temporary SwiftUI preview render (removed). Not checked on device.

## QF-SOCIAL-030 — per-app capsule colours (2026-12-11)

Platform capsules now carry each app's own colour (`PlatformAccentProvider`) instead of one shared cyan: the shared header capsule (`platformCapsuleGlass`, also used by the tab browser bars), the bottom navigation in both styles, Facebook's header and floating Back (new `platformTintedGlass`), and the floating Back/Close (tinted Liquid Glass). Dark Obsidian Glass stays underneath for legibility; selected tabs are white with a light pill. Build-for-testing passed; 14/14 focused tests. Not checked on screen.

## QF-SOCIAL-029 — Facebook bars step aside while scrolling; header below the clock (2026-12-11)

While the person scrolls down, Facebook's floating header, footer and Back slide away so the page uses the entire screen; they return when the scroll settles (~0.5 s, `WebModel.isScrollActive`) or reverses. The page keeps its header-to-footer insets, so at rest it spans the original area. VoiceOver keeps the bars visible. Fixed the header overlapping the status-bar clock after the page went full screen: it is now padded by the measured status-bar height (window inset fallback). Build-for-testing passed; 14/14 focused tests. Not checked on screen.

## QF-SOCIAL-028 — Facebook header on one line, no logo (2026-12-11)

Facebook's header is now a single-line capsule: profile photo + "What's on your mind?" + Photo (while the page offers the composer), then Search, Menu and Close. The "f" logo was removed (Home stays in the footer). Build-for-testing passed; 14/14 focused tests. Not checked on screen.

## QF-SOCIAL-027 — Facebook composer in header, floating Back (2026-12-11)

Facebook's header gains a second row while the feed offers it: the person's profile photo (Facebook CDN only, in memory), "What's on your mind?" and Photo, which press Facebook's own composer controls; Facebook's composer row in the page is hidden. Back moved out of the header to a floating glass button above the footer at bottom leading. Page stays full screen. Build-for-testing passed; 15/15 focused tests incl. the avatar URL check; `node --check` OK. Not checked on screen.

## QF-SOCIAL-026 — Facebook page reaches the top edge (2026-12-11)

The platform screen frame now also ignores the top safe area in Facebook's app-style layout; before, it clipped the page below the status bar, leaving an empty strip. The floating header still sits inside the safe area. Build-for-testing passed; 14/14 focused tests. Not checked on screen.

## QF-SOCIAL-025 — Facebook full-screen with floating header and footer (2026-12-11)

In the app-style layout Facebook's page now fills the screen (including under the status bar), and the header capsule and footer capsule float over it instead of taking their own space. `WebModel.setOverlayInsets` applies their measured heights as scroll insets, so the page starts below the header and its last item clears the footer while content scrolls beneath both. Build-for-testing passed; 15/15 focused tests. Not checked on screen.

## QF-SOCIAL-024 — hide Facebook's own tab strip (2026-12-11)

Facebook's tab strip under its top bar (Home, Video, Friends, …) is now hidden while QuietFeed's header and footer replace it. Fixed a loop where the script hid the row, then stopped recognizing its now-hidden links and showed it again; added a backup that finds the strip by position (compact full-width strip near the top with ≥3 recognized destinations), including inside Facebook's main region. Footer taps still use Facebook's own links in the hidden strip. Build-for-testing passed; focused tests 12/12; `node --check` OK. Not checked on screen.

## QF-SOCIAL-023 — Facebook header capsule with Close (2026-12-11)

Facebook's header is now one floating Obsidian Glass capsule: Back (when available), the "f" mark, Search, Menu and Close at the right. The floating Back/Close pair is removed for Facebook; page actions (Show Header, Refresh, Filters, …) moved to a long-press on the header's Close. Build-for-testing passed; PlatformTabsTests + EdgeControlsPlacementTests 14/14. Not checked on screen.

## QF-SOCIAL-022 — Facebook minimal header (2026-12-11)

In the default app-style layout, Facebook gets QuietFeed's own header with only the "f" mark (Home), Search and Menu (three lines). Facebook's own top bar (logo, create, search, Messenger) is hidden by the page script while that header is shown, and returns with Show Header or while its search field is in use. Search uses Facebook's own control or `/search/`. Build-for-testing passed; focused tests 12/12; script syntax checked with `node --check`. Not checked on screen.

## QF-SOCIAL-021 — Facebook capsule footer (2026-12-11)

Facebook's QuietFeed footer now mirrors the iOS app reference: a floating Obsidian Glass capsule with icon-only tabs (Home, Video, Friends, Groups, Notifications, Menu) and a tinted pill behind the selected tab. Messages and Marketplace remain in Facebook's own header. Other providers keep the labeled bar. Fixed the bar never appearing: Swift rejected navigation reports above 6 ids while the page script reports up to 8; the six tabs now always show and open their route in place when Facebook's own link is not recognized. Xcode live diagnostics are clean; build, tests and device validation were not run.

## QF-SOCIAL-019 — Facebook native-app layout default (2026-12-11)

Facebook now opens in the immersive provider layout when no saved layout choice exists, keeps its recognized live bottom navigation visible there, and no longer couples that navigation bridge to Hide header. Stored layout choices, keyboard/fullscreen safeguards, live-link routing and the website-navigation fallback remain intact. Xcode live diagnostics are clean; build, tests and device validation were not run.

## QF-SOCIAL-017 — validate social chrome defaults and runtime (2026-12-11)

Corrected Facebook's bundled Hide header default to off so the shared capsule is the actual default. The requested native selection passes 38/38 after the fix. TikTok's full-app promotion was absent in the simulator and is verified for that state. Facebook visual validation remains pending because the app exited both while loading Facebook and, on a fresh run, before interaction; no actionable crash reason was captured.

## QF-SOCIAL-016 — Facebook app-style live navigation (2026-12-11)

Wired Facebook's recognized live primary links to QuietFeed's bottom glass navigation so the embedded layout follows the Facebook app's bottom-tab pattern instead of retaining a duplicate website tab row. Added Friends, Groups, Messages and Marketplace recognition alongside Home, Watch, Alerts and Menu. Build for testing passed and the focused navigation test passed 1/1; device visual verification remains pending.

## QF-SOCIAL-015 — dismiss TikTok full-app promotion (2026-12-11)

Added a TikTok-only Stay in QuietFeed handler for the screenshot-confirmed “Get the full app experience” modal. It uses the modal's close control and hides only that exact promotion as a fallback. Xcode diagnostics and build pass; device re-check pending.

## QF-SOCIAL-014 — hide Facebook Open app promotion (2026-12-11)

Broadened Facebook's exact Open app promotion match beyond anchors: links, buttons and button-role controls are recognized, nested fixed/sticky single-action banners are hidden, and the exact control is the fallback. Posts, forms and dialogs remain excluded. Xcode diagnostics and build pass; the screenshot-confirmed layout needs a device re-check.

## QF-SOCIAL-013 — Facebook destination merge repair (2026-12-11)

Restored `PlatformTabs.facebookDestinations` as the JSON-safe Feed, Watch, Notifications and Menu route metadata used by the Facebook document bridge. This resolves the `WebModel.swift` compile errors without promoting any candidate footer to verified. Xcode live diagnostics and the project build pass; tests and signed-in device verification remain pending.

## QF-SOCIAL-010 — shared capsule header and staged glass footers for social providers (2026-12-11)
## QF-SOCIAL-012 — Facebook promotion cleanup

QuietFeed restores elements that Facebook reuses after showing an Open app promotion. It rechecks the target when labels or content change. Signed-in iPhone verification is pending.

## QF-SOCIAL-011 — Facebook capsule navigation

Owner request: Facebook and the other providers follow the YouTube/Instagram Obsidian Glass capsule pattern. No builds or tests run (not authorized).
- **Header:** the shared `WebTopBar` capsule is again the default for every provider, including Facebook, X, Reddit, Threads, TikTok, LinkedIn and Instagram (QF-SOCIAL-004 had made edge-to-edge the default by tying it to Hide header). The capsule shows the provider logo, Back when available, page actions and Close; Search and Profile stay limited to providers with verified routes (`PlatformSearchRoute`: YouTube, YouTube Music, Prime Video), so none are shown for social providers. Immersive (edge-to-edge with movable Back/Close) is now a per-provider opt-in (`immersiveLayout.<platform>`) from page actions ("Immersive Layout"), with "Show Header" in the floating pill's menu to return. Hide header keeps its original meaning (the site's own top bar follows scrolling); the six social providers' descriptions now say so.
- **Footer:** `PlatformTabs` generalised with per-tab path prefixes and a verified flag; YouTube and YouTube Music tabs, active-tab matching and actions are unchanged. Candidate tabs (unverified while signed in, so hidden by default; shown in DEBUG with launch argument `-QFCandidateFooters`): Facebook Feed / Watch (incl. Reels) / Notifications / Menu (`/bookmarks/`); X Home / Search / Notifications / Messages; Reddit Home / Popular / Inbox; Threads Home / Search / Activity; LinkedIn Home / Network / Jobs (incl. saved jobs) / Notifications. TikTok, Instagram, streaming and music providers keep their own navigation (no QuietFeed footer, no duplicate bar). Social tabs navigate in place (`WebModel.open`), keeping account, session and Back history. The footer hides while the software keyboard is up (all providers, including YouTube) and in the immersive layout; it already hid in video fullscreen.
- **Content:** providers render their own feeds and media; Facebook filtering stays ads-only (Stories, Watch, Reels, videos and posts untouched).
Tests added (not executed): `candidateFootersStayHiddenUntilVerified`, `capsuleIsTheDefaultAndImmersiveIsOptIn`. Xcode live diagnostics clean for edited Swift files.
Facebook now defaults to the compact capsule and can move matched provider navigation into the glass footer. Stay in QuietFeed covers supported standalone Facebook app promotions. Signed-in device verification remains pending.

## QF-SOCIAL-009 — QF-SOCIAL-008 validated (2026-12-11)

Owner authorized validation. Build for testing passed; NavigationGuardTests, LauncherLinkTests and AuthenticationRoutingTests 43/43 (including share hosts, TikTok opt-in and parked-page link reuse); JS 233/233 (including the nested-comment sponsored fixture). No failures to fix. Signed-in iPhone flows remain pending (see NEXT_TASK.md).

## QF-SOCIAL-008 — Facebook-first navigation and session continuity (2026-12-11)

Source review and changes (no builds or tests run; not authorized):
- **Reopen continuity (verified from source):** Home passes no start URL for Facebook (`preferredStartURL` is YouTube-only), so reopening reuses the same account's parked WebView with its scroll position and history (`PlayerSession.takePreloaded`).
- **Shared links into the parked page (new):** an explicit link on a social provider (Instagram, Facebook, X, Reddit, Threads, TikTok, LinkedIn) now opens inside that account's parked page via `WebModel.open(_:)` (same `load` path and navigation policy), so Back returns to the feed in the same WebView instead of a fresh page replacing it. History resumes with a playback position and all other providers (YouTube, YouTube Music unchanged) keep the previous path. Pure rule `PlatformScreen.reusesParkedPageForLink`.
- **Share hosts:** Facebook adds `fb.watch`, `fb.me`; Reddit adds `redd.it`. Rules still apply only to the main host. Outbound shims (`l.facebook.com/l.php`) still end in `.external` (explicit handoff); Messenger and other app-only features already hand off the same way.
- **Overlap:** while the software keyboard is up, a bottom-corner floating Back/Close pill shows in the top corner on the same side, so it never sits over a comment composer; the chosen corner is kept. Drag, menu cycling and VoiceOver actions unchanged.
- **Sponsored filter (selector logic change):** a label now counts only for its innermost matched container. Facebook comments are `role="article"` inside posts, so a comment reading exactly "Sponsored" previously could hide the whole regular post. New fixture in `social-sponsored.test.js`. Worst remaining case: a comment that is exactly "Sponsored" hides that comment only.
- **TikTok:** One video at a time is now opt-in (default off) so shared videos swipe like the app; saved choices are kept (`toggles[key] ?? defaultOn`).
- **Not added:** Facebook Search/Notifications/Groups/Marketplace shortcuts; the provider's own entry points stay, and shortcuts need verification in a signed-in WebView first.
Tests added (not executed): `facebookReelsAndWatchOpenLikeTheApp` (TikTok opt-in), `socialShareLinksStayInTheAppAndOutboundLinksHandOff`, `sharedLinksReuseTheParkedPageOnlyForSocialProviders`, JS nested-comment fixture. Xcode live diagnostics clean for edited Swift files.

## QF-SOCIAL-007 — Facebook like the real app: ads only (2026-12-11)

Owner request: Facebook must not hide videos or Reels; handle ads only. Removed Facebook Hide Reels, Hide Watch, One reel at a time and Hide suggested posts (all from QF-SOCIAL-006). Facebook keeps the global ad protection, `hide_sponsored` (now **on by default** by owner choice; exact "Sponsored" label only, still experimental and unverified on a live feed), the edge-to-edge layout and Stay in QuietFeed. TikTok's One video at a time is unchanged. Also from the non-YouTube audit: on social feeds a bare "Ad"/"Sponsored" tag next to a playing video is no longer treated as a playback ad break (it inflated detected-break metrics and could raise Strict notices); provider ad-break signals and Skip Ad presses still apply. New fixtures in `global-ad-protection.test.js`; tests updated. JS 231/231; native 260/261 (1 skipped live YouTube probe). Not confirmed: that the new social ad-break fixture fails without the fix (verification command blocked by a hook timeout).

## QF-SOCIAL-006 — Instagram-style look and focus filters for social sites (2026-12-10)

Owner request: match Instagram's treatment. Look: Home card art for X ("Posts & news"), Threads ("Conversations"), TikTok ("Short videos"), LinkedIn ("Jobs & network"); Facebook and Reddit already had it. Direct sign-in pages for Facebook, X, Reddit, Threads, TikTok, LinkedIn (each answered 200), and "Sign In" in the edge-to-edge long-press menu while signed out. Focus filters (URL-based, on like Instagram's): Facebook Hide Reels (links + /reels feed), Hide Watch (links + bare /watch feed; `?v=` shared videos still open), One reel at a time (/reel/<id>); TikTok One video at a time (/@user/video/<id>). Text-based Hide suggested posts for Facebook and Threads ship off (experimental). New navigation test covers blocked feeds, allowed shared videos and single-item pages; native 260/261 (1 skipped live YouTube probe); JS rules/social 19/19. Live feeds not checked.
## QF-GLOBAL-SKIPPER-022 — visible scoped ad indicators

Source `b38cd02` searches visible indicators for generic press-only providers instead of allowing a hidden first match to mask a visible timer. Prime and dedicated YouTube paths unchanged. Synthetic regression fixture `d0fea52` added; no tests or builds executed. Live provider behavior unverified.

## QF-GLOBAL-SKIPPER-021 — terminal shutdown regression fixture

Fixture `978a510` exercises repeated shutdown, rejected new authentication tabs and popups, late removed-tab callbacks and pending auth-check cleanup. Existing production code unchanged. Fixture not compiled or executed; signed-in device validation remains pending.

## QF-HOME-CATEGORIES-001 — platforms grouped by category (2026-12-10)

Owner request. New pure `PlatformCategory` (RuleSet.swift): Social (Instagram, Facebook, X, Reddit, Threads, TikTok, LinkedIn), Video (YouTube, Twitch, Tubi, Pluto TV), Streaming (Netflix, Prime Video, HBO Max, Disney+, Hulu, Paramount+, Peacock, Apple TV, Crunchyroll), Indian (aha, ETV Win, Sun NXT, ZEE5), Music (YouTube Music, Spotify, Pandora, Amazon Music); unknown ids go to More. Home's All Platforms grid shows a small header per category, and the Platforms sheet shows one card per category; each keeps the person's order within a group, and Move earlier/later now stays inside the category. Titles are localizable. Tests: `PlatformCategoryTests` (every bundled platform has a real category; grouping keeps order and drops empty groups); native suite 257/258 (1 skipped live YouTube probe). Home preview added and rendered (Social header above Instagram, Facebook, X, Reddit).

## QF-SOCIAL-005 — draggable edge-to-edge controls (2026-12-10)

Owner choice after the TikTok check: the floating Back/Close pill can be dragged to any corner and snaps to the nearest one; each platform remembers its corner (UserDefaults `edgeControlsCorner.<platform>`). Long-press Close adds "Move Controls to Next Corner" (also the VoiceOver path). Placement logic is the pure `EdgeControlsPlacement` (3 unit tests). iPhone 17 simulator, TikTok signed out: drag to bottom-right settles above TikTok's tab bar; the ☰ menu is uncovered; the menu item cycles corners; the corner persists after closing and reopening; Close works in every tested corner. Every TikTok corner still overlaps something small (bottom-right: sound disc; bottom-left: start of the caption), so the corner is the person's choice. Open from QF-SOCIAL-004: X-only "get the app" dialog, scroll fade unconfirmed.

## QF-SOCIAL-004 — edge-to-edge social layout and app-prompt dismissal (2026-12-10)

Owner choice: social sites (Instagram, Facebook, X, Reddit, Threads, TikTok, LinkedIn) open like their apps while Hide header is on: no capsule, page directly under the status bar on black, small floating Back and Close at the top leading corner; long-press Close for Refresh, Share, Save, Filters, Switch Account, Shrink to Mini Player, Open in Safari. Streaming sites keep the capsule. Inner feed scrollers now report direction (`pageScroll`, boolean) so the controls fade while scrolling down and return after 1.2 s idle. New `stay_in_quietfeed` click rule (on) presses only a dialog's own decline ("Not now", "No thanks", "Continue in browser"…), never Open app, Log in or Close. Tests: JS 229/229 (2 new), native 252/253 (1 skipped live YouTube probe). iPhone 17 simulator (signed out): capsule gone, page at y=62 under the status bar, long-press menu and Close work. Open: floating Back covers TikTok's top-left ☰; TikTok's first "Get the full app experience" dialog has only an unlabelled X so it is not auto-dismissed; fade not observed (TikTok may page without scroll events); signed-out feed stops after that dialog (provider limit, not bypassed).

## QF-SOCIAL-003 — app-like layout and in-app sign-in for social platforms (2026-12-10)

The six social platforms had no `hide_header`, so they opened inside QuietFeed's full browser header, and no identity hosts, so "Continue with Google/Apple/Facebook" left for Safari. Added the standard generic `hide_header` (on: floating controls, site's own top bar follows scrolling) and `hide_footer` (off) rules for Facebook, X, Reddit, Threads, TikTok, LinkedIn. Identity hosts: TikTok Google+Apple+Facebook; X, Reddit, LinkedIn Google+Apple; Facebook signs in on its own host and Threads through instagram.com (already allowed). New `socialSignInHandOffsStayInTheApp`; 40/40 routing, registry and navigation tests pass. Real sign-in not exercised.

## QF-SOCIAL-002 — sponsored-label probe for live verification (2026-12-10)

DEBUG-only `mode=label-probe` lines (with ad diagnostics on, on Instagram, Facebook, X, Reddit, Threads, TikTok, LinkedIn): every 3 s, each element whose whole text or aria-label is exactly "Sponsored", "Ad" or "Promoted" is logged once with the label word, `via` (text/aria), whether `hide_sponsored` is on, whether its selectors reach the post (`covered=depthN` or `no`), and up to 10 ancestors as tag + role + data-testid/data-e2e/data-pagelet with digits masked (`FeedUnit_#`). Never logged: post text, URLs, names, IDs, account data; capped at 64 distinct lines. Release builds never enable it. Fixtures: 3 new (structure logged, rule coverage, silent without diagnostics); JS 227/227.

How to use: DEBUG build on a signed-in device, open a social platform, scroll until an ad appears, filter the Xcode console for `mode=label-probe`, and send the lines. If a label word is visibly shown but no line appears, the provider is scrambling the label (expected on Facebook).

## QF-SOCIAL-001 — social platforms and experimental sponsored-post hiding (2026-12-10)

Owner request: add Facebook and other social apps and remove their ads. Added Facebook (m.facebook.com), X, Reddit, Threads (threads.com; Instagram sign-in host allowed), TikTok and LinkedIn; each base URL answered 200 before registration. Every new platform receives the existing global press-only ad rule plus network blocking. New rule field `label_matches`: a `hide` rule hides a matched feed container only when a short element's whole text or an `aria-label` (≤ 24 chars) matches an anchored label — the post's own words never count; containers are found from late-added labels too. `hide_sponsored` added for those six and Instagram ("Sponsored", X "Ad", Reddit/LinkedIn "Promoted", TikTok "Sponsored"/"Ad"), **off by default and titled experimental** per owner choice. Container selectors and labels are unverified against live feeds; Facebook is known to scramble its label, so it may miss ads there. Tests: `Tests/js/social-sponsored.test.js` (6 synthetic fixtures), Swift `socialPlatformsAreRegisteredWithExperimentalSponsoredRules`; JS 224/224, native 251/252 (1 skipped live YouTube probe). No live/simulator/device check.

## QF-GLOBAL-SKIPPER-020 — scroll-chrome rescans bounded (QF-012, 2026-12-10)

Measured in jsdom (deterministic call count, not timing): with an autohide rule on and no pinned bar on the page, 40 downward scroll events ran 40 full bar scans, each forcing layout reads (6 `elementFromPoint`, `getComputedStyle` walks, `querySelectorAll`, `getBoundingClientRect`). A scan that finds no bar is now retried at most every 500 ms; a successful hide and a new page still scan immediately. After: at most 2 scans for the same 40 events, a bar created later is still hidden after the interval, and scrolling to the top still shows it. New `Tests/js/scroll-chrome.test.js` (3 fixtures); JS 218/218. Real-device scroll performance (Instruments) remains unmeasured.

## QF-GLOBAL-SKIPPER-019 — remaining QF-UI-024 items (2026-12-10)

No simulator UI approval. Filters now sets a large navigation title like the other tabs (left automatic, it started inline and turned large after a search). Not changed, by decision rather than oversight: the Filters search field's width is the system `.searchable` navigation-bar drawer; the teal band is the shared Obsidian Glass surface's 20 pt, 24% bottom glow drawn behind text (changing it would restyle every card; owner design call). Build passed; title behavior not re-checked at runtime.

## QF-GLOBAL-SKIPPER-018 — QF-UI-024 polish (2026-12-10)

No simulator UI run approved, so preview-verifiable polish only. Home header: the title sat 29 pt left of centre because the avatar side (42 pt) was narrower than the two trailing buttons (100 pt); the header now balances both sides when the full title fits and falls back to the compact row otherwise (`ViewThatFits`). Preview at 680 pt: title on the centre line; at 320 pt: compact row, no truncation. Weekly counts say "item" for exactly one (Home insights card, its VoiceOver label, Stats). Home empty-search text mentions the YouTube action only when that button is shown. Build passed via preview; no tests cover these strings. VoiceOver over covered tabs, keyboard checks and the landscape Platforms sheet still need a simulator run.

## QF-GLOBAL-SKIPPER-017 — simulator re-check of recent UI fixes (2026-12-10)

Owner-approved iPad Air 11-inch (M4) simulator runs, signed out. PASS: Platforms sheet toolbar Done is visible without scrolling and closes the sheet; mini-player Close closes on the first tap 12 pt off the glyph when reveal and tap are chained (an earlier failure came from the 3 s auto-hide expiring between slow automation steps). UNRESOLVED: under a full-screen platform page the tab-bar buttons and Home content still appear in the automation hierarchy, even after moving `accessibilityHidden` onto each tab page and the floating bar inside `MainTabs` (`isCovered`); the hierarchy may include elements VoiceOver skips, so this needs Accessibility Inspector or VoiceOver. SKIPPED: keyboard checks; no on-screen keyboard appeared even after setting the global Simulator `ConnectHardwareKeyboard` to false and relaunching (setting restored to unset afterwards). Native suite 250/251 (1 skipped live YouTube probe).

## QF-GLOBAL-SKIPPER-016 — mini-player hit areas, covered tab bar, Platforms Done (2026-12-10)

QF-UI-020: mini-player Play/Pause, Expand and Close had 44 pt frames but no content shape, so only the glyph was tappable and near misses fell through to the reveal-controls layer; they now hit-test the full 44 pt square. The platform header's Back/Close already had 44 pt content shapes (the audit's small frames were the glyphs). QF-UI-021: `MainTabs` is hidden from accessibility while a full-screen platform covers it; the mini-player keeps the tabs accessible. QF-UI-022: the Platforms sheet's Done button moved from the end of the list to the toolbar. Build passed; native suite 250/251 (1 skipped live YouTube probe). Runtime hit testing and VoiceOver behavior not re-checked in the simulator.

## QF-GLOBAL-SKIPPER-015 — iPad runtime layout audit (QF-003, 2026-12-10)

Owner-approved iPad Air 11-inch (M4) simulator run (iOS 27.2), signed out, portrait and landscape. Found the floating tab bar covering content and search results: tab content never received the bar's inset (only Home padded itself by 88 pt). Fixed: shared `Layout.floatingTabBarClearance` (88 pt) used by Home, Filters, `GlassScreen` (Blocking, Stats and other glass screens) and the Settings form. Re-run in landscape: every tab now ends 22–44 pt above the bar; Stats "Export usage as CSV" was fully hidden and is now tappable. Also: the tab bar steps aside while the software keyboard is shown (landscape search results were under bar + keyboard), and opening a platform from Home dismisses the search keyboard. Those two keyboard changes are unverified: the simulator used a hardware keyboard, so no software keyboard appeared. Native suite 250/251 (1 skipped live YouTube probe). Findings not fixed are listed in KNOWN_ISSUES (QF-UI-020..024).

## QF-GLOBAL-SKIPPER-013 — media error code capture (QF-015 groundwork, 2026-12-10)

The native playback bridge now sends the standard `MediaError.code` (1-4, never the message) with `error` status. `WebModel` records the existing `provider playback failed` outcome plus one detail outcome (`media error: aborted/network/decode/source not supported (n)`); other codes are ignored. Details appear in the copyable diagnostics summary but are not error outcomes, so Platform Health counts are unchanged, and user-facing text is unchanged until device signals justify classification. DRM refusals (EME) and provider-specific states are not captured by this. New `MediaErrorDiagnosticsTests` (9 cases). Validated (QF-GLOBAL-SKIPPER-014): build passed; MediaErrorDiagnosticsTests 9/9 and Platform Health suites pass (22/22).

## QF-GLOBAL-SKIPPER-011 — adaptive layout static audit (QF-003, 2026-12-10)

Source audit for resizable windows: no `UIScreen.main`, idiom, orientation or key-window layout decisions on iOS (one macOS-only `NSApplication.keyWindow`). Content screens cap at 720 pt; tab and Prime strips use size classes. Fixed: the Home Watch Later card was a fixed 350×92 pt, wider than a 320 pt window and clipped under large Dynamic Type; it now takes `min(350, 88%)` of the carousel width and a 92 pt minimum height, stacks the thumbnail above the title (up to 4 lines) at accessibility sizes, and caps the duration badge at xLarge. Continue Watching (232 pt) and library cards (≤ 210 pt) fit all supported widths. Validated 2026-12-10 (QF-GLOBAL-SKIPPER-012): build passed; new `#Preview` rendered at 320 pt width at default size and AX3 — card fits with the next card peeking, title readable when stacked. No simulator UI run. Keyboard avoidance, landscape and split-width runtime checks remain.

## QF-GLOBAL-SKIPPER-010 — pending Prime work validated (2026-12-10)

Owner authorized validation. Build for testing passed; native 241/242 (1 skipped: live YouTube probe) on the active iOS simulator; JS 215/215. Covers owner Prime changes, QF-PRIME-ADS-019 and QF-GLOBAL-SKIPPER-009. Committed as two commits per owner choice. Device checks remain pending.

## QF-GLOBAL-SKIPPER-009 — Prime stall recovery strip (2026-12-10)

The engine's existing Prime `deadlock-suspect` check (media playing but not advancing for 10 s) now also posts `primeStall` from the main frame, and `deadlock-cleared` posts it inactive. `WebModel.primePlaybackStalled` accepts it only from the main frame on Prime and resets on navigation, shutdown and process termination. The expanded Prime player shows the existing recovery strip ("Playback stuck": Reload page, Safari) for a stall as well as native buffering. Motivated by a simulator log with `stalled` but no `waiting`, where no recovery was offered. Nothing reloads, seeks or resumes automatically; the stall itself is not fixed. One JS fixture added; 4 related Prime fixtures pass locally. Xcode live diagnostics clean; no native build or test run (not authorized). Device behavior unverified.

## QF-GLOBAL-SKIPPER-008 — lifecycle seam validation (2026-12-10)

Owner authorized validation. Xcode build for testing passed. `AuthenticationProbeLifecycleTests` 5/5 plus neighbouring `AuthenticationTabSessionTests` and `AdBlockerTests` (12/12 total) passed on the active iOS simulator; JS 214/214 locally, including the uncommitted QF-PRIME-ADS-019 fixture. Full native suite and device runs not performed.

## QF-GLOBAL-SKIPPER-007 — auth probe lifecycle test seam (2026-12-10)

`WebModel` exposes a read-only `hasPendingAuthCheck`, a `private(set)` `authCheckGeneration`, and an internal (was private) `checkProviderAuthStatus` so tests can schedule a sign-in check without a live page load. Probe behavior is unchanged. New Swift Testing suite `AuthenticationProbeLifecycleTests` (5 tests, synchronous, YouTube Music probe) covers supersession, navigation start, shutdown, web content process termination and a platform without a probe. Xcode live diagnostics report no issues in both files; no build or test run (not authorized), so the suite has never executed.

## QF-GLOBAL-SKIPPER-006 — asynchronous lifecycle review (2026-12-10)

Static review of `WebModel` delayed work after `3141dbe`. Auth probe, load watchdog, retry, Prime PiP close and Prime frame sync tasks are each cancelled in `shutdown()` or guarded by a generation/revision that shutdown advances; none can write state after teardown. Diagnostics stay bounded (status word, fixed outcome names). Residual: `startPictureInPicture` (YouTube, user-initiated) has no teardown guard but only evaluates JavaScript and reports to its caller. No native fixture added: the probe path is private and reached only via WebKit navigation callbacks, so coverage needs an injectable probe trigger. No source change; no builds or tests run for this phase.

## QF-PRIME-ADS-019 — frozen ad releases the cover (2026-12-10)

Conceal mode now ends concealment for the current break once the selected Prime media has made no progress for 10 s (`COVER_STALL_MS`), using the same path as the explicit Show player action: cover cleared, saved audio restored, heartbeats stop, next break concealed normally. Previously a frozen ad (seen in the simulator with or without filters) kept the cover renewed for up to `STALE_AD_MS` (5 min), hiding provider controls and recovery. No seek, rate change, pause or forced playback; the freeze itself is not fixed. One synthetic fixture added. JS 214/214 locally; native build and device behavior unverified.
## QF-GLOBAL-SKIPPER-009 — PiP session identity and regression fixtures

Source `90ffd45` guards PiP request completions by WebView identity and playback generation. Fixtures `4cb4448` cover stale presentation events after closure and replacement in the existing playback state machine; they do not exercise the SwiftUI callback directly. No builds or tests manually executed; native compilation and device behavior unverified.

## QF-GLOBAL-SKIPPER-008 — observer and PiP shutdown guards

Source `eabfed2` rejects post-shutdown KVO and notification updates, foreground/background entry points and delayed PiP results (completion reports false), and prevents late background audio-session activation. Existing provider filtering and account stores unchanged. Static review only; native compilation, fixtures and device validation pending.

## QF-GLOBAL-SKIPPER-007 — authentication tab callback guards

Source `0979af3` rejects new tabs and popups after shutdown, popups from removed parent tabs, and finish/close callbacks from removed tabs. Sign-in rechecks cannot start after shutdown. Existing website data stores and provider filtering are unchanged. Static review only; no builds/tests manually executed; native regression fixtures and device verification pending.

## QF-GLOBAL-SKIPPER-006 — shutdown guards

Source `276f8c2` adds a terminal shutdown flag and guards bridge, navigation, reload, park/unpark, audio resumption and process recovery entry points. Static source edits only; native compilation, regression fixtures and device behavior remain unverified. No builds/tests manually executed. Provider ad-filtering code unchanged.

## QF-GLOBAL-SKIPPER-005 — authentication probe lifecycle

Source `3141dbe` tracks the delayed authentication probe task, cancels and invalidates superseded work on navigation, process termination and shutdown, checks cancellation after JavaScript evaluation, and closes outstanding load signposts on shutdown. Account data and provider filter paths are unchanged. Static review only; no builds or tests manually executed. Native compilation and cancellation behavior remain unverified; no dedicated native fixture added in this phase.

## QF-GLOBAL-SKIPPER-004 — per-check player scope reuse

Source `b10c527` resolves the generic press-only player once per synchronous ad check, avoids an unused document player lookup and drops disconnected/ended tracked media when scope is missing. No persistent scope cache introduced. Fixture `ca80450` covers player removal and rediscovery. No builds/tests manually executed, performance and live compatibility unmeasured. Prime and dedicated YouTube paths retained.

## QF-GLOBAL-SKIPPER-003 — bounded generic Skip lifecycle

Source `d70996b` and fixtures `663bc95`: generic press-only providers receive one Skip attempt per detected break; state clears on observed ad end or missing scoped media. Continuous evidence retains the attempt limit, including replacement controls. Prior fixtures `605125d` cover scoped media discovery and enabled Skip selection. No builds/tests manually executed; live compatibility unverified. Prime experimental and dedicated YouTube behavior unchanged.
## QF-PRIME-STALL-VALIDATE — automated validation

Fixed a compile error: the Prime "Playback waiting" bar now shows Safari only when `openInSafari` is available. JS 186/186 and native 236 passed, 1 skipped, on simulator at afcc142 + fix. Signed-in physical-device comparison remains pending; simulator Prime playback still stalls, a known simulator limit.


## QF-PRIME-STALL-015 — regression preparation

Consolidated the three Prime launch-flag checks in one nonisolated, pure provider-scoped helper and added a Swift regression covering absent/exact flags, provider isolation and Release behavior. Existing lifecycle/recovery checks remain device-validation items; no new runtime results. Reviewed cumulative source paths; no build or tests executed, CI deferred per owner. Prior JS result 186/186 applies only to f4d1ae2, not this head. Native Xcode compatibility and signed-in device playback remain pending.


## QF-PRIME-STALL-014 — validation preparation

Prepared signed-in physical-device A/B comparison protocol in docs/modules/PLAYBACK.md, including configuration checks, sanitized observations, interpretation and recovery checks. No source changes, builds or tests. All device outcomes remain pending.


## QF-PRIME-STALL-013 — unfiltered comparison

Prime Debug launch argument `-QFPrimeUnfiltered` omits native network content rules and all document-start scripts installed by installScripts, including filter engine, media hooks and progress bridge. Rule updates cannot reinstall scripts; automatic saved-position restore is suppressed in this comparison. Same persistent account store, WebView configuration, native navigation policy and explicit close/park controls remain. Read-only auth check and other native actions remain; not a standalone bare WebKit test. Fresh launch required. Ads will be visible and native progress/history may be absent. Default/Release and other providers unchanged. Native compilation and playback validation deferred.


## QF-PRIME-STALL-012 — manual recovery

Prime expanded non-fullscreen player now offers a compact Playback waiting recovery strip when the existing native state reports buffering. Reload page and Safari reuse existing user-controlled actions. Reload may restart playback or an ad; no automatic reload, media seeking, or speed changes. The strip is not a deadlock detector and may not appear for stalls without a native buffering event, including Debug bridge isolation. Other providers unchanged. Build/tests deferred.


## QF-PRIME-STALL-011 — playback bridge isolation

Added Prime Debug launch argument `-QFPrimeNoPlaybackBridge` to omit native playbackStatus injection, including metadata DOM reads and five-second progress messages. Filter engine, play hook, Skip detection, network configuration and account store remain unchanged. Use a fresh app launch, compare separately from the network-rule argument. During isolation native playback state/history/progress can be incomplete; this is not a production mode. Other providers and Release unchanged. No native compile or device validation performed.


## QF-PRIME-STALL-010 — suspension callback safeguards

Prime does not support app-initiated PiP. Its presentation-stop callback now leaves playback to the provider instead of scheduling the generic delayed pause of every video. Park and unpark cancel any pending Prime PiP close task; explicit park/shutdown suspension is retained. The observed foreground stall preceded park, so this is a defensive lifecycle change, not a confirmed fix. Other providers unchanged. Build/tests deferred.


## QF-PRIME-STALL-009 — configuration isolation

Prime Debug main WebView supports the launch argument `-QFPrimeNoNetworkRules` to omit global native content-rule installation for an A/B playback comparison. Default and Release retain existing rules; other providers are unchanged. Fixed QF-PRIME-CONFIG logs report the rule-installation choice, gesture mask, AirPlay and (non-macOS) inline/PiP settings. This does not disable JavaScript filters, affect account storage or change playback settings. No build/device validation performed. Compare the same title on the same environment with and without the argument; then review suspension paths. Root cause remains unknown.


## QF-PRIME-ADS-016 — bounded native cover lifecycle (2026-12-09)

Main-document concealment now has a monotonic seven-second native lease checked by the existing two-second expiry task. Active concealment renews every two seconds; an expired cover clears and requests the existing reveal/audio-restore action without changing playback. Heartbeats cannot reopen a dismissed cover. Main cover events require the current Prime HTTPS WebView; activation and renewal require the enabled skip rule and Conceal preference. Reset lease on navigation, explicit reveal and filter disable. Child-frame expiry remains as before. Added two synthetic heartbeat fixtures; builds/tests deferred. Native timing, throttling, and actual provider playback remain unverified; expiry may reveal a non-skippable ad when reports stop. No stream changes.


## QF-PRIME-ADS-015 — playback-first cover recovery (2026-12-09)

Owner screenshot shows the native advertisement cover, not proof of content playback. Prime ad detection now searches for a visible indicator instead of accepting the first matching element; a user-controlled Show player action releases the cover and restores saved audio for the current detected break, including known covered frames. The next break can be concealed normally. No seek, rate change, stream manipulation or forced playback. A non-skippable ad can still be visible after explicit reveal. Added one synthetic fixture; build and tests deferred. Actual recovery and signed-in playback remain unverified.

## QF-PRIME-ADS-014 — native validation and merge decision (2026-12-09)

PR #4 was merged by the owner (merge 3499b5f); remote branches `qf-prime-reliability-deferred-build` and `qf-ad-improvements-deferred-build` deleted after confirming both were fully contained in `main`. Local native validation at a12141a (plus the uncommitted YouTube portrait-overlay CSS in `WebModel.swift`): Xcode `BuildProject` passed; `RunAllTests` on the iPhone 17 simulator (iOS 27.2) 235 passed, 0 failed, 1 skipped (live YouTube probe, disabled by design); `cd Tests/js && npm test` 174/174. A first `RunAllTests` on Karunakar's iPhone ran nothing: the free developer profile has reached its installed-app limit, so the UI test runner could not install and the unit bundle did not load. Signed-in iPhone checks (inline/mini-player concealment, natural audio restoration, delayed/failed Skip, Strict Watch/Leave, settings changes, session preservation) remain UNVERIFIED.

## QF-PRIME-ADS-013 — validation checkpoint (2026-12-09)

PR #4, tested source 9366d22: GitHub Actions run 48354344739 JavaScript suite passed 174/174, zero failures, cancellations or skips (job 148483273049; retry job 148495568926 also returned the same totals). Native jobs 148483272998 and 148495566027 both cancelled without recorded steps; logs unavailable (404). No native compilation result or cancellation cause established. Previous Xcode mismatch is historical, not a confirmed cause here. Preserve draft PR until compatible local/native validation or explicit owner merge decision. Current signed-in device verification remains pending. No source changes or further build requested by this documentation-only checkpoint.


## QF-PRIME-ADS-010 / Phase 7 — diagnostics and regression preparation (2026-12-09)

Added trusted DEBUG-only child-frame event codes (native allowlist, no URLs or page text), explicit frame disposal on pagehide, registered-frame check for presentation messages, teardown guards, immediate mode recheck and filter re-enable play hook. Added two synthetic settings regression fixtures. All seven implementation phases committed; no builds or tests executed. Phase 8 must verify JavaScript fixtures and native compilation, then signed-in iPhone inline, mini-player, fullscreen, delayed Skip, consecutive breaks, mode changes, child-frame navigation and audio restoration. Hosted Xcode previously incompatible; do not downgrade or claim live ad removal. No stream modification.


## QF-PRIME-ADS-009 / Phase 6 — active frame settings (2026-12-09)

Register trusted Prime child documents with bounded ephemeral frame references, synchronize revisioned mode and enabled state with targeted WebKit calls, reinstall future document scripts when mode changes, and clear presentation state when filtering is disabled. Keep the Prime engine available in future child documents even when initially disabled. Reject older settings revisions; no page reload. No builds/tests executed. Live frame registration, mode races, rule re-enable and strict pause recovery need validation; no protected stream changes.


## QF-PRIME-ADS-008 / Phase 5 — presentation reliability (2026-12-09)

Prime concealment now covers the app-owned inline and compact mini-player WebView surfaces. Compact cover is icon-only, underlying web accessibility content is hidden while covered, and existing mini controls stay above it. Strict stop expands the mini-player to expose Leave/Watch and prevents minimizing while stopped, including an asynchronous minimize race. Cover copy no longer guarantees mute; Filters explicitly warns that system fullscreen and PiP cannot be guaranteed covered. No attempt to override native fullscreen or provider restrictions. No builds/tests executed; layering, accessibility, fullscreen and real device transitions unverified.


## QF-PRIME-ADS-007 / Phase 4 — scoped shadow media discovery (2026-12-09)

Discover connected media inside recognised Prime player boundaries, including nested open shadow roots and media initialized without a play() call. Prefer active tracked Prime media over unrelated previews; never apply Prime concealment to unscoped media. Reset stale discovery and Skip state when media disappears and associate stall tracking with the selected media. Three synthetic fixtures added; no builds or tests executed. Closed shadow roots, unrecognised provider markup and actual signed-in player selection remain unverified. No protected stream changes.


## QF-PRIME-ADS-006 / Phase 3 — Skip outcome and concealment reliability (2026-12-09)

Prime Conceal gives an initial official Skip a three-second grace interval; persistent ad signals trigger concealment after an unconfirmed attempt. An existing cover stays active while the detected break persists, even if a Skip appears. Official Skip attempts are bounded to two per detected break and reset on signal clear. Strict does not fight an enabled Skip or automatically resume a paused player. Two synthetic regression fixtures added; no builds or tests executed. Actual provider outcome, brief signal loss and retry timing remain unverified. No protected stream changes.


## QF-PRIME-ADS-005 / Phase 2 — trusted player-frame lifecycle (2026-12-09)

Prime-only HTTPS child-frame ad presentation messages are origin-gated against the active platform, main page and enabled skip rule. Native overlay state aggregates independent main/child reports; child reports use ephemeral UUIDs, bounded storage and heartbeat expiry. Explicit Watch ad routes to reporting stopped frames. Navigation, process termination, rule disable and shutdown clear native state. Existing main-frame-only policy remains for every other bridge message. No build or tests executed. Live frame origin, background heartbeat, fullscreen and cross-frame mode updates remain unverified.


## QF-PRIME-ADS-004 / Phase 1 — consistent mode defaults (2026-12-09)

Conceal is the shared native fallback for absent or invalid Prime mode preferences. Explicit saved Standard, Conceal and Strict choices are preserved. Filters and player settings use the same fallback. UI and rule descriptions explain detection, audio and cover limitations, and the Skip ads prerequisite. No builds or tests executed; signed-in playback unverified. No provider stream changes.


## QF-ADS-007 — bounded filtering and diagnostics (2026-12-09)

Source commit 67ccddef: bounded non-YouTube scan queues, stale media cleanup, idle Spotify gating, bounded diagnostic deduplication, response-size guard, one-time XHR listeners and banner observer configuration on rule updates. Added banner toggle regression fixture. No build, tests or profiling executed. Shared engine regression and signed-in provider captures remain pending.


## QF-ADS-002 — player-scoped generic detection (2026-12-09)

Audited 22 registered platforms; YouTube and YouTube Music dedicated paths excluded. Generic press-only detection now requires an active connected media element in a local structural player boundary (`.player`, region/group with exactly one media element, or open shadow root); ad indicators and Skip controls are scoped to that boundary. Added three illustrative regression fixtures for unrelated feed badges, timers and controls. No live provider markup was captured, so provider-specific selectors are not verified; unknown layouts fail open and may miss ads. No build or tests executed. Source commits de139c2 and 417e790.


## QF-ADS-001 — non-YouTube ad lifecycle (2026-12-09)

Source changes committed on `qf-ad-improvements-deferred-build`: generic press-only providers require explicitly labelled ad Skip controls; disabled controls surface a strict notice; notices and Prime cover/audio state clear on filter disable or missing media; an enabled Prime Skip releases concealment. Four global regression fixtures added. No build or tests run by owner request. Dedicated YouTube/YouTube Music paths unchanged; shared engine regression validation pending. No claim of server-inserted ad removal.


## 2026-12-09 — Prime Video ad modes (QF-PRIME-ADS-003)

- Filters > Prime Video ads: Standard (Skip only), Conceal (mute and black cover until the ad ends), Strict (pause once; Watch Ad or Leave). Ads still play in full and are never counted as removed.
- The current mode is re-applied when a Prime page kept from earlier is shown again.
- Watch Ad now logs `strict-resume result=played|failed`.
- Results: JS 147/147, build passes. iPhone: Conceal cover and mute, Strict pause and Leave confirmed. Pending: sound back after a natural ad end, Watch Ad, fullscreen.

## 2026-12-08 — Prime Video ad delivery investigated (QF-PRIME-AD-003)

- Probe: Prime's video ads are stitched into the same protected stream as the episode, with no separate ad request to block. They remain unsupported and are not counted as removed.
- Hidden: the detail page's free-trial sign-up card (seen on the simulator).
- Removed: the "ad can't be skipped" banner, the Strict toggle, and its leftover wiring.
- Results: JS 128/128, Swift 233/234 (1 skipped by design), build passes. No physical-iPhone run.

## 2026-12-08 — Strict Ad-Free Mode no longer pauses (QF-ZERO-ADS-001)

- Pausing could leave a provider's player frozen. Strict mode now only shows "This ad can't be skipped" with Leave while the ad plays, and clears it when the ad ends. Nothing is paused, muted, or hidden, and the ad is never counted as removed.
- Audit: the app has no network blocking; none added (ads on the DRM streaming services are stitched into the stream, and a blocked ad SDK can stall a player).
- Results: JS 127/127, Swift 233/234 (1 skipped by design), build passes. Not run on a physical iPhone.

## 2026-12-08 — Strict mode confirmed on Prime; Spotify 100-transition test (QF-ZERO-ADS-001)

- Live on the simulator: Strict Ad-Free Mode paused a Prime ad and it stayed paused for the whole ad (`held=yes`, then `strict=held`). The "Ad stopped" banner showed.
- Diagnostics: `held`, `strict=repaused`, `strict=held`.
- New fixture: 100 Spotify track changes with skips; all 6 ads caught and every song after them audible.
- Results: JS 127/127, build passes.

## 2026-12-08 — Global ad protection and Strict Ad-Free Mode (QF-ZERO-ADS-001)

- Every platform without its own ad rule, now and in future, gets press-only ad protection: provider Skip controls are pressed and media is never altered.
- Strict Ad-Free Mode (Filters > Ads, off by default) pauses playback when an ad can't be skipped and offers Leave.
- Live on the simulator: a Prime ad was detected and the Strict pause was sent.
- Results: JS 126/126 (7 new global-protection fixtures), Swift 233/234 (1 skipped by design; 1 new), build passes.

## 2026-12-08 — Logo-only capsule on every platform (QF-GLOBAL-SKIN-004, header)

- Every platform's header: logo, Search where supported, page actions, Close. The M avatar, Main label, status dot, and status line are gone everywhere; the account is in page actions. Future platforms inherit this.
- The compact scrolling capsule is logo-only. The Filters paused badge is icon-only (fixes QF-UI-012).
- Results: full Swift suite 232/233 (1 skipped by design); new inheritance test covers all 22 platforms plus an unregistered ID. Seen on the simulator: Instagram, Prime Video, ETV Win in landscape.

## 2026-12-08 — 11 new platforms (QF-STREAMING-EXPANSION-001)

- Added, in your priority order: aha, ETV Win, Sun NXT, Apple TV, Tubi, Pluto TV, ZEE5, Pandora, Amazon Music, Twitch, Crunchyroll. Registry version 15, 22 platforms.
- Each loads inside QuietFeed on the simulator (signed out). Home shows each with a lettermark icon, accent, and Obsidian Glass card.
- Video services get full screen and PiP eligibility; paid and protected ones show the existing "official app may be needed" fallback.
- Sign-in stays in the app for Apple TV (Apple Account) and Tubi (Google).
- On a set-up install, newly registered platforms now appear on Home instead of arriving switched off.
- No filter, skin, or ad rules for the new platforms yet. Not verified: sign-in, playback, PiP, background audio, device.
- Results: full Swift suite 232/233 (1 skipped by design; 1 new registry test), build passes.

## 2026-12-08 — Prime Video ad check fix (QF-PRIME-AD-002, QF-STREAMING-EXPANSION-001 priority 1)

- Fixed: the ad check could skip every pass on Prime. Its gate looked for `<video>` only in the document, and Prime's player sits in shadow roots. The `play()` hook now opens the gate on Prime hosts.
- Live on the simulator (signed out, a free title): a Prime ad was detected (`ad=yes signal=player`). Prime offered no Skip control, so it is provider-enforced and plays normally. QuietFeed cannot remove it without altering the protected stream.
- Ad playback does not progress in the simulator even with filters paused, so playback and Skip need a device.
- Diagnostics: kind, ad-continues after a failed press, latency, duration, and loop start and stop.
- Results: JS 119/119 (5 new Prime shadow-root fixtures, all failing on the previous engine); RuleStore, decode, and skip-rule tests 11/11; build passes.

## 2026-12-08 — In-app sign-in and tabs (QF-AUTH-BROWSER-001, partial)

- Root cause: identity-provider hosts (Google, Apple, Facebook, Disney) were sent to Safari; pop-ups never opened in the app. Identity hosts are now exact per-platform allowances that stay in the app.
- New-window requests open as in-app tabs with WebKit's related configuration and the page's account data store.
- Sign In shows a login method chooser (in-app, new tab, Safari); the choice is remembered per platform. Secure System Sign-In is listed as unavailable.
- Sign In is reachable while the status is unknown on every platform.
- Sanitised `[QF-AUTH*]` and `[QF-TAB]` debug logs record origins only.
- Not done: ASWebAuthenticationSession (no OAuth client or callback exists), physical-device login checks, signed-in session persistence, MFA, iPad and landscape checks, memory-pressure test, Retry in the chooser.
- Results: Swift 231/232 (1 skipped by design; 14 new tests), JS 114/114, build passes. Netflix sign-in tab and return checked on the simulator.

## 2026-12-08 — Shared floating header (QF-UNIFIED-HEADER-010)

- YouTube and YouTube Music now use Instagram's floating Obsidian Glass capsule (`WebTopBar` + `PlatformHeaderStyle`).
  - YouTube: Back, symbol, Search, page actions, Close.
  - YouTube Music: adds its own profile control before Close.
  - No name, Main label, status line, local avatar, or status dot.
- The account panel and Sign In open from page actions, in the same sheet.
- The provider's top bars are hidden (skins YouTube v8, YouTube Music v9), with the space they reserved closed. Their own menus are in page actions.
- Removed: the integrated header path and the anchor script's trailing-row mode.
- Landscape iPhone: 40pt capsule capped at 560pt, for every platform.
- Results:
  - Full Swift suite 217/218 (1 skipped by design), with 3 new header tests.
  - JS 114/114, with the skin guard tests updated to the new header.
  - Build passes. Simulator checks are listed in PLATFORM_SKIN.

## 2026-12-07 — Spotify long-session ads and 11-platform audit (QF-GLOBAL-AD-002)

- Found on the simulator: Spotify plays from a media element outside the page (`played=detached`), so its ad seek-and-mute never ran. The engine now records the played element; the page's `play()` is unchanged and playback continued.
- Spotify ads are also detected from an exact "Advertisement" tab title or Media Session entry, independent of the layout's test IDs (QF-019).
- DEBUG diagnostics add `signal`, `media`, and `played`, with no titles or URLs. The Spotify switch description now matches its behaviour.
- Audit of all 11 platforms recorded in `modules/AD_HANDLING.md`. Streaming ads in DRM streams stay untouched. Statistics count hidden items only.
- Results: JS 114/114 (6 new Spotify fixtures, 3 fail on the previous engine). Full Swift suite 215/216 (1 skipped by design); RuleStore and rule decode 8/8 after the description change. No live Spotify ad seen.

## 2026-12-07 — Prime Video ad audit (QF-PRIME-AD-001)

- Generic skip path (Prime Video, Spotify): presses each Skip control once instead of on every check. Ignores disabled controls. Never presses Skip Intro, Recap, Credits, or Next Episode. Logs when the ad ends after a press. Prime media is still never seeked, muted, or sped up.
- The Prime "Skip ads" switch description no longer claims it advances ad segments.
- Not changed: no Prime promotion rule (none captured); ad skips are not counted in Stats (hidden items only).
- Results: JS 108/108 (6 new Prime fixtures; 4 fail on the previous engine). Full Swift suite 215/216 (1 skipped by design). Build passes. No live Prime ad seen.

## 2026-12-07 — Final media headers (QF-MEDIA-FINAL-001, part 1)

- YouTube header: logo, Search, Close. QuietFeed's avatar and status dot are removed; the account panel and Sign In open from Close's long press.
- YouTube Music: "Open App" hidden in the ☰ guide; "Upgrade" entries hidden by exact label (fixture only, not shown signed out). The ⋮ provider menu is kept.
- Seen on the simulator (logged out): both headers in portrait and landscape, the guide, the landscape rail, Close's long press and the account panel.
- Results: full Swift suite 215/216 (1 skipped by design), JS 102/102 (the new hiding test fails without the rules), build passes.

## 2026-12-07 — Internal pages pass 3 (QF-OBSIDIAN-SKIN-004)

- YouTube Music skin v8: search result rows are glass with an even 16pt inset; Explore genre tiles get a glass fill and edge while keeping their colours.
- Verified on the simulator (logged out): YouTube Music album and Explore; YouTube fullscreen video (no QuietFeed chrome) and exit (header and bottom bar return); related cards inset on the watch page.
- Results: full Swift suite 214/215 (1 skipped by design), JS 100/100, build passes.

## 2026-12-07 — Internal pages pass, continued (QF-OBSIDIAN-SKIN-004)

- YouTube search results and related videos (`ytm-media-item` cards) get the feed's inset and rounded bordered thumbnails.
- QuietFeed's bottom bar is shorter and narrower in iPhone landscape.
- Tried and removed: YouTube Music section spacing rules (no visible effect) and a landscape offset rule (no effect).
- Tried and reverted: hiding YouTube Music's landscape rail; it broke the ☰ drawer in portrait. A test now guards the rail and drawer.
- Results: full Swift suite 214/215 (1 skipped by design), JS 99/99, build passes.

## 2026-12-07 — Buffering banner removed

- The "The provider is buffering. Back and Close remain available." banner no longer shows over the page. The provider's player shows its own buffering state, and Back and Close are always available. The buffering state still reaches playback diagnostics.
- Build passes; full Swift suite 214/215 (1 skipped by design).

## 2026-12-07 — Internal pages pass (QF-OBSIDIAN-SKIN-004, partly)

- Checked on the simulator (logged out): YouTube search results, a card's ⋮ sheet, the watch page, landscape home; YouTube Music search.
- Fixed: a bubble behind every YouTube ⋮ (the inline `ytm-bottom-sheet-renderer` wrapper was styled as a sheet); the open sheet is now the glass `.ytSpecBottomSheetLayoutContainer`. The header no longer falls back to the capsule while a provider sheet dims the page.
- Fixed regression: YouTube Music search showed a transparent field over the menu and logo, with Close beside the provider's clear ×. Its search mode is `ytmusic-nav-bar[is-search-page]`; rules are scoped to it and Close hides while searching (`SiteBarSlot.hidesSlotWhen`).
- Verified: Subscribe is cyan; landscape keeps the header and inset two-column cards.
- Results: full Swift suite 214/215 (1 skipped by design), JS 98/98, build passes. Screenshots in `artifacts/screenshots/obsidian-glass/deep-skin-audit/`.
- Open: QF-SKIN-005 (search and related cards edge to edge, plain music search rows, section gaps, landscape bar height).

## 2026-12-07 — Premium refinement of the YouTube and YouTube Music skin (QF-OBSIDIAN-SKIN-005, QF-OBSIDIAN-SKIN-004 partly)

- Symbol-only logos; one flat Obsidian background from the status bar through the header, chips, and page (YouTube Music's browse gradient band flattened); hairline header separator.
- YouTube: signed-out "Open App" pill hidden; the account panel offers Sign In while the status is unknown and opens `m.youtube.com/signin` (`ProviderSignInRoute`). A first version hid the pill before Sign In was reachable on unknown status; found on the simulator and fixed.
- YouTube Music: one avatar (the provider's); QuietFeed's panel and page actions from Close's long press and VoiceOver actions; search button outline removed until opened.
- Bottom bar: restrained glass without the bottom reflection band. YouTube chips: fallback selectors for older markup.
- Results: full Swift suite 213/214 (1 skipped by design), `PlatformTabsTests` 4/4, JS 97/97, build passes. Screenshots in `artifacts/screenshots/obsidian-glass/premium-refinement/`.
- Not done: internal pages, menus and dialogs opened, landscape, fullscreen, signed-in, device, performance measurement. See the coverage matrix in `modules/PLATFORM_SKIN.md`.

## 2026-12-07 — Inset glass mini player, collapsed state only (QF-SKIN-002)

- Captured with a temporary DEBUG probe (removed): YouTube Music sets `player-page-open` on `ytmusic-player-bar` while Now Playing is open.
- The mini player inset (12pt sides, 8pt above the bottom bar, 20pt corners, cyan-tinted border) now applies only to `ytmusic-player-bar:not([player-page-open])`.
- Simulator: collapsed mini player is an inset glass card with the cyan progress line; Now Playing renders fully. JS 97/97, full Swift suite 213/214 (1 skipped by design).

## 2026-12-07 — Single-row header for YouTube and YouTube Music (QF-OBSIDIAN-SKIN-003 phase 3)

- The provider's own top bar is the header. QuietFeed's account button and Close sit in an 88pt slot the bar keeps free at its end (`SiteBarSlot.trailingRow`, anchor trailing mode). The provider logo stays visible; QuietFeed's capsule, title, "Main", and status text are gone from these two platforms.
- The account panel holds the status and a new "Page Actions" row that shows the overflow panel in the same sheet. "Go Back" joins the page actions.
- Fallbacks: buttons float top trailing while loading; the capsule returns if the bar is missing.
- Simulator: both headers seen; account panel, Page Actions, and Close used. A first version chained two sheets and Page Actions did not open; fixed.
- Results: full Swift suite 213/214 (1 skipped by design), JS 96/96, build passes.
- Open: wordmarks beside the logos and the capsule during YouTube search (QF-SKIN-004).

## 2026-12-07 — Obsidian Glass skin, phases 4–6 partly (QF-OBSIDIAN-SKIN-003)

- Compared the target screenshots with the current build; captured YouTube and YouTube Music markup with the DEBUG tap logger (class names only).
- QuietFeed bottom navigation restored (`PlatformTabs`, `PlatformNavigationBar`): YouTube Home / Subscriptions / Library, YouTube Music Home / Explore / Library, active tab from the page path, glass surface with a cyan glow. YouTube's own bottom bar is hidden so there is one bar.
- YouTube skin v5: glass chips with a cyan selected state, cards inset 12pt with rounded bordered thumbnails, glass duration badges, camelCase button selectors. YouTube Music skin v4: glass chips, glass song rows, carousel arrows, artwork borders, cyan Now Playing progress.
- Tokens: `--qf-border` (cyan 0.22, 0.45 with Increase Contrast) and `--qf-glow`.
- Found on the simulator and fixed: inset cards overflowed on the right (inner widths now capped); insetting the mini player blanked Now Playing (reverted).
- Kept: YouTube's "Open App" pill, which is its signed-out account control.
- Results: full Swift suite 213/214 (1 skipped by design), JS 96/96, build passes.
- Not done: compact header (phase 3), mini player inset (QF-SKIN-002), internal pages, landscape, device.

## 2026-12-07 — Visual-only skin for YouTube and YouTube Music (QF-PLATFORM-SKIN-002)

- Direction: keep the original provider interfaces; change only the skin. Supersedes QF-FULL-SKIN-001, QF-NATIVE-EXPERIENCE-005, and QF-HEADER-008 where they hid or replaced provider controls.
- Restored: YouTube's bottom navigation (hidden by adapter v3), YouTube Music's search box (hidden by QF-HEADER-008). Removed: v3 card and player margins, QuietFeed's floating Home/Subscriptions/Library bar, and the native YouTube Music mini player and Now Playing sheet (the provider's own are used).
- Tokens: `ObsidianGlassPalette` now backs the SwiftUI colours and `ObsidianGlassWeb.tokenCSS`, injected once per document as `--qf-*`. Reduce Transparency and Increase Contrast variants.
- Skins: YouTube v4 (all pages except sign-in, account, consent) and YouTube Music v3 (all pages). They map provider theme variables and restyle header, navigation, chips, search, menus, sheets, dialogs, toasts, buttons, progress, and the provider mini player. No display, visibility, position, size, or spacing changes.
- Tests: full Swift suite 210/211 (1 skipped by design); JS 93/93 with a shared visual-only rule audit.
- Simulator (logged out): before and after screenshots; video and song played; provider mini player in its place. A first pass drew oversized outlines around YouTube Music chips; those rules were removed.
- Open: QF-SKIN-001 (components whose selectors did not match). No device or performance check.

## 2026-12-06 — Ad probe for Spotify and Instagram (DEBUG only)

- Request: remove ads in other apps too. Netflix, Disney+, HBO Max, Hulu, Paramount+, Peacock, and Prime Video are out of scope: their ads are inserted into DRM-protected streams, and removing them would be DRM and subscription bypass. Their existing banner hiding and Prime's Skip stay.
- `FilterEngine.js`: on Spotify and Instagram, DEBUG builds log each distinct request type with host label, ID-free path, API operation name, body kind, and ad-related key names. No URLs, query values, IDs, response values, or account data. Release builds do not wrap `fetch` or XHR.
- Tests: `ad-probe.test.js` (8 fixtures: Spotify ad endpoint, GraphQL GET and POST operation names, IDs replaced and service names kept, one line per request type, Instagram XHR GraphQL with sponsored keys, release builds silent, other platforms not probed). `npm test` 88/88; build passes; `RunSomeTests` 4/4.
- Simulator smoke (Spotify, logged out): 26 sanitized lines; no ad played. A signed-in run is needed to find the ad source.

## 2026-12-06 — YouTube ad schedule removal reaches get_watch (QF-024 follow-up)

- Simulator check of the first version: the `player` response had no ad keys (`removed=0`) and ads still played. A DEBUG diagnostic (endpoint names and ad key names only) showed mobile YouTube delivers the ad schedule in `get_watch`.
- `FilterEngine.js`: the player hooks now cover `get_watch` as well as `player`, a list-shaped response, and `XMLHttpRequest` as well as `fetch`. Endpoints that only begin with `player` are not matched.
- Simulator result (logged out, iPhone 18 Pro): `endpoint=get_watch`, then `adKeys=playerAds+adPlacements+adSlots+adBreakHeartbeatParams removed=3`; no `ad=yes` followed; the video played. Screenshot `docs/artifacts/screenshots/ad-handling/youtube-get-watch-no-ad.png`.
- Tests: `npm test` 80/80 (XHR via a local server, `get_watch` list, `player_heartbeat` not matched). Build passes; `RunSomeTests` 5/5.
- `AI_CONTEXT.md`: the constraint now records the owner's decision for YouTube and YouTube Music ad removal. DRM and auth bypass remain prohibited.
- Not verified: device, signed-in session, YouTube Music, and a longer session.

## 2026-12-06 — YouTube ad schedule removal (QF-024 follow-up)

- User report: ads still showing. Request: remove them.
- `FilterEngine.js`: while the YouTube or YouTube Music ad rule is on, the engine deletes `adPlacements`, `playerAds`, and `adSlots` from the player response (the `ytInitialPlayerResponse` global and `fetch` responses from `/youtubei/v1/player`). `JSON.parse` is not replaced; other requests pass through. Hiding, Skip Ad, and fast-forward stay as fallbacks.
- `rules.json`: `ad_response_keys` on both rules; rule text updated. `RuleSet.swift`: `FilterRule.adResponseKeys`.
- Tests: `ad-response-prune.test.js` (5 fixtures: first response, fetched and nested response, other requests untouched, switch off, switch turned off at runtime). Swift `youTubeAdFieldsReachTheEngine` checks the fields survive encoding to the engine.
- Results: `npm test` 77/77; build passes; `RunSomeTests` 6/6.
- Not verified live. `XMLHttpRequest` responses are not covered. YouTube may respond with an ad-blocker warning.
- Policy: `AI_CONTEXT.md` still says "no DRM/ad/auth bypass". The owner asked for ad removal; that line needs the owner's update.

## 2026-12-06 — Ad hiding uses the engine's ad detection (QF-024 follow-up)

- The earlier hiding keyed on `#movie_player.ad-showing`, which was never confirmed on a page. The engine now sets `data-stillfeed-ad` on `<html>` while its own ad detection (`ad_selectors`, confirmed `ad=yes` in the simulator log) sees an ad, and the hiding CSS applies only under that marker.
- Ad detection uses layout, not visibility. Hiding with `visibility:hidden` had been switching detection off and on during an ad.
- Simulator: the engine logged ads, fast-forwards, Skip Ad clicks, and ad end. No ad frame was captured, so the hidden state is not visually confirmed.
- Results: `npm test` 72/72; build passes; `RunSomeTests` 4/4.

## 2026-12-06 — YouTube and YouTube Music ads hidden while they play (QF-024 follow-up)

- User request: "don't show ad at all". Chosen option: cosmetic hiding only, no change to playback.
- `rules.json`: skip-button rules gain `ad_hide_selectors` (the ad video and ad overlay, each under `#movie_player.ad-showing`).
- `RuleSet.swift`: `FilterRule.adHideSelectors` (optional, decoded from `ad_hide_selectors`).
- `FilterEngine.js`: `writeStyle` emits `visibility:hidden!important` for these selectors. Never `display:none`, so layout and playback are not changed.
- Tests: JS `filter-engine.test.js` checks the video and overlay are hidden during an ad, and visible again after it ends. Results: `npm test` 72/72; build passes; `RunSomeTests` 6/6.
- Not verified live. The `ad-showing` class is assumed from the existing rule.
- Policy: `AI_CONTEXT.md` says "no DRM/ad/auth bypass". This change is a cosmetic ad hide and needs owner review against that line and the provider terms.

## 2026-12-06 — YouTube fast-forward fallback for unskippable ads (QF-024 follow-up)

- User report: unskippable YouTube and YouTube Music ads played through after the skip-button change.
- Decision: press Skip Ad when it is visible. If no Skip Ad control is visible, fast-forward the ad (seek to end, 16x, mute) and restore the media when the ad ends.
- `FilterEngine.js`: the media fast-forward moved into `fastForwardAdMedia`, shared with the generic path. Button mode calls it only with no visible skip control, and `restoreMedia` runs when the ad ends. Spotify and Prime Video are unchanged.
- `rules.json`: YouTube and YouTube Music rule text now describes the fallback.
- Tests: the YouTube fixture asserts fast-forward and restore; the restore test uses a child-list change, the path YouTube's player produces.
- Results: `npm test` 71/71; build passes; `RunSomeTests` 4/4 (bundled rules, skip-button rule validation, navigation guard).
- Not verified live. Restore can take up to about two seconds on a page with no DOM change.

## 2026-12-06 — YouTube and YouTube Music use skip-button mode (QF-024, decision "a")

- `rules.json`: the YouTube and YouTube Music skip rules are now `skip_ad_button`. They press only the visible, enabled Skip Ad control (`.ytp-ad-skip-button` family) while `#movie_player.ad-showing`, `.ytp-ad-player-overlay`, `.ytp-ad-text`, or `.ytp-ad-simple-ad-badge` is present. The user's `skip_ads` switch is unchanged.
- Seek to the end, 16x speed, and mute no longer run on these two providers. Spotify keeps the generic path: it has no verified structural ad indicator (QF-019).
- `FilterEngine.js`: button mode runs only on pages with a video or audio element, so feed pages are not scanned for ads.
- Tests: the YouTube fixtures now assert that the Skip Ad control is pressed and the media is untouched; the switch on/off test checks the button only. `rules.test.js` accepts `skip_ad_button`.
- Results: `npm test` 71/71; build passes; `RunSomeTests` 6/6 (bundled rules, skip-button rule validation, navigation guard, bundled-rules benchmark).
- Not verified: a live YouTube or YouTube Music ad. The selectors are unobserved on a live page.

## 2026-12-06 — Overflow panel: remaining items checked on the simulator (QF-HEADER-009 follow-up)

- Browser Sessions: opens the session list (YouTube Music, YouTube, Paramount+, Hulu, Spotify) in Obsidian Glass. Screenshot browser-sessions-sheet.png.
- Report an Issue: opens the Platform Health sheet (connection, filters, recent events, and a privacy-safe summary). It does not send a report. The label overstates what it does; a decision is needed (rename, or add a share of the sanitized summary). Screenshot report-issue-sheet.png.
- Share Page: opens the system share sheet. Screenshot share-page-result.png.
- Fullscreen hiding of the platform bars: still not checked (needs a playing video).
- No code change.

## 2026-12-06 — Provider Settings sections checked for playback, quality, and account routes (QF-HEADER-012, audit)

- Checked on the simulator by hand (signed out, YouTube Music): the ⋮ menu and its Settings sheet. Titles recorded only.
- General: one toggle (Restricted Mode). No playback or quality setting.
- Downloads: one destructive action (Clear downloads). Not exposed in QuietFeed.
- Privacy & data: clear and pause history controls. No account link.
- Language & location: already offered (QF-HEADER-011).
- Conclusion: no verified native route for playback settings, audio and video quality, or Manage Account on the signed-out page. Open App needs a device check. The provider ⋮ icon stays.
- Not checked: signed-in views, where account and quality settings are more likely to appear (needs QF-AUTH-001 or a device session).
- No code change.

## 2026-12-06 — Language and Region through the provider's Settings (QF-HEADER-011, partial)

- The bridge now also opens one row of the provider's Settings sheet: `openProviderSettingsRow(labelled:)`, with a fixed list ("Language & location", "General"). It clicks the ⋮ button, then Settings, then the row. It reads no link target and logs nothing.
- The first attempt clicked the row inside the popup container only, and the sheet was not there. The search now covers the whole page for the exact label.
- Overflow panel: "Language and Region" is offered for YouTube Music only. Five `PlatformOverflowRulesTests` pass.
- Simulator (YouTube Music, signed out): Language and Region opens the Language & location page. Screenshot language-region-route.png.
- Still hidden: playback and quality (no route found yet), Manage Account, and Open App (the official app; no verified hand-off). The provider ⋮ icon stays.

## 2026-12-06 — Provider Settings through the provider's ⋮ menu (QF-HEADER-010, partial)

- Probe (structure only, removed before commit): the provider's ⋮ button is `ytmusic-nav-bar #menu-button`; its items are `a[role=link]` in `ytmusic-popup-container`, labelled by `yt-formatted-string#label`.
- Click bridge `WebModel.clickProviderMenuItem(labelled:)`: clicks the ⋮ button, then the item whose label matches a fixed list (only "Settings"). It reads no link target and logs nothing.
- Overflow panel: "Provider Settings" is offered for YouTube Music only (`PlatformOverflowRules.isOffered`). Four `PlatformOverflowRulesTests` pass.
- Simulator (YouTube Music, signed out): Provider Settings opens the provider's Settings sheet (General, Downloads, Privacy & data, Language & location, About). Screenshot provider-settings-route.png.
- Not native yet: language and region as its own item, playback and quality, Manage Account, Open App. The provider ⋮ icon stays.

## 2026-12-06 — Provider ⋮ menu mapped (QF-HEADER-010, partial)

- Opened YouTube Music's own ⋮ menu on the signed-out page. It lists Open App, Get Music Premium, Settings, Terms & privacy policy, Help, and Send feedback. Screenshot: provider-overflow-menu-probe.png.
- Mapping: Settings → provider settings; Open App → open in official app; Send feedback and Help → the provider side of report an issue. None is native yet.
- No code change. The provider ⋮ icon stays, as approved.
- Simulator note: a tap on the captured hit point opened the provider menu; the hierarchy also reported QuietFeed's Home tree underneath. The screenshot shows the YouTube Music page with the menu open.

## 2026-12-06 — Native overflow panel for platform actions (QF-HEADER-009)

- The page-actions button now opens one Obsidian Glass panel instead of the system menu. It has two sections: QuietFeed (Switch Account, QuietFeed Filters, pause and reload filters, Shrink to Mini Player, Picture in Picture, Save to QuietFeed, Browser Sessions, Report an Issue, Close) and the provider's page (Search, Refresh Page, Go Forward, Share Page, Copy Page URL, Open in Safari).
- Not offered, because no route is verified: Manage Account, provider settings, playback settings, audio and video quality, language and region, and Open in Official App. The panel's footer says provider settings stay in the page's own ⋮ menu.
- The provider's ⋮ icon on YouTube Music is kept. It is removed only after equivalent native actions are verified, and it returns automatically if a native action is missing.
- Rules live in `PlatformOverflowRules` (pure, tested: 3 tests, plus the 1 existing shrink-rule test).
- Simulator (YouTube Music, signed out): the panel opens; the QuietFeed section and the page section render with glass rows; Refresh Page runs and the panel dismisses. Screenshots: overflow-panel-youtube-music.png, overflow-panel-youtube-music-provider.png, overflow-refresh-after.png (in platform-header/).
- Not checked: Report an Issue, Browser Sessions, and Share on the simulator; the Share sheet and the diagnostics sheet were not opened.

## 2026-12-06 — Navigation and layout checks completed in part (QF-NATIVE-005I.1)

- Landscape (YouTube, simulator): capsule, feed, and the three bottom tabs fit; nothing overlaps. The feed has black margins on both sides, which were observed but not investigated. Screenshot 005i1-youtube-landscape.png.
- Music mini player above the bottom bar: verified earlier in the 005G portrait check (screenshot 005g-now-playing-sheet.png and the mini player in the same session). Not repeated.
- Fullscreen video hiding the platform bars: NOT checked. It needs a playing video and the provider's fullscreen control on the simulator.
- Simulator note: the device session boots the simulator, which can time out an `openurl` immediately afterward. A RunProject before the URL open cleared it.

## 2026-12-06 — Validation pass (QF-NATIVE-005J, functional only)

- Full Swift suite: 201 tests, 200 passed, 1 skipped by design (the appearance probe). JavaScript fixtures: 70 of 70.
- Not run: performance and memory measurements (Instruments is BLOCKED on this machine; a device profile is needed). Scrolling-regression and playback-hang checks need a physical device. No performance claim is made.
- Simulator checks from earlier 005 sub-tasks are recorded in their own entries, not repeated here.

## 2026-12-06 — YouTube Music home: duplicate provider search hidden (QF-HEADER-008, partial)

- Probe (counts and positions only, removed before commit) of the signed-out nav bar: guide button (x16, 40pt), search box (x207, 52pt), right content with the sign-in link (x267) and the overflow menu.
- Adapter v2: hides only `ytmusic-nav-bar ytmusic-search-box` on the home page. QuietFeed's own search runs the same verified YouTube Music route from the page-actions menu.
- Kept on purpose: the guide button (it holds destinations beyond QuietFeed's three tabs), the sign-in link (sign-in depends on it), and the overflow menu (it is the provider's own settings, not a QuietFeed control).
- JS suite 70 of 70 (new test checks the hide rule and that guide, sign-in, and player controls are never hidden). Build passes.
- Simulator (signed out): provider search gone; guide, Sign in, and overflow visible; content starts below the capsule. Screenshot ytm-header-search-hidden.png.

## 2026-12-06 — Delete confirmations show Cancel (QF-HEADER-005 follow-up)

- "Delete weekly insight data?" and "Delete everything QuietFeed has stored on this device?" are now alerts, the same change made for the account and sign-out confirmations. Alerts always show Cancel.
- Build passes. Not checked on the simulator: the Settings route to these confirmations was not reached in this pass, so the visual result is not recorded.

## 2026-12-06 — Ad handling: skip-button mode, sanitized diagnostics, and audit (QF-023, QF-024)

- Audit of all 11 platforms: four have ad rules (YouTube, YouTube Music, Spotify, Prime Video); seven have none. YouTube, YouTube Music, and Spotify seek to the end and mute ads; YouTube also sets 16x speed. Compliance decision recorded as QF-024.
- New `skip_ad_button` action (Option A): clicks only a visible, enabled control named by the rule's `selectors`, while a visible control named by `ad_selectors` is present. Never seeks, changes speed, or mutes. Validation requires both selector lists.
- Diagnostics: the DEBUG-only Spotify dump (which logged link URLs and media sources) is removed. `[QF-AD]` lines now carry only short codes, for every platform, and are off in release builds.
- No provider rule shipped for the seven additional platforms: their ad markup has not been captured.
- Tests: JS 69 of 69 (11 new skip-button fixtures). Swift: `SkipAdButtonRuleTests` 2 of 2; `NavigationGuardTests` in the same run (21 total). Build passes.
- Docs: `docs/modules/AD_HANDLING.md` (new), `PLATFORM_CAPABILITIES.md`, `KNOWN_ISSUES.md`.
- Not verified: live provider sessions, signed-in ads, physical device.

## 2026-12-06 — Navigation and adaptive layout, partial audit (QF-NATIVE-005I)

- Tabs: the platform bar had four tabs. Removed Sessions so it has three contextual tabs, as in the reference (YouTube: Home, Subscriptions, Library; YouTube Music: Home, Explore, Library). Browser Sessions stays in the page actions menu, so no route is lost. Simulator: three tabs shown.
- Capsule at the largest accessibility text size: defect confirmed. The title was clipped, the status was cut off, and the icons spilled past the bar. The capsule's Dynamic Type is now capped at the first accessibility size. Simulator: "YouTube", the status, avatar, and controls fit inside the bar. Larger text still reaches the page and the native sheets.
- Bottom bar at the largest size: icons only, labels hidden, fits.
- Not checked in this pass: landscape layout, immersive and fullscreen hiding of the bar, and the music mini player's position above the bar (on YouTube Music). Recorded as open checks.
- Build passes. Screenshots: 005i-youtube-three-tabs.png, 005i-youtube-tabs-accessibility-xxxl.png (before the cap), 005i-capsule-xxxl-capped.png (after).

## 2026-12-06 — Library Music section from stored counts (QF-NATIVE-005H.1)

- New "Music" section in the library. Rows: Recently Played (YouTube Music history records), Watch Later (YouTube Music items), and Imported Audio (offline audio tracks). A row appears only when its count is above zero. Counts come from QuietFeed's stores only; no provider lists.
- Pure helper `MusicLibraryCounts` (counts by platform; zero rows dropped; fixed order). Swift tests: 2 of 2 pass. Build passes.
- Simulator: the library shows no Music section, which is correct: the only platform with library items is YouTube (28), and no YouTube Music record exists. The populated state was NOT verified on the simulator. The YouTube Music track played earlier did not create a history record.
- Not done: row navigation. Recently Played and Watch Later are already browsable in the library's existing sections; Imported Audio is reached from Settings. Rows show counts only.
- Screenshot of the empty state: Verify Music Library capture is in the session log only; the library screenshot was not saved.

## 2026-12-06 — Music queue, lyrics, and library audit (QF-NATIVE-005H, audit only)

- Queue (current song, upcoming, reorder, remove, shuffle, repeat): no native source exists in QuietFeed. The provider's player keeps them. Not built.
- Lyrics (timed or untimed, text size, Playing and Lyrics selector): no native source exists. The provider's Lyrics tab stays on its own player. Not built; no provider text was scraped.
- Library, with a real source: recently played history (PlaybackHistoryItem), saved collections, Watch Later, and imported offline audio (OfflineAudioLibrary, currently reached only from Settings). Counts come from these stores.
- Library, provider data with no verified route: Liked Music, playlists, albums, artists, and podcasts. Left out.
- No code change. Build unchanged.

## 2026-12-06 — Album in YouTube Music Now Playing (QF-NATIVE-005G.1)

- The page's Media Session album is shown under the artist in Now Playing. It is trimmed and limited to 180 characters, and it is never shown on other sites.
- Kept transient: album travels to the progress handler as its own argument and into `NowPlayingInfo`. `MediaMetadata` and the saved history record are unchanged.
- The page sends metadata only when it changes, so the last reported album is held until a new one arrives. It is cleared on each new navigation.
- Tests: JS fixtures for the trimmed album, the missing-album case, and other sites (JS suite 58 of 58). Swift: album parsing and the model default (YouTubeMusicNowPlayingTests 7 of 7).
- Simulator: "Tallulah" shows under "Feeder" in Now Playing. Screenshot 005g1-album-in-now-playing.png. A track without an album was not checked on the simulator; it is covered by the tests.
- Build passes.

## 2026-12-06 — YouTube Music player audit (QF-NATIVE-005G, partial)

- Audit (code and simulator, with a track playing): Mini player: artwork, title, artist, play or pause, next, previous when the page has one, and a thin cyan progress line with elapsed and total time. It sits above bottom navigation. Now Playing sheet: 280pt artwork, title, artist, progress with times, and previous, play or pause, and next. Both work on the simulator (screenshot 005g-now-playing-sheet.png).
- Not built natively: album (the media session has it, but the value travels through persisted `MediaMetadata`, so it needs its own transient path); shuffle, repeat, favorite, more, queue, audio route. Shuffle, repeat, Lyrics, and Up next are on YouTube Music's own full player, which is still shown when a track is opened, so they remain available as provider controls. Nothing was invented.
- Artwork-derived background: not added. The sheet's existing flat panel was a deliberate choice for cheap rendering.
- No code change. Build unchanged.

## 2026-12-06 — YouTube Music Home audit (QF-NATIVE-005F, audit only)

- Probe (counts and sizes only, removed before commit), signed out: 1 chip cloud with 11 chips; 3 carousel shelves; 1 two-row item; 40 responsive list rows; 1 section list; 1 nav bar; 43 image-shadow wrappers; 0 carousel headers.
- The v1 adapter already targets the confirmed elements (chips, carousel shelves, two-row items). No new rule was added, because `yt-img-shadow` holds both circular artist avatars and square album art, and counts can't tell them apart. Section headers have no verified class.
- Screenshot 005f-youtube-music-home-audit.png (signed out): chips and list-style song shelves. The reference's carousel cards (Listen Again, Recently Played) don't appear on this signed-out home. Sign-in visible.
- The provider's own menu, search, and Sign in row show under the capsule (QF-HEADER-008). Not changed here.
- Not built: artist and community-playlist sections, favorites, and podcasts. They need a signed-in view or verified classes.
- No code change; build unchanged.

## 2026-12-06 — YouTube search and library audit (QF-NATIVE-005E, partial)

- Audit. Search: the only verified route is the typed query (`m.youtube.com/results?search_query=`). Categories (All, Videos, Channels, Playlists) and suggestions have no route in code. Result thumbnails, durations, and channel details exist only on the provider's own results page, so QuietFeed can't draw them natively without provider data. Recent searches already exist, with Clear.
- Library: counts already come from QuietFeed's stored data (Continue Watching, Watch Later, Favorites, History, collections, platforms). Liked Videos, Playlists, History, and Your Videos are provider data; their routes are not verified, and they can only be checked while signed in. Left out.
- Change: the recent-searches list now has a "Recent searches" header (native section style). Simulator (YouTube): the label shows above lofi music and quiet feed, with Clear. Screenshot: 005e-search-recent.png. Build passes.
- Follow-ups (not built): verify YouTube's category filter parameters from its results page chips; verify provider library routes on a signed-in device; any suggestions need a verified source.

## 2026-12-06 — Video player audit and mini player controls (QF-NATIVE-005D, partial)

- Audit, YouTube video (provider page vs QuietFeed). Native in QuietFeed: Shrink to mini player and Back in the toolbar, Search, Share, Save to QuietFeed, Reload, Picture in Picture (when the capability is available), Close. Mini player: video only, rounded corners, glass edge, drag and corner snapping (existing), tap to show controls, Expand and Close, VoiceOver Expand and Close actions. Provider page: play or pause, seek, fullscreen, captions, speed, audio, info, subscribe, like and dislike, comments. Absent natively: forward and back seek buttons, speed, captions, and audio route. These stay in the provider's own player; none were invented.
- Mini player controls: tapping the video shows play or pause, Expand, and Close for about 3 seconds. Previously a tap expanded directly. Expand remains one tap away and on the VoiceOver Expand action. This is a trade-off between the two requirements (tap to expand, temporary controls).
- Simulator (YouTube, watch page of a playing video): Shrink from the page actions menu produced a video-only mini player; tapping it showed the three controls; Expand returned to the watch page ("Opening YouTube"). Screenshots: 005d-mini-controls.png, 005d-after-expand.png.
- Timing note: the controls hide after 3 seconds. The simulator needs the reveal tap and the Expand tap in one command to hit Expand reliably.
- Build passes. JS suite unchanged (55 of 55).
- Not verified: drag and corner snapping after this change; Picture in Picture outside QuietFeed (a device check); Close from the new visible control.

## 2026-12-06 — YouTube Home feed spacing (QF-NATIVE-005C, partial)

- Measured on the logged-out simulator (m.youtube.com, Home): 4 feed cards, 14 chips, 1 section wrapper, 13 thumbnails. The existing adapter selectors match these. The probe logged only counts and sizes; it was removed.
- Adapter v3: feed card gap reduced from 18pt to 14pt; section wrapper gap set to 4pt. Fixture test updated (JS suite 55 of 55 pass).
- Build passes.
- Not verified: the visual size of the spacing change. The before and after captures show different videos, so the gap is not compared like-for-like. Chips were not changed. Screenshot: 005c-youtube-home-after.png (before: 005a-youtube-toolbar.png).
- Not done: duration badges, channel avatars as native views, native context menus, and Save to QuietFeed on cards. Those are separate work.

## 2026-12-06 — Account screen: active profile, actions, and Cancel on account confirmations (QF-NATIVE-005B, partial)

- The Accounts screen opens with an "Active profile" card: the QuietFeed account label, "QuietFeed account", and the observed sign-in state (for example "Status unknown"). It is not the provider's name or email.
- New "Actions" card: Sign In or Re-authenticate only when the observed state calls for it (the rule is `AccountScreenRules.offersSignIn`, tested); Open in Safari; and, for YouTube, Sign Out…, which runs the existing local-removal confirmation.
- Simulator: the card, actions, and YouTube account list render; Sign Out… shows its confirmation with Cancel; Cancel leaves the account in place.
- Confirmation fix: removing an account and switching accounts used confirmation dialogs, which hid Cancel when shown from this sheet (the same defect as sign-out). Both are now alerts. Verified for removal; the switch alert uses the same change and was not separately captured.
- Not built: Manage Account, Your Channel or Profile, and Open in Official App. No verified provider URL exists for them, and Open in Safari does not hand off to the YouTube app, so it is labeled as Safari. The account switcher is the existing list with Switch buttons; no new switcher screen was added.
- Build passes. 4 Swift tests pass (AccountScreenRulesTests, PlatformAccountSummaryTests).
- Screenshots: 005b-account-screen.png, 005b-sign-out-confirmation.png, 005b-sign-out-alert-cancel.png.

## 2026-12-06 — Remove the QuietFeed brand row from platform screens (QF-NATIVE-005A)

- Removed the QuietFeed brand row above the platform toolbar. QuietFeed branding stays on Home.
- Platform switching moved into the title menu ("Switch Platform"), so the platform list is still reachable.
- The toolbar shows the observed sign-in state under the platform title: "Signed in", "Signed out", "Sign-in needed", or "Status unknown". This is the provider status check only; saved account names are not shown there.
- Simulator (YouTube): one toolbar, no QuietFeed row, content starts directly below. Title menu opens the platform list (11 platforms, YouTube checked). Screenshots under `native-media-v2/`.
- 10 Swift tests pass (ProviderAuthStatusTests, PlatformHeaderMenuRulesTests, PlatformSwitcherTests). Build passes.
- Not done: 005B through 005J (registered in ROADMAP phase 28).

## 2026-12-06 — Shrink hidden on YouTube Music (QF-HEADER-007, QF-022 resolved)

- The page actions menu no longer offers "Shrink to mini player" on YouTube Music, because it always failed there (audio has no video element). YouTube and other platforms keep it. The rule is `PlatformHeaderMenuRules.offersShrinkToMiniPlayer`.
- The hide option was chosen by default, since the decision was not answered. It is a one-line change to revert if route is preferred.
- Build passes. Test: `PlatformHeaderMenuRulesTests` passes.
- Simulator: YouTube Music menu lists Search and Reload but not Shrink; YouTube still lists Shrink. Screenshot: ytm-page-actions-no-shrink.png.

## 2026-12-06 — Header checks: Shrink and expanded Now Playing (QF-HEADER-006)

- Shrink to mini player from the page actions menu: with nothing playing, it shows "Mini-player unavailable" and the page stays open. With a track playing, it still shows that message, because YouTube Music plays audio and the video mini player needs a video element. Recorded as QF-022.
- QuietFeed's expanded Now Playing (opened by tapping the music mini player's track): artwork, title, artist, progress (1:08 of 4:56), and transport controls are shown.
- Screenshots: shrink-from-menu.png (nothing playing), shrink-playing-from-menu.png (playing), now-playing-expanded.png.
- No code change.

## 2026-12-06 — Sign Out confirmation shows Cancel (QF-HEADER-005)

- The sign-out confirmation on the Accounts screen is now an alert. The previous confirmation dialog showed only "Sign out" when presented from that sheet, with no Cancel.
- Simulator (YouTube Music): the alert shows the message and both Cancel and Sign out. Cancel dismissed it; the Accounts screen stayed open. Sign out itself was not run. Screenshot: sign-out-alert-cancel.png.
- Build passes.

## 2026-12-06 — Header capsule: Search and Shrink moved into the page actions menu

- Removed the standalone Search and Shrink-to-mini-player buttons from the capsule. Both are now in the page actions menu, so the platform name has room.
- Simulator (YouTube Music, 402pt): "YouTube Music" fits in full in the capsule. Page actions lists "Search YouTube Music" and "Shrink to mini player". Search from the menu opens the inline bar.
- Build passes. Screenshots: capsule-menu-move.png, page-actions-menu.png, search-from-menu.png (the last is mid-transition).
- Not checked: Shrink from the menu on the simulator.

## 2026-12-06 — QF-HEADER-005 checks and title fit (partial)

- Sign Out path, simulator (YouTube Music): the account panel's Sign Out… opens Accounts, and its "Sign out of YouTube Music" button shows a confirmation: "This closes YouTube Music and deletes its cookies and website data from QuietFeed. Your YouTube Music account itself isn't touched." Dismissed by tapping outside; nothing was signed out.
- Finding: the confirmation shows only a destructive "Sign out" button, with no visible Cancel. Tapping outside is the only way out. Not changed here.
- Title fit: the capsule's title now falls back to a version without the brand icon and shrinks to 75% before truncating. At 402pt width, "YouTube Music" still truncates to "YouTube…", because five 44pt controls plus Back take most of the capsule. Fixing that needs moving controls out of the capsule, a design decision.
- Build passes. Screenshots: ytm-title-fit.png, sign-out-confirmation.png.
- QF-AUTH-001 (signed-in marker) is blocked: it needs a signed-in session on the user's device.

## 2026-12-06 — Read-only provider sign-in status (`QF-NATIVE-HEADER-003`, partial)

- Added `ProviderAuthStatus` (signedIn, signedOut, authenticationRequired, unknown) and `ProviderAuthProbe`. The probe is a single read-only script per platform. It counts narrow structural elements, returns only counts, and runs only in the top frame of the provider's host. It never reads text, attributes, values, cookies, or storage.
- One check runs after each main-frame load, with one 3-second delay for the page to draw. No polling. A result that arrives after another navigation is discarded. Every navigation starts as `unknown`, so account and session switches reset the status.
- Conflicting or zero matches resolve to `unknown`. A saved QuietFeed account never implies signed in.
- YouTube Music: one signed-out indicator, verified on the logged-out simulator page (`AUTH-STATUS youtube_music signedOut`). YouTube (m.youtube.com): no reliable indicator found on the logged-out page, so it stays unknown.
- Signed-in indicators are empty on every platform. No signed-in page has been observed, so none is trusted yet.
- Header: avatar status dot (green signed in, red authentication required, grey otherwise). The account panel shows the status and a Sign In or Re-authenticate row, which opens the provider's home page in the same session.
- Account panel labels the QuietFeed label as a QuietFeed account, so it is not mistaken for the provider's identity.
- 11 Swift tests pass (ProviderAuthStatusTests, PlatformAccountSummaryTests, PlatformSwitcherTests). Simulator: signed-out panel and Sign In navigation verified.
- Not verified: the signed-in side on any platform, and the sign-out path. The signed-out result on YouTube Music is not yet checked against a signed-in account, so a signed-in user could see "Signed out" until a signed-in marker is verified on device.

## 2026-12-06 — Inline platform search bar and header checks (`QF-NATIVE-HEADER-003`, partial)

- Replaced the platform search sheet with a glass bar beneath the header: a field with the platform-aware placeholder, a clear button, Cancel, and recent searches. Submit uses the existing `PlatformSearchRoute`, records history, and opens the result in the current session. The header's search control toggles the bar, with a light selection haptic.
- Simulator (YouTube): bar opened; "lofi music" submitted and its results loaded. Landscape header checked with no overlap.
- Tokens: the existing Obsidian Glass values match the spec except `success` (#30D158), which is not added until signed-in state exists to use it.
- 5 Swift tests passed (PlatformSwitcherTests, PlatformAccountSummaryTests).
- Not built: signed-in state, name, masked email, Manage Account, Profile, Re-authenticate, Open in Official App, provider duplicate-chrome removal, scroll hiding, local-library and suggestion results in search, and the signed-out and expanded-collapsed screenshots.

## 2026-12-06 — Glass account panel for the platform header (`QF-NATIVE-HEADER-004`, partial)

- Restyled the header's account panel to the Obsidian Glass reference: "Account" title, "Platform · QuietFeed", a local account card with "Account status unknown", rows with subtitles (Switch Account, Open in Safari, Sign Out…), and Cancel.
- No provider data is shown. Name, masked email, and signed-in state need a verified provider signal, which QuietFeed does not have, so they are not shown.
- Sign Out… still opens the account screen, where the existing confirmation runs.
- Build passes. Simulator (YouTube): panel verified at default size. Screenshot: `artifacts/screenshots/obsidian-glass/platform-header/account-panel-glass.png`.
- Not built: Manage Account, Open Profile, Re-authenticate (no verified provider URLs). The provider's own top chrome is not changed.

## 2026-12-06 — Platform brand row and platform switcher (`QF-HEADER-004`)

- Added a brand row above the platform capsule: the existing BrandMark asset, "QuietFeed", and an "N Platforms" control that opens the registered platforms. The row is hidden in immersive mode.
- Choosing a platform hands it to `intentRouter.pendingPlatformID`, so RootView applies the Focus block and the existing open path.
- At accessibility text sizes the count becomes an icon with the full label for VoiceOver, so "QuietFeed" stays unclipped.
- Simulator: row and switcher verified at default size; row verified at accessibility XXXL. Screenshots in `artifacts/screenshots/obsidian-glass/platform-header/`. Selecting a platform from the switcher was not exercised on the simulator.
- Existing issue seen at XXXL, not changed here: the capsule's icons grow past the bar.

## 2026-12-05 — Streaming provider logged-out checks (`QF-010`)

- Opened all seven streaming providers in the simulator, logged out. Netflix, Prime Video, Disney+, Paramount+, and Peacock load without a login wall.
- HBO Max shows a legal-terms dialog that requires "Agree". QuietFeed does not accept it automatically; this is intended.
- Hulu shows a bundle promotion modal that the shipped rules don't match. Logged as QF-020.
- No code change.

## 2026-12-05 — Instagram logged-out check (`QF-IG-001`)

- Simulator check: the logged-out landing page loads. Its "Open Instagram" and "Log in or sign up" controls are visible.
- The feed, Reels, Explore, and suggested-post rules cannot be exercised without signing in, so they are unverified. No code change.

## 2026-12-06 — YouTube Music mini player shows on the simulator (`QF-021`)

- The probe showed the metadata reached the app with valid URLs; the page's document title stays "YouTube Music" while a track plays, so the track title was rejected as the platform name.
- On music.youtube.com only, the playback script now takes title, artist, and largest artwork from the page's Media Session, falling back to the page metadata.
- Previous and next now use the track-skip symbols.
- 54 JS tests pass (3 new); 8 Swift tests pass; simulator shows the mini player above the capsule.

## 2026-12-06 — Header account avatar and native account panel, partial (`QF-NATIVE-HEADER-003`)

- Added a 30pt account avatar to the expanded platform header. It opens a native account panel (popover, a bottom sheet on iPhone) on the Obsidian panel background.
- The panel shows the local label, the platform, and "Account status unknown"; it never claims a signed-in state. Actions: Switch Account, Open in Safari, Sign Out (confirmed in the existing account screen).
- Added header-spec tokens to `ObsidianGlass`. 8 focused tests pass; build passes; simulator check on YouTube.
- Not built: QuietFeed wordmark, platform switcher, signed-in status, profile and re-authenticate, expanding search, header hiding on scroll, haptics, landscape, and removing website header elements.

## 2026-12-05 — YouTube Music mini player and Now Playing, partial (`QF-NATIVE-UI-001D`)

- Added ephemeral `NowPlayingInfo` in `PlayerSession`, a mini player above the bottom capsule (artwork, title, artist, previous where the page defines it, play or pause, next, cyan progress), and an expanded Now Playing sheet. Controls reuse the page's track actions.
- 5 focused tests pass; build passes.
- Not working on the simulator yet: track metadata reaches the progress path but maps to nil (QF-021), so the bar does not appear. Probe runs were interrupted by device channel disconnects.

## 2026-12-05 — Reference-match pass: platform bottom navigation (`QF-NATIVE-UI-001`)

- Added a floating glass bottom capsule for YouTube (Home, Subscriptions, Library, Sessions) and YouTube Music (Home, Explore, Library, Sessions), placed as a safe-area inset so the page's own controls stay visible.
- YouTube adapter v2 hides the site's bottom bar to avoid a duplicate, and adds thin glass borders to chips.
- Build passes; 51 JS tests pass. Simulator screenshots saved. Mini player and header title truncation remain open.

## 2026-12-05 — YouTube Music home styling adapter v1 (`QF-NATIVE-UI-001C`)

- A temporary probe measured the YouTube Music home page: 20 two-row cards with 0px artwork radius, 11 chips, 5 carousel shelves, and the player bar.
- Added a versioned, home-only adapter that rounds card and artwork corners, pill-shapes the chips, tightens shelf spacing, and sets a deep background. It never changes `object-fit` or the mini player.
- The top of the page looks essentially unchanged; the rounding is visible in the carousels.
- 51 JS tests pass (5 new). Playback and search are not verified on the page.

## 2026-12-05 — YouTube watch-page player styling (`QF-NATIVE-UI-001B2`)

- A temporary probe measured the watch page: the rounded container is `#player-container-id` (full width, 402x226 on the simulator); the video is 16:9 with YouTube's own `object-fit: cover`.
- The player rule now targets only `#player-container-id`, with 12pt side margins and rounded corners. It never changes `object-fit`, so the aspect ratio is preserved.
- The earlier `#player-container` alias matched nothing on watch pages and was removed.
- 46 JS tests pass (1 new). Playback controls on the adapted page are not verified.

## 2026-12-05 — YouTube feed styling adapter v1 (`QF-NATIVE-UI-001B`, partial)

- Added a versioned, YouTube-only styling adapter that styles feed, results, and watch pages on `m.`/`www.youtube.com`. It excludes sign-in, account, consent, and other hosts.
- The first version had no visible effect on the feed: the selectors matched, but full-bleed cards hid the rounding. Added 12pt side margins; feed cards now show rounded corners.
- Watch-page player styling has no visible effect yet and remains unverified.
- 45 JS tests (5 new) and 7 Swift tests pass. Before/after screenshots saved under `artifacts/screenshots/obsidian-glass/native-platforms/`.

## 2026-12-05 — Native platform header search (`QF-NATIVE-UI-001A`)

- Added a search control to the expanded platform header. It appears only where a verified search route exists.
- Added `PlatformSearchSheet`: a glass search field, this platform's recent searches, and clear. It runs through `PlatformSearchRoute` and the current session, and records history.
- Build passes; 12 focused search and capability tests pass; manual simulator check on YouTube.
- Reference images were not attached to the request, so fidelity to them is unverified.

## 2026-12-05 — Spotify ad log check (`QF-019`)

- Reviewed the debug `[QF-AD]` logger and ran the debug build on the simulator, logged out, for about three minutes.
- The logs show track changes but no ad. The now-playing widget that the ad rule uses is absent on the mobile layout (`bar=none`).
- No code change. Logged as QF-019, open, needing a real ad log from a device.

## 2026-12-05 — YouTube Music Premium card not reproduced (`QF-YTM-002`)

- A temporary probe polled for the "No thanks" button across two windows while YouTube Music played. It was not found in the DOM, and the card wasn't visible in the results list either.
- Decision deferred: no markup captured, so no rule change. Logged as QF-018.
- Probe reverted; no net code change.

## 2026-12-05 — Spotify Premium home card hidden (`QF-SPOTIFY-002`)

- A temporary debug probe captured the card's markup: a `premium-banner` div whose Close button sits one wrapper down, and whose text begins "Spotify logo" before the headline.
- The Premium rule's text pattern now accepts the logo label and the "Come back to Premium" headline. Its selector was already correct.
- Fixture from the captured markup: fails before, passes after. JS suite 40/40. Simulator: card hidden, other content kept.
- The probe was reverted and not committed.

## 2026-12-05 — Spotify check (`QF-SPOTIFY-001`)

- Simulator check: Spotify home loads; playing a playlist works without sign-in; audio-only minimize shows the intended message.
- Reproduced QF-017: the "Come back to Premium" card is not hidden. A text-pattern change was tried, found ineffective on the page, and reverted. The likely cause is the card's markup, which needs DOM inspection.
- No net code change. JS suite 39/39.

## 2026-12-05 — YouTube Music check and search route (`QF-YTM-001`)

- Simulator check: YouTube Music loads, in-page search returns results, playing a track shows the mini-player with next and pause working.
- Enabled the YouTube Music search route after the deep-link search applied the query in the simulator.
- Observed: no previous control in the mini-player; the Premium card's "No thanks" is not dismissed. Neither is changed here.
- 7 focused tests pass. Sign-in and device audio are not verified.

## 2026-12-05 — Search history verified in the running app (`QF-SEARCH-004`)

- Ran YouTube and Prime Video searches with the app launched under the debugger. Each stored one entry; the disabled Spotify route stored nothing.
- Cleared history from Settings > Storage and Cache after confirming. Both keys were empty afterward.
- Simulator-only manual check. No code changed.

## 2026-12-05 — Local platform search history (`QF-SEARCH-003`)

- Added a bounded per-platform history (10 queries, most recent first, case-insensitive de-duplication). A query is stored only after its search route opened, and never if it contains a URL or the route is disabled.
- Stored entries are re-validated on read. Invalid entries are dropped.
- Added Settings > Storage and Cache > Clear Search History, with confirmation. It clears history for every registry platform.
- 21 focused tests pass with build-for-testing. Suggestions in the UI were not added because the app has no platform search field to attach them to.

## 2026-12-05 — In-browser search route check (`QF-SEARCH-002`)

- Opened each enabled search deep link in the simulator's in-app browser. YouTube applied the query and showed results; Prime Video showed results; Spotify opened an empty search screen without applying the query.
- Disabled the Spotify route and updated its tests and the intent description to YouTube and Prime Video.
- 16 focused tests pass. Manual simulator check, not a device check.

## 2026-12-05 — Home accessibility layout at XXL (`QF-016`)

- Home title moves to its own line at accessibility sizes instead of truncating beside three buttons.
- Tab bar shows icons only at accessibility sizes; each item keeps its label for VoiceOver.
- Resume card stacks its two buttons at accessibility sizes.
- Verified on the iPhone 18 Pro simulator at XXL and at default size; default layout unchanged. Manual check, not a device check.

## 2026-12-05 — Verified platform search routes (`QF-SEARCH-001`, partial)

- Consolidated the platform search deep link and App Intent onto one route table (`PlatformSearchRoute`). Routes that aren't checked return nil, and the Intent reports search as unavailable for them.
- Enabled Spotify and Prime Video, plus the existing YouTube results route. Checked other providers with server-side fetches: HBO Max, Disney+, and Peacock returned 404; Netflix and Instagram require sign-in; Paramount+, Hulu, and YouTube Music were inconclusive.
- Query validation: trim, reject empty and over 200 characters, encode path segments so `/`, `?`, and `#` can't change the route.
- 25 focused tests passed (route, native integration, widget routing). In-browser confirmation, search history, and Home or widget entry points are not done.

## 2026-12-05 — Health sheet simulator check and styling (`QF-HEALTH-003`)

- Verified on the iPhone 18 Pro simulator: the Health section shows earlier-launch history after a real relaunch.
- Applied the shared Obsidian Glass list treatment (hidden scroll background, glass backdrop, panel rows) to the Health sheet.
- Switched the sheet to an inline title, which had truncated at accessibility XXL. Readable at accessibility XXL after the change.
- Logged Home and tab-bar truncation at accessibility XXL as QF-016 (not fixed here).
- 13 focused tests pass after the change. Device verification remains open.

## 2026-12-05 — Persisted platform health ledger (`QF-HEALTH-002`, partial)

- Added a bounded per-platform UserDefaults ledger of health-relevant outcomes (12 events). It stores only fixed outcome names and times, tagged with a per-launch ID.
- WebModel appends the newest event when a health-relevant outcome is recorded. High-frequency playback events are not stored.
- The Health section falls back to earlier-launch events when this launch has none for a question, and labels them "in an earlier launch."
- 28 focused tests passed. Relaunch and sheet styling are unverified on device.

## 2026-12-05 — Platform health report (`QF-HEALTH-001`, partial)

- Added a pure `PlatformHealthReport` built from recent diagnostic events, connectivity, switch counts, and capability tiers. It contains no URLs, titles, or account data.
- The existing platform diagnostics sheet now leads with a Health section and is titled Platform Health. It reads the live WebModel's in-memory snapshot and creates no WebView.
- Diagnostic entries now carry a timestamp for last-success reporting.
- 21 focused tests passed. Not yet persisted across launches; sheet styling and device behavior are unverified.

## 2026-12-05 — Sign-in failure classification (`QF-015`, partial)

- Failed loads on a provider's sign-in host (an allowed domain outside the platform's own domain, or an `accounts.` subdomain) show provider-specific guidance and record a `sign-in page failed` diagnostic.
- Classification uses only the failing URL's host from the error; other failures keep the generic message. No cause is guessed.
- Build passed; 13 focused tests passed. DRM, unsupported-playback, buffering, and unavailable-media classes remain unimplemented pending observed signals.

## 2026-12-05 — Scoped filter scans and query-count fixtures (`QF-013`)

- Click and `:has()` text rules remain document-wide; other hide/remove rules scan only added subtrees.
- Mutation batches are deduplicated; text added to an element re-checks that element; batches with no added elements skip subtree rules.
- Added five fixtures (`Tests/js/filter-scan.test.js`). The suite passes 39/39; the committed engine fails the two query-count tests.
- Device effect on YouTube Music, Spotify, and Prime Video is UNVERIFIED.

## 2026-12-05 — YouTube device measurement attempt (`QF-YT-PERF-002`, blocked)

- Built and launched the current build on Karunakar's iPhone (`0782566`); the process was confirmed running.
- Command-line `xctrace` could not attach to the device (two attempts, same assertion). Recorded as QF-004 detail and TEST_STATUS entry.
- No trace, performance, or playback result was produced; no code changed.

## 2026-12-05 — Capability sheet PiP claim corrected (`QF-PLAT-002`)

- Re-verified the 11-platform registry and playback source; rewrote `PLATFORM_ENHANCEMENTS.md` as the reconciled backlog with cross-platform gap findings.
- Fixed the capability sheet, which claimed Picture in Picture for all nine video services and automatic start on leaving the app. PiP availability now comes from `PlatformPlaybackCapabilities`, which only YouTube satisfies.
- Added a regression test that pins the PiP claim per platform; build-for-testing passed and `PlatformCapabilitiesTests` passed 3/3.
- Recorded source-confirmed YouTube scroll and click-scan candidates (QF-012, QF-013) without changing them, because the NEXT_TASK measurement gate applies. Physical playback, PiP, and performance remain unverified.

## 2026-12-04 — Platform enhancement audit and YouTube filter cost (`QF-PLAT-001`)

- Audited the 11 registered providers against the shared registry, rules, browser, playback, metadata, session, and native-integration architecture.
- Added the verified platform backlog and reconciled capability, roadmap, feature, issue, and handoff documents.
- Removed YouTube's document-wide JSON/response interception; bounded DOM/player-state filter behavior remains.
- Build-for-testing passed, JavaScript filter/rule fixtures passed 34/34, and focused browser/playback/navigation tests passed 36/36. Live performance and physical playback remain unverified.

## 2026-12-04 — Required-reason privacy manifests (`QF-PRIV-001`)

- Audited app, widget, share, TV, and shared source for Apple's required-reason API categories.
- Added target-specific manifests for the only evidenced category, UserDefaults: app-local `CA92.1` and App Group `1C8F.1` as applicable.
- Verified all three property lists, confirmed each manifest is copied into the intended executable bundle, and completed build-for-testing.
- Focused shared-storage, widget privacy, Watch Later handoff, and app-lock tests passed 14/14.

## 2026-12-04 — Security settings validation (`QF-SEC-001`)

- Verified six target types and current Enhanced Security settings; the repository is Swift-only, so C-family warning additions are not applicable.
- Preserved signing and entitlements. Recorded that main-app compiler protection is enabled while runtime hardened-process keys remain deferred.
- Build-for-testing passed; focused navigation/privacy/session tests passed 40/40.
- Command-line static analysis failed while loading WidgetKit preview macros under the sandbox; no analyzer success is claimed.

## 2026-12-04 — Performance baseline attempt (`QF-PERF-001`)

- Recorded simulator reference measurements for rule decoding, navigation policy, and local search; focused benchmarks passed 3/3.
- Confirmed the existing WebKit page-load signposts and documented the repeatable live-provider scenario and hang-triage flow.
- Xcode launched the app successfully, but command-line `xctrace` could not connect to CoreSimulatorService; no Time Profiler, allocations, leaks, hang, or energy trace was produced. Live profiling remains pending rather than inferred.

## 2026-12-04 — Adaptive iPad and resizable layouts (`QF-ADAPT-001`)

- Width-bounded and centered the floating tab bar and universal library content on regular-width windows.
- Made library quick access adapt its column count to width and accessibility text sizes.
- Made the video mini-player derive its size and safe position from the live container, including extremely constrained windows, without replacing its WebView.
- Build-for-testing passed; focused mini-player geometry tests passed 2/2. Portrait, landscape, and live-resize visual checks remain pending.

## 2026-12-04 — Context foundation (`QF-DOC-001`)

- Added persistent agent guidance, architecture/state indexes, module handoffs, matrices, and release workflow.
- Preserved historical `AUDIT_REPORT.md` and security plan.
- Build/test result: documentation-only phase relies on the preceding verified build; Markdown validation performed before commit.

## 2026-12-04 — iOS 27 Share loading

- Replaced deprecated Share Extension item loading with `loadObject(ofClass:)` async bridging.
- File: `QuietFeedShare/QuietFeedShare.swift`.
- Build passed. Commit: `bb3b0fd`.

## 2026-12-04 — Native iOS intelligence and UI-test configuration

- Added typed App Intents/entities, Spotlight and quick actions, Automation Center, supported Control Center surface, and routing tests.
- Configured the UI-test target application and made launch/stability checks deterministic.
- Commits: `90f201f`, `d4b2452`. UI checks: 2 passed, 0 failed.

## Earlier phases

Home, platform browser, control center, universal library, playback state, browser sessions, widgets, account management, and Share handoff landed in focused commits visible in Git history. Use `git log --oneline` and module docs; do not expand this file with conversation transcripts.
