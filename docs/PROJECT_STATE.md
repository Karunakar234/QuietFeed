# Project State

## Resume label matches the video it opens (2026-12-31)

YouTube history no longer pairs the next video's URL with the previous video's title or artwork during same-document navigation, the likely cause of Home's Resume opening a different video than its label. Rows already saved with a wrong title correct themselves the next time that video reports its own title. A new video whose title is exactly the previous video's keeps the platform name until it changes. Not checked in the app yet.

## Dailymotion ad blocking verified in a WebView (2026-12-31)

In a windowed WebView, Dailymotion played no ads with the blocks: before, one or two pre-rolls played. Content started at once and seeking worked. Still to check in the app: playback and Continue Watching.

## Dailymotion ad servers blocked (2026-12-31)

Dailymotion player ads are now blocked at the network level, but only on Dailymotion pages. Built and unit-tested; an offscreen WebView with the blocks still loaded the player (duration read, no player error). Not yet confirmed in the app that ads stop and content plays.

## Portrait and landscape fullscreen alignment (2026-12-31)

YouTube fullscreen aligns the picture and transport to the viewport, hides the recommendation drawer and uses inset landscape controls. The native header adds queue autoplay and the existing AirPlay picker for supported videos.

## Dailymotion playback bridge (2026-12-31)

`Web/Scripts/DailymotionPlayer.js` (main frame, Dailymotion only, installed with the playback bridge) listens to Dailymotion's documented Player SDK and reports content progress through the existing `playbackStatus` message. That should give Dailymotion history and Continue Watching. Nothing is sent while an ad plays (`AD_START` until `AD_END`/`AD_ERROR`, or `adIsPlaying`), so ad time never becomes watch position. Messages carry only status, position, duration and paused, never titles, IDs or URLs. The script only listens and never controls the player. On a live watch page it attached to Dailymotion's player. Events from real playback, and the history row they create, have not been seen yet (that needs the app). Controls (play/pause/seek, mini-player) are not wired yet.

## Dailymotion player structure (2026-12-31)

An offscreen WKWebView probe of a Dailymotion watch page (iPhone user agent, no account) found no `<video>` in the main document. The player is a cross-origin iframe, `geo.dailymotion.com/player/xtv3w.html`. The main frame exposes Dailymotion's official Player SDK as `window.dailymotion` (`getPlayer`, `getState`, `events`). Its state includes `videoTime`, `videoDuration`, `playerIsPlaying`, `adIsPlaying`, qualities, subtitles and speed. Its events include `AD_START`/`AD_END`, `VIDEO_TIMECHANGE` and `VIDEO_END`. QuietFeed therefore no longer claims system PiP for Dailymotion (parity: M). Playback progress, history and Continue Watching probably never record there, because `PlaybackStatus.js` reads main-frame media; this has not been checked in the app.

## Dailymotion Discover keeps its rows (2026-12-31)

`PlatformScreen` owns one `DailymotionHomeFeed` per Dailymotion screen. Reopening Discover within 10 minutes shows the loaded rows without fetching. A failed, unfinished or cancelled load, Refresh, pull-to-refresh, or coming back online fetches again. Not checked in the Simulator.

## Dailymotion Simulator pass (2026-12-31)

Discover, its rows and paging, search (debounce, sort, paging), recent searches with removal, opening a result into the web session, and Page Actions → Discover all worked in the iOS Simulator, with no crash. Fixed: hour-long durations now read h:mm:ss, search thumbnails are a fixed 16:9, artwork takes no touches, and the shared thumbnail cache is larger so rows don't reload on return. Still open: rows fetch again when Discover is reopened (each presentation creates a new feed), the first Featured cards repeat the top News and Sports items, and the player question for the owner.

## Up Next and fullscreen scrubbing (2026-12-31)

YouTube fullscreen timeline presses now cancel the matching Up Next countdown before YouTube commits the seek. Native queue completion is ignored during active scrubbing.

## Cancel Up Next when playback changes (2026-12-31)

The YouTube queue now cancels the matching Up Next countdown as soon as the player starts replay, autoplay, seeking or navigation. Unrelated previews do not cancel it.

## Queue stalls and watch navigation (2026-12-31)

Pending fullscreen return requires actual pre-roll progress for renewals. A same-document watch video change cancels stale queue actions, including when the previous URL is restored.

## Queue fullscreen timing during pre-roll (2026-12-31)

