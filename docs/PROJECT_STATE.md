# Project State

## QF-091 — Phase 8 platform health (2026-12-14)

Platform Health now offers a manual, read-only check for the current page across all registered providers. Its transient observations are excluded from diagnostic exports. Device validation is still required. The capability grid remains unchanged.

## QF-090 — Phase 7 provider filters (2026-12-14)

The 11 providers that previously had only global ad and app-prompt protection now offer two more filters. Banner filtering defaults on and Hide recommendation rows defaults off. The engine restores reused sections and tracks each hidden element once. Live validation remains pending.

## QF-089 — Phase 6 system playback (2026-12-14)

YouTube Music can request system Picture in Picture for eligible visible music videos. Twitch can keep the audio session active when its stream remains audible in the background. The registry still requires device validation. No system playback behavior is guaranteed.

## QF-088 — Phase 5 streaming mini-player (2026-12-14)

The streaming registry now reports conditional in-app video minimization for 16 services. A compatible main-document player must be active. Confirm on signed-in devices before marking individual services verified. System PiP, DRM and background policies are unchanged.

## QF-087 — Phase 4 music controls (2026-12-14)

Pandora and Amazon Music now share the compact music bar with Spotify and YouTube Music. Track changes, sign-in, skip availability, artwork and page destinations need signed-in iPhone checks. The existing system media control and background policies are unchanged.

## QF-086 — Phase 3 streaming and social controls (2026-12-14)

The shared header offers explicit website search for providers without an enabled results URL. Page Shortcuts scans the current page on demand for streaming and social destinations. Device checks are pending for signed-in pages, alternate hosts, localization and player overlays.

## QF-085 — Phase 2 playback and search (2026-12-14)

YouTube has speed controls and a manual Up Next list for the current session. YouTube Music and Spotify can keep a compact player above Home. Website search, queue, lyrics and library access depend on the controls available on each provider page. Signed-in iPhone checks remain pending.

## QF-084 — Phase 1 media identity and profile isolation (2026-12-13)

All 28 provider IDs now have explicit share hosts and media rules. The active QuietFeed profile supplies playback history. SwiftData migration, iOS Share and signed-in device checks are pending.

## QF-083 — Search privacy, library and playback (2026-12-13)

Home filters, local playlists, account-scoped recents, provider privacy controls and playback changes are implemented. Native validation and provider testing remain pending.

## QF-SEARCH-082 — Search and media controls (2026-12-13)

Home searches saved media and playback history. Settings → Search can hide and pause remembered searches or opt into candidate destinations. Home and platform bars offer on-device voice input on iOS. Website suggestions require a matching search control on the provider page. Media selection and background transitions have fixture coverage. Native build, permissions and signed-in behavior await device verification.

## QF-SEARCH-081 — Search from Home and local suggestions (2026-12-13)

Home uses enabled release routes. Provider search filters local history and supports individual removal. Focus blocks shortcut searches before navigation and history writes. Native validation is pending.

## QF-PROVIDER-080 — Platform switching and website controls (2026-12-13)

The switcher now searches provider names and aliases on device. Every registered platform has a dedicated mark. Immersive browsing exposes the same switcher from Close. Social and Spotify dismissals require promotion context, and scroll filters protect editing, playback and provider styling. See [provider coverage](PROVIDER_FEATURE_PARITY.md) and [test status](TEST_STATUS.md). Swift compilation and signed-in behavior remain unverified.

## QF-SEARCH-002 (part 2) — native validation of the merge (2026-12-12)

Owner ran Product › Test on `2001eff`. On the physical iPhone the build succeeded but 0 tests ran (free-profile 3-app limit blocked the UI test runner; the unit test bundle failed to load on device). On the iPhone 17 simulator: 276 tests, 0 failed, 1 skipped (the live YouTube probe `providerLoadsUnderObsidianAppearance`). This covers `CandidateSearchRouteTests` (4), `PlatformSearchRouteTests`, `everyPlatformInheritsTheLogoOnlyCapsule` and `expansionPlatformsAreRegisteredOnceOverHTTPS` (failing since QF-SOCIAL-055, now passing). Candidate search routes remain unverified on live sites.

