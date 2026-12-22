# Development Changelog

## QF-246 — Suggestions with QuietFeed's hidden YouTube header (2026-12-21)

YouTube suggestions now load even though QuietFeed hides YouTube's own header. The header stays invisible and untouchable while suggestions load and returns to its normal hidden state when search closes.

## QF-245 — Live suggestion selectors fixed (2026-12-21)

YouTube and YouTube Music search now shows real live suggestions. The bridge targets the providers' current search boxes, opens them before typing, and closes them again on cancel.

## QF-244 — Live YouTube and YouTube Music search suggestions (2026-12-21)

The YouTube and YouTube Music search panels now show the provider's own live, personalized suggestions as you type. Suggestions are debounced, can't be replaced by an older reply, highlight the typed text and can be edited with an arrow before searching. They are clearly separated from on-device history, which shows as a labeled fallback.


## QF-243 — Unambiguous music track metadata (2026-12-21)

Pause the shared music dock while two track-title identities are simultaneously visible inside one provider player, then recover when exactly one visible title remains. This prevents DOM order from assigning stale metadata or controls during track transitions.

## QF-242 — Hidden social draft visibility (2026-12-21)

Stop fully transparent retained composer wrappers from blocking social navigation while preserving visible draft protection. The shared draft check still leaves provider text untouched and immediately blocks a pending shortcut if the composer becomes visible.

## QF-241 — Stable global guide shortcut priority (2026-12-21)

Make streaming shortcut discovery prefer a provider's site-wide navigation or heading over an earlier player-local control with the same label. This removes DOM-order-dependent Live TV routing on Tubi and Pluto TV while retaining player ownership checks for episode, language and playback controls.

## QF-240 — Restorable automatic WebView eviction (2026-12-21)

Keep sanitized evicted session cards when automatic cache or memory-pressure eviction releases a WebView, while explicit close and cleanup remain destructive. Consume an evicted card before its fresh exact-account restore so it cannot remain stale or reopen repeatedly.

## QF-239 — Immediate browser cache-limit enforcement (2026-12-21)

Apply reductions from the Cached sessions picker immediately through the existing LRU eviction policy, releasing excess eligible WebViews while preserving active, pinned and playing sessions.

## QF-238 — Restoration opt-out and metadata privacy (2026-12-21)

Make the restore toggle immediately remove restart-only cards and persisted metadata without closing live cached pages, prevent cache refreshes from rewriting data after opt-out, and sanitize persisted restoration URLs/titles including decoded legacy records.

## QF-237 — Account-bound browser session restoration (2026-12-21)

Restore parked browser sessions only through their exact provider/account data-store identity, persist that account selection before opening, discard orphaned summaries and force a fresh presentation when the ordinary same-platform Home shortcut would expand the wrong account.

## QF-236 — Async saved-page and playback owner validation (2026-12-20)

Reject Save Current Page results after navigation, teardown, native-tab presentation, model replacement or account/session replacement. Accept playback status only from the WebModel's owned main WebView before progress/history or playback-state mutation.

## QF-235 — Unambiguous provider search handoff (2026-12-20)

Prevent active website search from choosing a duplicate eligible field or launcher by DOM order. Recheck uniqueness during delayed mounting and after focus; retain dialog scope, local/credential/draft guards and recovery when a duplicate retires.

## QF-234 — YouTube retained player and panel ownership (2026-12-20)

Require unambiguous YouTube speed targets across retained watch roots and unambiguous YouTube/YouTube Music queue and lyrics panel controls. Preserve provider button priority, tab fallback, selected-control no-ops, and existing watch-player and media safety rules.

## QF-233 — Social composer ellipsis draft protection (2026-12-20)

Recognize punctuated bare composer placeholders in the existing shared draft matcher. Preserve unsent text during provider search handoff and navigation; exclude recycled composers from passive search health while retaining genuine Message search.

## QF-232 — Retained player accessibility and failure-state ownership (2026-12-20)

Prevent explicitly ARIA-hidden competing streaming/social players from claiming status. Reject delayed playing/pause reports while a media error remains, including failing replacement players, and resume normal reporting once error clears.

## QF-231 — Unambiguous streaming player shortcuts (2026-12-20)

Withhold ambiguous streaming player-bound shortcuts when two distinct eligible controls resolve to the same action, including retained players and duplicate toolbars. Recheck on selection; preserve site-wide navigation and independent controls.

