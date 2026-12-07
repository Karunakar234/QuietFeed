# Platform Skin (YouTube, YouTube Music)

> Updated 2026-12-07 for QF-OBSIDIAN-SKIN-003. That task supersedes the visual-only rule where the targets require it: QuietFeed's bottom navigation is back, the provider's YouTube bottom bar is hidden, and YouTube feed cards are inset. The compact single-row header (phase 3) is the next task.

**Purpose:** Give the original YouTube and YouTube Music interfaces the QuietFeed Obsidian Glass appearance, changing only the skin. Every provider header, footer, navigation tab, menu, account control, search control, and playback control stays in its original place with its original behavior (QF-PLATFORM-SKIN-002).

**Implementation:**
- `ObsidianGlassPalette` (`Theme/ObsidianGlass.swift`): the RGB values behind both the SwiftUI colours and the web tokens.
- `ObsidianGlassWeb.tokenCSS(reduceTransparency:increaseContrast:)`: `--qf-*` custom properties (colours, hairlines, translucent glass gradients, radii 16/24/pill, system font). Glass is a light gradient with a hairline, never a backdrop blur.
- `WebModel.obsidianTokensSource`: injects the tokens once per document (`#qf-obsidian-tokens`) for YouTube and YouTube Music. It reads Reduce Transparency and Increase Contrast when the page's scripts are installed.
- `WebModel.youTubeStyleSource` (v4) and `youTubeMusicStyleSource` (v3): versioned, idempotent, navigation-aware stylesheets. They map the provider's own theme variables (`--yt-spec-*`, `--ytmusic-*`, Polymer `--paper-*`) to the tokens and restyle named components.

**Rules (enforced by `Tests/js/skin-rules.js`):** no `display`, `visibility`, `opacity`, position, size, margin, padding, flex, overflow, or `object-fit` declarations; colours come only from `--qf-*`; the video element and player container are never styled. Sign-in, account, and consent pages (YouTube), and every other host, keep the provider's appearance.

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
