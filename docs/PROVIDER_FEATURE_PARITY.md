# Provider Feature Parity

Central capability inventory for every provider registered in `QuietFeed/Filtering/rules.json`
(29 providers). `Tests/js/provider-parity-doc.test.js` fails when a registered provider has no section here.
Last full review: 2026-12-12, from source at `f5e9d60` plus QF-SEARCH-001; re-checked after merging local QF-SOCIAL-036…074 (Reddit search promoted, Stay in QuietFeed on every provider). No runtime evidence was added in that
review, so nothing was promoted to VERIFIED.

## Status legend

| Code | Status | Meaning |
|---|---|---|
| V | VERIFIED | Exercised at runtime (simulator or device) and recorded in `PROJECT_STATE.md` / `TEST_STATUS.md` |
| IVP | IMPLEMENTED — VALIDATION PENDING | Code path exists; only unit/fixture tests or nothing at runtime |
| P | PARTIAL | Some of the official behavior is covered (e.g. only the global ad protection) |
| M | MISSING | Supportable in principle; no QuietFeed path yet |
| B | BROKEN | QuietFeed path exists and is known to fail |
| PR | PROVIDER RESTRICTED | Provider site/DRM/sign-in decides; QuietFeed cannot implement it legitimately |
| PLR | PLATFORM RESTRICTED | Not possible with public Apple/WebKit APIs |
| NA | NOT APPLICABLE | Not a feature of that provider |

## Shared capability grid

The provider's own website supplies feeds, content pages, comments, likes, follows, messaging, uploads,
playback controls, quality, captions and account menus. QuietFeed adds the columns below around it. "Home" means
the provider's start page renders inside QuietFeed; the signed-in state is unverified everywhere.