## QF-SEARCH-002 (part 1) — merge, open-app store links, validation (2026-12-12)

Merged GitHub `main` (QF-SEARCH-001) into the owner's unpushed local `main` (QF-SOCIAL-036…074) as `5266acb`, keeping both; Reddit was already a verified search route locally (QF-SOCIAL-045), so it left the candidate list. The full JS suite on the merge was 263/283: the 20 `open-app-prompts` failures recorded as in-progress in QF-SOCIAL-055. Cause: on the 20 non-social providers, App/Play Store hand-off selectors were either missing or (Prime) inside the same rule as the "Open app" text pattern, and a rule's text pattern applies to all its selectors, so a store link labelled "Install" never matched. Each of those providers now has one selector-only hide rule (`itms-apps:`, `intent:`, `market:`) under its existing app-prompt key and title, so the Filters switch is unchanged; Prime's text rule drops the unreachable store selectors. `expansionPlatformsAreRegisteredOnceOverHTTPS` now expects the ad rule plus two app-prompt hide rules with one shared title. JS 283/283. Swift build and tests still pending (Xcode access here is click-only; owner to run ⌘U).

## QF-SEARCH-001 — candidate search routes and provider parity inventory (2026-12-12)

Full parity request (all providers, all phases). Work possible without Xcode, devices or provider accounts:
- **Search:** `PlatformSearchRoute` gains a candidate tier for 11 providers without a verified route (Facebook, X, Threads, TikTok, LinkedIn, Twitch, Netflix, Apple TV, Tubi, Crunchyroll, Amazon Music). Candidates are offered only in DEBUG builds launched with `-QFCandidateSearch` (same pattern as `-QFCandidateFooters`); release behavior, verified routes, the header and App Intent search are unchanged. Candidate searches are not stored in history. Path-style routes (Tubi, Amazon Music) escape `/ ? # ;` so a query stays one segment. Spotify, HBO Max, Disney+, Peacock, Hulu, Paramount+ and Instagram stay without search (earlier evidence); providers with unknown patterns are not guessed.
- **Parity inventory:** new `docs/PROVIDER_FEATURE_PARITY.md` covers all 28 registered providers with a status grid (counted: 168 applicable cells, 7 VERIFIED = 4.2%, 103 VERIFIED + IMPLEMENTED — VALIDATION PENDING = 61.3%) and per-provider gaps. New `Tests/js/provider-parity-doc.test.js` fails when a provider is added or removed without updating it, or when the stated totals drift.
- **Validation:** JS suite run locally (see TEST_STATUS). Swift changes and the new `CandidateSearchRouteTests` were not compiled: no Xcode or Swift toolchain in this environment. No simulator, device or signed-in check.
- **Not done in this pass (blocked, not attempted as fakes):** signed-in provider flows, playback/mini-player changes, TV targets review, performance measurement. Each needs Xcode, a device or accounts.

## QF-SOCIAL-073 — restore TikTok header over video (2026-12-12)

TikTok remains an edge-to-edge video surface but now keeps QuietFeed's shared header floating above it. The standalone video Back control is suppressed on TikTok to avoid duplication; other full-screen providers retain their existing Back-only chrome. Build and runtime validation are pending.

## QF-FILTER-069 — Hide Continue Watching (2026-12-12)

Settings → Home Screen now includes hide switches for every optional Home section: Continue Watching, Favorite Platforms, Saved Library, Recently Opened, Usage Insights, Focus Mode, Pick Up Where You Left Off and Recommended for a Quieter Feed. Each uses a persistent preference observed by Home; the first five stay synchronized with Edit Home. Hiding sections does not delete recovery state, playback history, Watch Later, saved content, favorites or usage data.

