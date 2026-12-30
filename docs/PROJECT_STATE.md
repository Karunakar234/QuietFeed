# Project State

## Home category holograms (2026-12-29)

Home uses a whale, cinema screen, headphones and conversation bubbles for its four categories. Visual and performance checks on iPhone and iPad are pending.

## Stalled interruption recovery (2026-12-29)

YouTube and YouTube Music stop waiting for unresolved play requests after four seconds of page timer time. A paused player falls back to manual Play. Buffering and replacement players retain control of their own status.

## Interruption retries (2026-12-29)

YouTube and YouTube Music now check the original player, page and media source between interruption retries. A changed player ends recovery without sending it a play request or a paused update.

## Music dock restoration (2026-12-29)

When another provider closes, the returning music player offers Expand and Close while fetching track details. A four-second foreground timeout opens the page if the provider stalls. Changing the player or returning from the background starts a fresh window.

## Stalled music skips (2026-12-29)

A stalled dock skip now falls back to the provider page after four uninterrupted foreground seconds. Live WebKit timing remains unverified.

## Music dock refresh after skips (2026-12-29)

Music dock skips now trigger an immediate inspection. Overlapping dock commands are ignored until the next successful read. Device validation is pending.

## Seeking across track changes (2026-12-29)

YouTube Music now expires the previous slider token before sending a dock skip. An old slider cannot commit a different track’s pending drag. Live device verification is pending.

## Compact music controls (2026-12-29)

Compact music controls retain supported track skips during keyboard and window changes. Hiding the seek slider clears the pending drag. Native verification remains open.

## Mini-player navigation clearance (2026-12-29)

Video placement and drag snapping now exclude the tablet sidebar. Wide regular-height windows reserve labeled footer space when labels are visible. Native checks are pending.

## Provider focus after expansion (2026-12-29)

Home and mini-player expansion now share a focus request on the visible provider Close button. On-device behavior remains unverified.

## Accessible restored music focus (2026-12-29)

The music dock requests accessibility focus on Play/Pause or the narrow Music controls menu when it appears. The earlier focus request targeted only the video player. Device verification is pending.

## Accessible immersive corner state (2026-12-29)

Immersive navigation now reports whether the Close control is at the top/bottom leading/trailing corner before a person repositions it with VoiceOver or Switch Control.

## QF-247 background media eligibility recheck (2026-12-29)

The background handoff now fails closed for detached, hidden, inert, preview, and ad-marked media, preventing stale provider elements from being resumed after a transition.

## QF-247 background navigation ownership (2026-12-29)

Background resume now verifies the original page URL again in the native completion callback, preventing a successful old-page result from activating audio after navigation.

## QF-247 single-owner background handoff (2026-12-29)

Background entry now fails closed when more than one media element remains eligible, preventing a hidden retained player from restarting alongside the visible provider page. Single-owner resume behavior and physical route validation remain device checks.

## Accessible footer unread counts (2026-12-29)

VoiceOver and Switch Control now hear unread counts from the same footer buttons that display the badge, without exposing duplicate decorative badge elements.

## RTL footer badge placement (2026-12-29)

Notification badges in the shared footer now follow layout direction instead of being pinned to physical top-trailing. This keeps unread indicators attached to the semantic trailing edge in LTR and leading edge in RTL.

## Shared footer label policy (2026-12-29)

UnifiedFooterMetrics now owns the decision to show footer labels, and both the rendered footer and PlatformScreen use it. This prevents landscape/Split View measurements from reserving labeled-footer height when the visible footer is compact.

## Accessible immersive navigation repositioning (2026-12-29)

VoiceOver and Switch Control can reposition the edge-to-edge Close control through an explicit corner action. Touch drag and the existing long-press page-actions menu remain available.

## RTL immersive navigation controls (2026-12-29)

Immersive provider navigation controls now share the mini-player’s semantic RTL mapping. A persisted leading corner appears on the trailing physical edge in RTL, and drag snapping stores the correct semantic corner.

## RTL semantic mini-player corners (2026-12-29)

Mini-player corner persistence now stores semantic leading/trailing positions and maps them to the correct physical side in RTL and LTR layouts. Dragging and VoiceOver corner cycling therefore restore consistently across language direction changes.

## Persistent accessible mini-player position (2026-12-29)

