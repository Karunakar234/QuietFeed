# Browser

## YouTube search and queue reliability (2026-12-30)

YouTube Filter Results uses the shared shownModal check. A retained closed sheet no longer masks rendered cards. Visible dialogs and password fields still suppress results.

## YouTube comments and sharing (2026-12-30)

The YouTube Comments panel reads at most 50 rendered comments from the active watch page in the isolated WebKit world. Search text stays local and the panel does not persist comments. Timestamp buttons use the existing inspected player and seekable range. A provider modal can prevent jumps. Show comments on YouTube scrolls to loaded comments or tries a single comments entry point. Only YouTube handles replies and likes. Video share links omit page tracking and comment data.

## YouTube result filters (2026-12-30)

Filter Results reads up to 100 rendered cards from the active mobile YouTube results page in an isolated WebKit world. For long pages the scan starts near the viewport. It strips tracking parameters and reconstructs eligible links. Upload age uses machine-readable dates or approximate English relative times. Duration and date filters exclude unknown values. Title and creator refinement stays local. A refresh or a change of session invalidates previous reads. Queue additions preserve the current results page.

## YouTube My Videos search (2026-12-30)

YouTube search maintains separate provider and My Videos drafts. The latter cancels suggestion handoff and uses LocalSearch on device-wide Watch Later and history belonging to the active account. Global or YouTube search history opt-out suppresses history matches. Empty searches offer up to 12 unfinished and saved videos. Typed searches rank exact, prefix and partial title, creator and tag matches and show up to 24. Open validates session, focus and connectivity and passes an eligible position to PlayerSession. No local search entry is recorded.

Sapphire tab switcher (2026-12-26): each row in the Tabs sheet is a drawn glass card with the provider mark on a crystal tile. The tab being shown is the selected card, with a sapphire edge, a filled check and the `isSelected` trait. The tab-load error panel uses a crystal symbol on an opaque glass card. There are no page snapshots, so the switcher shows no previews. Swipe to close, Close All and the header and footer bars are unchanged.

Facebook's rounded-feed styling suspends both clip-path on marked rows and overflow clipping on fixed-width cards while a descendant native dialog is open. Closing the dialog restores the usual clipping.

Reddit's header menu uses the shared dialog check in addition to the header script's layout checks. A transparent comments sheet that still receives taps blocks the menu. Once the sheet or its wrapper is transparent and stops receiving taps, the menu becomes available again.

## QF-250 — Episode shortcuts with duplicate player controls (2026-12-25)

Duplicate player controls make only player-bound candidates ambiguous. When the provider also exposes a catalog destination or heading with the same label, a fresh shortcut can target it. Selection still requires the originally discovered element, so a pending player shortcut cannot switch to a catalog destination.

## QF-242 — Hidden social draft visibility (2026-12-21)

The shared `unsentDraft` helper now applies ancestor display, visibility and opacity checks after finding nonempty composer text. A provider may therefore keep a dismissed, fully transparent composer mounted without disabling social shortcuts. Visible drafts retain the existing conservative navigation guard, including a second check at selection time, and QuietFeed never clears or submits provider text.

## QF-241 — Stable global guide shortcut priority (2026-12-21)

SiteShortcut candidate priority is now independent of DOM order when a provider exposes the same label in a player and in global navigation. An eligible non-player navigation control or heading replaces an earlier player-bound candidate; once global navigation is selected, later player controls cannot replace it. Player-only episode, subtitle, language and playback controls keep their existing exact-owner, reload, panel and ambiguity checks.

## QF-240 — Restorable automatic WebView eviction (2026-12-21)

Automatic cache-limit and memory-warning eviction now moves the sanitized summary into `restoredSessionSummaries` after the lifecycle transition and before WebModel shutdown, provided restoration is enabled and the account key is nonprivate. Explicit session close, Close inactive, account cleanup and full platform cleanup use the default destructive eviction path. Selecting an evicted card removes and persists that restored entry before opening a forced new visit; selecting a still-live cached card leaves it available for the existing exact-account `takePreloaded` handoff.

## QF-239 — Immediate browser cache-limit enforcement (2026-12-21)

Changing Cached sessions now calls PlayerSession with the selected bound. Reductions immediately run the existing BrowserSessionPoolPolicy until no eligible over-limit candidate remains, using the normal eviction path to transition lifecycle state, shut down the WebModel, update counters and refresh/persist summaries once. Pinned and playing sessions may temporarily keep the pool above the preference by design; active pages are not part of the parked pool. Raising the value has no side effect.

## QF-238 — Restoration opt-out and metadata privacy (2026-12-21)