## QF-230 — Unambiguous music transport ownership (2026-12-20)

Require a unique physical transport toggle for music dock inspection and commands across Spotify, Pandora, Amazon Music and YouTube Music. Ignore preview/ad/form controls, deduplicate nested root aliases and disable ambiguous previous/next controls rather than clicking by DOM order.

## QF-229 — Music catalog metadata and preview ownership (2026-12-20)

Prevent explicitly marked Spotify, Pandora and Amazon Music previews from taking over the playback bridge or retaining an obsolete mini-player pin. Withhold stale catalog page descriptions on explicit same-kind secure identity disagreement while retaining music progress, controls and provider content.

## QF-228 — YouTube video aliases and terminal identity (2026-12-20)

Recognize YouTube Shorts, live, embed and short-link metadata identities alongside watch IDs. Withhold stale terminal history reporting across explicitly different known YouTube/YouTube Music video IDs until playback ownership is refreshed, while preserving continuous progress and same-ID aliases.

## QF-227 — Final playback position and completion reporting (2026-12-20)

Report the established media owner’s measured final position as paused on explicit completion, even inside the progress throttle, deduplicate repeated terminal events, and reset on playback restart or reload. Preserve AirPlay route reset and avoid stale/unowned or marked preview/ad completion.

## QF-226 — Playback failure ownership and terminal event accuracy (2026-12-20)

Prevent ambiguous startup and explicit ad/preview failure diagnostics, ignore error-state progress and terminal buffering, and constrain emitted media error codes to standard numeric values. Preserve sole-player startup, valid pins and normal recovery events.

## QF-225 — Explicit passive video state and isolated PiP evidence (2026-12-20)

Distinguish visible playing, paused, not-ready, ended and errored video states; validate the fixed passive health schema and avoid provider-text or DRM/auth inference. Withhold positive PiP evidence for a DOM-marked pin whose ownership is not visible to the isolated page check.

## QF-224 — Passive PiP and handoff eligibility (2026-12-20)

Align passive PiP diagnostics with actual handoff player selection, mini-player ownership, presentation and capability checks. Malformed or throwing capability probes fail closed without losing unrelated health flags. Preserve the existing handoff and lifecycle verification.

## QF-223 — Passive filter evidence accuracy (2026-12-20)

Page health requires the active QuietFeed marker hiding rule and a marked element with computed display none before reporting hidden banners or recommendation rows. Retain the independent stylesheet-presence flag and read-only diagnostics.

## QF-222 — Passive provider health search and audio accuracy (2026-12-20)

Share active search scope and selector rules with passive page health, so local scopes/composers are not reported as global search and supported launchers are recognized. Ignore marked preview/ad media in audible-playback observations while retaining hidden background audio.

## QF-221 — Secure provider metadata identity evidence (2026-12-20)

Apply a shared secure content-identity URL boundary across playback metadata providers; do not use restricted, malformed, or cross-provider YouTube/Music references as independent staleness evidence. Preserve definite same-provider contradictions and existing playback status.

## QF-165 — On-demand episode metadata ownership (2026-12-20)

Align Hulu, HBO Max/Max, Paramount+ and Peacock playback/metadata ownership with known library keys; preserve same-content aliases, retain full parent tails where required, and withhold stale descriptions on explicit same-provider same-kind OG mismatch.

## QF-164 — Streaming metadata ownership and music continuity (2026-12-20)

Align Netflix, Prime Video and Disney+ playback/metadata ownership with recognized library content keys, keep same-ID aliases continuous, avoid stale descriptive fields for conflicting explicit same-kind OG identities, and reject ambiguous Prime query changes. Exclude Amazon Music from the broader Prime episode guard.

## QF-163 — Coherent music dock metadata (2026-12-19)

Prevent the shared music dock from mixing old Media Session fields with new DOM titles or stale DOM details with session-only titles. Keep compatible matching metadata, skip empty artwork slots and preserve complete player snapshots and controls during catalog browsing.

## QF-162 — Social post aliases and metadata ownership (2026-12-19)

Align social post playback and metadata ownership for X, Threads, Reddit, TikTok and LinkedIn with recognized library keys. Preserve same-ID route aliases, reject stale/hidden contenders on identity changes, and suppress descriptive page metadata when explicit same-provider IDs disagree.

