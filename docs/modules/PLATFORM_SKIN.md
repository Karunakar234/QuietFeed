# Platform Skin (YouTube, YouTube Music)

## YouTube feed cards (2026-12-30)

YouTube v15 applies extra card styles on / and /feed/subscriptions. History navigation updates the existing stylesheet scope in place. Metadata text can shrink and wrap alongside the avatar and menu. Feed rules preserve the original anchors, duration, progress width and video fit. Watch, Search and Shorts retain the base skin.

## Facebook shared header correction (2026-12-27)

Facebook's app-style layout now composes `browserTopBar`/`WebTopBar`, exactly like the other providers, with its Groups filter control below. The shared provider-button model carries Facebook's notification badge and profile artwork; create and photo actions keep their existing destinations. No runtime path mounts the legacy capsule header.

## Playback and navigation recovery (2026-12-27)

`PlatformScreen` measures the toolbar alone. Inline video reserves its height as padding and documents use scroll insets. Search overlays both. `UnifiedFooter` placement is already included in the measured YouTube clearance. Edge-to-edge Close remains tappable while scrolling. Media failures leave page controls accessible and do not replace navigation errors.

## Pinned provider header (2026-12-27)

The shared header stays mounted while browsing and watching inline, including Reels. Video pages reserve its measured height as top padding. Browsing pages keep their top inset during footer scrolling. This supersedes the compact `streaming.close` toolbar. Page Shortcuts remain in the provider menu. Explicit edge-to-edge layouts retain their own controls.

## Close on streaming pages (2026-12-27)

`PlatformScreen.streamingShortcuts` exposes `streaming.close` alongside Page Shortcuts. It calls the same `close()` as the header, independent of playback and navigation history. The toolbar remains hidden in fullscreen and mini-player mode.

## Sapphire provider header runtime audit (2026-12-26)

A signed-out simulator pass found that provider page colour could overwhelm native material: YouTube, YouTube Music and Spotify appeared dark, while Netflix and Prime Video appeared saturated blue. The native surface now supplies its own pearl gradient under Liquid Glass, keeps provider colour at the edge, and does not reserve a disabled Back slot. Instagram already matched the pale treatment. Prime still shows its original header beneath the native capsule on the signed-out page, and Spotify keeps provider-owned bottom chrome; neither is hidden until QuietFeed has a verified equivalent for every exposed action. Post-fix screenshots remain pending because the simulator log volume filled.

## Unified footer (2026-12-27)

`UnifiedFooter` is the only QuietFeed footer implementation. Home, Filters, Blocking, Stats, Library, Settings and every registered provider supply `UnifiedFooterItem` values to it. `UnifiedFooterMetrics` owns height, width, margins, bottom distance, radii, padding, icon spacing, touch targets and the mini-player gap; `UnifiedFooterStyle` owns the shared Sapphire surface, selection capsule and placement. Providers keep their existing routes, selected states, profile artwork and badges. Providers without verified destinations automatically use Home, Search, Save and Filters. Plex remains unregistered/reference-only, so no non-working launcher was introduced; a future registered provider inherits the fallback footer automatically.

The music dock uses the same width ceiling and sits 8 pt above the footer clearance. Keyboard, fullscreen, video-page and immersive visibility rules are unchanged, and hidden footer views are not built or exposed to accessibility.

## Sapphire provider docks (2026-12-26)

The provider bottom bars now use `UnifiedFooter`, a pearl Liquid Glass dock with a white upper edge and a lavender shadow:

| Bar | Used for | Change |
| --- | --- | --- |
| `labeled` | Most providers | Icon over label; the selected tab gets a filled sapphire icon and a semibold label |
| `capsule` | Instagram | Icon-only with 22 pt icons; the selected icon is filled sapphire; the old tinted pill is removed |

Unchanged:

- Facebook's `glassLabeled` bar and YouTube's classic graphite bar.
- Destinations, actions, badges, the selected accessibility trait, keyboard and video-page hiding.

A selection haptic now fires whenever the selected tab changes, as Facebook's bar already did.

## Sapphire provider headers (2026-12-26)

`PlatformHeaderStyle.treatment` decides how `WebTopBar` looks:

- **Integrated:** every provider, including Facebook, Instagram and ones added later, uses the lighter bar. It drops the capsule for a pearl fade that keeps the wordmark legible over scrolled pages.

All headers:

- Show the provider's name next to its mark as a wordmark (`showsWordmark`). It uses the system font in a colour close to the brand (`ProviderWordmark`). It never shows an account name or status. When space is tight, only the symbol shows.
- Put Search, provider profile and Close on 38 pt crystal discs, with 44 pt tap targets.
- Keep the control order: verified provider controls, Search, profile, Close.
- Keep Back, page actions and the account panel unchanged.

Exceptions and unchanged behaviour:

- YouTube's classic graphite chrome keeps its graphite capsule and plain icons.
- There is still no local avatar (QF-GLOBAL-SKIN-004). Profile appears only where the provider's own control is verified (YouTube and YouTube Music).
- Facebook and Instagram keep their verified provider controls in the shared integrated header.

## Sapphire glass (2026-12-25)

[Sapphire glass targets and per-provider interactions](../prompts/SAPPHIRE.md). ObsidianGlassPalette now supplies a light palette to SwiftUI and the YouTube skins. RoundedContent handles eligible social, music and streaming elements in place. Only a sampled light body receives the pearl canvas. Provider-owned catalogs, tabs and actions remain dependent on real markup.

## QF-159 — Discussion search and parked shortcut ownership (2026-12-19)

WebsiteSearch traverses complementary landmarks and named asides as well as existing region/search landmarks; exact discussion labels (“Stream Chat”/“Chat” on Twitch, “Comments”/“Episode Comments” on Crunchyroll) make nested generic search local during discovery and after focus. SiteShortcut excludes non-heading actions wholly outside the horizontal viewport at discovery and selection. Vertically scrolled global navigation and headings remain available; player controls retain both-axis intersection checks. PageCheck excludes post-local controls using the same structural selector as the search bridge, without reading field values; its positive flags remain observations, not a guarantee of search handoff.

## QF-158 — Named guide and language search scopes (2026-12-19)

WebsiteSearch now walks named HTML sections as well as explicit region, tabpanel and search landmarks. Exact language-panel labels apply to regions and tabpanels; exact guide-only labels on Tubi and Pluto TV include “Search this guide.” A nested generic search is still local if the outer scope is local, including after focus. PageCheck launcher observations reject form-owned buttons and links with unsafe origin, target or download attributes; diagnostics remain boolean-only and do not read drafts or execute actions.

## QF-157 — Regional catalog search readiness (2026-12-19)

WebsiteSearch waits within the existing bounded polling loop if the discovered search launcher is already aria-expanded=true. Explicit searchbox semantics remain language-independent, but an unresolved or empty aria-labelledby reference is rejected rather than overwriting a recycled field. Both discovery and post-focus revalidation reject aria-readonly=true; PageCheck applies the same read-only check without reading values. No provider-specific routes or media controls are added.

## QF-156 — Streaming panel ownership and page health (2026-12-19)

SiteShortcut snapshots weak references for mounted aria-controls targets, alongside the raw ID list and whether the target is a heading. A reused ID with a different panel, disappearing/appearing panel, or changed heading/action behavior requires a fresh menu. PageCheck now loads the existing ClosedDialog helper in the isolated client world, treating active role-only and zero-size entering dialogs as obstructions. Ordinary candidate visibility rejects fully transparent wrappers; explicit test-ID preview videos do not produce video/playing/PiP observations. Outputs stay fixed booleans, with no field values or actions.

## QF-155 — Streaming search launchers and shortcut media ownership (2026-12-19)

WebsiteSearch evaluates origin, draft, target and download constraints for each anchor during launcher discovery, allowing an existing safe button to be chosen when an earlier candidate is unsafe. SiteShortcut uses shared renderedMedia and shownDialog checks to exclude retained invisible videos and trailers inside closed/offscreen dialogs from player ownership. The selection still rechecks the current player and video, blocks multiple eligible videos and refuses visible dialogs. No new provider routes, media actions or restrictions are introduced.

## QF-154 — Music search scope and dock visibility (2026-12-19)

WebsiteSearch rejects explicit playlist/queue/library/collection-scoped search labels at the input or enclosing landmarks on Spotify, Pandora and Amazon Music, preserving global catalog search. PlayerAction rejects a mismatched provider origin before invalidating the current token; restricted pages and modal checks still invalidate on the correct origin. Visibility follows open shadow hosts as well as parent elements, rejecting fully transparent controls even when pointer events remain enabled. No provider media, queue, account or navigation API changes.

## QF-153 — Social provider search scope and shortcut ownership (2026-12-19)

WebsiteSearch now checks explicit local search labels on all enclosing search landmarks, regions and tab panels, rather than only the closest search landmark. This preserves post/reply/conversation boundaries even when a nested generic search box or launcher masks the outer label and when focus changes the surrounding scope. Existing language-panel and Tubi/Pluto guide semantics remain guarded. SiteShortcut rejects mismatched origins before clearing or consuming menu state. Provider routes, requests, controls and credentials are unchanged.