| Provider | Home | Search | Nav bar | Sign-in | Filters | Mini-player | PiP | Bg audio | Track ctrl |
|---|---|---|---|---|---|---|---|---|---|
| Instagram (`instagram`) | IVP | IVP | NA | IVP | IVP | NA | NA | NA | NA |
| YouTube (`youtube`) | IVP | V | V | IVP | IVP | V | IVP | IVP | NA |
| YouTube Music (`youtube_music`) | IVP | V | V | IVP | IVP | IVP | IVP | IVP | IVP |
| Netflix (`netflix`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Prime Video (`amazon_prime`) | IVP | V | NA | IVP | IVP | IVP | PR | NA | NA |
| Spotify (`spotify`) | IVP | IVP | NA | IVP | IVP | IVP | NA | IVP | IVP |
| HBO Max (`hbo_max`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Disney+ (`disney_plus`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Hulu (`hulu`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Paramount+ (`paramount_plus`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Peacock (`peacock`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| aha (`aha`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| ETV Win (`etv_win`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Sun NXT (`sun_nxt`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Apple TV (`apple_tv`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Tubi (`tubi`) | IVP | IVP | NA | IVP | IVP | IVP | IVP | NA | NA |
| Dailymotion (`dailymotion`) | IVP | IVP | NA | IVP | IVP | IVP | M | NA | NA |
| Pluto TV (`pluto_tv`) | IVP | IVP | NA | IVP | IVP | IVP | IVP | NA | NA |
| ZEE5 (`zee5`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Pandora (`pandora`) | IVP | IVP | NA | IVP | IVP | IVP | NA | IVP | IVP |
| Amazon Music (`amazon_music`) | IVP | IVP | NA | IVP | IVP | IVP | NA | IVP | IVP |
| Twitch (`twitch`) | IVP | IVP | NA | IVP | IVP | IVP | IVP | IVP | NA |
| Crunchyroll (`crunchyroll`) | IVP | IVP | NA | IVP | IVP | IVP | PR | NA | NA |
| Facebook (`facebook`) | IVP | IVP | IVP | IVP | IVP | NA | NA | NA | NA |
| X (`x`) | IVP | IVP | IVP | IVP | IVP | NA | NA | NA | NA |
| Reddit (`reddit`) | IVP | IVP | IVP | IVP | IVP | NA | NA | NA | NA |
| Threads (`threads`) | IVP | IVP | IVP | IVP | IVP | NA | NA | NA | NA |
| TikTok (`tiktok`) | V | IVP | NA | IVP | IVP | NA | NA | NA | NA |
| LinkedIn (`linkedin`) | IVP | IVP | IVP | IVP | IVP | NA | NA | NA | NA |

Search includes explicit handoff to a compatible field on the provider’s base host. This is conditional on the current page and sign-in. Direct search routes use `PlatformSearchRoute` (verified: YouTube, YouTube Music, Prime Video, Reddit; candidates require Settings → Search → Experimental platform search or the DEBUG launch flag); Nav bar `PlatformTabs`
(candidates need DEBUG `-QFCandidateFooters`; Facebook uses the live destination bridge); Sign-in
`AuthenticationRoutes` / `allowed_hosts`; Filters `rules.json` plus the global press-only ad rule and network blocks
for every provider; playback columns `PlatformPlaybackCapabilities` and `WebModel.playerActionScript`.

**Counted from this grid (2026-12-31):** 174 applicable cells (87 NA excluded): 7 V, 153 IVP, 0 P, 1 M, 13 PR,
0 B. Verified parity is **4.0%** (7/174); implemented including validation pending is **92.0%** (160/174). The low
verified figure reflects missing signed-in device runs, not known failures.

## What every provider shares

| Feature | Status | Implementation | Notes |
|---|---|---|---|
| Embedded provider site in one WKWebView per account | IVP | `WebModel`, `PlayerSession` | Bounded pool; parked pages reused on reopen |
| Obsidian Glass capsule header (logo, Back, actions, Close) | IVP | `WebTopBar` (`Primitives.swift`), `PlatformHeaderStyle` | Default for all; Immersive opt-in for social |
| Recent searches / type-ahead / individual removal / clear / cancel | IVP | `PlatformSearchBar`, `PlatformSearchHistory` | Verified routes only; candidates not stored |
| Live provider suggestions / trending | PR | — | Provider endpoints are private; the site's own search UI provides them after the route opens |
| Process-termination and load-failure recovery | IVP | `WebModel` watchdog/retry, `PlaybackDiagnostics` | Fixtures and unit tests; no device crash run |
| Account isolation (UUID WebKit stores) | IVP | `docs/modules/SESSION_MANAGER.md` | Never log cookies/tokens |
| Ad protection (global press-only rule + network blocks) | IVP | `FilterEngine.js`, `AdBlocker.swift` | JS 233/233 on 2026-12-12; live behavior unverified |
| DRM / paid entitlement bypass | NA | — | Out of scope by policy |

## Phase 7 filters

aha, ETV Win, Sun NXT, Apple TV, Tubi, Pluto TV, ZEE5, Pandora, Amazon Music, Twitch and Crunchyroll now have banner and recommendation controls in addition to app-prompt and playback rules. The grid records the presence of provider filters. It does not measure ad removal rates or live compatibility. Recommendation matching uses a small set of English labels and may miss localized, interactive or unrecognized rows.

## Phase 6 system playback

The grid now has an implementation path for each previously missing cell. This is a source inventory. Signed-in device behavior remains unverified for these additions. Twitch audio continuity depends on the website continuing playback. YouTube Music audio-only tracks cannot enter system PiP.

## Phase 5 streaming mini-player

The mini-player column covers the shared in-app path for 16 streaming services. A recognized playback URL and a visible, ready video in the main document are required. Twitch also accepts live channel paths. Frame isolation, protected playback, page design and provider restrictions can prevent shrinking. No per-service runtime success is claimed. System PiP availability remains separate.

## Phase 3 page shortcuts

On social and streaming pages, Page Shortcuts looks for visible supported controls and headings. It can open site navigation or scroll to a section. Player actions require matching provider controls. The English labels and page structure may vary by region. No signed-in provider has been verified for these additions.

## Provider review on 2026-12-13

Source review at `39629ab` covered all 28 registry entries. The switcher changes apply across this list. Local platform lookup does not enable new provider search routes. These checks still need runtime validation.

| Services | Next check |
|---|---|
| YouTube, YouTube Music | Keep the watch controls, chips and music bar reachable while scrolling. |
| Instagram, Facebook, TikTok | Check comments, switching from immersive mode, and real app prompts separately. |
| X, Threads, Reddit, LinkedIn | Verify the site’s own navigation, replies, account prompts and Back from a post. |
| Spotify | Check Premium dismissal without dismissing account or playlist actions. |
| Netflix, Prime Video | Check player controls, search focus and provider menus during scroll. |
| HBO Max, Disney+, Hulu, Paramount+, Peacock | Confirm the five distinct marks and account continuity after switching. |
| aha, ETV Win, Sun NXT, ZEE5 | Verify name lookup and region-dependent playback after sign-in. |
| Apple TV, Tubi, Pluto TV, Twitch, Crunchyroll | Verify return to a live channel or title after switching platforms. |
| Pandora, Amazon Music | Check site-owned queues and active playback after switching. |

## Per-provider notes

Each section lists the official-app behavior QuietFeed lacks, the required change, and the blocker.

### youtube
- Verified: search route, nav bar, in-app mini-player. Filters: hide_shorts, clean_player_controls, skip_ads (owner decision QF-024).
- Playback Speed, manual Up Next and provider search handoff have new code paths. Signed-in playback, native fullscreen, PiP and background audio need device checks.

### youtube_music
- Verified: search route, nav bar. Track controls via `TrackButtons`.
- System PiP requires a visible playing music video and permission from the provider and iOS. A compact music bar reads the active track and available controls. Seeking requires a seekable media range. Lyrics and Up Next open the corresponding provider tabs when present. Device checks pending.

### instagram
- Filters: hide_reels, hide_explore, hide_suggested, lock_single_reel, hide_sponsored (experimental), stay_in_quietfeed.
- Search: website field only. Instagram has no verified query URL; the site's Explore search works after sign-in. DMs, Stories, comments: the site's own (signed-in check pending).

### facebook
- **QF-FB-APP-018** Reference-design chrome (default tabs, Groups chips, dark cards, compact actions) is covered by simulated pages and unit tests. The /groups/joins and /groups/discover fallbacks are unverified on the live site.
- **QF-FB-APP-017** Simulated Pages and Events routing, control replacement, RSVP and Follow preservation, drafts and Back are covered. Live markup and calendar export need checks on a signed-in iPhone.
- **QF-FB-APP-016** Simulated Menu and Saved routing, collection links and Back covered. More search and layout pending native checks.
- **QF-FB-APP-015** Watch routing, Back, fullscreen events and Reel command guards covered by simulated pages. Native layout and playback pending device verification.
- **QF-FB-APP-014** Marketplace routing, local search and styling use existing provider controls. Signed-in results, filters and seller messaging need iPhone verification.
- **Home feed** Card spacing, Story taps and selected reaction styling tested in simulated pages. Live markup and rendering pending.
- **Screenshot review** Darker bars and independent Alerts control pending iPhone checks. Portrait crop and cleanup tested in simulated pages only.
- **QF-FB-APP-013** Simulated Groups feed routing, comment protection and Back from a post. Signed-in device checks pending.
- **QF-FB-APP-012** Simulated Friends tab selection, pending counts and Back from profiles. Signed-in verification pending.
- **QF-FB-APP-011** Simulated inbox routing and unsent reply protection after blur. Signed-in device checks pending.
- **QF-FB-APP-010** Notification tab selection and Back tested on simulated list pages. Live navigation and scroll restoration pending.
- **QF-FB-APP-009** Simulated dialogs, editing, title changes and navigation replacement covered. Signed-in badge updates pending.
- **QF-FB-APP-008:** Feed composer and Photo handoff tested with simulated replacement, disabled and retargeted controls. Real picker presentation and cancellation pending.
- **QF-FB-APP-005:** Pin and replace from More and Customize Tabs. Accessibility actions and pinned search indicators implemented. Swift tests and live layout pending.
- **QF-FB-APP-004:** tabs, Create and Search check for active editors, visible drafts and open sheets. Only missing destinations permit URL fallback. JS fixtures passed. Signed-in testing pending.
- **QF-FB-APP-003:** searchable More cards, Create menu, Discover title, semantic feed outlines and Reel control guards. JS fixtures passed. Swift and device checks pending.
- **App-style chrome (QF-FB-APP-001, 2026-12-17):** `Scripts/FacebookChrome.js`, `FacebookHeader`, `FacebookMoreSheet`. Simulator-verified while signed in (iPhone 17); jsdom and Swift tests cover the logic.
- **Glass navigation and Reels controls (QF-FB-APP-002, 2026-12-17):** labelled Feed/Video/Friends/Alerts/More navigation, Friends/Groups segmentation, ordered More destinations and bounded controls for the visible Reel. Build and focused Swift/JS tests pass; device verification pending.
  - **Header:**
    - "facebook" on Home; the page title elsewhere (Reels, Friends, Groups, Marketplace, Notifications, Profile, Menu, Search).
    - Back except on Home.
    - Create appears only while Facebook offers its composer, and presses it. Facebook's "What's on your mind?" row stays in the feed.
    - QF-FB-APP-007: Search reuses Facebook’s own field, protects result queries and cancels delayed focus on Back. JS fixtures passed. Signed-in keyboard and suggestions pending.
    - Notifications (in Create when present), your profile picture (Facebook's CDN only, kept in memory) and Close.
  - **Tab bar:**
    - Up to four pinned tabs. Defaults are Feed, Video, Friends and Alerts. Stored locally as `facebookFooterTabs`.
    - Then More, which opens a native sheet with the other destinations, Facebook's own Menu and Customize Tabs. More is highlighted on pages without their own tab.
    - QF-FB-APP-006: reselect scrolls at a recognized section root and opens the section from nested items. Watch and Reels share the Video highlight. JS fixtures passed, iOS pending.
    - Badges show only unread counts that Facebook announces in its own tab labels (English and selected Spanish, French and Portuguese patterns). Home's new-post count is never shown as a badge.
  - **Routing:** a tab presses Facebook's own link when the page has one, otherwise opens the route in place. Profile opens at `/profile.php`, because `/me/` gives Facebook's broken-link page. The address Facebook redirects to is recognized for the rest of the session, in memory only.
  - **Reels:** the header and tab bar show for 3 s on arrival and on each tap, then leave the reel edge to edge.
- **Restricted by Facebook's mobile website:**
  - **Messages:** only "Switch Over to Messenger" is offered (simulator, 2026-12-17). QuietFeed explains this and offers the Messenger app; it never reads or simulates conversations.
  - **Video:** `/watch` opens Reels, so there is no separate Video tab.
  - **Facebook's own content and actions:** posts, Stories, reactions, comments, sharing, saving, hide and report, friend requests, groups, Marketplace listings, notifications, search results, profile editing, settings and logout all stay on Facebook's pages and use its own controls. QuietFeed doesn't recreate them or act on your behalf.
- **Known issues:**
  - Facebook's refresh band stays visible at the top of Groups and Profile.
  - There is an empty gap above Facebook's Menu page.
  - On Create post, Facebook's own bar sits under QuietFeed's header; it is kept because it holds the Post button.
  - Composer detection requires English. Video and unread labels have partial translation coverage.
- **Device pending:** a physical iPhone, iPad, landscape, Dynamic Type at accessibility sizes, VoiceOver and slow networks.
- Open-app promotion hiding, as before.
- Search: candidate `m.facebook.com/search/top/?q=`.
- Blocker: simulator exit during Facebook load (QF-SOCIAL-017); needs signed-in device run.
- Reels (QF-FB-REELS-001, 2026-12-14). Facebook's own web player and controls in the existing signed-in WKWebView; `Scripts/FacebookReels.js` coordinates playback, `FacebookReels` validates its reports. Status per item:
  - **Implemented, fixture-tested, device pending (IVP):**
    - Reel detection on `/reel` and `/reels`, including in-page navigation.
    - Edge-to-edge reel: Facebook's fixed viewer heights are fitted to the screen and its own title bar and top shade are hidden (simulator-verified). The compact glass Reels header (Back, Reels, Search, Menu, Close and page actions) stays hidden until a tap on the reel, then hides on the next tap or after 3 s; it is always shown with VoiceOver (simulator-verified). Bottom navigation is hidden until you leave Reels.
    - One playing reel at a time: off-screen and stray videos are paused; the visible reel resumes after a swipe, a comment sheet or a return from the background, never over your own pause.
    - Sound choice carried to the next reel; replay when a reel ended without advancing; next reel preloaded with the standard `preload` hint.
    - Playback position restored when a comment sheet resets it.
    - Double tap presses Facebook's own Like only when it isn't liked yet. QuietFeed's heart shows only after Facebook marks the button.
    - Stalled, error and offline notices, with Retry for the first two (Retry reloads the reel's own video, not the page).
    - Full cleanup on leaving Reels.
  - **Requires physical-device validation:**
    - Every item above with real Facebook Reels signed in.
    - Swipe smoothness and switching delay.
    - Comments, replies, reactions, share, copy link, follow, save, profiles, hashtags, audio pages, More, Hide, Report, Not interested.
    - Orientation, backgrounding, slow networks.
    - Home, Watch, Marketplace, Notifications, Search and Settings after leaving Reels.
  - **Restricted by Facebook's website:**
    - Facebook's mobile web decides which actions it offers. Some (saving, Not interested, the reactions picker, some audio pages) may be missing or redirect to the app; QuietFeed shows the site's own result and never simulates one.
    - The double-tap Like recognises Facebook's English "Like" label only.
    - Facebook's tap-to-pause, looping, recommendations and video streams stay Facebook's; QuietFeed reads no stream and calls no private API.

### x
- Candidate footer (Home, Search, Notifications, Messages); X has its own bottom bar, so a duplicate must be resolved before verification.
- Search: candidate `x.com/search?q=&src=typed_query` (requires sign-in on the site).

### reddit
- Candidate footer (Home, Popular, Inbox). Search: verified route `reddit.com/search/?q=` in `url(for:query:)` since QF-SOCIAL-045 (shared header with Reddit's menu); runtime evidence not re-checked here, so the cell stays IVP. Share hosts `redd.it`.

### threads
- Candidate footer (Home, Search, Activity). Search: candidate `threads.com/search?q=`. Sign-in through instagram.com.

### tiktok
- Verified (simulator, signed out): page loads; full-app promotion dismissal. lock_single_video opt-in.
- Search: candidate `tiktok.com/search?q=`. Uploads/LIVE/creation are app-only (PR).

### linkedin
- Candidate footer (Home, Network, Jobs, Notifications). Search: candidate `/search/results/all/?keywords=`.

### netflix
- Search: candidate `/search?q=` (sign-in required). PiP and download: PR (DRM). Filters: header/footer only.

### amazon_prime
- Verified search route `/search/?phrase=`. skip_ads, hide_upsells (Prime DEBUG-only experimental behavior preserved). Stall recovery strip.

### spotify
- In-page search uses the website field. Direct query URLs remain off. The music bar shows read-only progress and invokes available transport controls. Library, Playlists and Queue use existing website controls. Device checks pending.

### hbo_max
- Search: website field only (`?q=` returned 404). block_ad_banners only. Playback DRM: PR.

### disney_plus
- Search: website field only (`?q=` returned 404). block_ad_banners only.

### hulu
- Search: website field only (inconclusive server check). block_ad_banners only.

### paramount_plus
- Search: website field only (inconclusive server check). block_ad_banners only.

### peacock
- Search: website field only (`?q=` returned 404). block_ad_banners only.

### aha
- Search: website field only (route unknown). Filters include banner protection and optional recommendation rows (IVP).

### etv_win
- Search: website field only (route unknown). Filters include banner protection and optional recommendation rows (IVP).

### sun_nxt
- Search: website field only (route unknown). Filters include banner protection and optional recommendation rows (IVP).

### zee5
- Search: website field only (route unknown). Filters include banner protection and optional recommendation rows (IVP).

### apple_tv
- Search: candidate `tv.apple.com/search?term=`. Filters include banner protection and optional recommendation rows (IVP).

### tubi
- Search: candidate `tubitv.com/search/<query>` (query as one escaped path segment). Free, ad-supported: ad skipping is not claimed.

### dailymotion
- Registered 2026-12-30 as open web video (`www.dailymotion.com`, `dai.ly`). Search: candidate `www.dailymotion.com/search/<query>/videos`. Share and Watch Later keys use the `x…` video ID from `/video/`, `/embed/video/`, `dai.ly/` and `player.html?video=`. Ad-supported: on owner request (2026-12-31), Dailymotion's ad server and Google IMA are network-blocked on Dailymotion pages only (`provider_network_blocks`). Pre-roll removal verified in a windowed WebView; not yet in the app. The global press-only Skip rule and banner filters still apply. PiP is M: the video plays in a cross-origin `geo.dailymotion.com` player frame (checked in a WebView, 2026-12-31) that QuietFeed's main-frame PiP request cannot reach; the page exposes the official Player SDK as `window.dailymotion`, the planned control path. Sign-in identity hosts are unverified, so third-party sign-in opens Safari. A native Discover sheet (`DailymotionHomeScreen`, built on the public Data API) opens once at the start page and from Page Actions; it includes native catalog search with recents. The official Player SDK is not integrated.

### pluto_tv
- Search: website field only (route unknown). Live channels are the site's own guide.

### crunchyroll
- Search: candidate `/search?q=`. Filters include banner protection and optional recommendation rows (IVP).

### twitch
- Search: candidate `/search?term=`. Background audio can continue when the website keeps an audible stream playing. System PiP and the in-app mini-player depend on the active stream.

### pandora
- Search: website field only (route unknown). The music bar reads the tuner and offers available transport buttons. Skip limits and background playback depend on the site. My Collection and Stations use existing destinations.

### amazon_music
- Search: candidate `music.amazon.com/search/<query>`. The music bar reads the active player. Queue, library and playlist access require matching website controls. Background audio depends on an already playing provider stream.

## Native modules and other targets

| Module | Status | Notes |
|---|---|---|
| Home, Filters, Blocking, Stats, Settings tabs | IVP | Simulator layout checks recorded (QF-GLOBAL-SKIPPER-015/017) |
| Watch Later, Saved library, playback history | IVP | Unit tests (not re-run 2026-12-12) |
| Widgets, Live Activity, Control Center, App Intents | IVP | Platform search intent uses verified routes only |
| Share extension | IVP | Shared links reuse parked social pages |
| QuietFeedTV (tvOS) | IVP | Not reviewed in this pass |
| QuietFeedFireTV (Android/Fire OS) | IVP | youtube.com/tv inside QuietFeed (owner choice); not reviewed in this pass |

## Promoting a cell to VERIFIED

1. Run the specific flow (signed in where relevant) on a device or stable simulator.
2. Record date, device, build and result in `TEST_STATUS.md`.
3. For a search candidate: confirm the query is applied and results open in QuietFeed, then move the platform from
   `PlatformSearchRoute.candidateURL` into `url(for:query:)`, update `PlatformSearchRouteTests`, and change the cell.
4. For a footer candidate: set `isVerified` in `PlatformTabs` as described in `NEXT_TASK.md`.