## QF-161 — Social content identity and metadata ownership (2026-12-19)

Align Facebook video and Instagram post/Reels/TV status ownership with recognized saved-library identities. Reject stale progress after content changes and hidden Instagram contenders, preserve same-ID aliases, and suppress old descriptive page fields when explicit same-provider Open Graph IDs disagree.

## QF-160 — Coherent playback metadata snapshots (2026-12-19)

Keep YouTube Music track fields coherent, retain available artwork despite empty slots, and suppress descriptive page fields when explicit YouTube watch IDs disagree. Use structured metadata deduplication and retry a fresh snapshot after a bridge delivery failure.

## QF-159 — Discussion search and parked shortcut ownership (2026-12-19)

Protect Twitch chat and Crunchyroll comment-sidebar searches from catalog handoff. Reject horizontally parked shortcut actions while preserving vertically scrolled links and headings. Exclude post-local search controls from read-only page health.

## QF-158 — Named guide and language search scopes (2026-12-19)

Keep global search out of named local guide and audio/subtitle sections, including during focus changes; recognize “Search this guide” without blocking combined catalog labels. Exclude external-window, download, cross-origin and form-owned search launchers from page-health observations.

## QF-157 — Regional catalog search readiness (2026-12-19)

Wait for an already expanded search instead of toggling it closed, reject unresolved referenced searchbox labels, and respect explicit ARIA read-only fields throughout handoff and page health observations.

## QF-156 — Streaming panel ownership and page health (2026-12-19)

Reject recycled shortcut panels with unchanged IDs and headings changed into actionable controls. Align read-only page health with shared dialog and rendered-media rules, including transparent controls and marked preview videos.

## QF-155 — Streaming search launchers and shortcut media ownership (2026-12-19)

Skip unsafe search anchors while looking for existing safe provider launchers. Keep drafts when an overlay search is available. Exclude visibility-hidden media and trailers retained in closed/offscreen dialogs from playback shortcut ownership; retain ambiguity and modal safeguards.

## QF-154 — Music search scope and dock visibility (2026-12-19)

Protect global music search from scoped collection and queue filters. Reject transparent retained transport/library controls and hidden open shadow hosts; ignore mismatched-provider invocations without invalidating the current dock.

## QF-153 — Social provider search scope and shortcut ownership (2026-12-19)

Protect global search handoff from nested post, reply and conversation search scopes, including fields retargeted on focus. Ignore wrong-origin shortcut requests before touching a pending menu. Preserve genuine global people search and existing provider controls.

## QF-152 — Search and shortcut ownership (2026-12-19)

Reject fully transparent retained search and shortcut controls; prevent mismatched-host handoffs from cancelling current search, clean old YouTube/Music search presentation on same-host restricted requests, and prevent obsolete shortcut taps from consuming newer menus. Preserve modal/draft protections.

## QF-151 — Twitch live, VOD and clip playback ownership (2026-12-19)

Add Twitch to the streaming reporting guard. Recognize VOD and channel-clip IDs, retain same-page chat/tracking continuity, reject stale media status after channel/catalog navigation, and drop recycled preview pins without altering provider playback.

## QF-150 — Apple TV, ZEE5 and Crunchyroll playback ownership (2026-12-19)

Apply streaming status ownership and recycled preview pin checks to Apple TV, ZEE5 and Crunchyroll. Scope Apple TV to its registered TV domain and preserve Crunchyroll watch/series ID across slug changes while guarding catalog returns. No provider media or controls changed.

## QF-149 — Regional on-demand playback ownership (2026-12-19)

Extend the streaming playback status guard to aha, ETV Win and Sun NXT primary domains. Reject stale episode/catalog transitions and marked/hidden competing takeover; release recycled preview pins while preserving provider control panels and valid pins. No provider playback or restrictions are modified.

## QF-148 — Live guide and on-demand playback ownership (2026-12-19)

Protect Tubi and Pluto TV playback reporting from stale recognized content identities, hidden competing players and marked previews, including recycled pins. Preserve continuous status through guide/catalog navigation without a recognized ID and same-ID slug changes. Leave provider playback, controls and restrictions unchanged.

## QF-147 — Streaming preview and pin recovery (2026-12-19)

Extend streaming episode/preview status ownership to Hulu, HBO Max/Max, Paramount+ and Peacock. Release an explicitly marked preview owner and disregard its now-stale reporting pin even when the replacement reports first; retain valid pin and provider-dialog behavior.