## QF-152 — Search and shortcut ownership (2026-12-19)

WebsiteSearch refuses a mismatched origin before updating its request token or ending the previous presentation. On the matching origin, the previous cleanup runs before checking restrictions, removing old YouTube/Music header overrides even when a same-document account page denies search. Search and SiteShortcut reject targets inside opacity-zero ancestors even if pointer events are enabled. This changes candidate visibility only; the conservative shared ClosedDialog rule continues treating entering modals as obstructions. SiteShortcut rejects a mismatched selection request before guards that consume a pending menu; a matching selection still rechecks the page, dialog, draft and target. No new provider search routes were enabled. Native async callback scheduling and signed-in DOM changes remain unverified.

## QF-138 — Media reloads (2026-12-18)

SiteShortcut captures loadstart and emptied once per document. A weak set records changed media for the pending menu. A new menu starts fresh and unrelated previews do not invalidate the active player.

## QF-137 — Live guide search (2026-12-18)

WebsiteSearch checks English guide and channel search labels on Tubi and Pluto TV. It walks enclosing search regions and tab panels so a nested search box does not mask the guide label. It checks the field again after focus.

## QF-136 — Catalog search and subtitle tabs (2026-12-18)

WebsiteSearch checks explicit English language search labels and enclosing audio or subtitle tab panels before and after focus. SiteShortcut rechecks the panel target before treating a tab with aria-selected=true as already open.

## QF-135 — Shortcut navigation (2026-12-18)

SiteShortcut installs one pair of popstate and pagehide listeners per document. They clear the pending menu even if the provider reuses the player and URL. Selection consumes a matching request before URL validation. A mismatched request ID leaves a newer menu available.

## YouTube card polish (2026-12-18)

v11 keeps outer card menus unclipped, clips preview wrappers at the top and restores overflow in fullscreen. Thumbnail sources, captions and video fit remain provider controlled. PlatformScreen reserves measured tab height outside the WebView instead of adding another bottom scroll inset.

## Facebook feed rows and search (2026-12-18)

FacebookChrome marks separate vertical list rows for the composer and Stories. RoundedContent fits fixed widths to the post gutters and uses a 22px clipping radius without changing horizontal overflow. Search fields use pill corners.

## YouTube and Music graphite surfaces (2026-12-18)

The v10 YouTube and Music adapters own their card corners while installed. RoundedContent falls back on unskinned pages. Native bars use GraphiteCapsule with accessibility variants. Only recognized Shorts shelf children receive horizontal snapping. Provider playback and media sources stay untouched.

## QF-134 — Search cancellation and music controls (2026-12-18)

WebsiteSearch rechecks cancellation and request identity after dispatching input. PlayerAction invalidates the dock snapshot on popstate and compares the YouTube Music source locally. Swift receives no media source URL from this check. Ordinary playback progress keeps the same token.

## Facebook mobile card sizing (2026-12-18)

RoundedContent excludes marked Facebook mobile posts from shared margins. For near-viewport inline pixel widths it applies CSS zoom to the whole post with automatic side margins and 24px total clearance. Recalculate when list width or inline dimensions change. Open menus, dialogs and editors release clipping. Short video routes skip these rules.

## Rounded provider content (2026-12-18)

WebModel loads RoundedContent.js at document end for configured provider hosts and their mobile or www variants. CSS applies 22px post corners (18px on LinkedIn feed and job cards, QF-185), 16px tiles and 14px media edges with highlights and shadows. Short-video players (Reels, Shorts, TikTok) stay flush with no rounding (QF-175). Social feed cards receive 12px gutters outside short video routes. No media cropping, DOM wrapping or playback actions. Native and document fullscreen suspend the treatment. Sensitive routes are excluded. Existing provider-specific skins remain in place.

## QF-133 — Conversation search and Messages shortcuts (2026-12-18)

WebsiteSearch checks explicit English conversation, chat and recipient search labels before and after focus. Ordinary people search stays available. Messages uses the shared aria-controls and aria-expanded checks without binding the shortcut to a video.

## QF-FB-APP-018b — Facebook live markup (2026-12-18)

