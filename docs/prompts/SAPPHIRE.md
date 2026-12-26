# QuietFeed · Sapphire glass implementation prompt

Use the following brief with the six reference boards in this directory. Treat them as design targets. The pictures contain fictional metadata, sample brands and generated text. Use live provider data and local state in production.

> Act as the senior SwiftUI, WebKit and accessibility engineer for Karunakar234/QuietFeed. Start at current main, follow AGENTS.md, review the existing Sapphire implementation and compare each screen against the boards below. Implement and verify remaining visual and behavioral gaps in code. Preserve the existing player, provider session pool, account boundaries, SwiftData records, routing, filtering and search. Work in the current theme and provider adapters. Keep the app usable throughout. Deliver code, tests and a per-screen report of verified behavior, limitations and pending device work.

## Reference set

| Screen | Reference | Layout from left to right |
| --- | --- | --- |
| Home | [Sapphire whale](sapphire/home.jpg) | One 852 × 1847 portrait composition |
| Video and audio | [Media](sapphire/music.jpg) | YouTube, YouTube Music, Spotify |
| Social | [Feeds](sapphire/social.jpg) | Facebook, Instagram, Instagram Reels |
| Streaming | [Cinema](sapphire/cinema.jpg) | Netflix, Prime Video, Disney+ |
| Series | [Series](sapphire/series.jpg) | Hulu, HBO Max, Paramount+ |
| Live and free | [Live](sapphire/live.jpg) | Peacock, Tubi, Plex |

Compare individual columns at equal viewport widths. The columns are separate phone screens. Keep the artwork, logos and text in their own layers. Never use these boards as page backgrounds or stream thumbnails. Preserve live media aspect ratios. Use the standalone SapphireHero asset for the home illustration.

## Material and geometry

- Work in points. Use a 393 × 852 portrait baseline, 16 horizontal outer inset, 8 between related elements, 12–16 between sections, 20–24 before major headings. Respect status, sensor and home-indicator safe areas. Center the home column on tablets. Reflow in compact landscape.
- Use pearl #EFF3FF, raised #F9FAFF, panel white, highlight #DCE7FF, glass #EDF2FF. Use ink #17144C, secondary #414574, muted #525779, action #1845D9, electric blue #005CE2, violet #7140CE. Use restrained blush highlights and soft blue shadows. Retain provider colors in marks, badges and edge reflections. Keep video, captions and original artwork color-accurate.
- Use SF system fonts with Dynamic Type. Wordmark title bold, section title 20–22 semibold, primary card 16–17 semibold, metadata 13–15, tab labels 11–12. Allow two title lines. At accessibility sizes stack controls and allow scrolling. Keep touch areas at least 44 × 44.
- Continuous corners 14–16 on media, 18 on track tiles, 22 on feed cards, 24 on bars and story trays, 28 on hero art. Circular controls and capsule filters. Thin white-to-periwinkle reflective edge, 1 pt, restrained blue shadow radius 8 offset 4. Give thin dark icons an opaque light backing over bright or moving video. Use material for floating bars and lightweight gradients on repeated cells. Avoid per-cell live blur.
- Active controls use saturated sapphire with white ink or blue icons and a selected accessibility trait. Press scale 0.97 for 120 ms, return in 200 ms. Use subtle matched selection. Reduce Motion disables rotation and spatial movement. Reduce Transparency replaces translucent surfaces with solid fills. Increase Contrast strengthens borders. Never communicate progress, selection or live state through color alone.

## Home, top to bottom

1. Keep the system status row. Use the prism play mark, QuietFeed wordmark, search and account in the top row. Preserve real notification access and account actions. Search swaps into a focused field, supports cancellation, offline handling and existing results.
2. The whale rises from a crystal pool over clouds with a luminous orbit, suspended islands and cool daylight. The artwork should occupy roughly the top third. Overlay a sapphire progress arc with a pearl marker and circular play control at the trailing rim. Display the actual title and remaining time and a separate bookmark. Resume the selected visible account's unfinished item, reject live streams and invalid positions, and keep progress read-only when seeking is unavailable. On empty history show an enabled provider shortcut. Respect hero visibility, collapse and rotation preferences. Avoid rotating during user interaction, VoiceOver reading, background or active playback.
3. Place For you, Watch, Listen and Social in a single glass capsule with sparkle, video, headphones and people symbols. Filter the launcher and continue row together. For you follows enabled favorites and user ordering. Keep all enabled services discoverable. Never infer an account or expose history from another profile.
4. My apps has a trailing All apps action and a horizontally scrolling row of crystal tiles. Aim for six across at standard width. Use actual local marks or existing brand fallbacks. Preserve long-press editing, categories, reordering, enabled flags, recent apps and deep links. All apps exposes the existing searchable grid and management.
5. Continue uses two landscape previews with provider marks, legible title scrims, remaining time and a thin progress line. Keep resume, restart, save and remove actions. Hide unavailable rows. Keep real watchlists, saved collections, insights and customizable sections accessible below.
6. Protection opens Filters. Report active, limited, off or unavailable using real switches. Stats is the actual seven-day hidden count. Focus opens real start, pause and end controls. If there is a timer, expose its state. Never mislabel hidden feed items as blocked ads.
7. For active audio place a pearl mini-player immediately above navigation. Use circular cover art, title, artist, blue-violet waveform motif and play/pause in a cobalt disc. Retain previous, next, expand, close, supported seeking and accessibility labels. Hide unsupported actions or mark them unavailable. A decorative waveform must not imply measured audio. Use the existing session token when changing tracks. Retain the existing draggable video mini-player and full-screen return.
8. Floating navigation order is Home, Filters, Blocking, Stats, Library, Settings. Library uses SavedLibraryScreen. Keep the dock below the mini-player, above the home indicator, and off the keyboard. A full-screen provider hides the app dock from touch and VoiceOver.