## QF-146 — Streaming episode playback ownership (2026-12-19)

Guard Netflix, Prime Video and Disney+ status against stale episode routes, marked preview ownership and hidden competing players. Recognize Prime episodeId/asin query transitions without treating unrelated query parameters as episode identity. Keep provider playback, DRM, ad handling and controls untouched.

## QF-145 — YouTube and Music retained-player ownership (2026-12-19)

Resolve YouTube Music seek ownership instead of selecting the first video; disable seeking when candidates conflict while retaining provider transport and sole hidden audio-mode playback. Reject YouTube preview status takeover and let expired mini-player pins release playback reporting.

## QF-144 — Facebook Reels transition ownership (2026-12-19)

Guard Facebook Reels autoplay fallback, pause classification and Retry position restoration against stale player/route ownership. Cancel pending restores on replacement and exit, leave early Home playback alone, and extend the social-path playback status guard to Facebook.

## QF-143 — Social post playback ownership (2026-12-19)

Guard X, Threads and LinkedIn playback status against stale post-path events and hidden/inert retained-player takeover. Preserve visible dialog and reused-player playback, and leave continuous watch/music URL behavior unchanged.

## QF-142 — Feed playback status ownership (2026-12-19)

Keep feed playback status owned by the current media element even after pause. Recover to a running replacement when the previous owner is no longer running; reset progress throttling and metadata on real media changes and active reloads. Preserve sole-player startup diagnostics and paused seeks.

## QF-141 — Music dock and background audio ownership (2026-12-19)

Protect music dock tokens from exposed audio replacement, source changes and same-source reloads. Ignore unrelated marked previews; keep audio identity within the page. Expire a background snapshot on its own media reload without forcing Spotify, Pandora or Amazon Music playback.

## QF-140 — Retained players and PiP recovery (2026-12-18)

Reject videos inside fully transparent or non-rendered wrappers during mini-player selection, status checks and PiP selection. PiP tracks confirmed activation and original request state through close; delayed pause and foreground cleanup do not target reloaded media or a new presentation.

## QF-139 — Mini-player ownership during media reloads (2026-12-18)

Expire a minimized video's ownership on its own loadstart or emptied events, even when the URL and element are unchanged. Refuse stale transport, PiP handoff and background resume; remove the old listeners when expanding or establishing a new pin.

## QF-CARPLAY-003 — Imported audio voice actions (2026-12-18)

Added background imported-audio search and transport actions for user-created Siri shortcuts. Existing connected CarPlay scene, local library and remote-command ownership are reused. Ambiguous matches do not start playback.

## QF-CARPLAY-002 — Eligible video routing (2026-12-18)

Added provider AirPlay route chooser, routed-video lifecycle signals and iOS 27 system video presentation in a separately approved CarPlay signing mode. System restrictions remain authoritative.

## QF-CARPLAY-001 — CarPlay audio (2026-12-18)

Added opt-in native CarPlay audio scene with offline library/search, system Now Playing, scoped remote commands and privacy/Focus gating. No video entitlement or provider playback claims.

## QF-138 — Media reloads (2026-12-18)

Playback shortcuts expire when their video reloads even if the player and source URL stay the same. Reopen the menu to get fresh controls.

## QF-137 — Live guide search (2026-12-18)

Catalog search on Tubi and Pluto TV now skips recognized guide controls and preserves channel filters. Combined channel, movie and show searches remain available.

## QF-136 — Catalog search and subtitle tabs (2026-12-18)

Website search skips recognized subtitle and audio language filters. Panel shortcuts avoid tapping tabs that are already selected.

## QF-135 — Shortcut navigation (2026-12-18)

Pending website shortcuts expire on history traversal or page exit. A shortcut rejected after a URL change cannot be retried when the previous URL returns.

## YouTube card polish (2026-12-18)

Refined video preview clipping, badge and metadata spacing, Shorts and album touch feedback, and measured YouTube/Music footer clearance.

## Facebook feed rows and search (2026-12-18)

Rounded the Facebook search field, composer row and Stories strip. The two rows now share the post gutters and a subtle glass edge.

## YouTube and Music graphite surfaces (2026-12-18)

Unified YouTube cards and Music artwork, queue and track surfaces. Replaced bright capsule borders with graphite and reserved red for selection and progress.