## QF-SOCIAL-065 — provider-owned Reel playback controls (2026-12-12)

Instagram Reels, Facebook Reels/video and TikTok video pages keep the provider's own play/pause, seeking and progress controls without a duplicate QuietFeed playback overlay. Edge-to-edge video and vertical navigation remain.

## QF-VIDEO-067 — full-screen layout for every video provider (2026-12-12)

Recognized Reel/watch routes still enter full screen immediately. Every registered video provider now enters the same edge-to-edge layout once its playback bridge reports ready, playing, paused, buffering, seeking, interrupted or completed media. Catalog/home pages do not hide navigation merely because the provider supports video, and music-only providers are excluded. Playback controls remain provider-owned to prevent duplicates. Build, tests and device interaction are pending.

## QF-SOCIAL-059 — Instagram and Facebook Reels play like their apps (2026-12-11)

Instagram now matches Facebook's playback-first default: Hide Reels is off, `/reels/` opens normally, and One reel at a time is off so a shared Reel can swipe onward. Both Instagram focus controls remain available and explicit saved choices still win. Facebook already had no Reels/Watch/single-item filters and remains unchanged. Source/static validation pending; build/tests/device not run for this change.

## QF-SOCIAL-051 — Instagram app-style scrolling chrome (2026-12-11)

Instagram now defaults to the same app-style layout policy as Facebook while preserving stored layout choices: its unified replacement header remains visible in the full-screen layout, and its live website bottom navigation follows scroll direction by default. Scrolling down lets the feed use the entire screen; the header/footer return after scrolling settles or reverses. No unverified native footer routes were introduced. Source diagnostics pending; build/tests/device not run under the current validation rule.

## QF-SOCIAL-049 — Instagram controls unified into the shared header (2026-12-11)

Instagram's shared capsule now includes its account chevron, Create (+), and Activity (heart) controls. A provider bridge presses Instagram's live controls and hides the duplicate website row only after all three are detected together in one compact top row; missing or changed markup leaves the original row visible. The controls use a reusable, stable-identity SwiftUI header section shared with Reddit's live menu. Source diagnostics pending; build/tests/device not run under the current validation rule.

## QF-SCROLL-047 — remove per-frame scroll task/timer churn (2026-12-11)

Native WebKit scrolling no longer cancels and allocates a Swift `Task` for every `contentOffset` update. One settle monitor now follows the latest activity timestamp and clears the chrome state after the same 500 ms idle period; shutdown cancels it. Nested website scrollers likewise keep one JavaScript idle timer with a moving 1.2 s deadline instead of recreating a timeout every frame. Hide/show thresholds and behavior are unchanged. Source diagnostics pending; no build, tests, runtime comparison or Instruments trace under the current validation rule, so smoothness improvement is not yet measured.

## QF-SOCIAL-045 — Reddit controls unified into the shared header (2026-12-11)

Reddit's shared capsule now includes its hamburger navigation and Search. A document bridge hides Reddit's duplicate website header only after it detects both controls in a compact top bar; otherwise the website header remains as the safe fallback. The hamburger presses Reddit's live control in place, while Search uses Reddit's `/search/?q=` page in the existing inline search flow. YouTube, YouTube Music and Facebook retain their existing integrations; providers without verified controls keep their own headers. Source diagnostics pending; build/tests/device not run under the current validation rule.

## QF-SOCIAL-043 — remove the circular ellipsis from every provider header (2026-12-11)

The shared `WebTopBar` no longer renders a separate circular three-dot Page Actions control. Page Actions remains available from the existing platform logo/name menu, including logo-only YouTube and YouTube Music headers, so filters, sharing, sessions and verified provider actions are preserved. Facebook's three-line provider Menu remains because it is navigation rather than the removed ellipsis. Source diagnostics pending; build/tests/device not run under the current validation rule.

## QF-SOCIAL-041 — remove open/install-app promotions on every provider (2026-12-11)