The Restore previous platforms toggle now calls PlayerSession immediately. Turning it off clears only evicted restart summaries and `browserSessionRestorationMetadata.v1`; live cached WebModels remain available during the launch. Every summary refresh checks the preference, so parking, pinning, eviction or closing cannot recreate the metadata while disabled. HTTP(S) restoration URLs retain scheme, host, port and path but drop user/password, query and fragment; titles remove control characters, collapse whitespace and stop at 160 characters. The same sanitizers run when reading legacy metadata and corrupt payloads are removed. Search sessions and private keys remain excluded under the prior rules.

## QF-237 — Account-bound browser session restoration (2026-12-21)

`BrowserSessionSummary.key` remains the authoritative provider/account identity. The session switcher resolves both fields against SwiftData, activates and saves that exact account, then opens with `forceNewVisit` so PlatformScreen rebuilds or takes the cache for the selected data store even when the restored URL is Home. Missing providers/accounts close only that orphaned cached entry; a save failure rolls back and leaves the session available for retry. Ordinary platform opens still expand an already presented same-platform Home page. No credentials, cookies, account labels or page metadata are copied across stores.

## QF-235 — Unambiguous provider search handoff (2026-12-20)

WebsiteSearch now collects eligible fields in the existing active dialog/document scope. Multiple eligible fields abort without writing or opening a launcher; with no field and no obstructing dialog, exactly one eligible launcher may be used. The same uniqueness guard applies to delayed mounting and after focus. Existing local search, form, account, draft, visibility and request cancellation guards remain. Passive PageCheck still reports presence, not unique ownership or authorization. This deliberately prefers an unavailable handoff to guessing; visitors can use the site’s own search or retry after a transition.

## QF-233 — Social composer ellipsis draft protection (2026-12-20)

PageDraft.messageInput treats bare message/reply/comment labels with a trailing ellipsis or whitespace as composer prompts even if the provider retains input type=search. Existing explicit action prompts and search labels with substantive following words (e.g. Message search) retain prior meaning. Shared WebsiteSearch pre/post-focus selection, SiteShortcut draft checks and passive PageCheck benefit from this classification; no new input-value inspection in passive diagnostics, submission or provider navigation was added.

## QF-231 — Unambiguous streaming player shortcuts (2026-12-20)

SiteShortcut discovery and selection now apply existing eligibility and owner checks to duplicate candidates for an already selected player-bound logical action. A second distinct eligible player-bound control suppresses that action for the entire scan; a third alias cannot add it back. This avoids DOM-order clicks during retained player/toolbar transitions, including Next Episode, Episodes and Audio & Subtitles, while keeping other actions and first non-player navigation/headings as before. Existing request IDs, single-use selection, video/source, panel, account, draft and modal guards remain in force.

## QF-225 — Explicit passive video state and isolated PiP evidence (2026-12-20)

Passive PageCheck returns a fixed 13-boolean snapshot with one video-state flag when visible unmarked video exists: playing, ready paused, not ready, media error, or ended. In mixed-player pages the order is playing, paused, not ready, error, ended, so an unusable secondary player does not imply total failure. Not ready is deliberately not a buffering/DRM/sign-in diagnosis. No error text, URL, source or provider message crosses the bridge. PlaybackDiagnostics rejects missing/unexpected keys or inconsistent video/PiP flags. QF-224 fixture behavior assumed shared JS globals; actual native PageCheck uses defaultClient while active PiP runs in the page world. A visible DOM mini-player marker with no accessible ownership now conservatively suppresses positive PiP evidence; the label is Not confirmed on this player. No world switch or transport action was introduced.

## QF-224 — Passive PiP and handoff eligibility (2026-12-20)

PageCheck uses the shared pictureInPictureSelection/pictureInPictureAPI helper and additionally requires the selected video to be in its visible playing set. It no longer claims an available API from a secondary player when the preferred or pinned player cannot hand off. Fullscreen, already-active PiP, wrong music origin, stale/invalidated pin, unsupported/throwing probes and explicit provider veto prevent positive evidence; other flags remain available. This observation does not initiate playback or presentation and is not a guarantee of native PiP.

## QF-223 — Passive filter evidence accuracy (2026-12-20)

PageCheck keeps Filter stylesheet = Present as a presence-only flag. Hidden banner/row observations require the actual filter marker rule in an enabled matching stylesheet and computed display none on a correspondingly marked node. An inaccessible stylesheet fails closed for hidden-match evidence without suppressing other health flags. This is a passive observation, not proof of ad blocking or rule ownership, and does not change filters or DOM.

## QF-222 — Passive provider health search and audio accuracy (2026-12-20)