Live m.facebook.com markup, observed on the iPhone 17 simulator on 2026-12-18:
- Tabs are `div[role=tab]` inside a `role=tablist`, labelled "Friends, 2 of 6". `tabLabel()` removes only a trailing position before matching or counting.
- The `MScreen` container carries `data-theme-color` (#242526 in Dark mode). `pageTone()` reads it first and falls back to text colour.
- Posts are `[data-tracking-duration-id]` units directly inside `[data-type=vscroller]`, as relatively positioned flex items. They get vertical margins, 18 pt corners and a dark #171E27 surface, with no side margins or clipping.
- Story tiles are `role=button` tiles labelled "View …'s story. N unseen stories". Only the label's shape is checked, and names are never read. `syncStories()` marks them and their sibling tiles with `data-quietfeed-story` (value `unseen` when Facebook says so), plus `-positioned` when the tile is already positioned. Unseen tiles get a cyan ring through `::after`.
- The semantic article and main selectors remain as fallbacks.

## QF-FB-APP-018 — Facebook reference design (2026-12-18)

- **Footer:** `facebookDefaultFooterIDs` is home, reels, friends, groups, plus More (`line.3.horizontal`). It is used only while nothing is stored, so saved orders are kept. More no longer counts Notifications, which the header bell shows. Home and Reels use their own titles; Notifications keeps "Alerts" when pinned.
- **Groups chips:** the Friends/Groups segment is gone. `facebookGroupsFilters` (Feed, Your groups, Discover) renders as chips in `GlassSegmentedControl`. `facebookGroupsFilterID` picks the selected chip from the path. `WebModel.facebookGroupsFilter` calls `FacebookChrome.js` `groupsFilter`. That function presses only exact-label controls or root links outside posts, dialogs, menus and forms, returns `scroll` on the current view and honours draft and sheet blocks. `missing` opens the view's path in place.
- **Header and bar:** `FacebookGlass` is #18232F at 92% with a white hairline. The header is about 54 pt tall with a title3 semibold title. The Reels header has no Search and sits over a top fade. The bar rows are 58 pt.
- **Page styling:** `data-quietfeed-facebook-tone` is read from Facebook's text colour, which QuietFeed never changes. Under dark tone the page background is #090F16 and cards are #171E27. The `groups` surface shares feed cards at 18 pt. Stories use 16 pt. Post actions are transparent with 12 pt corners and 44 pt height.

## QF-FB-APP-017 — Facebook Pages and Events (2026-12-18)

`FacebookChrome.js` treats `pages` and `events` as root-only destinations. Links with item or category queries, individual pages, individual events (`/events/<id>`, `?event_id=`) and list sub-paths like `/events/calendar` never become the shortcut or contribute its badge. Button labels must be exactly "Pages" or "Events" plus an optional unread count. `/pages` sets the `pages` surface, which styles top-level list items and articles in main as spaced glass cards. Event lists set the `events` surface, which styles numeric event links as cards. Individual pages and events use the generic `section` surface. Nested controls, dialogs and menus stay unstyled. Reselect on an individual page or event opens the list, and Back restores list styling and scroll reselect.

## QF-FB-APP-016 — Facebook Menu and Saved (2026-12-18)

The More sheet filters Menu and Customize Tabs alongside destination matches. Pinned destinations remain searchable. The Facebook bridge validates Menu and Saved roots before selection. Recognized Saved links inside main content use rounded cards, excluding dialogs and article content. Collection names remain on the provider page.

## QF-FB-APP-015 — Facebook Video and fullscreen (2026-12-18)

Watch shortcuts require a section root or recognized Video label. The Facebook scripts listen for native WebKit fullscreen events in capture phase. Navigation and Reel commands pause during fullscreen. Entry cancels pending replay and drops the portrait crop. Exit schedules a fresh scan. PlatformScreen restores the header and insets on fullscreen exit.

## QF-FB-APP-014 — Facebook Marketplace (2026-12-18)

Marketplace browse, search and category pages use scoped styles for recognized listing links and labeled filter controls. Item pages and dialogs keep provider styling. The tab requires the Marketplace root. Search focuses a qualifying provider input or activates a labeled non-submit button. Without a local control, filtered pages return unavailable. Provider history and filter state remain with Facebook.

## QF-132 — Post and comment search (2026-12-18)

WebsiteSearch checks English labels, referenced labels, placeholders and titles on search fields, launchers, dialogs and their search regions. It checks fields again after focus. A post search dialog blocks handoff to the header behind it. Providers retain control of their own local searches.

## Facebook feed styling (2026-12-18)

The Facebook Home stylesheet adds 12px vertical margins to semantic post cards, 18px Story corners and 44px minimum heights to recognized Like, Unlike, Comment and Share buttons. Styling follows the existing surface attribute and does not copy content or intercept taps. English labels are used for actions. Unrecognized markup retains provider styles.

## Facebook screenshot review (2026-12-18)

Facebook adds dark capsule backing and edge gradients outside Reels. Create and Alerts are separate. The active portrait video uses object-fit cover inside a vertical snap item when already near full size. Only absolutely positioned players expand to viewport height. Cover is removed on dismissal, rotation to landscape, opening comments and leaving the route. Embedded black borders or clipping by parent wrappers can still leave a gap.

## QF-FB-APP-013 — Facebook Groups and feed navigation (2026-12-18)

Groups links must pass the section root check before supplying a tab or badge. Buttons labeled Groups or Groups feed may include new or unread counts. Individual posts retain provider navigation and history.

## QF-FB-APP-012 — Facebook Friends and requests (2026-12-18)

Friends and Profile links must pass the section root check before tab selection. The Friends button matcher excludes audience controls and request actions. English Friends labels can announce a request count without the word new. Existing localized unread labels still use the shared parser.

## QF-FB-APP-011 — Facebook Messages and unsent replies (2026-12-18)

Messages uses the section root check before extracting badges or caching controls. Facebook passes an optional input matcher to the shared draft guard for text inputs named body or showing Aa on conversation routes. The matcher excludes search regions. Draft values stay on the page.

## QF-FB-APP-010 — Facebook notifications and Back (2026-12-18)

Only notification list anchors passing the section root check can supply tab actions and unread counts. Notification buttons must have a tab label with an optional count. The existing popstate handler refreshes the toolbar after Back. Facebook retains control of individual alert links and browser history.

## QF-FB-APP-009 — Facebook unread badges (2026-12-18)

The Facebook bridge suspends badge reports while editing or viewing a sheet if the URL, row and linked controls are still present. Explicit refresh invalidates the report. Title changes trigger discovery. The bridge rejects faded, noninteractive rows and rechecks destinations before clicking.

## QF-FB-APP-008 — Facebook Create and Photo (2026-12-18)

Create and Photo are scoped to recognized feed roots. A Photo label must still own an enabled media-compatible file input. Hidden file inputs are supported. The bridge reads no files. Duplicate launches on the same control are suppressed for 450 ms. Attribute changes trigger another discovery pass.

## QF-131 — Music dock track changes (2026-12-18)

PlayerAction checks duplicate metadata in the player bar and its open shadow root using the existing visibility test. A single match still works in compact layouts. The displayed title and the link used to validate the playback command come from the same title element.

## QF-130 — Drafts in reused search fields (2026-12-18)

PageDraft checks search inputs for an explicit English composer prompt or an exact Message, Reply or Comment label. A name alone is insufficient for these fields. Message search remains eligible. Website search repeats the check after focus, and navigation shortcuts recheck drafts before selection.

## QF-129 — Mini-player handoff (2026-12-18)

MiniVideoStatus checks other videos in the same document for WebKit fullscreen and Picture in Picture before toggling playback and after play resolves. It leaves both videos untouched when a competing presentation is already active. The original pinned video remains the only eligible target.

## QF-128 — Episode and subtitle panels (2026-12-18)

Episodes in a recognized player reuse the media identity checks. Episodes and Audio & Subtitles now check aria-controls and aria-expanded like Live TV. Global episode links remain independent of the current stream.

## QF-127 — Live TV guide shortcuts (2026-12-18)

Live TV controls within recognized player containers reuse the playback shortcut checks for media identity, source, previews, interruptions and viewport position. Selection rechecks the player context and aria-controls value. A guide reporting aria-expanded=true already satisfies the request. Global links outside a player remain independent of the media.

## QF-126 — Streaming shortcuts and Facebook Create (2026-12-18)

Facebook composer discovery and activation use the same control checks. A form submit or reset action cannot stand in for Create or Photo. A replacement photo label must be rediscovered before use. Streaming shortcuts recheck PageDraft on selection and suppress links and episode changes during edits. In-player subtitle and skip buttons remain eligible. All shortcut labels with aria-labelledby require complete references.

## QF-FB-APP-007 — Facebook Search focus and return (2026-12-17)

FacebookChrome tracks the active search field or a pending header for up to 1.2 seconds after a launcher press. It uses DOM events and the existing observer. Back, page hiding, modal and editor checks prevent late focus. Blur allows 300 ms for refocus. Existing results fields retain their values and selections. No query is sent to the native bridge.

## QF-FB-APP-006 — Facebook section navigation (2026-12-17)

PlatformTabs maps Watch to Video for selection only. WebModel allows scrolling only on a matching destination outside locked items and Reels. FacebookChrome checks draft and dialog guards first, then checks the live path and query. Nested routes and unknown query keys use normal navigation. A provider link pointing at an item cannot stand in for a section root. The native scroll response is discarded if navigation changed.

## QF-FB-APP-005 — Facebook tab customization (2026-12-17)

FacebookMoreSheet and FacebookTabEditor share the stored tab binding and FacebookPinChoices. At capacity select a specific tab to replace. An outdated replacement ID leaves the saved order intact. More offers card context actions and accessibility actions, single-column cards at accessibility sizes, and a pinned indicator in search.

## QF-FB-APP-004 — Facebook draft protection (2026-12-17)

FacebookChrome runs inside a private scope with ClosedDialog and PageDraft. The page returns an action status only. WebModel allows a known Facebook URL fallback only for an explicit missing destination in the same navigation generation. The static English composer prompt is exempt from draft detection only on a noneditable launcher. Draft content never enters the native result.

## QF-FB-APP-003 — Facebook shortcuts and Reel controls (2026-12-17)

Home offers Create while Facebook exposes its composer. Revalidate the control and dialog state at tap time. Keep the original composer available. More searches all destinations including pinned ones, while the default grid omits pins. Feed outlines apply to semantic articles only in app-style mode. Hidden and background Reel controls stop fetching snapshots. The page rejects playback actions at half visibility or less and while dialogs are open.

## QF-FB-APP-002 — Facebook glass navigation and Reels controls

Facebook's default bar uses four labelled destinations—Feed, Video, Friends and Alerts—plus More, keeping labels readable on narrow iPhones. Friends and Groups share a Discover segmented control. More presents unpinned destinations in a stable order and keeps Messenger and Settings outside the pinnable set. Reels read only position, duration, paused and muted state from the visible provider video; QuietFeed's glass controls invoke bounded play/pause, seek, skip and mute commands on that video. A one-time note links to Facebook's own Dark mode rather than recolouring provider content.

## QF-124 — Single-line message drafts (2026-12-17)

WebModel prefixes website search and page shortcuts with ClosedDialog.js and PageDraft.js. The shared draft check recognizes text inputs with English message, reply or comment labels, referenced labels, placeholders or matching names. Search rechecks the field after focus. Existing in-page search remains available without following a link. Other languages and unlabelled fields require further evidence.

## QF-123 — Reddit and Threads dialog transitions (2026-12-17)

Website search and page shortcuts use shownDialog from ClosedDialog.js for individual dialogs, as does the Reddit header inside a private script scope. A zero-height wrapper can contain fixed controls. Opacity zero alone does not close a sheet while it accepts taps. Search can still target an eligible field inside a provider search dialog. Media callers retain the existing shownModal selector.

## QF-122 — App prompt dismissal (2026-12-17)

For Instagram, Facebook and TikTok, recheck the promotion, its layer and the dismissal control after each synthetic pointer or mouse event. If interrupted, leave that dialog node alone for the rest of its lifetime, including fallback hiding. Skip dialogs inside editors and release hidden prompts when their aria-label changes to Comments or Sign in. Tests use simulated pages with English labels.

## QF-118 — One closed-dialog rule (2026-12-14)

Edit the closed-dialog rule only in `Scripts/ClosedDialog.js`. `WebModel.closedDialogSource` is prefixed to `siteShortcutScript`, `playerActionScript` and `miniVideoStatusScript`, and interpolated as `\(Self.closedDialogSource)` into the setMiniPlayerMode and startPictureInPicture literals. JS tests load it the same way: the `extract()` helper substitutes the interpolation. This supersedes the QF-117 note about editing five copies.

## QF-117 — Closed-dialog contract (2026-12-14)

To change the closed-dialog rule, edit all five `shownModal()` copies (SiteShortcut, PlayerAction, MiniVideoStatus and two WebModel.swift literals) identically; `every shownModal copy is the same code` enforces this. The related ancestor checks in SiteShortcut `displayed()`, PlayerAction and WebsiteSearch/PageCheck `visible()`, and FacebookReels `dialogVisible()` are not text-identical, because their scope differs. Their behaviour is covered by the per-provider fixtures.

## QF-116 — Reels sheets that close without leaving (2026-12-14)

`FacebookReels.js` `dialogVisible()` follows `shownModal()` with one difference: it covers `[role="dialog"]` as well as `[aria-modal="true"]`, and still excludes QuietFeed's own app-prompt marker. Its MutationObserver now also watches `aria-hidden`, `inert`, `class` and `style`. Those changes schedule a pass only when the changed node is, contains or sits inside a sheet. The closed-dialog rule now exists in seven places (five `shownModal()` copies, SiteShortcut `displayed()` and the Reels check). A shared source is the next cleanup.

## QF-115 — Search after sheets close (2026-12-14)

`visible()` in `WebsiteSearch.js` and `PageCheck.js` now applies the same ancestor rule as `shownModal()` and `PlayerAction.js`: stop at `display: none`, or at `opacity: 0` combined with `pointer-events: none`. This affects dialog detection, field lookup and launcher lookup. A wrapper with opacity 0 that still takes taps keeps its dialog open.

## QF-114 — Music controls after closing panels (2026-12-14)

In `PlayerAction.js`, `visible()` also rejects elements with an ancestor that has `display: none` or combines `opacity: 0` with `pointer-events: none`. `shown()` adds an on-screen test and is used for every control lookup, press and tab search. YouTube speed still uses `visible()` for videos, so a scrolled-away watch player keeps working.

## QF-113 — Panels closed with visibility (2026-12-14)

`shownModal()` treats computed `visibility: hidden` as closed when `html.quietfeed-mini-player` is absent. When it is present, it does so only if `window.__quietFeedMiniClosedModals` holds the dialog with an identical `className|style` snapshot. `setMiniPlayerMode` fills that WeakMap before adding the mini class, only on the first enable, and deletes it on disable. A dialog first shown during mini mode, or changed since the snapshot, counts as open.

## QF-112 — Faded sheets after closing (2026-12-14)

`shownModal()` and SiteShortcut's `displayed()` stop at any node in the ancestor chain that has `display: none`, or that combines `opacity: 0` with `pointer-events: none`. Opacity alone does not close a dialog, because sheets fade in from 0 while taking taps. Mini mode uses only visibility, so it does not trigger this rule.

## QF-111 — Offscreen drawers after closing (2026-12-14)

`shownModal()` (SiteShortcut, PlayerAction, MiniVideoStatus, setMiniPlayerMode, startPictureInPicture) treats a modal with a non-zero width wholly left or right of the viewport, or a non-zero height wholly above or below it, as closed. A zero-size wrapper at the edge stays open. SiteShortcut's role=dialog check also requires the dialog to intersect the viewport. A partly visible drawer still blocks.

## QF-110 — Streaming panels after closing (2026-12-14)

`SiteShortcut.js` uses `displayed()` (no display:none on the element or an ancestor) when counting player videos and when deciding whether a role=dialog blocks shortcuts. A shown panel still blocks, and reopening it between discovery and selection invalidates the pending shortcut. A player whose only video is hidden still offers no playback shortcuts.

## QF-109 — Social drafts and dialog return (2026-12-14)

Social Page Shortcuts return nothing while a visible, enabled textarea, contenteditable or textbox holds text other than whitespace or zero-width characters. The check runs on both discovery and selection, so text typed after the menu opened still blocks navigation. Website search refuses a search link (not an in-page search button) while such a draft exists, on every provider. The open-modal guard in SiteShortcut, PlayerAction, MiniVideoStatus, setMiniPlayerMode and startPictureInPicture uses `shownModal()`. It ignores `dialog[open]` and `[aria-modal="true"]` that are hidden, inert, aria-hidden or under a display:none ancestor, and still treats a zero-height modal as open. Visibility is ignored because mini mode hides the rest of the page with it.

## QF-107 — Search and navigation recovery (2026-12-14)

Website search cancels pending focus and query delivery on popstate and pagehide, even at an unchanged URL. YouTube and YouTube Music remove the temporary header style on those events. Reddit header actions wait for visible dialogs to close and ignore hidden dialogs.

## QF-106 — Chat and playback transitions (2026-12-14)

Website search ignores fields and launchers inside role="log" containers. Page Shortcuts exclude links, headings and controls inside those logs on discovery and selection. Chat widgets without this role need separate live review.

## QF-103 — Website search labels (2026-12-14)

Website search resolves plain text aria-labelledby references in order. A referenced launch button must read Search or Open Search. Generic text fields with references must have a complete Search label, rechecked after focus. Explicit search inputs and searchbox roles still support localized names. Other localized launchers may require manual navigation.

## QF-102 — Referenced control labels (2026-12-14)

Page Shortcuts resolve aria-labelledby text in ID order during discovery and selection. Website search uses the same precedence for dialog titles. Empty referenced text suppresses the action when IDs are specified. These checks support plain text labels only and do not compute the full accessibility tree. Checked controls and radio or checkbox menu items are excluded from shortcut actions.

## QF-101 — Streaming shortcut selection (2026-12-14)

Skip Intro, Skip Recap, Next Episode and Audio & Subtitles recheck the player container, control and any associated video and current source before acting. A visible streaming dialog invalidates pending selection. Hidden and marked preview videos are excluded. Multiple eligible videos suppress playback shortcuts while leaving library navigation available. A toolbar without an exposed video can only be checked against its controls and container. Same-element changes with an unchanged source and page URL may be indistinguishable. No media URLs are sent to Swift by this bridge.

## QF-100 — Social search and draft protection (2026-12-14)

Social Page Shortcuts exclude feed and editor descendants on discovery and selection. An open editor dialog invalidates pending navigation. Hidden drafts leave ordinary controls available. X, Threads and LinkedIn were checked with simulated pages.

## QF-099 — Social dialogs and navigation (2026-12-14)

Facebook and Instagram release promotion markers when the site reuses a dialog. Their prompt script and the TikTok bridge leave dialogs with media, forms, editors or nested dialogs alone. A fixed wrapper containing a separate dialog cannot supply its dismissal control. TikTok requires a named dismissal action before pressing. Reddit checks that menu and search remain eligible inside the same header, restores the provider row if discovery fails and declines navigation behind an open modal.

## QF-096 — Phase 11 provider privacy (2026-12-14)

Page shortcuts invalidate cached selections on a restricted page or blocking dialog. Search, shortcuts and health checks recognize sensitive path segments, hash routes and credential or payment inputs. This conservative policy can also suppress controls when providers preload hidden password fields. Validate on device before promoting any provider status.

## QF-094 — Phase 9 adaptive layout (2026-12-14)

The shared provider header and bottom tabs use centered width limits and at least 44 points of control height. In short windows the keyboard temporarily collapses the header during search. Website suggestions, notices and recent searches scroll under the field.

## QF-091 — Phase 8 platform health (2026-12-13)

Open Platform Health from the platform menu or immersive controls. On a streaming video page, long-press Page Shortcuts or use its Platform Health accessibility action. Check current page runs once. After changing playback or opening search, use Check again to refresh. The privacy-safe summary remains separate.

## QF-089 — Phase 6 system playback (2026-12-13)

For YouTube Music, open a playing video and choose Picture in Picture in Page Actions. Audio-only tracks stay in the music bar. Twitch, Tubi and Pluto TV also expose PiP beside the in-app shrink control when video hides the toolbar. The two presentations remain separate.

## QF-088 — Phase 5 streaming mini-player (2026-12-13)

When the streaming toolbar hides, Shrink to Mini Player sits beside Page Shortcuts outside native fullscreen. Tap the minimized picture to reveal playback, expand and close. With VoiceOver active the buttons stay visible. Expanding removes the temporary layout and the injected style element.

## QF-087 — Phase 4 music controls (2026-12-13)

From Page Actions, choose Shrink to Mini Player during playback. Tap the track to expand. Pandora offers My Collection and Stations. Amazon Music offers Open Website Queue, Your Library and Playlists. These commands look for existing website controls and report when a destination is unavailable.

## QF-086 — Phase 3 streaming and social controls (2026-12-13)

Use Search in the capsule or Page Actions. Without an enabled route, submit hands the text to a compatible field on the configured base host. The bridge never submits the form. A full document navigation may require another attempt. Page Shortcuts recognizes English navigation labels for Messages, Notifications, Saved and Following. An immersive layout can expose the actions from the Close menu.

## QF-085 — Phase 2 playback and search (2026-12-13)

Expose website search for suggestions and restore the surrounding controls on dismissal. Track native video and document fullscreen independently on YouTube. Keep music playback in the same WebView when minimizing. Show the compact player above Home and expand it by tapping the track. Queue, lyrics and playlist actions depend on provider controls.

## QF-083 — Search privacy, library and playback (2026-12-13)

Settings → Search → Search privacy by platform controls local recents. Website history is separate. Old unscoped queries stay hidden until cleared. A standard search must finish loading the matching URL with a successful HTTP response to enter the current account’s recents. Redirects can therefore omit entries. Query edits, cancellation and route changes invalidate pending website handoffs. Diagnostics report status without text. Retry resets the attempt count and reuses a pending app destination.

## QF-SEARCH-082 — Search and media controls (2026-12-13)

Tap Use website suggestions to hand input to a visible site search field on the platform’s HTTPS host. With text present, the button explicitly sends that query to the site. The website owns results and suggestions. The bridge neither submits forms nor reads suggestion text. Unsupported pages keep the native search bar. Experimental routes require explicit opt-in or the existing DEBUG launch argument. Shortcuts keep the verified route list.

## QF-SEARCH-081 — Local search history

PlatformSearchBar ranks recent searches by prefix then substring, preserving recency within each group. The list scrolls after three rows. Remove one query with its labeled x button or clear this platform’s history with the field empty. Changing platform resets the search view. No autocomplete service is contacted.

## QF-PROVIDER-080 — Shared platform switcher

`PlatformSwitcherSheet` uses the same provider marks as Home, including five new streaming lettermarks. Search terms match the name and registry ID locally in any order. Clearing the query restores registry order. The immersive Close menu and standard platform menu both route selection through the existing Focus-aware handler.

> Updated 2026-12-07 for QF-OBSIDIAN-SKIN-003. That task supersedes the visual-only rule where the targets require it: QuietFeed's bottom navigation is back, the provider's YouTube bottom bar is hidden, and YouTube feed cards are inset. The compact single-row header (phase 3) is the next task.

**Purpose:** Give the original YouTube and YouTube Music interfaces the QuietFeed Obsidian Glass appearance, changing only the skin. Every provider header, footer, navigation tab, menu, account control, search control, and playback control stays in its original place with its original behavior (QF-PLATFORM-SKIN-002).

## QF-SOCIAL-019 — Facebook app-style default

Facebook defaults to the immersive provider layout only when the person has not made a layout choice. This follows the supplied native-app reference: Facebook's own top header and feed remain visible, while a fully recognized provider navigation row is represented by QuietFeed's bottom Obsidian Glass bar. QF-SOCIAL-021 draws that bar as the app's floating capsule (`PlatformNavigationBar.Style.capsule`): icon-only tabs in `PlatformTabs.facebookFooterIDs` order with a tinted selected pill; titles remain VoiceOver labels. QF-SOCIAL-022 adds `FacebookHeader` at the top in that layout, a floating capsule (Back when available, the "f" mark → Home, Search, Menu, Close; long-press Close for page actions; QF-SOCIAL-023 removed Facebook's floating Back/Close pair); QF-SOCIAL-033 applies the full-screen page with floating header/footer (`usesFloatingChrome`, `chromeHidden`, `WebModel.setOverlayInsets` → `obscuredContentInsets`) to every app; QF-SOCIAL-031/032 make every platform capsule (header, footer, floating controls) see-through clear Liquid Glass with a border in that platform's `PlatformAccentProvider` colour (`platformTintedGlass`, `platformCapsuleGlass`); QF-SOCIAL-029 slides the bars away while scrolling down (`isImmersive && isScrollActive`, not under VoiceOver) and pads the header below the status bar; QF-SOCIAL-028 puts everything on one capsule line and drops the "f" mark; QF-SOCIAL-027 adds the composer to the header (`WebModel.FacebookComposer`; avatar limited to `*.fbcdn.net` over HTTPS, never stored or logged; Facebook's row hidden via `data-quietfeed-facebook-composer`) and moves Back to a floating button above the footer; QF-SOCIAL-025 makes the page full-screen with both capsules as overlays, using `WebModel.setOverlayInsets` for scroll insets; QF-SOCIAL-024 also hides Facebook's tab strip (`data-quietfeed-facebook-tabs`, found by position) while the header is replaced, and controls inside QuietFeed-hidden rows still count as present so rows are not re-shown; `WebModel.setFacebookHeaderReplaced` tells the page script to hide Facebook's own top bar (`data-quietfeed-facebook-header`) only while it is replaced and not while its search field is focused. QF-SOCIAL-035 gives YouTube the YouTube Music header layout (symbol, Search, provider profile → YouTube's own avatar/sign-in control, Close; no separate ⋮ menu). Show Header and Immersive Layout remain reversible stored choices. Hide header affects the website header's scrolling behavior and no longer disables the Facebook navigation bridge. The footer still disappears for the keyboard and fullscreen video, and the provider's own navigation remains when live destinations cannot be safely recognized.

**Implementation:**
- `ObsidianGlassPalette` (`Theme/ObsidianGlass.swift`): the RGB values behind both the SwiftUI colours and the web tokens.
- `ObsidianGlassWeb.tokenCSS(reduceTransparency:increaseContrast:)`: `--qf-*` custom properties (colours, hairlines, translucent glass gradients, radii 16/24/pill, system font). Glass is a light gradient with a hairline, never a backdrop blur.
- `WebModel.obsidianTokensSource`: injects the tokens once per document (`#qf-obsidian-tokens`) for YouTube and YouTube Music. It reads Reduce Transparency and Increase Contrast when the page's scripts are installed.
- `WebModel.youTubeStyleSource` (v4) and `youTubeMusicStyleSource` (v3): versioned, idempotent, navigation-aware stylesheets. They map the provider's own theme variables (`--yt-spec-*`, `--ytmusic-*`, Polymer `--paper-*`) to the tokens and restyle named components.

**Rules (enforced by `Tests/js/skin-rules.js`):** no `display`, `visibility`, `opacity`, position, size, margin, padding, flex, overflow, or `object-fit` declarations; colours come only from `--qf-*`; the video element and player container are never styled. Sign-in, account, and consent pages (YouTube), and every other host, keep the provider's appearance.

## QF-SOCIAL-010 — shared capsule header and staged glass footers for social providers (2026-12-11)

Integration note (QF-SOCIAL-013): `PlatformTabs.facebookDestinations` remains the JSON-safe route metadata used by the Facebook document bridge. Its Feed, Watch, Notifications and Menu IDs match the current candidate tabs; restoring it repaired compilation after the generalized tab model landed. This does not verify or ship the candidate footer.

Promotion note (QF-SOCIAL-014): with Stay in QuietFeed enabled, an exact Open app link, button or button-role control is hidden outside posts, forms and dialogs. A fixed/sticky wrapper is hidden only when it represents that single action; otherwise only the exact control is hidden. The supplied screenshot confirmed the fixed bottom layout before this revision; the result needs a device re-check.

All-provider promotion note (QF-SOCIAL-041): every registered provider has a default-on Stay in QuietFeed/open-app rule. Exact app hand-off controls are recognized from visible text, `aria-label`, title or value, including Open/Get/Use/Watch/Listen/Play/Continue in app variants. Matching stays on actionable controls, so ordinary page copy that mentions an app is not removed. Live markup remains provider-controlled and needs on-page verification.

Header actions note (QF-SOCIAL-043): the shared provider capsule has no separate circular ellipsis. Page Actions lives in the existing platform logo/name menu for every provider, including logo-only headers. Facebook's three-line Menu remains its provider navigation control.

Reddit header note (QF-SOCIAL-045): the shared capsule offers Reddit's hamburger and Search. The injected bridge requires a near-top Reddit header containing both controls before marking that website header hidden; if detection fails, Reddit's header remains. The hamburger clicks the provider's live drawer control, and Search opens Reddit's `/search/?q=` route through QuietFeed's inline search field. Other providers are integrated only where their controls or routes have been verified.

Instagram header note (QF-SOCIAL-049): the shared capsule offers the account chevron, Create (+), and Activity (heart). The injected bridge hides Instagram's website row only when all three live controls are visible together in one compact top row. Each capsule button presses the original control in place; failure to detect the complete set preserves Instagram's row.

Instagram app-style note (QF-SOCIAL-051): first use now defaults to the full-screen app-style layout, as Facebook does, while a stored Show Header/Immersive choice wins. The replacement capsule remains the header in that layout. Instagram's live bottom navigation uses `autohide_bottom` by default and returns with the header after scrolling; it is not replaced with unverified native routes.

TikTok promotion note (QF-SOCIAL-015): Stay in QuietFeed dismisses only a modal containing the exact “Get the full app experience” heading and an “Open TikTok” action. It presses an exposed small close control and marks that modal hidden as a fallback. The supplied screenshot established the target; the updated result needs a device re-check.

Facebook app-style navigation (QF-SOCIAL-016): when Facebook exposes a complete recognized primary row, QuietFeed hides that duplicate row and renders its live Home, Watch, Friends, Groups, Messages, Alerts, Marketplace and/or Menu links in the bottom glass bar. Only links present in the document are shown and taps press those provider controls in place. If recognition fails, the website row stays. The QuietFeed capsule remains above the page for Back, actions and Close.

Validation checkpoint (QF-SOCIAL-017): Facebook's bundled Hide header default is now off, matching the capsule-default design; existing saved choices are not overwritten. Requested native suites pass 38/38. TikTok promotion dismissal is verified in the current simulator state. Facebook visual checks remain pending because the simulator app exited before inspection without an actionable crash reason.

Owner request: Facebook and the other providers follow the YouTube/Instagram Obsidian Glass capsule pattern. No builds or tests run (not authorized).
- **Header:** the shared `WebTopBar` capsule is again the default for every provider, including Facebook, X, Reddit, Threads, TikTok, LinkedIn and Instagram (QF-SOCIAL-004 had made edge-to-edge the default by tying it to Hide header). The capsule shows the provider logo, Back when available, page actions and Close; Search and Profile stay limited to providers with verified routes (`PlatformSearchRoute`: YouTube, YouTube Music, Prime Video), so none are shown for social providers. Immersive (edge-to-edge with movable Back/Close) is now a per-provider opt-in (`immersiveLayout.<platform>`) from page actions ("Immersive Layout"), with "Show Header" in the floating pill's menu to return. Hide header keeps its original meaning (the site's own top bar follows scrolling); the six social providers' descriptions now say so.
- **Footer:** `PlatformTabs` generalised with per-tab path prefixes and a verified flag; YouTube and YouTube Music tabs, active-tab matching and actions are unchanged. Candidate tabs (unverified while signed in, so hidden by default; shown in DEBUG with launch argument `-QFCandidateFooters`): Facebook Feed / Watch (incl. Reels) / Notifications / Menu (`/bookmarks/`); X Home / Search / Notifications / Messages; Reddit Home / Popular / Inbox; Threads Home / Search / Activity; LinkedIn Home / Network / Jobs (incl. saved jobs) / Notifications. TikTok, Instagram, streaming and music providers keep their own navigation (no QuietFeed footer, no duplicate bar). Social tabs navigate in place (`WebModel.open`), keeping account, session and Back history. The footer hides while the software keyboard is up (all providers, including YouTube) and in the immersive layout; it already hid in video fullscreen.
- **Content:** providers render their own feeds and media; Facebook filtering stays ads-only (Stories, Watch, Reels, videos and posts untouched).
Tests added (not executed): `candidateFootersStayHiddenUntilVerified`, `capsuleIsTheDefaultAndImmersiveIsOptIn`. Xcode live diagnostics clean for edited Swift files.