Every registered provider now has a default-on Stay in QuietFeed/open-app rule, including streaming, video, music and Indian services rather than only YouTube and social providers. Exact action controls such as Open/Get/Use/Watch/Listen/Play/Continue in app are hidden when supplied as visible text, `aria-label`, title or value; ordinary page copy that mentions an app remains. Existing provider-specific dismissals and app-scheme rules remain. JSON validation and coverage checks passed; automated suites and live-provider checks were not run under the current validation rule.

## QF-SOCIAL-036 — floating app chrome, first on-screen check (2026-12-11)

QF-SOCIAL-021…035 (full-screen pages with floating clear-glass header/footer in brand colours for every app; Facebook one-line composer header and six-tab footer; YouTube header like YouTube Music) are committed in `92a28b5`. They were checked on the iOS 27.2 simulator: the core layout works with no crash. Open issues: the footer overlaps the home indicator, the clock is unreadable on Facebook's white feed, the shared header returns collapsed after scrolling, hit targets are small, and Reddit's top bar is duplicated (QF-SOCIAL-037). Signed-in device checks are pending.

## QF-SOCIAL-021 — Facebook capsule footer (2026-12-11)

Facebook's bottom navigation now uses the iOS app's floating capsule style: icon-only Home, Video, Friends, Groups, Notifications and Menu with a selected pill. Messages and Marketplace are still recognized for routing but left to Facebook's header. Live diagnostics clean; build/tests/device not run.

## QF-SOCIAL-019 — Facebook native-app layout default (2026-12-11)

Facebook now defaults to the immersive provider layout when no layout preference has been saved: Facebook's own header remains at the top, its feed fills the browser, and QuietFeed's recognized live Facebook destinations remain in the bottom Obsidian Glass navigation. A person's stored Show Header or Immersive Layout choice still wins. The Facebook navigation bridge is no longer coupled to Hide header, so that filter continues to control the provider header's scroll behavior without removing the bottom replacement. Other providers keep their existing defaults. Xcode live diagnostics are clean for the three edited Swift files; builds, tests and device validation were not run under the current validation rule.

## QF-SOCIAL-017 — social chrome validation checkpoint (2026-12-11)

Validation found and fixed one registry mismatch: Facebook's bundled Hide header default was still on, contradicting the capsule-default behavior and failing `socialPlatformsAreRegisteredWithExperimentalSponsoredRules`. It is now off for new/default settings; existing user choices remain stored. Build for testing passed and the requested PlatformTabs, LauncherLink and NavigationGuard selection passed 38/38 after the fix. Simulator runtime: TikTok loaded and the “Get the full app experience” promotion was absent, so dismissal is verified for that state. Facebook could not be inspected because the app unexpectedly exited; a fresh follow-up reproduced the exit immediately after install/run, before Facebook interaction. Captured output had XPC warnings and stdout closure but no exception, assertion, signal or termination reason, so no cause is claimed. Facebook footer and Open app removal remain pending on a physical iPhone or a stable simulator run.

## QF-SOCIAL-016 — Facebook app-style live navigation (2026-12-11)

Using the supplied Facebook app and embedded-site screenshots as the reference, QuietFeed now moves a fully recognized Facebook primary navigation row into its bottom glass bar. The live bridge supports Home, Watch, Friends, Groups, Messages, Alerts, Marketplace and Menu, but renders only the destinations present together in the current page; tapping uses Facebook's own live links in the same WebView. The matched website row is hidden only while the replacement is available. QuietFeed's Back/actions/Close capsule remains for app routing and recovery. Build for testing passed; the focused route/selection test passed 1/1. The signed-in layout still needs an on-device visual re-check.

## QF-SOCIAL-015 — dismiss TikTok full-app promotion (2026-12-11)