Active marked YouTube pre-rolls can renew the pending queue fullscreen window for 15 seconds at a time up to 90 seconds after navigation. A playing content event is still required for restoration.

## Confirm queue playback before fullscreen return (2026-12-31)

YouTube queue fullscreen return waits for confirmed playback in the watch player. Progress, previews and marked pre-rolls cannot request a return. Countdown requires the source and player that actually played.

## Fullscreen queue cancellation (2026-12-31)

A queued YouTube video gets at most one automatic fullscreen attempt per new document. Leaving fullscreen, switching to PiP or backgrounding cancels stale requests. Audio interruption cancels the native countdown and pending return.

## YouTube comment availability (2026-12-31)

The YouTube discussion panel recognizes an explicitly disabled thread and offers Refresh. The page script rechecks the video, visible entry and modal state after scrolling.

## Load YouTube comments in the panel (2026-12-31)

The YouTube discussion panel offers Load comments when empty. It opens the thread once and retries reading while the panel stays open.

## Dailymotion native search (2026-12-30)

Discover now searches Dailymotion's public catalog natively. Typing waits 350 ms before searching and each keystroke cancels the previous request. Results can be sorted by relevance, newest or most viewed, and they page as you scroll without duplicates. There are placeholder, empty, error and offline states. Recent searches are per account, can be removed one at a time or cleared, and follow the Settings history switch. Only submitted searches and searches whose result was opened are stored, never partial typing. No Simulator or device run yet.

## Dailymotion native home (2026-12-30)