## QF-134 — Search cancellation and music controls (2026-12-18)

Website search now reports cancellation when the page closes search during input. Music dock commands expire on history traversal and when YouTube Music changes the source of an existing video.

## Facebook mobile card sizing (2026-12-18)

Fixed-width Facebook posts now scale as a unit to keep photo grids, text and the overflow menu inside centered rounded cards.

## Rounded provider content (2026-12-18)

Added subtle glass edges to supported posts, thumbnails, music and streaming cards across provider pages. Rounded short videos keep their existing paging dimensions.

## QF-FB-REELS-002 — Full-screen Facebook Reels (2026-12-18)

Facebook Reels is a dedicated full-screen player. QuietFeed's header and the bottom navigation no longer appear on Reels, even after a tap, and Facebook's own Reels title bar is hidden even when its viewer already fills the screen. The only control is a 44 pt Back button on a dark glass disc at the top left. Back returns to the Facebook screen the reel was opened from, skipping per-reel history, or to Facebook Home, and the reel is paused on leaving. A tap shows the play/pause, ±10 s, position and mute controls for 3 seconds. Facebook's snap list becomes a one-reel pager sized to the visual viewport, with mandatory always-stopping snaps, no overscroll chaining and no sideways drift. Playback switches only once a swipe settles, with hysteresis, and an open comment, share or other sheet holds the reel and stops background paging. Engagement icons get a light shadow and 44 pt targets. IntersectionObserver drives visibility where available, and every observer, timer and mark is removed on leaving.

## QF-HOME-201 — Home visual refinement (2026-12-18)

Cards use one continuous glass surface with a soft brand-coloured light and a thin reflective edge, replacing the stacked top and bottom bands. A dark backdrop covers the status bar, and scroll margins keep the last row clear of the dock and the mini-player. The header has a 42 pt logo and compact glass Search, Notifications and Profile buttons. Notifications opens each switched-on provider's own notifications page. The hero is 120 pt with drawn night-sky artwork and a small glass action, and it hides the History page until there is history. Status cards are about 80 pt with short labels ("23/23 apps", "hidden · 7d"). Continue Watching appears only with real history and adds "Add to Watchlist". Favorites uses 110 × 85 pt brand cards with drag reordering and an Add card. All Platforms defaults to a 4-column icon grid, with Detailed Cards as an option. Chips are 36 pt glass. Twitch and Pluto TV move to a new Live category. Facebook, X, Reddit, Threads, TikTok, YouTube, YouTube Music and Spotify have redrawn marks, through a logo registry that prefers licensed assets when bundled. The dock uses dark glass with a silver-blue edge. Settings adds Platform Layout, Glass Intensity, Reduce Visual Effects and Reset Home Layout.

## QF-HOME-200 — Obsidian Liquid Glass Home (2026-12-18)

The palette moves to #03080F backgrounds with #00DFFF cyan, #168BFF blue and new purple, green and amber accents. The Home header shows the ringed logo, the "Private • Focused • Connected" subtitle, Search and a Profile sheet that holds Edit Home, Saved Library and shortcuts to the management tabs. A four-page Highlights carousel (Explore, Focus, Protection, History) opens real destinations. It can be collapsed or hidden, and its rotation can be turned off. Rotation pauses after a swipe, under Reduce Motion or when the app is inactive. Four status cards show real protection coverage, the Focus timer with presets, the Watch Later count and items hidden this week. Continue Watching now comes before Favorites, and category capsules filter the platform grid. The floating tab bar has labeled icons with a cyan selection pill.

## QF-133 — Conversation search and Messages shortcuts (2026-12-18)

Website search skips recognized conversation and recipient fields. Messages shortcuts leave an open panel expanded and cancel if the button now controls another panel.

## QF-FB-APP-018b — Facebook live markup (2026-12-18)

Facebook's duplicate icon strip under the header is hidden again, and unread counts reach the bell and tab bar. Posts in Facebook's live mobile markup get dark rounded surfaces with spacing. Story tiles are rounded, with a cyan ring on unseen stories. The composer is a glass pill.

## QF-FB-APP-018 — Facebook reference design (2026-12-18)

