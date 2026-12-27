# Obsidian Glass Design System

Obsidian Glass is the only application appearance. `RootView` enforces dark presentation; accessibility adaptations remain mandatory.

## Implemented tokens

Source: `QuietFeed/Theme/ObsidianGlass.swift` and `Theme.swift`.

| Role | Value |
|---|---|
| Background | `#03080F` |
| Raised background | `#07121F` |
| Panel | `#101D2C` |
| Highlight | `#263B50` |
| Cyan | `#00DFFF` |
| Electric blue | `#168BFF` |
| Purple | `#8B5CF6` |
| Success | `#34D399` |
| Warning | `#FBBF24` |
| Primary text | `#F5F7FA` |
| Secondary text | `#A7B3C5` |
| Muted text | `#718096` |

Spacing is `0, 4, 8, 12, 16, 20, 24, 32, 48`; radii are `8, 12, 20`, plus pill. Minimum tap target is 44 pt. Typography uses Dynamic Type system roles in `TypeRole`.

`ObsidianGlassSurface` is one clipped panel fill (opacity set by Glass Intensity) with a soft radial accent light, a faint top sheen, a 0.75 pt reflective border and a restrained shadow. Reduce Visual Effects and Reduce Transparency make it opaque. The floating dock uses dark tinted `glassEffect` with a silver-blue edge and a cyan selection pill without an outline. Avoid per-row material blur; reserve `glassEffect` for floating interactive controls.

Home components (QF-HOME-200): `HomeHeroCard` uses 24 pt corners and a gradient border; `StatusCard` is a 104 pt glass tile with its accent as the ambient reflection; category capsules are 44 pt, cyan with dark text when selected; the floating tab bar shows icon and caption with a cyan 14% pill and drops labels at accessibility sizes.

Provider accents are restrained: YouTube red, YouTube Music red-pink, Spotify green, Instagram magenta, Facebook blue, Reddit orange, Pandora blue, and service-specific streaming accents. They never replace the obsidian background.

## Patterns

- Home: ambient static background, compact platform tiles, horizontal media, library/recents, adaptive platform grid.
- Browser: compact floating toolbar with stable Back/Close and secondary menu.
- Navigation: six-tab floating capsule (Home, Filters, Blocking, Stats, Library, Settings) via `ObsidianFloatingTabBar`.
- Media: 16:9 thumbnail, actual progress only when duration is valid, metadata fallback without fabrication.
- Mini-player: active video only, thin glass frame, no permanent metadata.
- Widgets: lightweight obsidian gradient; system tint/accessory families respected.

Respect Reduce Motion, Reduce Transparency, Increase Contrast, VoiceOver, safe areas, and accessibility text sizes. Reference designs are goals; verified screenshots and device checks belong in `TEST_STATUS.md`.

## Native platform header (QF-NATIVE-UI-001A)

- Above the expanded header sits a brand row: the BrandMark, "QuietFeed", and an "N Platforms" switcher. It is hidden in immersive mode.
- The expanded platform header is one compact glass capsule (`WebTopBar`): Back, platform logo and name with the account menu, page actions, and close. Page actions open one Obsidian Glass panel with two sections: QuietFeed, and the provider's page. Search, minimize, and the other actions live in that panel, and unverified actions are not offered.
- Search opens a glass sheet (`PlatformSearchSheet`) with the same Obsidian list treatment used elsewhere: hidden scroll background, `ObsidianGlassBackground`, panel-tinted rows.
- Obsidian Glass remains the only appearance. No new gradients or glow effects were added in this step.

## YouTube feed styling adapter v1 (QF-NATIVE-UI-001B)

- A versioned, YouTube-only style element (`qf-youtube-style`, `data-version=1`) on `m.youtube.com` and `www.youtube.com` feed, results, and watch pages only. Sign-in, account, and consent paths and other hosts are excluded.
- Styles: inset rounded feed cards (12pt side margins), rounded thumbnails, pill chips, a rounded and inset player container on watch pages (`#player-container-id`, measured on device-simulator; `object-fit` is never changed), and a deep background.
- Idempotent: one element, one set of history listeners per document. No polling.