The mini-player now remembers its selected corner separately for each provider, so returning to a provider preserves the person’s layout choice. This applies equally to touch dragging and the accessible corner action; device lifecycle validation remains open.

## Accessible music seek time (2026-12-29)

VoiceOver now hears a music dock seek value such as “1:05 of 3:42” instead of only “Playback position.” The slider remains bound to the observed track token and existing seek ownership checks.

## QF-247 final failure ownership guard (2026-12-29)

The last bounded resume attempt can no longer publish a paused/failure result after a replacement tab, parked page, new interruption or URL change takes ownership. This keeps diagnostics and playback state attached to the original page.

## Accessible music transport state (2026-12-29)

The music dock now exposes its current Playing/Paused state and the corresponding Play/Pause hint through the existing transport button, improving VoiceOver and Switch Control clarity without changing provider commands.

## Accessible mini-player corner control (2026-12-29)

VoiceOver and Switch Control can now reposition the floating video mini-player through an explicit “Move to next corner” action. The control reports its current top/bottom and leading/trailing position; touch dragging remains unchanged. Physical VoiceOver verification remains open.

## QF-247 post-play tab-handoff guard (2026-12-29)

Interruption recovery now rejects a late page-side play result if a tab opens, the page parks, a new interruption begins, or the recovery generation/URL changes while the promise is pending. This closes a replacement-page ownership race; physical interruption and signed-in provider validation remain open.

## RTL sidebar mini-player geometry (2026-12-29)

MiniPlayerLayout.Window now mirrors the content column rather than the whole window when the iPad sidebar is on the trailing edge in RTL. This prevents the dock from crossing into the sidebar while preserving the existing phone-wide footer placement. Native device verification remains pending.

## QF-249 public player structure captured (2026-12-29)

The signed-out public YouTube Music player currently exposes a single `ytmusic-player-bar` with `.title`, `.byline`, `#play-pause-button`, `.previous-button` and `.next-button`. The existing bridge selectors match this structure; a sanitized fixture now verifies inspection and toggle ownership. This does not establish iOS WKWebView or signed-in behavior, so the physical restore flow remains open.

## Playback ownership fixes (2026-12-28)

Music controls now reject competing track titles even when Media Session still supplies metadata. Interruption recovery revalidates the page, source and sole eligible media element after an asynchronous play result; superseded attempts stop without retrying or publishing a paused state for replacement playback. Playlist-collapse polling now stops on navigation. These changes have local JavaScript regression coverage; live YouTube Music inspection (QF-249), phone calls, native tests and iPad acceptance remain open. The landscape footer review found no proven width defect at the existing 640 pt threshold; two geometry regression tests were added, not run on this Linux host.

## Provider pages in landscape (2026-12-28)

Provider pages now use the full screen width in iPhone landscape. Before, a page stopped at the side safe areas and the app background showed as strips beside it and beside the footer band. The header and footer stay centred, and pages keep their own content clear of the Dynamic Island. Checked on the iPhone 18 Pro simulator (YouTube feed, Instagram, both landscape orientations, portrait). The YouTube watch page in landscape now hides the footer and narrows the page so YouTube's player, its seek bar and its full-screen button fit below the header. On playlists the player ends where YouTube's Next bar starts, and YouTube's playlist panel is collapsed once if it opens expanded. A Back button sits in the free side area. Single videos and Mixes were checked in the simulator; no physical device yet.

## Adaptive Sapphire Home (2026-12-27)

Home adapts to phone landscape and tablet windows. The existing session overlay remains mounted while the layout changes. Native layout and device verification are pending.

## Layout regression audit, first pass (2026-12-27)

Three issues fixed (LRA-001 to LRA-003 in `docs/LAYOUT_REGRESSION_AUDIT.md`): a single owner for the header backdrop, shared header metrics, and a test target that compiles again. The full Swift suite passes. Three findings remain open, including a possible double WebView inset (LRA-101). Fullscreen, gestures, playback, search and authentication were not re-audited. No visual verification yet.

## Samsung TV app (2026-12-27)

New `QuietFeedSamsungTizen/`: a Sapphire launcher for Tizen 4+ and a TizenBrew module that runs the Fire TV YouTube filters. Not yet run on a Samsung TV; app ids, launching and the module's injection need a device check.