Opening Dailymotion at its start page now shows a native Discover sheet once. It has a featured trending carousel, then Continue Watching (this account's unfinished Dailymotion history), then News, Sports, Music, Entertainment, Technology and Movies. Each row has placeholders, empty, error and offline states, and loads more as it scrolls. Discover is also in Page Actions. Choosing a video dismisses the sheet and opens the watch page in the existing web session. Deep links, resumed videos and the minimized player never open the sheet. No Simulator or device run yet.

## Dailymotion catalog client (2026-12-30)

`DailymotionCatalogClient` reads trending, category, search, related, creator, creator-playlist and playlist lists from the public Data API, without a key, cookies or credentials. It applies language, region and family filters, removes duplicates across pages, retries with bounded backoff, honours short `Retry-After` values, has a circuit breaker and supports cancellation. Nothing in the UI uses it yet. Playlist search needs sign-in, so it is not offered.

## iPhone fullscreen queue (2026-12-30)

The five-second YouTube queue countdown now supports iPhone in-window fullscreen. Returning to fullscreen depends on the next page starting playback. Device verification pending.

## YouTube search and queue reliability (2026-12-30)

YouTube Filter Results and queue completion now ignore closed sheets retained on the page. Visible dialogs still block both operations.

## Dailymotion provider registration (2026-12-30)

Dailymotion is registered as an open web video provider (`www.dailymotion.com`, `dai.ly`). It is in the Video category, Home, the provider switcher, Filters, the candidate search route, Share/Watch Later keys and search thumbnails, and it has a drawn mark. QuietFeed only presses the provider's own Skip control; ads in the player are not removed. The official Player SDK, Player ID, native catalog and native player are not integrated. No simulator or device run yet.

## Fullscreen caption clearance (2026-12-30)

YouTube fullscreen captions can move clear of the visible timeline and native action row. Rotation and subsequent seek ownership have simulated regression coverage.

## Fullscreen control insets (2026-12-30)

The fullscreen control area now reserves the same space for absolutely positioned controls and flex children. Native iPhone verification remains open.

## Portrait fullscreen header and footer (2026-12-30)

YouTube in-window fullscreen reserves space below the seek bar for native actions. Portrait places the title and channel under the inset provider controls. YouTube owns the visible clock and chapter.

## Comments leaves full screen (2026-12-30)

The fullscreen action bar's Comments leaves full screen and then opens the comments panel, checked in the Simulator. The panel's "Show comments on YouTube" still reports the comment section unavailable on that page, a separate open issue.

## 16:9 fullscreen zoom (2026-12-30)

YouTube full screen shows the whole picture in both orientations, and pinch zoom stays inside the picture's own 16:9 box. Checked in the Simulator in landscape; real pinches still need a device.

## Landscape fullscreen controls (2026-12-30)

The iPhone YouTube landscape overlay leaves the timer to the provider. QuietFeed shares the top row when measured controls and the rotation button leave enough room. Visual verification on device remains open.

## Shared autoplay deadline (2026-12-30)

The iPhone in-window player uses one five-second limit across source loss, player changes and empty video placeholders. The shorter 1.5-second exit for an empty container without a loading signal remains in effect. Device checks are pending.

## Reused fullscreen video elements (2026-12-30)

iPhone YouTube fullscreen now handles resource resets on a retained video. Background media loading no longer invalidates the active timeline or Undo Seek. Device verification remains pending.

## Bounded autoplay recovery (2026-12-30)

An empty fullscreen player exits after 1.5 seconds unless the player explicitly reports loading. A busy player or ambiguous replacement has up to five seconds total. Native verification is pending.

## Fullscreen autoplay recovery (2026-12-30)

The iPhone in-window player now follows a replacement video through autoplay and exits when its fullscreen container disappears. A missing video inside a surviving container gets 1.5 seconds to return. Device verification is pending.

## Fullscreen panel lifetime (2026-12-30)

YouTube in-window playback rejects old panel commands across same-URL reloads, history traversal, loss of a valid player and disjoint DVR intervals. Overlapping live windows retain the current interaction.

## Fullscreen playback changes during gestures (2026-12-30)

Fullscreen precision seeks now use a single request per snapshot. Provider transport events invalidate stale requests and delayed gestures. Both web adapters give up temporary speed ownership when the provider changes the rate.

## Fullscreen seek and hold recovery (2026-12-30)

In-window Undo Seek is tied to one jump, page, media element and source for three seconds. Both web gesture adapters release temporary speed on early pointer capture loss. Device confirmation remains pending.

## Local movies and compatible web player gestures (2026-12-30)

Library options now open local movies for private frame inspection on iOS. Compatible HTML players can opt into hold and seek fallbacks. The iPhone YouTube panel adds chapter markers and available track menus, plus optional center double-tap and horizontal seeking. Native build and device validation remain open.

## Fullscreen playback tools (2026-12-30)

iPhone YouTube now connects provider touch ownership to the native swipe and pinch recognizers. The playback panel adds a buffered precision timeline, conditional DVR controls, device controls and guarded exits to existing playback tools. Native validation is pending.

## YouTube comments and sharing (2026-12-30)

YouTube watch pages offer a Comments panel with on-device text and author search, timestamp filtering, channel links and video sharing. Speed & Seek can share its selected time.

## YouTube full screen undo seek and screen lock (2026-12-30)

iPhone YouTube full screen offers Undo Seek for three seconds after any jump of more than a minute. A lock button holds back every touch and the phone's rotation until Tap to Unlock. Device validation is pending.

## YouTube full screen labels (2026-12-30)

iPhone YouTube full screen adds QuietFeed's collapse button, title and channel at the top and time and chapter at the bottom. Tapping the time switches to time remaining. YouTube's own controls remain the player UI. The labels sit only between the measured bands of YouTube's visible controls and hide with them. Any value the page does not show is left out, and nothing appears when the bands cannot be measured. Device validation is pending.

## Unit suite backlog (2026-12-30)

The full native unit suite passes (458 tests). Remaining verification is UI tests and physical-device checks.

## Shape-aware YouTube full screen (2026-12-30)

iPhone YouTube full screen now chooses landscape for wide video and portrait for vertical or square video. Unmeasured video assumes 16:9 and corrects once the page measures it. Turning the phone sideways on a watch page enters landscape; turning it upright exits. Rotate (in the ••• panel) works with rotation lock on. Swipe to exit follows the finger, and pinch zooms the picture continuously from 1× to 8×, with panning while zoomed. Fit and Fill stay in the ••• panel. YouTube's own controls remain the player UI. Device validation is pending.

## YouTube playlists and repeat (2026-12-30)

YouTube Up Next now offers My Playlists, queue shuffle, Repeat One and Repeat All. Local playlists belong to the active account and do not change YouTube subscriptions or playlists.

## YouTube result filters (2026-12-30)

YouTube search result pages offer Filter Results through Search and the page menu. Viewers can narrow loaded results by type, duration, upload date, title or creator and queue regular videos without leaving results.

## YouTube Creators (2026-12-30)

YouTube’s Creators panel opens subscriptions, discovers channels from the current page and saves local pins per account. For You prioritizes cards with pinned channel identities.

## Sapphire preview consistency (2026-12-30)

Watch uses the local cinema sunset in static Home and preview fallbacks. Home and 3D Preview share the same 16:9 cover renderer. All six previously failing Sapphire Home checks now pass.

## My Moments (2026-12-30)

Library now includes My Moments for the active YouTube account. Search by title, label or time and tap a row to request playback from the saved second.

## YouTube chapters and bookmarks (2026-12-30)

The YouTube Speed & Seek panel now shows chapters when available and lets viewers save, revisit and remove timestamp bookmarks per account.

## YouTube Speed & Seek (2026-12-30)

Regular mobile YouTube watch pages offer Speed & Seek with eight presets from 0.25× to 2×, a time slider, one-second adjustments and explicit Jump. Fullscreen fallback double taps show the target time.

## YouTube Shorts transitions (2026-12-30)

YouTube Shorts now use the full-height feed layout when Hide Shorts is off. The default redirect to regular watch pages is unchanged.

## YouTube For You picks (2026-12-30)

YouTube Up Next now offers Page order by default and an optional For You list. Play next inserts a video at the front without navigating.

## YouTube queue autoplay (2026-12-30)

YouTube Up Next now offers session-only autoplay, off by default. An eligible video ending on the foreground watch page starts a five-second countdown. The sheet also exposes the existing sleep timer.

## YouTube My Videos search (2026-12-30)

YouTube search has a My Videos tab for on-device discovery. It combines device-wide Watch Later with active-account history when search history is enabled. Offline results remain readable. Opening a video requires connectivity and respects Focus Mode.

## Continue Watching (2026-12-30)

Continue Watching filters eligible providers before filling eight slots. Selected times are account-specific and restart requests use zero. Explicit resumes bypass cached playheads. YouTube watch restoration checks page and video ownership.

## YouTube mini-player controls (2026-12-30)

YouTube mini video has ten-second skips and a progress strip when duration is known. Compact windows use a menu. Transport taps are serialized and a stalled command returns to the provider after four seconds.

## YouTube fullscreen gestures (2026-12-30)

iPhone YouTube in-window fullscreen now offers ten-second side double taps when the provider leaves the playhead alone. The mobile progress host and playhead receive drag protection. Device validation remains pending.

## YouTube feed cards (2026-12-30)

YouTube Home and Subscriptions now use feed-specific typography, menu sizing and avatar styling across three card layouts. Live iPhone and iPad layout checks remain pending.

## YouTube Up Next (2026-12-30)

YouTube Up Next can queue videos from the current page without opening them. Queue entries support manual playback, moving to the top, reordering and removal. Live provider and device validation remain pending.

## Accessible 3D Preview controls (2026-12-30)

Preview controls adapt to narrow widths and accessibility text sizes. VoiceOver has rotation, tilt and reset actions. Device checks are pending.

## 3D Preview gestures (2026-12-30)

3D Preview separates horizontal rotation from scrolling and stores independent viewing angles for artwork and sculpture. Device checks remain pending.

## 3D Preview visibility and cover art (2026-12-30)

3D Preview now pauses automatic motion offscreen and uses selected Watch artwork. Device checks remain pending.

## Dropped page connections (2026-12-30)

A lost provider page connection with a usable network path now gets bounded retries. Offline devices wait for connectivity. Loaded media is left alone.

## Home scene lifecycle (2026-12-30)

Frozen hero snapshots now follow Home visibility and reuse matching frames. Camera resets cancel on pause and subsequent taps. Device checks are pending.

## Home transitions and frozen artwork (2026-12-30)

Home now overlaps category fades and settles interrupted selections. Frozen Watch frames use available artwork. Device verification remains pending.

## Foreground mini-video recovery (2026-12-30)

Returning from the lock screen or another app uses one mini-video monitor. A transient failure while Picture in Picture closes no longer triggers immediate expansion.

## Cinematic glass (2026-12-30)

The four Home scenes use revised crystal reflections. On-device lighting and shader validation are pending.

## Home resume controls (2026-12-30)

Home resume controls reserve space for Play in both layout directions. Device testing remains pending.

## Sapphire Home framing (2026-12-30)

Sapphire Home uses a wider stage, a mountain sunset asset, a curved filmstrip and compact launch controls. Device comparison is pending.

## Instagram feed card containment (2026-12-29)

RoundedContent marks Instagram feed posts and their media frames. It clips cards and fits media wider than the inset frame. Dialogs, nested posts, Reels, Stories, Direct and account routes are excluded. Only fixtures with stubbed bounding rects check this so far; live Instagram markup and device rendering are unverified.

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