With Stay in QuietFeed enabled, a TikTok-only document handler matches the screenshot-confirmed modal by its exact “Get the full app experience” heading and “Open TikTok” action. It presses the modal's small close control when exposed and hides only the matched modal as a fallback. The handler follows live rule changes and excludes unrelated TikTok dialogs. Xcode diagnostics and build pass; the result needs a device re-check.

## QF-SOCIAL-014 — hide Facebook Open app promotion (2026-12-11)

Facebook's Stay in QuietFeed handling now recognizes the screenshot-confirmed exact Open app action whether Facebook renders it as a link, button or button-role element. It hides a bounded fixed or sticky single-action wrapper when safe, otherwise the exact control itself; posts, forms and dialogs remain excluded. Xcode diagnostics and the project build pass. The updated behavior still needs a device re-check.

## QF-SOCIAL-013 — Facebook destination merge repair (2026-12-11)

Restored the JSON-safe Facebook destination descriptors consumed by `WebModel` after the staged `PlatformTabs` generalization removed that member during integration. The descriptors use the current Feed, Watch, Notifications and Menu IDs/routes and do not mark candidate footer tabs as verified. Xcode live diagnostics are clean and the project build passes; no tests or signed-in device checks were run.

## QF-SOCIAL-010 — shared capsule header and staged glass footers for social providers (2026-12-11)
## QF-SOCIAL-012 — Facebook promotion cleanup

QuietFeed restores elements that Facebook reuses after showing an Open app promotion. It rechecks the target when labels or content change. Signed-in iPhone verification is pending.

## QF-SOCIAL-011 — Facebook capsule navigation

Owner request: Facebook and the other providers follow the YouTube/Instagram Obsidian Glass capsule pattern. No builds or tests run (not authorized).
- **Header:** the shared `WebTopBar` capsule is again the default for every provider, including Facebook, X, Reddit, Threads, TikTok, LinkedIn and Instagram (QF-SOCIAL-004 had made edge-to-edge the default by tying it to Hide header). The capsule shows the provider logo, Back when available, page actions and Close; Search and Profile stay limited to providers with verified routes (`PlatformSearchRoute`: YouTube, YouTube Music, Prime Video), so none are shown for social providers. Immersive (edge-to-edge with movable Back/Close) is now a per-provider opt-in (`immersiveLayout.<platform>`) from page actions ("Immersive Layout"), with "Show Header" in the floating pill's menu to return. Hide header keeps its original meaning (the site's own top bar follows scrolling); the six social providers' descriptions now say so.
- **Footer:** `PlatformTabs` generalised with per-tab path prefixes and a verified flag; YouTube and YouTube Music tabs, active-tab matching and actions are unchanged. Candidate tabs (unverified while signed in, so hidden by default; shown in DEBUG with launch argument `-QFCandidateFooters`): Facebook Feed / Watch (incl. Reels) / Notifications / Menu (`/bookmarks/`); X Home / Search / Notifications / Messages; Reddit Home / Popular / Inbox; Threads Home / Search / Activity; LinkedIn Home / Network / Jobs (incl. saved jobs) / Notifications. TikTok, Instagram, streaming and music providers keep their own navigation (no QuietFeed footer, no duplicate bar). Social tabs navigate in place (`WebModel.open`), keeping account, session and Back history. The footer hides while the software keyboard is up (all providers, including YouTube) and in the immersive layout; it already hid in video fullscreen.
- **Content:** providers render their own feeds and media; Facebook filtering stays ads-only (Stories, Watch, Reels, videos and posts untouched).
Tests added (not executed): `candidateFootersStayHiddenUntilVerified`, `capsuleIsTheDefaultAndImmersiveIsOptIn`. Xcode live diagnostics clean for edited Swift files.
Facebook defaults to a compact QuietFeed header with Back, page actions and Close. Keep the Hide header preference available for the edge-to-edge layout. The glass footer uses the live Facebook links found in a fully matched navigation row and replaces that row only when every control has a supported destination. It preserves the site's own navigation when the row cannot be matched or a composer, dialog or fullscreen presentation takes focus. Stay in QuietFeed can hide a fixed, standalone Open app promotion linked to Facebook's app. The Facebook feed keeps its own theme and Ads-only filtering. The signed-in layout, routes and promotion markup still need device verification.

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


