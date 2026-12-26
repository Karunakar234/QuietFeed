# Filters

## Prime Video playback safeguards (2026-12-25)

Prime Video now checks net forward progress and the visible countdown during experimental acceleration. It restores owned settings when the countdown stays near real time. Show Player survives temporary media loss. Strict resume is single-use and requires the original connected player, media source and current ad evidence. Equal or older frame settings revisions are ignored. Signed-in WebKit behavior remains unverified.

The Prime watchdog uses performance.now() and advances its high-water mark after 100 ms of net media progress. The acceleration check requires at least two countdown decreases over four seconds and reverts when the average drop is at most 1.25 seconds per second. A missing or increasing countdown resets the sample. These are conservative heuristics. The five-minute intervention deadline is checked during observation, not by a background timer. A missing player alone does not clear a release. A non-ad observation, navigation away or explicit mode change clears it.

## QF-095 — Phase 10 performance and battery (2026-12-14)

Pending roots are deduplicated across observer deliveries. At scan time, discard detached roots and descendants already covered by an ancestor. Apply the 256-root full-scan fallback to independent roots only, with a 4,096-entry emergency limit before flush. Both limits exclude the dedicated YouTube path. Document-scoped rules retain their existing scope. The two-second history fallback uses every other tick of the player safety timer when enabled and a separate interval otherwise.

## QF-090 — Phase 7 provider filters (2026-12-13)

Rules version 17 adds block_ad_banners and hide_recommendation_rows to the 11 expansion providers. Balanced enables banners. Distraction Free also hides recommendation sections. Exact matches use the section label, an internal heading reference or a direct heading. Item text alone never triggers the filter. Sections with media, buttons, editors, navigation or focus stay visible. Recognized library and search paths suppress recommendation filtering. The engine rechecks changed containers, releases only its own markers and retains the count marker across toggles. Check localized headings, custom controls and client-side navigation on signed-in devices.

## QF-PROVIDER-080 — Website interactions

For social Stay in QuietFeed and Spotify upsells, generic decline labels require promotion text or an app control in the nearest prompt. The engine skips editors and disabled or hidden targets. Prime and YouTube Music retain their separate matching policies.

Scroll filtering skips media, dialogs, menus, editors and focused controls. Focusing a translated bar restores it. QuietFeed restores only its own inline translation and keeps the website's transition rules and subsequent layout writes. See `open-app-prompts.test.js` and `scroll-chrome.test.js`.

## QF-FILTER-069 — Hide Continue Watching (2026-12-12)

Hide Continue Watching belongs to Settings → Home Screen rather than provider Filters. It is the inverse of the existing `showHomeContinueWatching` AppStorage preference used by Home and Edit Home. The change is immediate and persistent, with no provider DOM filtering and no deletion of playback history, Watch Later or saved items.

## QF-SOCIAL-059 — Reels playback-first defaults (2026-12-11)

Instagram's Hide Reels and One reel at a time controls are now opt-in. With defaults, `/reels/` opens and a shared `/reel/<id>/` page can swipe onward like Instagram; explicit saved choices still hide the feed or lock a shared Reel. Facebook remains ads-only with Reels and Watch untouched.

**Purpose:** Apply user-controlled, bundled per-platform content rules without breaking essential provider features.

**Implementation:** `rules.json` defines platforms/rules; `RuleSet.swift` validates structure/presets; `RuleStore.swift` loads preferences; `FiltersScreen.swift` renders summary, presets, platform cards, reset, and toggles; `FilterEngine.js` performs bounded DOM actions; `WebModel` installs state and supports temporary pause.

**Flow:** bundled rule → RuleStore effective toggle → WebModel document configuration → FilterEngine action → local insight count.

**Dependencies/interfaces:** PlatformSetting rule toggles, NavigationGuard, WeeklyInsightsStore.

**Limits:** selectors are provider-sensitive; unmatched selectors are inconclusive. Rules do not provide device-wide blocking or guaranteed ad removal. Some changes require page reload.

**Tests:** `NavigationGuardTests` release validation/presets/defaults; `Tests/js` synthetic YouTube/YouTube Music feed/search/player fixtures.

**Pending:** live provider compatibility checks and release-time JS suite.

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

## QF-SOCIAL-001 — social platforms and experimental sponsored-post hiding (2026-12-10)

Owner request: add Facebook and other social apps and remove their ads. Added Facebook (m.facebook.com), X, Reddit, Threads (threads.com; Instagram sign-in host allowed), TikTok and LinkedIn; each base URL answered 200 before registration. Every new platform receives the existing global press-only ad rule plus network blocking. New rule field `label_matches`: a `hide` rule hides a matched feed container only when a short element's whole text or an `aria-label` (≤ 24 chars) matches an anchored label — the post's own words never count; containers are found from late-added labels too. `hide_sponsored` added for those six and Instagram ("Sponsored", X "Ad", Reddit/LinkedIn "Promoted", TikTok "Sponsored"/"Ad"), **off by default and titled experimental** per owner choice. Container selectors and labels are unverified against live feeds; Facebook is known to scramble its label, so it may miss ads there. Tests: `Tests/js/social-sponsored.test.js` (6 synthetic fixtures), Swift `socialPlatformsAreRegisteredWithExperimentalSponsoredRules`; JS 224/224, native 251/252 (1 skipped live YouTube probe). No live/simulator/device check.

## QF-GLOBAL-SKIPPER-020 — scroll-chrome rescans bounded (QF-012, 2026-12-10)

Measured in jsdom (deterministic call count, not timing): with an autohide rule on and no pinned bar on the page, 40 downward scroll events ran 40 full bar scans, each forcing layout reads (6 `elementFromPoint`, `getComputedStyle` walks, `querySelectorAll`, `getBoundingClientRect`). A scan that finds no bar is now retried at most every 500 ms; a successful hide and a new page still scan immediately. After: at most 2 scans for the same 40 events, a bar created later is still hidden after the interval, and scrolling to the top still shows it. New `Tests/js/scroll-chrome.test.js` (3 fixtures); JS 218/218. Real-device scroll performance (Instruments) remains unmeasured.

## QF-GLOBAL-SKIPPER-019 — remaining QF-UI-024 items (2026-12-10)

No simulator UI approval. Filters now sets a large navigation title like the other tabs (left automatic, it started inline and turned large after a search). Not changed, by decision rather than oversight: the Filters search field's width is the system `.searchable` navigation-bar drawer; the teal band is the shared Obsidian Glass surface's 20 pt, 24% bottom glow drawn behind text (changing it would restyle every card; owner design call). Build passed; title behavior not re-checked at runtime.