## YouTube Music home adapter v1 (QF-NATIVE-UI-001C)

- A versioned, home-only style element (`qf-youtube-music-style`, `data-version=1`) on `music.youtube.com/` only. Search, playback, login, and other hosts are excluded.
- Measured selectors (simulator, 2026-12-05): `ytmusic-two-row-item-renderer` (20 cards, artwork `img` with radius 0px before), `ytmusic-chip-cloud-chip-renderer` (11), `ytmusic-carousel-shelf-renderer` (5), `ytmusic-player-bar` (left unstyled).
- Styles: 16pt card corners, 14pt artwork corners, pill chips, 8pt shelf gap, deep background. Artwork `object-fit` is never changed; the mini player is never styled.

## Platform account panel and header tokens (QF-NATIVE-HEADER-003)

- Tokens added to `ObsidianGlass`: `glassSurface` #142333, `elevatedSurface` #1C2D3D, `destructive` #FF453A. The palette's other values were already in use.
- The header avatar (30pt, initial only) opens `PlatformAccountPanel`: a popover that becomes a sheet on iPhone, with the Obsidian panel as its background.
- The panel shows only the local account label, the platform, and "Account status unknown". Names, emails, and signed-in status are not shown, because the app cannot verify them yet.

## Provider skin (QF-PLATFORM-SKIN-002, 2026-12-07)

- YouTube and YouTube Music keep their own headers, bottom navigation, menus, and players. Only their appearance changes, through `--qf-*` CSS tokens generated from `ObsidianGlassPalette`, the same values as the SwiftUI colours.
- Glass on the web is a translucent gradient with a 1px hairline, never a backdrop blur. Reduce Transparency makes bars and surfaces opaque; Increase Contrast raises the hairline to 0.32.
- QF-OBSIDIAN-SKIN-003: QuietFeed's floating bottom navigation is back (an `obsidianGlassSurface` with radius 24, cyan selected tab with a soft glow), and YouTube's own bottom bar is hidden so there is one bar. Tokens gained `--qf-border` (cyan 0.22, the glass surface edge) and `--qf-glow`. The native YouTube Music mini player stays removed. Phase 3 put Close in a slot of the provider's own bar; QF-UNIFIED-HEADER-010 replaced that with the shared capsule (below); no QuietFeed title or status text in the header. Refinement (QF-OBSIDIAN-SKIN-005): symbol-only logos, one flat `background` from the status bar through the header and chips, one avatar per bar, and a bottom bar of panel 0.94 with a faint top reflection and no bottom band. See [PLATFORM_SKIN](modules/PLATFORM_SKIN.md).

## Unified floating header (QF-UNIFIED-HEADER-010, 2026-12-08)

QF-GLOBAL-SKIN-004 (2026-12-08): the logo-only, avatar-free capsule is now the default for every platform. Search appears only where a search route is verified.

- Every platform uses the same `WebTopBar` capsule Instagram uses: 48pt high (40pt in compact height, capped at 560pt and centred), radius 24, ultra-thin material under a highlight-to-panel gradient, a 0.8pt reflective border with the platform accent, a faint accent underline, accent shadow, 12pt side margins, 4pt top padding.
- `PlatformHeaderStyle` sets what each platform shows. YouTube is Back | symbol | Search | page actions | Close. YouTube Music is Back | symbol | Search | page actions | its own profile | Close. Neither shows a name, account label, status line, local avatar, or status dot. Instagram keeps the default.
- Without the avatar, the "Account and Status" entry in page actions opens the account panel inside the same sheet, and Sign In stays there.
- The provider's own top bar is hidden, so there is one header row. Its menus are listed in page actions. The bottom navigation and mini player are unchanged.