Passive PageCheck now loads the existing pageNavigationSource (ClosedDialog + PageDraft) and uses the same providerSearchScope helper as WebsiteSearch, including scoped region/label, collection/queue, language, live guide and discussion exclusions, composer semantics, unresolved references and supported search field/launcher selectors. Accessibility labels are inspected locally to classify controls; no field values or page text leave the script, no focus/click/navigation actions occur, and modal restrictions remain. The check deliberately does not inspect drafts, so launcher presence is not proof that active navigation would be allowed. Audio flags exclude explicitly marked previews/ads, but hidden unmarked background audio still counts. No provider controls or playback are modified. Native diagnostics execution and live provider accuracy remain unverified.

## QF-SCROLL-047 — bounded scroll settling work (2026-12-11)

WebKit `contentOffset` still drives the existing direction thresholds, but offset updates now only update a timestamp. One Swift task per active gesture checks for 500 ms idle instead of cancelling and allocating a task every frame. Inner page scrollers use one JavaScript timer following a moving 1.2 s deadline instead of clearing and recreating a timeout on every event. Runtime smoothness and frame pacing remain unmeasured pending an authorized Instruments trace.

## QF-SOCIAL-051 — Instagram app-style chrome (2026-12-11)

Instagram defaults to its full-screen app-style layout while preserving a person's stored layout choice. Its unified replacement header remains active rather than collapsing to movable Back/Close, and its live website footer follows scroll direction by default. The feed therefore uses the entire screen while scrolling without introducing unverified native footer routes.

## QF-SOCIAL-010 — shared capsule header and staged glass footers for social providers (2026-12-11)

Owner request: Facebook and the other providers follow the YouTube/Instagram Obsidian Glass capsule pattern. No builds or tests run (not authorized).
- **Header:** the shared `WebTopBar` capsule is again the default for every provider, including Facebook, X, Reddit, Threads, TikTok, LinkedIn and Instagram (QF-SOCIAL-004 had made edge-to-edge the default by tying it to Hide header). The capsule shows the provider logo, Back when available, page actions and Close; Search and Profile stay limited to providers with verified routes (`PlatformSearchRoute`: YouTube, YouTube Music, Prime Video), so none are shown for social providers. Immersive (edge-to-edge with movable Back/Close) is now a per-provider opt-in (`immersiveLayout.<platform>`) from page actions ("Immersive Layout"), with "Show Header" in the floating pill's menu to return. Hide header keeps its original meaning (the site's own top bar follows scrolling); the six social providers' descriptions now say so.
- **Footer:** `PlatformTabs` generalised with per-tab path prefixes and a verified flag; YouTube and YouTube Music tabs, active-tab matching and actions are unchanged. Candidate tabs (unverified while signed in, so hidden by default; shown in DEBUG with launch argument `-QFCandidateFooters`): Facebook Feed / Watch (incl. Reels) / Notifications / Menu (`/bookmarks/`); X Home / Search / Notifications / Messages; Reddit Home / Popular / Inbox; Threads Home / Search / Activity; LinkedIn Home / Network / Jobs (incl. saved jobs) / Notifications. TikTok, Instagram, streaming and music providers keep their own navigation (no QuietFeed footer, no duplicate bar). Social tabs navigate in place (`WebModel.open`), keeping account, session and Back history. The footer hides while the software keyboard is up (all providers, including YouTube) and in the immersive layout; it already hid in video fullscreen.
- **Content:** providers render their own feeds and media; Facebook filtering stays ads-only (Stories, Watch, Reels, videos and posts untouched).
Tests added (not executed): `candidateFootersStayHiddenUntilVerified`, `capsuleIsTheDefaultAndImmersiveIsOptIn`. Xcode live diagnostics clean for edited Swift files.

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

## QF-SOCIAL-005 — draggable edge-to-edge controls (2026-12-10)

Owner choice after the TikTok check: the floating Back/Close pill can be dragged to any corner and snaps to the nearest one; each platform remembers its corner (UserDefaults `edgeControlsCorner.<platform>`). Long-press Close adds "Move Controls to Next Corner" (also the VoiceOver path). Placement logic is the pure `EdgeControlsPlacement` (3 unit tests). iPhone 17 simulator, TikTok signed out: drag to bottom-right settles above TikTok's tab bar; the ☰ menu is uncovered; the menu item cycles corners; the corner persists after closing and reopening; Close works in every tested corner. Every TikTok corner still overlaps something small (bottom-right: sound disc; bottom-left: start of the caption), so the corner is the person's choice. Open from QF-SOCIAL-004: X-only "get the app" dialog, scroll fade unconfirmed.