## Superseded and restored (2026-12-07)

| Earlier change | Now |
|---|---|
| YouTube v3 hid the provider's bottom bar (`ytm-pivot-bar-renderer`) | Restored and restyled |
| QF-HEADER-008 hid YouTube Music's search box | Restored and restyled |
| YouTube v3 added margins to feed cards and the player | Removed (layout is the provider's) |
| QuietFeed's floating Home / Subscriptions (Explore) / Library bar | Removed for YouTube and YouTube Music; the provider's navigation is used |
| QuietFeed's native YouTube Music mini player and Now Playing sheet | Removed; the provider's own mini player and Now Playing are used, so there is one of each |

Kept: the QuietFeed outer platform header (back, title, account, page actions, close), the provider ⋮ menu (QF-HEADER-009), the account status check, ad handling, and every user-configured filter.

## Coverage inventory (simulator, logged out, iPhone 18 Pro)

Styled = a rule exists. Visual = seen on screen. Functional = the interaction was used. Nothing below is verified on a physical device, and no performance measurement was taken.

| Surface | Styled | Layout preserved | Visual | Functional | Notes |
|---|---|---|---|---|---|
| YouTube header | Yes | Yes | Yes | Search icon present (not opened) | Glass bar with hairline |
| YouTube bottom navigation | Yes | Yes | Yes | Not tapped | Home and You shown; Shorts tab hidden by the user's Hide Shorts filter |
| YouTube category chips | Yes | Yes | Yes | Not tapped | Selected "All" keeps YouTube's white fill: selector did not match |
| YouTube feed cards and thumbnails | Yes (thumbnail corners) | Yes | Yes | Video opened | |
| YouTube watch page and player | Partial | Yes | Yes | Video played | Progress bar and playhead cyan (feed preview). Subscribe button keeps YouTube's white: selector did not match. Comments box keeps YouTube's surface |
| YouTube search, results, filters | Rules present | Yes (by rule audit) | No | No | Not reached |
| YouTube menus, sheets, dialogs, toasts | Rules present | Yes (by rule audit) | No | No | Not opened |
| YouTube channel, playlists, library, history, notifications, settings | Variables only | Yes | No | No | Signed-in pages not reachable |
| YouTube sign-in, account, consent | Excluded | Yes | n/a | n/a | Provider appearance kept by design |
| YouTube Music nav bar and search box | Yes | Yes | Yes | Not opened | Search box restored |
| YouTube Music chips | Variables only | Yes | Yes | Not tapped | Keep YouTube Music's grey: host-level rules drew oversized outlines and were removed |
| YouTube Music home shelves and rows | Yes | Yes | Yes | Song played | |
| YouTube Music Now Playing | Partial | Yes | Yes | Played, collapsed | Background on palette; progress slider stays white: variables did not reach it |
| YouTube Music mini player | Yes | Yes (original position) | Yes | Pause and next present; collapse used | Glass bar, hairline, rounded artwork |
| YouTube Music explore, library, artist, album, playlist, lyrics, queue | Variables and rules | Yes | No | No | Not reached |
| YouTube Music menus, dialogs, guide, settings | Rules present | Yes (by rule audit) | No | No | Not opened |

## Exceptions

- The user's "hide header" filter keeps hiding the provider logo slot so QuietFeed's back and close can sit there (`navAnchorSource`). That is a filter, not part of the skin.
- Ad hiding (`FilterEngine.js`) uses `visibility:hidden` on ad elements only; it is the separate ad rule, not the skin.
- Fonts: only `html`, `body`, inputs, and buttons use the system font. Provider elements with their own font keep it.
- Reduce Transparency and Increase Contrast are read at page load; changing them takes effect on the next load.

## Screenshots

`artifacts/screenshots/obsidian-glass/visual-only-skin/`: `youtube/before-home.png`, `youtube/after-home.png`, `youtube/after-watch.png`, `youtube-music/before-home.png`, `youtube-music/after-home.png`, `youtube-music/after-playing.png`, `youtube-music/after-mini-player.png`.

## QF-OBSIDIAN-SKIN-003 (2026-12-07)

Markup was captured on the simulator with the DEBUG tap logger (tag, id, and class names only). YouTube now uses camelCase classes (`ytChipShapeChip`, `ytSpecButtonShapeNext*`, `yt-lockup-view-model`), which is why the earlier chip and Subscribe rules did not match.

| Surface | Change | Verified (simulator, logged out) |
|---|---|---|
| YouTube chips | Glass pills, cyan-tinted border; selected chip cyan with glow (`.ytChipShapeChip.ytChipShapeActive`) | Yes |
| YouTube feed cards | Inset 12pt, rounded bordered thumbnails, dark glass duration badges | Yes (after a fix: the first inset overflowed on the right) |
| YouTube bottom navigation | Provider bar hidden; QuietFeed's Home / Subscriptions / Library on a floating glass surface | Yes |
| YouTube buttons (Subscribe, outline, tonal) | camelCase selectors added | Not seen after the change |
| YouTube "Open App" pill | Kept: its markup is the signed-out account control (`mobile-topbar-header-sign-in-button`), not a promotion | Seen |
| YouTube Music chips | Glass pills (`.gradient-box`); selected state cyan | Unselected seen; selected not seen |
| YouTube Music song rows | Glass cards with cyan-tinted border | Yes; rows start at the screen edge (carousel padding unchanged) |
| YouTube Music bottom navigation | QuietFeed's Home / Explore / Library | Yes |
| YouTube Music Now Playing | Progress slider and knob cyan | Yes; playback works |
| YouTube Music mini player | Glass surface, cyan-tinted top edge, shadow | Not captured (session expired). Inset rounded card not shipped: it blanked Now Playing |

Screenshots: `artifacts/screenshots/obsidian-glass/final-platform-skin/` (`youtube/home.png`, `youtube-music/home.png`, `youtube-music/now-playing.png`). Earlier "before" captures are in `visual-only-skin/`.

## Integrated header (QF-OBSIDIAN-SKIN-003 phase 3, 2026-12-07)

One header row: the provider's own top bar with QuietFeed's account button and Close at its end. QuietFeed's capsule is not shown on YouTube or YouTube Music.

- `SiteBarSlot.trailingRow` (`.mobile-topbar-header-content` on YouTube, `ytmusic-nav-bar` on YouTube Music): the anchor script keeps the logo visible, pads the end of that row by 88pt, and reports the slot frame by frame. The anchor runs for these two platforms whatever the header filter says.
- `WebTopBar(isIntegrated: true)`: the account button (QuietFeed account initial and status dot; never provider data) and Close. The account panel shows the sign-in status and gains "Page Actions", which shows the existing overflow panel in the same sheet. "Go Back" is in the page actions; swipe back also works.
- Fallbacks: while the page loads, the two buttons float at the top trailing edge; if the bar is not found after loading, the capsule returns.

| Check (simulator, logged out) | Result |
|---|---|
| YouTube: logo, search, account, Close in one row; chips directly below | Seen (`youtube/home-header.png`) |
| YouTube Music: menu, logo, search, Sign in, ⋮, account, Close in one row | Seen (`youtube-music/home-header.png`) |
| Account panel opens with status, Page Actions, Switch Account, Safari, Sign Out | Used |
| Page Actions shows the QuietFeed and provider actions | Used (first version chained two sheets and failed; now one sheet) |
| Close returns to QuietFeed Home | Used |
| Cast and Notifications | Not shown signed out; they are the provider's own controls |

Known gaps: the provider logos include their wordmarks ("YouTube", "Music"); the targets show only the symbol. YouTube's search mode hides the logo, so the anchor reports "missing" and the capsule returns while searching.

## Premium refinement (QF-OBSIDIAN-SKIN-005, 2026-12-07)

- Header: symbol-only logos (YouTube logo clipped to 42px including its padding; YouTube Music to 25px); continuous `--qf-bg` header and chip bar with a hairline separator; YouTube's signed-out "Open App" pill hidden. Sign-in stays reachable: the account panel offers Sign In while the status is unknown where `ProviderSignInRoute` exists, and it opens `m.youtube.com/signin` (Google's page, unmodified).
- One avatar: YouTube Music's slot is Close-only (44pt), since its own Sign in/profile control sits in the bar. QuietFeed's account panel and page actions open from Close's long press and VoiceOver actions. YouTube keeps the QuietFeed avatar (no provider control on its home bar once the pill is hidden).
- YouTube Music: search button without outline until opened; the browse `.background-gradient` band flattened to `--qf-bg`.
- Native: the integrated platforms sit on one flat `ObsidianGlass.background` behind the status bar; the bottom bar uses a restrained glass (panel 0.94, faint top reflection, cyan 0.22 edge), with no bottom reflection band.
- YouTube chips: fallback selectors for the older `.chip-container` markup.