Updated: 2026-12-06 from working tree based on commit `e1d5b55` (ad handling QF-023/QF-024 uncommitted).

| Area | Status | Evidence / limitation |
|---|---|---|
| Obsidian Glass Home and navigation | DONE | Implemented and builds; screenshot fidelity history exists, current device recheck pending. |
| Provider skin (YouTube, YouTube Music) | IN_PROGRESS | 2026-12-08: QF-UNIFIED-HEADER-010: both use Instagram's floating capsule (logo only, Search, page actions, Close; YouTube Music's profile), provider top bars hidden; simulator checked, signed-in and iPad pending. QF-OBSIDIAN-SKIN-003 phases 4–6 partly done: glass chips with cyan selection, inset YouTube cards, glass music rows, cyan progress, QuietFeed bottom navigation restored. Full Swift suite 213/214 (1 skipped by design), JS 96/96, simulator screenshots of 3 screens. Phase 3 single-row header done on the simulator. Mini player inset, internal pages, landscape, and device checks are open. |
| Embedded platform browser | DONE | Shared WebModel/PlatformScreen architecture; 11-platform enhancement audit is recorded, while live provider behavior remains device/site dependent. |
| Filters, Blocking, Stats, Settings | DONE | Native control-center screens use real local data. |
| Universal media library | DONE | SwiftData merge, collections, search, archive, deduplication tests exist. |
| Playback state and mini-player | DONE | State machine and single-owner session implemented; physical PiP verification remains UNVERIFIED. |
| Intelligent browser sessions | DONE | Bounded cache, restoration metadata, private-session rules, switcher implemented. |
| Widgets and native integrations | DONE | Widgets, typed routes, App Intents, Spotlight/quick-action scaffolding implemented. System behavior needs device verification. |
| Share Extension | DONE | Durable validated Watch Later handoff; iOS 27 item loading fixed and build verified. |
| iPad/adaptive layout audit | IN_PROGRESS | Width-bounded tab bar/library and constrained mini-player geometry implemented; build and 2 geometry tests pass. Portrait/landscape/live-resize visual checks remain UNVERIFIED. |
| Performance/energy profiling | IN_PROGRESS | Removed a source-confirmed YouTube cost: global recursive interception of every JSON parse. JS fixtures pass 34/34, but live WebKit, memory, hangs, and energy remain unmeasured because command-line Instruments cannot access CoreSimulator services. |
| Security/stability audit closure | IN_PROGRESS | Required-reason API inventory is complete: app, widget, and share manifests declare only evidence-backed UserDefaults reasons. Build and 14 focused storage/privacy tests pass. Runtime hardened-process entitlements remain deferred; CLI static analysis is blocked by preview-macro sandbox loading. |
| Release readiness | BLOCKED | Physical iPhone, accessibility, PiP, provider login/playback, privacy, and App Store checks pending. |

Latest validation (2026-12-05): build-for-testing passed and `PlatformCapabilitiesTests` passed 3/3 after the PiP-claim fix. Earlier validation: build-for-testing passed, JavaScript filter fixtures passed 34/34, and focused browser/playback/navigation tests passed 36/36 from the platform-audit working tree. Privacy tests previously passed 14/14, security/navigation/privacy tests 40/40, and performance benchmarks 3/3. No full-suite, live-provider, physical-device, or static-analyzer success is claimed.

Failed tests: none currently confirmed. Unverified: live websites, Siri, widgets on device, Bluetooth/AirPlay, PiP, background playback, energy/memory, iPad resizing.

Next priority: measured YouTube device profiling, without displacing unresolved release blockers; see [NEXT_TASK.md](NEXT_TASK.md).