## QF-SOCIAL-004 — edge-to-edge social layout and app-prompt dismissal (2026-12-10)

Owner choice: social sites (Instagram, Facebook, X, Reddit, Threads, TikTok, LinkedIn) open like their apps while Hide header is on: no capsule, page directly under the status bar on black, small floating Back and Close at the top leading corner; long-press Close for Refresh, Share, Save, Filters, Switch Account, Shrink to Mini Player, Open in Safari. Streaming sites keep the capsule. Inner feed scrollers now report direction (`pageScroll`, boolean) so the controls fade while scrolling down and return after 1.2 s idle. New `stay_in_quietfeed` click rule (on) presses only a dialog's own decline ("Not now", "No thanks", "Continue in browser"…), never Open app, Log in or Close. Tests: JS 229/229 (2 new), native 252/253 (1 skipped live YouTube probe). iPhone 17 simulator (signed out): capsule gone, page at y=62 under the status bar, long-press menu and Close work. Open: floating Back covers TikTok's top-left ☰; TikTok's first "Get the full app experience" dialog has only an unlabelled X so it is not auto-dismissed; fade not observed (TikTok may page without scroll events); signed-out feed stops after that dialog (provider limit, not bypassed).

## QF-SOCIAL-003 — app-like layout and in-app sign-in for social platforms (2026-12-10)

The six social platforms had no `hide_header`, so they opened inside QuietFeed's full browser header, and no identity hosts, so "Continue with Google/Apple/Facebook" left for Safari. Added the standard generic `hide_header` (on: floating controls, site's own top bar follows scrolling) and `hide_footer` (off) rules for Facebook, X, Reddit, Threads, TikTok, LinkedIn. Identity hosts: TikTok Google+Apple+Facebook; X, Reddit, LinkedIn Google+Apple; Facebook signs in on its own host and Threads through instagram.com (already allowed). New `socialSignInHandOffsStayInTheApp`; 40/40 routing, registry and navigation tests pass. Real sign-in not exercised.

## QF-PRIME-STALL-013 — unfiltered comparison

Prime Debug launch argument `-QFPrimeUnfiltered` omits native network content rules and all document-start scripts installed by installScripts, including filter engine, media hooks and progress bridge. Rule updates cannot reinstall scripts; automatic saved-position restore is suppressed in this comparison. Same persistent account store, WebView configuration, native navigation policy and explicit close/park controls remain. Read-only auth check and other native actions remain; not a standalone bare WebKit test. Fresh launch required. Ads will be visible and native progress/history may be absent. Default/Release and other providers unchanged. Native compilation and playback validation deferred.


## QF-PRIME-STALL-009 — configuration isolation

Prime Debug main WebView supports the launch argument `-QFPrimeNoNetworkRules` to omit global native content-rule installation for an A/B playback comparison. Default and Release retain existing rules; other providers are unchanged. Fixed QF-PRIME-CONFIG logs report the rule-installation choice, gesture mask, AirPlay and (non-macOS) inline/PiP settings. This does not disable JavaScript filters, affect account storage or change playback settings. No build/device validation performed. Compare the same title on the same environment with and without the argument; then review suspension paths. Root cause remains unknown.


**Purpose:** Present provider websites with safe native navigation, filters, recovery, authentication persistence, and stable controls.

**Implementation:** `PlatformScreen.swift` presents one `WebModel` through `WebViewContainer.swift`. `WebModel.swift` owns WKWebView configuration/delegates, navigation, bridge/media events, temporary filter pause, recovery, and shutdown. `NavigationGuard.swift` validates schemes/hosts/origins; `RuleStore` supplies bundled rules.

**Flow:** Platform/account/session key → PlayerSession reuse/create → WebModel load → guarded navigation and versioned scripts → state events → SwiftUI overlay/history.

**Dependencies/interfaces:** `PlayerSession`, `Platform`, `Account`, `NavigationGuard`, `FilterEngine.js`, `ConnectivityMonitor`. WKWebView work remains main-actor.

**Limits:** Provider page changes can break selectors or playback. Live authentication and gestures require physical-device checks. Avoid polling, duplicate handlers, or WebView creation in views.

**Tests:** `NavigationGuardTests`, JS fixtures, browser session tests. Manually test sign-in, search, playback, back/forward, failure, filter pause.

**Latest change:** YouTube filtering no longer replaces global `JSON.parse`, `Response.json`, or `ytInitialPlayerResponse`. The broad recursive hook touched unrelated provider payloads and was removed; bounded DOM/player-state checks remain.

**Platform overflow (QF-HEADER-009, approved):** the page-actions button opens one Obsidian Glass panel (`PlatformOverflowPanel`), with a QuietFeed section and a provider page section. Verified-route rules live in `PlatformOverflowRules`.

