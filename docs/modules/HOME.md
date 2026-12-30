# Home

## Sapphire preview consistency (2026-12-30)

Static Watch uses the same bundled sunset as the cinema model, inside a clipped 16:9 frame. Home and preview share the 960 × 540 center crop. Artwork mode still fits the entire image. Preview models load covers only for eligible visible cinema screens. Explicit artwork viewing allows loading except under critical thermal conditions. Hidden previews release cover images on memory warnings.

## Continue Watching (2026-12-30)

The Continue shelf uses active-account history in reverse chronological order. It selects enabled providers in the current channel before deduplication and the eight-item limit. New, live and at least 90 percent complete items remain excluded. Resume selection includes the account and content key. Watch from beginning sends zero through the same checks as Resume.

## Accessible 3D Preview controls (2026-12-30)

Preview controls stack with text labels when space is limited. The picker uses a menu at accessibility sizes. VoiceOver reports manual rotation and tilt, adjusts rotation in 30-degree steps and offers available tilt directions and reset.

## 3D Preview gestures (2026-12-30)

3D Preview locks the initial gesture direction. Horizontal swipes change yaw and pause motion. Vertical and diagonal scrolling leave rotation alone. Use the tilt buttons for pitch. Artwork starts facing forward and Reset applies to the current view.

## 3D Preview visibility and cover art (2026-12-30)

3D Preview uses Home power and motion tiers. Automatic movement requires an active visible stage, permission for motion, VoiceOver off and no manual pause. Watch uses a 16:9 crop of the selected thumbnail and keeps the full image in Artwork mode.

## Home scene lifecycle (2026-12-30)

Frozen frames use the visible Home state, rounded display pixels and cover identity. They coalesce resize updates, cap the longest edge at 1600 pixels and release hidden snapshots on memory warnings. Pausing invalidates queued motion updates and cancels tap resets.

## Home transitions and frozen artwork (2026-12-30)

Home fades the two models together for 280 ms. Another selection during that fade settles immediately. Pausing clears outgoing nodes. Frozen Watch uses the same artwork material as live Watch. Low Power Mode and serious thermal pressure prevent new cover requests.

## Cinematic glass (2026-12-30)

The shared crystal shader uses directional highlights with cyan and rose edge tints. Watch applies a separate surface finish to the artwork face so changing the cover preserves the reflection.

## Home resume controls (2026-12-30)

The track uses the displayed scene bounds and reserves 104 pt on the Play side. A visible arc shorter than 88 pt falls back to a compact track. Horizontal input interpolates between rim samples.

## Sapphire Home framing (2026-12-30)

Tap the arrow to open the selected app. Hold it for preview, animation and collapse options. Resume cards keep a separate menu. SapphireRimProjection shares the Home camera angle and aspect with the scrubber.

## Home category holograms (2026-12-29)

HomeScreen maps each category to SapphireHeroKind independently of the provider. Watch uses the selected history thumbnail when available over HTTPS and a locally drawn sunset otherwise. Listen uses decorative bars. The shared stage replaces just the active sculpture and bounds outgoing nodes during rapid changes. Reduce Motion uses a frozen frame. Critical thermal state and disabled effects use static art. Provider cards keep their own previews.

## Adaptive Sapphire Home (2026-12-27)

`SapphireViewport` reads the hosting window. Phone landscape uses a split hero and launcher at 640 pt or wider. Tablets show eight shortcuts and three cards from 700 pt wide and 520 pt tall. Landscape windows at least 960 × 580 pt use the shared navigation actions in a sidebar. Narrow windows and accessibility text sizes use the stacked layout. Recently played uses visible audio history for enabled apps. The 3D Preview button and highlight menu open the same scene.

## Cinematic Home (2026-12-26)

Use Highlight options beside the title for 3D Preview, Live 3D whale and Collapse highlights. The compact wordmark stays inline. Category controls scroll if necessary. The launcher shows six shortcuts where space permits, with a 44 pt minimum width.

## Library entry points (2026-12-26)

Library is the fifth dock tab again (owner choice 2026-12-26, matching the reference). On iOS `MainTabs` hosts the six pages itself (built on first visit, then kept alive) instead of a system `TabView`, so no UIKit "More" list appears (QF-UI-025). Inactive pages get `isActiveAppTab == false`, which pauses the live hero. Home still presents `SavedLibraryScreen` as a sheet (Done shown only when presented) from:
- Profile → Saved Library;
- the Saved Library link under All apps;
- collection search results;
- the `library`, `librarySearch` and `collection` deep links (widgets, Control Center, App Intents).