## Fire TV Sapphire app (2026-12-27)

`QuietFeedFireTV` now matches the iPhone app's Sapphire look and six tabs, with 17 more platforms, Continue and Watch Later for YouTube, Focus sessions, usage stats and a sleep timer. The pinned December 5 filter assets and the YouTube and Instagram remote handling are unchanged. HBO Max, Disney+, Hulu, Paramount+ and Peacock now open their own Fire TV apps instead of a website that can't play DRM video. Not yet run on a Fire TV: playback, resume and the services' package names need a device check.

## Facebook integrated header correction (2026-12-27)

Facebook now renders the shared integrated `WebTopBar` used by YouTube and YouTube Music instead of its legacy capsule. Create, photo, notifications badge, profile artwork, Search, Close and Groups filters remain connected. The provider-wide policy has no remaining floating-header assignment; simulator/device appearance remains pending.

## Playback and navigation recovery (2026-12-27)

Media errors now leave provider navigation interactive. Search suggestions no longer resize the inline video viewport. Device reproduction and Swift tests remain pending.

## Single reusable footer implementation (2026-12-27)

Home, all six native tabs and every registered provider now render `UnifiedFooter`; the duplicated `ObsidianFloatingTabBar` and `PlatformNavigationBar` implementations are removed. One metrics type owns all footer geometry and mini-player clearance. Static Xcode diagnostics pass for the new footer and edited core files; manual builds, test execution, simulator and device checks were intentionally skipped per owner instruction.

## Pinned provider header (2026-12-27)

The shared header stays visible while scrolling and on inline video pages. Prime Video now uses the same WebTopBar as YouTube instead of the compact streaming overlay. Device verification is pending.

## Close on streaming pages (2026-12-27)

The compact streaming toolbar now includes Close when the regular header is hidden. Prime Video title pages still need simulator verification.

## One integrated header for every app (2026-12-27)

Every provider now uses the same integrated header treatment as YouTube and YouTube Music. The floating capsule exception for Netflix, Prime Video, Disney+, Facebook and Instagram is removed; provider-specific controls and header hiding rules are unchanged. Runtime appearance is pending simulator verification.


## One footer for every app (2026-12-27)

Every provider footer is now the Home dock's capsule, at the same position. Apps without verified tabs get Home, Search, Save and Filters. Builds and tests pass; the look on each provider (especially pages with their own bottom bar, such as TikTok and Spotify, now under a QuietFeed footer) is unchecked in the simulator.

## Back button removed (2026-12-27)

Owner request: no provider page shows a QuietFeed Back button; edge swipe is the only way back. Consequences to watch: Facebook Reels had Back as its only control (leave by swipe or the footer), and a single shared item no longer has "Back to chat". The floating controls are Close only, inside slots sized for two buttons; their look is unchecked in the simulator.

## Provider header pass (2026-12-27)

Signed-out simulator pass over nine providers: native headers and Close work everywhere; the header buttons' 14 pt targets are fixed. Open, not hidden because each exposes provider sign-in or menu controls without a native replacement: duplicate provider top bars on Spotify, Netflix, Prime Video (second search icon), Disney+, Hulu and HBO Max, and Spotify's black footer. The black band behind YouTube's search panel and the dark status-bar strip are fixed (2026-12-27). YouTube Music card text is readable (skin v14), and the row ⋮ buttons and the "We'll create an experience" line are readable too (skin v16). Still open on YouTube Music:
- uneven card heights;
- page content behind the status bar while the header is hidden;
- low-contrast artist name on the full player;
- dark-blue text on the near-black Up next sheet header (tab label, "Playing from", Autoplay).

Also open: a thin light-grey seam between our header and HBO Max's own bar, and Spotify's header has no account button.

## Simulator pass: six tabs, hero, hidden-tab accessibility (2026-12-27)

The six-tab dock, Library tab and sheet, scroll preservation, cloud-city islands and the rim progress track were checked in the simulator with demo data. Two defects were found and fixed: hidden tabs leaked into the accessibility tree, and long hero titles truncated. The Swift test runner cannot connect on this Mac (`testmanagerd` socket missing), so recent "passed" results are unconfirmed; see TEST_STATUS. Disk space was freed (about 33 GB) by removing outdated iOS DeviceSupport symbols, with owner approval.