| Requested action | Status | Route or reason |
|---|---|---|
| Provider settings | Offered (YouTube Music only) | Click bridge to the provider's ⋮ menu Settings item (clickProviderMenuItem). Verified on the simulator: opens the provider's Settings sheet (General, Downloads, Privacy & data, Language & location, About). Provider content is not restyled |
| Switch Account | Offered | Existing QuietFeed account screen |
| Manage Account | Not offered | Not in the signed-out Settings sheet (Privacy & data has history controls only). Needs a signed-in check |
| Playback settings | Not offered | Not in the signed-out Settings sheet (General has Restricted Mode only). Needs a signed-in check |
| Audio and video quality | Not offered | Not in the signed-out Settings sheet. Needs a signed-in check or the player's own menu |
| Language and region | Offered (YouTube Music only) | Click bridge: ⋮ menu, Settings, then the Language & location row (openProviderSettingsRow). Verified on the simulator: the Language & location page opens. Provider content is not restyled |
| QuietFeed filters | Offered | Existing filters sheet; pause and reload |
| Refresh page | Offered | Existing reload, in the provider section |
| Minimize | Offered where the mini player is supported | Existing shrink rule (not on YouTube Music, QF-022) |
| Open in official app | Not offered | No verified hand-off. "Open in Safari" is offered instead and says so |
| Report an issue | Offered | Existing sanitized playback diagnostics sheet (Platform Health). It shows diagnostics and does not send a report; the label should change or a share of the summary should be added (decision) |
| Close platform | Offered | Existing close action (also in the capsule) |

**Provider ⋮ menu, verified on the simulator (YouTube Music, signed out):** the menu lists Open App, Get Music Premium, Settings, Terms & privacy policy, Help, and Send feedback. These map to the native overflow items as follows, but none is native yet: Settings → Provider settings; Open App → Open in official app; Send feedback and Help → the provider side of Report an issue. Native routes need a click bridge to these items (a probe for their DOM selectors comes first, QF-HEADER-010).

The provider's overflow icon on YouTube Music is kept. It is removed only after an equivalent native action is verified, and it returns automatically if a native action is missing.

**Pending:** current Instruments/Web Inspector hang reproduction and provider matrix verification. Use [PLATFORM_ENHANCEMENTS](../PLATFORM_ENHANCEMENTS.md) rather than recreating provider services.

## Search routes (QF-SEARCH-001, 2026-12-12)

`PlatformSearchRoute.url(for:query:)` returns verified routes only (YouTube, YouTube Music, Prime Video, Reddit). `candidateURL(for:query:)` holds unverified public patterns for 11 more providers (Reddit was promoted to verified in QF-SOCIAL-045); `PlatformScreen` and `PlatformSearchBar` use them only when `candidatesEnabledAtLaunch` (DEBUG, `-QFCandidateSearch`). Promote a candidate by moving it into `url(for:query:)` after a signed-in check (see `docs/PROVIDER_FEATURE_PARITY.md`).


## Live provider suggestions (QF-244, 2026-12-21)

YouTube (`m.youtube.com`) and YouTube Music only (`ProviderSuggestionResult.supports`). `PlatformSearchBar` → `ProviderSuggestionLoader` (300 ms debounce, generation guard) → `WebModel.providerSuggestions(for:)` → `ProviderSuggestions.js` (composed after `ClosedDialog` + `PageDraft`, `.page` world, request-ID guard). The script finds exactly one header search box (`ytmusic-search-box input#input` / `yt-searchbox input[name=search_query]`). If the box is closed, it opens it first with the provider's single control: `button.topbar-button-search-button`, or YouTube Music's "Initiate search". Providers fetch suggestions only while their box is open. It then sets the value with one `input` event, never submits, and reads up to 12 rendered rows. Sign-in/account paths and pages with password fields are refused. `cancelProviderSuggestions(restorePage:)` clears the box on dismissal but not when results open or the query is handed to the provider's own field. Selection and submission use `PlatformSearchRoute`, so results, filters, pagination and playback remain the provider's. Selectors were checked against live signed-out markup on 2026-12-21 (QF-245). Not supported: deleting provider account history from QuietFeed, and suggestions for other providers. Account-history markers on signed-in rows are unverified.

## Back control removed (2026-12-27)

Owner request: QuietFeed draws no Back control anywhere (header capsule, `FacebookHeader`, `FloatingControls`, video and Reels overlays). Earlier entries that mention Back describe the history. Back navigation is the web view's edge swipe; floating controls are Close only (long-press Close for page actions still works).