## Coverage matrix (2026-12-07, simulator, logged out, portrait)

Counts (updated 2026-12-07, QF-OBSIDIAN-SKIN-004 pass): 34 surfaces identified. Visually and functionally verified: 19. Partly verified: 4. Styled but not seen: 4. Pending: 4. Unsupported or excluded: 3. Physical device: 0.

| Surface | Status |
|---|---|
| YouTube header (logo, search, account, Close) | Verified (seen and used) |
| YouTube chips (unselected, selected) | Verified |
| YouTube feed cards, thumbnails, badges | Verified |
| YouTube bottom navigation (QuietFeed) | Verified |
| YouTube account panel and Sign In route | Verified (opens Google sign-in) |
| YouTube Music header (menu, logo, search, Sign in, ⋮, Close) | Verified |
| YouTube Music Close long press (Account and Status, Page Actions) | Verified |
| YouTube Music chips (unselected) | Verified |
| YouTube Music song rows | Verified |
| YouTube Music bottom navigation (QuietFeed) | Verified |
| YouTube Music mini player (collapsed inset) | Verified |
| YouTube Music Now Playing (progress, controls) | Verified (playback works) |
| Seamless background, both platforms | Verified |
| YouTube watch page (title, Subscribe, actions) | Verified (Subscribe cyan); related cards inset (`youtube/watch-after-fullscreen.png`) |
| YouTube player progress | Seen on feed previews only |
| YouTube search and results | Verified (integrated header holds during search); result cards edge to edge |
| YouTube bottom sheet (card ⋮) | Verified (glass sheet, header stays one row); dialogs and toasts not opened |
| YouTube Music selected chip | Styled, not seen |
| YouTube Music menus, guide, dialogs | Styled, not opened |
| YouTube Music album and artist artwork borders | Styled, not seen |
| YouTube Music carousel arrows and Play all | Seen (inherit outline style) |
| YouTube Music search and results | Verified after a fix (opaque search field, one clear ×, Close hidden while searching); result rows glass with an even 16pt inset (`youtube-music/search-rows.png`); faint frame around the field |
| YouTube Music queue, lyrics, related tabs | Styled (tab colour), not opened |
| YouTube channel, playlists, library, history | Pending (variables only) |
| YouTube Music explore, library, album, artist pages | Partly verified: album rows glass (`album.png`), Explore tiles glass with genre colours kept (`explore.png`); library and artist pending |
| Signed-in states (Cast, Notifications, profile avatar) | Pending (device) |
| Landscape, iPhone (YouTube home) | Verified (header, chips, two-column inset cards); bottom bar is tall in landscape |
| iPad | Pending |
| Fullscreen video | Verified: native fullscreen with no QuietFeed chrome; exit restores the header and bottom bar |
| Keyboard-visible search | Pending |
| YouTube Music section spacing | Unsupported for now: the gap is inside the carousel shelf; spacing rules had no effect |
| YouTube Music rows inset from the screen edge | Pending (carousel paging) |
| YouTube search results and related cards inset | Verified on search results (radio card partial) |
| Bottom bar in landscape | Verified (shorter, capped width) |
| YouTube Music landscape rail duplicates the tabs | Kept by decision (hiding broke the ☰ drawer) |
| Loading and error states | Loading seen; error pending |
| Google sign-in, account, consent pages | Excluded by design |
| Video content, artwork, logos' colours | Unchanged by design |
| Provider ⋮ menu (QF-HEADER-009) | Kept, not restyled beyond menu surface |