## Sapphire logo (2026-12-26)

The Home header uses the transparent `BrandMark` asset at 38 pt beside the title. Keep its original colors and let the title provide the accessibility label.

## Sapphire sheets (2026-12-26)

- Focus quick start reuses `SapphireShieldHero`, with the same progress values as Blocking.
- Notifications and Profile use `ThemedSection` glass rows. Notification rows put provider marks on crystal tiles; Profile rows use `CrystalSymbol`.
- `GlassEmptyState` replaces the system unavailable view when no notification page is available.
- New DEBUG previews: "Sapphire profile sheet" and "Sapphire notifications sheet".

## Sapphire All Platforms and Edit Home (2026-12-26)

All Platforms (shown with "All apps"):
- Grid tiles put each provider's 40 pt mark on a 60 pt `crystalTile` in its brand tint, with `CrystalPressStyle`. The favourite star, context menu and VoiceOver actions are unchanged.
- Each category is one drawn glass group with a sapphire category icon.

Edit Home:
- Uses `ThemedSection` glass rows on the Sapphire background, with provider marks instead of SF Symbols.
- Its preview strip uses small crystal tiles, and "No Favorites" uses `GlassEmptyState`.
- Reorder (`onMove`, Move Up/Down) and the save path (`draft.apply`) are unchanged.

New DEBUG previews: "Sapphire Edit Home" and "Sapphire app tiles".

## Sapphire crystal tiles and spatial cards (2026-12-26)

My apps tiles use `crystalTile(tint:)` and `CrystalPressStyle`. The tile has a pearl face, the provider's tint inside, visible lower thickness, cyan and pink edge reflections and a coloured ground reflection. Pressing scales it to 0.94 and tips it in perspective, with a light haptic.

Continue and Explore cards use `spatialCard(_:)`, which alternates leading and trailing: (open book: the outer edge stays anchored and the inner edge tilts 6° toward the viewer; keep at least 24 pt between cards)

- a 4.5° Y and 2.2° Z open-book tilt with the outer edge raised;
- a spectral edge, a 14 s light sweep and a ground reflection.

Accessibility sizes lay the cards out in one column with one tilt. Reduced effects and Reduce Transparency draw solid tiles and plain edges. Reduce Motion stops the sweep.

## Sapphire live Home hero (2026-12-26)

`SapphireHeroScene` draws the hero on iOS. `SapphireHeroQuality` picks a tier:

| Tier | When | Rendering |
| --- | --- | --- |
| `full` | No limits apply | 60 fps |
| `balanced` | Fair thermal state | 30 fps, half the particles |
| `frozen` | Reduce Motion, Low Power or serious heat | One still 3D frame |
| `still` | Reduced effects or critical heat | `SapphireHero` image |

The scene animates only while visible, active and not under a provider. Device motion uses `CMMotionManager` gravity, which needs no permission. It is low-pass filtered and limited to about ±4° and ±3°. A tap starts a water ripple and a light haptic. Play sends a rim pulse. The scene is decorative and hidden from VoiceOver. The progress arc, Play and bookmark remain the existing SwiftUI controls.

Asset provenance: the mesh is the repository's `SapphireWhale` dataset. The sky, clouds, skin, water, droplet, bubble and sparkle sprites are drawn in code. No third-party models or textures were added.

Known gaps against the reference:

- The mesh is low-poly, so there is no fine surface detail.
- There is no true refraction (SceneKit shader modifiers cannot sample the backdrop).
- Islands are primitive shapes.
- The near pectoral fin dips below the rim.
- The whale does not extend behind the header.

## Sapphire 3D preview (2026-12-26)

On iPhone, tap 3D Preview on the expanded Home artwork or 3D on a Continue or Explore card. Drag, rotate by button, pause, reset or choose Done. The whale is a local 2,336-triangle mesh. Artwork is a texture on a beveled panel. A missing thumbnail uses labeled local art. Provider playback and opening still use the original card actions. Automatic motion stops with VoiceOver, Reduce Motion or reduced effects.

## Sapphire Home composition (2026-12-26)