The default Facebook bar is now Home, Reels, Friends, Groups and More, and Notifications moved to the header bell. Saved tab choices are kept. Groups gains Feed, Your groups and Discover chips that press Facebook's own controls. The header and bar use near-opaque #18232F glass. Reels shows Back, Reels and Close over a fade. Feed and group posts share 18 pt cards, with dark #171E27 cards only under Facebook's own Dark mode. Like, Comment and Share are compact text buttons with 44 pt targets.

## QF-FB-APP-017 — Facebook Pages and Events (2026-12-18)

The Pages and Events shortcuts ignore individual pages, individual events, filtered lists and similar buttons such as "Create event" or "Going". Pages and Events lists use Obsidian Glass cards. Follow, RSVP and calendar controls keep Facebook's styling and behavior.

## QF-FB-APP-016 — Facebook Menu and Saved (2026-12-18)

More places Facebook Menu and Customize Tabs above the grid and includes both in search. Search for collections to find Saved. Menu and Saved shortcuts skip settings, filters and individual collections.

## QF-FB-APP-015 — Facebook Video and fullscreen (2026-12-18)

Video opens the Watch feed and skips player settings, Watch Later and clip links. QuietFeed yields playback controls to fullscreen video and restores navigation on exit.

## QF-FB-APP-014 — Facebook Marketplace (2026-12-18)

Facebook Marketplace has rounded listing cards and highlighted active filters. The Marketplace tab skips secondary controls. Search reuses the local field or launcher when available.

## QF-132 — Post and comment search (2026-12-18)

QuietFeed now keeps site-wide search queries out of recognized comment, reply, post and thread search controls, including fields that change scope on focus.

## Facebook feed styling (2026-12-18)

Facebook Home gives top-level posts more space, adds rounded Story tiles and highlights selected reactions. Facebook retains control of media and taps.

## Facebook screenshot review (2026-12-18)

Facebook now has darker floating bars and separate Create and Alerts controls. Reel controls appear for five seconds on entry. Eligible portrait videos use a centered crop to reduce letterboxing.

## QF-FB-APP-013 — Facebook Groups and feed navigation (2026-12-18)

The Facebook Groups tab now skips post links, filtered views, recommendations and group settings when selecting the feed and reading its badge.

## QF-FB-APP-012 — Facebook Friends and requests (2026-12-18)

Friends and Profile shortcuts now skip request lists, filtered links and profile subsections. The Friends badge recognizes pending requests and ignores English suggestion counts.

## QF-FB-APP-011 — Facebook Messages and unsent replies (2026-12-18)

The Facebook Messages tab ignores thread links, requests and settings. QuietFeed protects unsent replies in additional Messenger fields after focus leaves the editor.

## QF-FB-APP-010 — Facebook notifications and Back (2026-12-18)

Facebook now ignores individual alerts and notification settings when choosing the Notifications tab and reading its badge. Returning to notifications.php uses the same styling as the standard list.

## QF-FB-APP-009 — Facebook unread badges (2026-12-18)

Facebook unread badges stay visible while typing or viewing a dialog. Tabs recheck the live navigation row before opening a destination.

## QF-FB-APP-008 — Facebook Create and Photo (2026-12-18)

Create and Photo ignore stale feed controls, unrelated upload labels and rapid repeat taps. Photo detects reconnected media inputs.

## QF-131 — Music dock track changes (2026-12-18)

The music dock now uses visible track details when providers keep hidden copies of the previous song. A tap for the previous song is rejected when the current title changes.

## QF-130 — Drafts in reused search fields (2026-12-18)

Website search and player shortcuts now protect unsent messages in fields that retain their search type when repurposed for chat or comments.

## QF-129 — Mini-player handoff (2026-12-18)

Mini-player controls now defer to another video in fullscreen or Picture in Picture even before the page reports the change.

## QF-128 — Episode and subtitle panels (2026-12-18)

Episodes and Audio & Subtitles shortcuts leave expanded panels open and reject controls that now point to another panel. Player episode shortcuts also check for a changed video.

## QF-127 — Live TV guide shortcuts (2026-12-18)

Live TV shortcuts now leave expanded guides open and reject stale player controls after a channel or panel change. Site-wide guide links remain available.

## QF-126 — Streaming shortcuts and Facebook Create (2026-12-18)

Facebook Create and Photo recheck controls before pressing them. Streaming shortcuts protect unsent drafts while keeping subtitle buttons available. Shortcuts reject faded, untappable containers and unresolved labels.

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