## QF-OBSIDIAN-SKIN-004 pass (2026-12-07)

Captured with the DEBUG tap logger and a temporary attribute probe (both removed):
- YouTube wraps each card's ⋮ in `ytm-bottom-sheet-renderer.media-item-menu`; the open sheet is `.ytSpecBottomSheetLayoutContainer` inside `bottom-sheet-container`. The skin now styles only the layout container; styling the wrapper had drawn a bubble behind every ⋮.
- Provider sheets dim the page and cover its bar. The anchor no longer treats a covered bar as missing in trailing mode, so the header stays one row while a sheet is open.
- YouTube Music search mode is `ytmusic-nav-bar[is-search-page]` (the box gains `has-query`; there is no `[opened]`). The transparent-search and logo-clip rules are scoped to `:not([is-search-page])`, and `SiteBarSlot.hidesSlotWhen` hides Close while searching (the provider's clear × is there).

## QF-OBSIDIAN-SKIN-004, continued (2026-12-07)

- YouTube search results and watch-page related videos use the older `ytm-media-item` card (captured). They now get the feed's inset: 12pt sides, `max-width` cap, rounded bordered thumbnail container. Seen on search results; the radio mix card sits further in, with a faint outline.
- QuietFeed's bottom bar is shorter in compact height (iPhone landscape): 44pt row, icon beside label, width capped at 520pt. Seen.
- Tried and removed, because they changed nothing on screen: YouTube Music section spacing (`ytmusic-section-list-renderer` children margins, carousel shelf padding) and the landscape content offset. The gap belongs to `ytmusic-carousel-shelf-renderer` and is not its padding.
- Tried and reverted: hiding YouTube Music's landscape rail (`#mini-guide`, captured). It repeats QuietFeed's tabs, but hiding it stopped the ☰ drawer from opening in portrait (compared with and without the rule). A test now guards the rail and drawer.
- YouTube Music search result rows (`ytmusic-item-section-renderer ytmusic-responsive-list-item-renderer`) get the glass row surface, 16pt on both sides with a `max-width` cap. Explore genre tiles (`ytmusic-navigation-button-renderer button`) get a glass fill and an inset-shadow edge, so their colour strips stay. YouTube Music skin v8.

## QF-MEDIA-FINAL-001, header and promotions (2026-12-07)

- YouTube's header is logo, Search, Close: `SiteBarSlot.trailingWidth` is 44 for YouTube too, so QuietFeed's "M" avatar and its status dot are gone. The account panel (with Sign In) and Page Actions open from Close's long press and VoiceOver actions, as on YouTube Music. Seen in portrait and landscape (`media-final/`).
- YouTube Music: the ☰ guide's "Open App" entry (`ytmusic-guide-entry-renderer`, captured) is hidden by exact label under "Stay in QuietFeed". Guide and pivot entries labelled exactly "Upgrade" are hidden under Skip ads; signed out the provider shows no Upgrade entry, so this is fixture-tested only. The landscape rail shows Home, Explore, Library, Sign in.
- Kept: the provider's ⋮ menu (YouTube Music; YouTube on some pages), which holds provider settings. Signed out, YouTube Music's profile control is its Sign in button.

## QF-UNIFIED-HEADER-010: shared floating capsule (2026-12-08)

Supersedes the integrated header (QF-OBSIDIAN-SKIN-003 phase 3, QF-MEDIA-FINAL-001 part 1).

- **Header:** YouTube and YouTube Music use Instagram's `WebTopBar` capsule, configured by `PlatformHeaderStyle`. The integrated path (`WebTopBar(isIntegrated:)`, `SiteBarSlot.trailingRow`, the anchor's trailing-row mode) is removed. YouTube and YouTube Music have no `SiteBarSlot`.
- **Skins** (YouTube v8, YouTube Music v9):
  - Hidden: `ytm-mobile-topbar-renderer`, `ytmusic-nav-bar`, and `#nav-bar-background`.
  - The space the pages reserved for their bars is closed. YouTube: `ytm-app` padding-top, the chip bar's `top`, and the sticky watch player's `top`. YouTube Music: `--ytmusic-nav-bar-height: 0`, kept at 64px inside the ☰ guide, whose items otherwise slid over its header. All were captured with the DEBUG tap logger on the simulator.