Sapphire uses separate artwork, collapse and status preferences. The initial order is header, whale, channels, six-wide apps, Continue or Explore, then status. All apps expands favorites and the category grid. Long-press Profile for notifications. Explore opens enabled providers with local illustrations and has no fictional history. Explore keeps a 10 pt inset (tilt projects past the frame) and a lone card stays half width. The featured title is heavy uppercase; Focus Mode uses a pale sapphire card.


## QF-HOME-201 — Home visual refinement (2026-12-18)

`ObsidianGlassSurface` is a single clipped fill with a radial accent, and it reads `HomeAppearance` (`glassIntensity`, `reducedVisualEffects`). The All Platforms layout is `homePlatformLayout` (`grid` by default, or `detailed`). `PlatformAppTile` renders the grid and `ServiceCard` the detailed view. `FavoriteBrandCard` and `HomeFavoriteOrder` handle favorites reordering: only favourites' existing `sortOrder` slots are reshuffled. `HomeNotificationsSheet.entries` lists providers with a known notifications or activity tab in `PlatformTabs`. Home reserves `Layout.floatingTabBarClearance` plus `HomeScreen.miniPlayerClearance` while the mini-player shows, through `contentMargins`. `ProviderLogoRegistry` is the single source for provider marks.

## QF-HOME-200 — Obsidian Liquid Glass Home (2026-12-18)

`ObsidianHomeHeader` takes `toggleSearch` and `openProfile`; Edit Home and Library moved to `HomeProfileSheet`. `HomeHeroCarousel` (`homeHeroAutoRotate`, `homeHeroCollapsed`, `showHomeHero`) routes pages through `HomeScreen.openHero`. `QuickStatusDashboard` (`showHomeDashboard`) uses `HomeProtectionSummary`, which counts enabled platforms whose rule toggles are on. `PlatformCategorySelector` stores `homePlatformCategory` and ignores stale selections. Tabs are switched with the `selectAppTab` environment value set in `MainTabs`.

## QF-100 — Social search and draft protection (2026-12-14)

Website search checks viewport intersection and skips post and editor controls. When a visible dialog is open, handoff requires one search dialog without an editor. It must have an English Search label or an unnamed dialog with a search landmark. Other or localized dialogs may need manual input. Field eligibility is checked again after focus. Direct search URLs and local search are unchanged.

## QF-096 — Phase 11 provider privacy (2026-12-14)

Website search rechecks the current route and sensitive inputs before launching, while waiting for a field and after focus. A password, payment autocomplete token or verification field anywhere on the page prevents handoff. Local search and direct provider routes are unchanged.

## QF-094 — Phase 9 adaptive layout (2026-12-14)

The Home search scope uses segments at 540 points of result width or more. Narrow windows and accessibility sizes use a menu bound to the same selection.

## QF-083 — Search privacy, library and playback (2026-12-13)

Use All, Videos, Music, Saved or History. View All expands a section beyond eight matches. Titles with unknown media type use the provider as a hint. Imported tracks play locally.
Continue Watching includes unfinished items with a known position even when duration is missing. Open the library shelves to favorite a title or add it to a local playlist. Collections support manual playback in saved-date order. Pin one first on Home through its menu. Playlists do not sync with websites or advance automatically.

## QF-SEARCH-082 — Search and media controls (2026-12-13)

Type a title, creator or platform to find saved items and playback history. Each section shows up to eight matches. Playback History uses the existing account-aware resume path. Search text stays local until a user chooses a platform. Settings → Search → Experimental platform search adds 11 optional destinations to the four default routes. Experimental searches stay out of recent searches. Turning off Remember platform searches hides stored entries and stops new writes. Clear Search History remains available separately.

The microphone appears in Home and platform search on iOS. Speech recognition requires on-device support for the current locale and user permission. Audio is processed in memory. Stop with the mic control or wait up to 15 seconds. Review text before submitting.

## QF-SEARCH-081 — Search on a platform

Home builds choices from enabled settings in display order and checks the release version of `PlatformSearchRoute`. Selecting a service opens the query through the normal Home navigation path. Offline and Focus checks precede navigation. Typing alone never contacts a provider.

**Purpose:** Launch platforms and expose favorites, Continue Watching, Watch Later, library, recents, and optional local insights.

## QF-HOME-071 — Settings visibility controls (2026-12-12)