## Inside every provider

Use the real provider mark on the leading edge. Align Search, verified provider actions, profile and Close in that order. Keep Page Actions and account switching discoverable. Show the actual profile only when available. Keep provider settings, consent, authentication, payment and account flows intact. Only replace duplicate web controls once their equivalent actions are available. Bind selected tabs to real routes. Never create decorative dead buttons. Collapse chrome in fullscreen and restore insets, focus, scroll position and playback on exit. Handle redirects, orientation, keyboard, offline, empty, error, signed-out and resumed states.

### Video and music

- YouTube uses a horizontal rounded topic row with an active blue chip, 16:9 thumbnails with bottom-right dark duration pills, avatars, titles, channel names, views, age and overflow. Preserve search suggestions, Shorts, subscriptions, history and account access where available. Avoid a second header or bottom bar. Keep player overlays readable and Shorts edge-to-edge.
- YouTube Music uses a large playlist or album feature with floating artwork and round play action, add, download when supported, share and overflow. Quick picks use small square art, two-line metadata, duration and a trailing menu. Keep the provider mini-player above Home, Explore and Library. Prevent simultaneous duplicate docks.
- Spotify uses mint edge highlights, Music and Podcasts filters, a two-column Recently played shelf, three square Made for you covers and a compact player with save and play/pause. Preserve provider queue, Home, Search and Library. Pandora uses station cards. Amazon Music uses album, playlist and track geometry. Preserve authentic playback and account availability.

### Social

- Facebook uses a capsule search/header, rounded composer, a separate horizontal story strip with rounded portrait cards and avatars, then glass feed articles. Keep author, timestamp, privacy, overflow, text, full media, reactions, counts, Like, Comment and Share. Fit fixed-width feeds and release clipping for dialogs and menus. Retain feed, friends, video, alerts, menu and profile access.
- Instagram uses a rounded story tray with circular color rings and labels. Each feed post contains avatar, creator, location, overflow, original media, heart, reply, share, trailing save, likes and expandable caption. Keep Home, Search, Create, Reels and Profile wherever supplied.
- Reels and TikTok use original vertical paging and full-bleed video. Place small glass actions on the right only over provider controls. Preserve follow, caption, sound attribution, counts, save, comment, sharing and navigation gestures. Avoid double audio and overlays on captions.
- X and Threads use clean conversation cards, author and time, native replies and repost actions. Reddit retains community identity, vote rail, flair and comment nesting. LinkedIn preserves professional metadata, expanded posts and actions. Use rounded search and outer cards without clipping nested controls or changing text layout.

### Movies, series and live TV

Use provider artwork in a wide hero fading into pearl, title and factual metadata, primary Play or Resume, list/bookmark and details where supported. Keep real carousel paging, Continue Watching, timing, horizontal poster shelves and available tabs. Render live markers only on actual live items. Use a readable local scrim when provider art requires white text.

| Service | Screen details |
| --- | --- |
| Netflix | Red mark, cinematic hero, Play and My List, continue cards and ranked Top 10 shelf, profile and downloads where available |
| Prime Video | Blue mark, feature art, compact episode resume row, continue cards, regional cinema, Movies, TV Shows, Live TV and My Stuff |
| Disney+ | Arc mark, featured art, studio selector tiles and family recommendations with profile and list access |
| Hulu | Green mark, resume with episode time and save, Keep Watching and TV recommendations |
| HBO Max | Indigo mark, hero with playback and save, Continue Watching, Trending and collection hubs |
| Paramount+ | Mountain mark, resume progress, Live TV with time windows, Originals and movie shelves |
| Peacock | Dotted mark, live sports feature, Watch Live, My Stuff, Details, channel tiles and on-demand shelf |
| Tubi | Purple mark, featured movie with metadata, Play, My List, Details, Trending and genre posters |
| Plex | Reference-only until supported. Gold mark, Watch, Watchlist, Details, posters and live guide with channel progress. Do not create a broken launcher |
| Aha, ETV Win, Sun NXT, ZEE5 | Preserve regional scripts, language options, episodes, film and series artwork, live and replay controls |
| Apple TV, Pluto TV, Twitch, Crunchyroll | Preserve title shelves, channel guide, live streams and chat, or episode and subtitle controls respectively |

## Implementation and verification

Use RootView, HomeScreen, HomeCards, ObsidianGlass, Primitives, PlatformScreen, WebModel and the shipped RoundedContent script. Keep one shared palette. Preserve signed-in web content, links and data stores. Honor secure screens, host checks, navigation changes, player routes and accessibility preferences. Do not reconstruct provider catalogs, modify DRM, automate sign-in or change playback policies. Some provider pages enforce their own dark surfaces. Preserve local contrast and native behavior there. Scope CSS to eligible components. Avoid document-wide polling and rewriting virtualized feeds.

Run the full JavaScript suite in Tests/js, then the app and extension builds and Swift tests on a compatible Xcode host. Check small and large iPhones, iPad, landscape, large text, VoiceOver, reduced effects, auth redirects, refreshed feeds, keyboard, profile switch, seek, interruptions and full-screen transitions. Verify long lists, empty history, hidden sections and invalid metadata. Compare device screenshots to all six boards. Report differences for each provider and separate tested behavior from pending work. Commit reviewed changes to main using a fast-forward with expected head and no force.