- **Provider controls** are pressed by `WebModel.pressProviderHeaderControl` with fixed selectors captured on the simulator:
  - YouTube menu: the bar's ⋮, or the avatar when signed in. On Home, signed out, there is no ⋮, so the hidden Sign in pill is pressed.
  - YouTube Music: `#guide-button` for ☰ and `#menu-button` for ⋮.
  - YouTube Music profile: `a.sign-in-link` first. Signed out, an inert `ytmusic-settings-button` is also present. Then `ytmusic-settings-button`.
- **Seen on the simulator** (iPhone 18 Pro, signed out; screenshots in `artifacts/screenshots/obsidian-glass/unified-header/`):
  - Both headers in portrait and landscape, and Instagram unchanged in both.
  - Search loads YouTube results.
  - Page actions → Account and Status → account panel with Sign In.
  - YouTube Menu opens YouTube's sheet on a watch page.
  - The YouTube Music guide opens with its header intact.
  - The YouTube Music profile button opens Google's sign-in, unmodified, and Back returns.
  - Fullscreen hides the capsule, and exiting restores it.
  - The mini player keeps playing over QuietFeed Home.
  - Rotation kept the same page content (no reload seen).
- **Not seen:**
  - Signed-in avatars (YouTube account sheet, YouTube Music account menu).
  - YouTube's Home ⋮ fallback after the change.
  - YouTube's search-results filter control, which lived in the hidden bar.
  - iPad.
  - YouTube Music's ⋮ (Options) entry; only Provider Settings, which uses the same button, was checked earlier.