Settings → Home Screen exposes inverse toggles for all optional Home preferences: `showHomeContinueWatching`, `showHomeFavorites`, `showHomeSavedLibrary`, `showHomeRecents`, `showHomeInsights`, `showFocusModeCard`, `showHomeResumeCard` and `showHomeRecommendations`. Changes are immediate and persistent. Hiding a section changes presentation only; it does not delete its data or discard recovery state. The five layout preferences shared with Edit Home stay synchronized through AppStorage.

**Implementation:** `HomeScreen.swift` queries SwiftData settings/history/saved data and routes through the environment `PlayerSession`/`IntentRouter`. `HomeCards.swift`, `ObsidianGlass.swift`, `EditHomeScreen.swift`, and `SearchResults.swift` provide reusable cards, editing, and grouped local search. Home layout preferences persist without modifying media/accounts.

**Flow:** SwiftData queries → filtered/ordered view data → typed route or `PlayerSession.open` → `PlatformScreen`. Launcher changes publish a widget snapshot.

**Dependencies/interfaces:** `RuleStore`, `PlatformSetting`, library models, `UsageStore`, `FocusSessionStore`, `LauncherSnapshot`. Use existing favorite/order/edit logic; do not add a second launcher registry.

**Limits:** Metadata can be partial; no fake cards. Current screenshot/device fidelity is not reverified. Adaptive iPad behavior is pending.

**Tests:** favorite reordering/cancel/hide/widget order and search ranking/routing in `LibraryTests.swift` (HomeLayoutDraftTests) and `SearchTests.swift`; run relevant Swift tests plus UI visual checks.

**Pending:** QF-ADAPT-001, screenshot/accessibility recheck.

## QF-SOCIAL-006 — Instagram-style look and focus filters for social sites (2026-12-10)

Owner request: match Instagram's treatment. Look: Home card art for X ("Posts & news"), Threads ("Conversations"), TikTok ("Short videos"), LinkedIn ("Jobs & network"); Facebook and Reddit already had it. Direct sign-in pages for Facebook, X, Reddit, Threads, TikTok, LinkedIn (each answered 200), and "Sign In" in the edge-to-edge long-press menu while signed out. Focus filters (URL-based, on like Instagram's): Facebook Hide Reels (links + /reels feed), Hide Watch (links + bare /watch feed; `?v=` shared videos still open), One reel at a time (/reel/<id>); TikTok One video at a time (/@user/video/<id>). Text-based Hide suggested posts for Facebook and Threads ship off (experimental). New navigation test covers blocked feeds, allowed shared videos and single-item pages; native 260/261 (1 skipped live YouTube probe); JS rules/social 19/19. Live feeds not checked.

## QF-HOME-CATEGORIES-001 — platforms grouped by category (2026-12-10)

Owner request. New pure `PlatformCategory` (RuleSet.swift): Social (Instagram, Facebook, X, Reddit, Threads, TikTok, LinkedIn), Video (YouTube, Twitch, Tubi, Pluto TV), Streaming (Netflix, Prime Video, HBO Max, Disney+, Hulu, Paramount+, Peacock, Apple TV, Crunchyroll), Indian (aha, ETV Win, Sun NXT, ZEE5), Music (YouTube Music, Spotify, Pandora, Amazon Music); unknown ids go to More. Home's All Platforms grid shows a small header per category, and the Platforms sheet shows one card per category; each keeps the person's order within a group, and Move earlier/later now stays inside the category. Titles are localizable. Tests: `PlatformCategoryTests` (every bundled platform has a real category; grouping keeps order and drops empty groups); native suite 257/258 (1 skipped live YouTube probe). Home preview added and rendered (Social header above Instagram, Facebook, X, Reddit).

## QF-GLOBAL-SKIPPER-018 — QF-UI-024 polish (2026-12-10)

No simulator UI run approved, so preview-verifiable polish only. Home header: the title sat 29 pt left of centre because the avatar side (42 pt) was narrower than the two trailing buttons (100 pt); the header now balances both sides when the full title fits and falls back to the compact row otherwise (`ViewThatFits`). Preview at 680 pt: title on the centre line; at 320 pt: compact row, no truncation. Weekly counts say "item" for exactly one (Home insights card, its VoiceOver label, Stats). Home empty-search text mentions the YouTube action only when that button is shown. Build passed via preview; no tests cover these strings. VoiceOver over covered tabs, keyboard checks and the landscape Platforms sheet still need a simulator run.