## QF-AUTH-BROWSER-001: in-app sign-in and tabs (2026-12-08)

Root cause: sign-in links left the app. `NavigationGuard` sent every host outside a platform's `allowed_hosts` to Safari, including identity providers the platform signs in through. Pop-ups (`target="_blank"`, `window.open`) were routed the same way and never opened in the app.

Status per platform (verified on the simulator, signed out; no account was signed in):

| Platform | In-app sign-in page | Identity hosts kept in app | Verified |
|---|---|---|---|
| Netflix | netflix.com/login (sign-in tab) | none | Sign-in page opens in a tab; returned to page after closing |
| YouTube, YouTube Music | m.youtube.com/signin; YouTube Music profile button | accounts.google.com | Not run this pass |
| Spotify | accounts.spotify.com/login | Google, Facebook, Apple | Fixture only |
| Instagram | accounts/login | Facebook | Fixture only |
| Disney+, Hulu | home page | registerdisney.go.com | Fixture only |
| Prime Video, HBO Max, Paramount+, Peacock | home page | none | Not run |

Not implemented: Secure System Sign-In (ASWebAuthenticationSession). It needs an OAuth client and registered callback per provider, and none exist in this repository. The sheet says so. Not claimed: successful signed-in sessions, MFA, passkeys, CAPTCHA, and the physical-device checks.

Tabs: `BrowserTab` (one `WKWebView` each, the page's account data store, no QuietFeed scripts), `BrowserTabList` (bounded at 4, children close with parents), `BrowserTabsScreen` (Obsidian Glass header and footer on the shared capsule glass).

## QF-GLOBAL-SKIN-004: one logo-only capsule for every platform (2026-12-08)

`PlatformHeaderStyle`'s default is now the YouTube design, so all 22 platforms, and any added later, get it with no per-platform code:
- Back, the platform's symbol, Search (only where `PlatformSearchRoute` has a verified route), page actions, and Close.
- No name, Main label, status line, M avatar, or status dot.
- Account and Status, with Sign In, is the first page action and opens in the same sheet.
- YouTube and YouTube Music keep their provider menus; YouTube Music keeps its profile control.

Header coverage (simulator, iPhone 18 Pro; screenshots in `artifacts/screenshots/obsidian-glass/global-header/`):

| Platform | Header | Evidence |
|---|---|---|
| Instagram | Logo, page actions, Close; account in page actions | Seen (signed-in feed) |
| Prime Video | Logo, Search, page actions, Close | Seen |
| ETV Win | Logo, page actions, Close (compact landscape) | Seen in landscape |
| YouTube, YouTube Music | Earlier pass (QF-UNIFIED-HEADER-010) | Seen |
| Other 16 platforms | Same default style; covered by `everyPlatformInheritsTheLogoOnlyCapsule` | Test only |

In-page skins: only YouTube and YouTube Music have Obsidian Glass page skins. The other 20 platforms keep their own page styling under the shared capsule. Skinning them needs per-site markup captures (next task).

## QF-SOCIAL-011 — Facebook capsule navigation

Facebook defaults to a compact QuietFeed header with Back, page actions and Close. Keep the Hide header preference available for the edge-to-edge layout. The glass footer uses the live Facebook links found in a fully matched navigation row and replaces that row only when every control has a supported destination. It preserves the site's own navigation when the row cannot be matched or a composer, dialog or fullscreen presentation takes focus. Stay in QuietFeed can hide a fixed, standalone Open app promotion linked to Facebook's app. The Facebook feed keeps its own theme and Ads-only filtering. The signed-in layout, routes and promotion markup still need device verification.

## QF-FB-APP-001 — Facebook app-style chrome

- **Script:** `Scripts/FacebookChrome.js`, formerly a Swift literal. It receives `window.__quietfeedFacebookOptions` (destinations, replaceHeader, footer, promotion), which WebModel adds before it. It reports `facebookNavigation {ids, badges}` and `facebookComposer`.
- **Routing:** `PlatformTabs` owns destinations, pinnable tabs, `facebookFooterIDs(stored:)`, badge text and header titles. `WebModel` keeps `facebookBadges`, `facebookAvatarURL` and `facebookProfilePath` in memory, and has `scrollFacebookToTop`.
- **Screens:** `PlatformScreen` draws `FacebookHeader` and the tab bar (`PlatformNavigationBar.Item.badge`). `Screens/FacebookMoreSheet.swift` holds the Menu sheet and the tab editor.
- **Composer:** the `data-quietfeed-facebook-composer` marker is no longer set; it is only removed, so Facebook's composer row stays in the feed.

## Back control removed (2026-12-27)

Owner request: QuietFeed draws no Back control anywhere (header capsule, `FacebookHeader`, `FloatingControls`, video and Reels overlays). Earlier entries that mention Back describe the history. Back navigation is the web view's edge swipe; floating controls are Close only (long-press Close for page actions still works).

## One footer style (2026-12-27)

Superseded by `UnifiedFooter`: the earlier duplicated `PlatformNavigationBar` and `ObsidianFloatingTabBar` renderers are removed. Apps without verified tabs still show `PlatformTabs.FooterAction` (Home, Search, Save, Filters), which use only QuietFeed actions, never provider routes.

## Header backdrop ownership (2026-12-27)

`ProviderChromeLayout` (`Theme/ProviderChromeLayout.swift`) holds the header metrics and decides who paints the region above the header. Integrated headers get one full-width `IntegratedHeaderBackdrop`, sized to the status bar plus the measured toolbar; `HeaderSurface` paints nothing for them. The white status-bar scrim is used only for a floating header, and never together with a backdrop. See `docs/LAYOUT_REGRESSION_AUDIT.md`.

## Instagram feed cards (2026-12-29)

RoundedContent marks each top-level Instagram feed post (`main article`, `[role="feed"] > [role="article"]`) with `data-qf-ig-post`. It skips dialogs, nested posts, absolutely positioned rows and short-video routes. The media frame (`data-qf-ig-media`) is the tallest ancestor of the post's main photo or video whose height adds no header or action row. Avatars and images in header or button elements are skipped.

- **Card:** `calc(100% - 24px)` width, auto inline margins, 14px bottom spacing, 22px radius, 1px translucent sapphire border, light shadow and `overflow: clip`. Pearl background only on light pages. Open menus, dialogs and editors release the clip.
- **Media:** `calc(100% - 16px)` width, 16px radius and its own clip. Images and videos are block-level with square edges, so slides show no gaps and inline baselines leave no strip. Provider aspect boxes, carousel tracks and transforms are untouched.
- **Fit:** when the main media is wider than the frame, the frame's child holding it gets `zoom: var(--qf-ig-media-scale)`, with a ratio of 0.7 to 0.995. The ratio is derived from the unscaled width, so re-measuring is stable. Ancestors between card and frame that extend past the card get `data-qf-ig-overflow` (auto width, 100% max-width, zero inline margins).
- **Updates:** one childList MutationObserver re-checks only touched posts; a ResizeObserver re-checks posts whose width changes (rotation, Split View). Reads and writes are batched per animation frame. Attribute changes such as carousel transforms are not observed.
- **Audit:** `window.__quietfeedInstagramCards.audit()` returns geometry issues only (`card-off-center`, `card-outside-viewport`, `media-outside-card`, `media-off-center`, `media-wider-than-frame`, `horizontal-page-overflow`) with 1px tolerance.
- **Footer:** unchanged. `PlatformScreen.overlayInsets` already sets the bottom scroll inset to the measured footer top plus a gap, keeping both insets in Instagram's app-style layout.
