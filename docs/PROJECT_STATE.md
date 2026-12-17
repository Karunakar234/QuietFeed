# Project State

## QF-119 — Picture in Picture handoff (2026-12-17)

YouTube, Twitch and Netflix fixtures reproduced Picture in Picture targeting a secondary video and overlapping WebKit presentation. Native Home, Control Center and return transitions and actual provider eligibility remain unverified.

## QF-118 — One closed-dialog rule (2026-12-14)

⌘U passed on the iOS 27.2 simulator (281 of 281), so the Swift from QF-109 to QF-117 compiles. `shownModal()` now lives only in `Scripts/ClosedDialog.js`. WebModel loads it ahead of SiteShortcut, PlayerAction and MiniVideoStatus, and interpolates it into setMiniPlayerMode and startPictureInPicture. The behaviour contract passes unchanged. This changes Swift again, so it needs one more ⌘B and ⌘U. The device checklist is still pending.

## QF-117 — Closed-dialog contract (2026-12-14)

The five `shownModal()` copies are now held together by tests instead of code sharing. One test fails, naming the file, if any copy differs from the others; a one-character change to PlayerAction was caught. Another runs eleven dialog cases through shortcuts, mini mode, Picture in Picture and the music dock and requires them to agree. No app code changed. The Xcode build and device pass are still pending. Moving the copies to a single bundled source needs Swift loading changes, so it waits for a green build.

## QF-116 — Reels sheets that close without leaving (2026-12-14)

Facebook Reels treated any rendered comment, share or More sheet as open. A sheet closed by fading out, becoming invisible, moving offscreen or sitting inside an aria-hidden wrapper therefore kept Reels in sheet mode: no double tap, no resume and no restored position. Its observer also ignored class, style, aria-hidden and inert changes. Both are fixed, and a sheet still fading in keeps Reels as Facebook set it. Shared search, shortcut, mini-player and Picture in Picture rules already handled these sheets on Facebook, Instagram and TikTok and now have regression cases. This completes the closed-panel review across all providers. The Xcode build and device checks are still pending.

## QF-115 — Search after sheets close (2026-12-14)

On simulated YouTube, Twitch and Reddit pages, a comment or chat sheet closed by fading out its wrapper, while staying mounted and untappable, still counted as an open dialog. Website search refused to run, and a search field inside the closed sheet could be chosen. Page Check also reported the page as obstructed. Both now ignore such sheets, and a sheet still fading in keeps blocking. Shortcuts, the mini-player and Picture in Picture already handled these sheets and now have regression cases. Xcode build and device checks are pending.

## QF-114 — Music controls after closing panels (2026-12-14)

On simulated Spotify, YouTube Music, Pandora and Amazon Music pages, a player copy left in a closed panel, faded out on a wrapper or slid offscreen, could be read and pressed by the music dock before the live player bar. YouTube Music's Up next and Lyrics tabs inside a closed, offscreen player page were pressed and reported as done. Both now skip such copies. Real panel markup, signed-in playback and the pending Xcode build from QF-109 to QF-113 remain open.

## QF-113 — Panels closed with visibility (2026-12-14)

On simulated Apple TV, Tubi, Pluto TV and Crunchyroll players, an episode panel closed with visibility:hidden kept blocking Page Shortcuts, the mini-player and Picture in Picture. Mini mode hides the page with visibility too, so setMiniPlayerMode now remembers which dialogs were already closed, by class and style, when it starts. A remembered dialog that changes reopens control to the page. Hidden, offscreen and faded panels on these four already released control and now have regression cases. Xcode build, real panel markup and device checks are pending.

## QF-112 — Faded sheets after closing (2026-12-14)

On simulated aha, ETV Win, Sun NXT and ZEE5 players, an audio-language sheet that stays mounted but fully transparent and untappable kept blocking Page Shortcuts, the mini-player and Picture in Picture. This applied whether the fade was on the sheet or on its backdrop. Both now release once the sheet has faded out, and a sheet that is still fading in keeps blocking. Real sheet markup, signed-in playback and the pending Xcode build of the Swift-embedded scripts remain open.

## QF-111 — Offscreen drawers after closing (2026-12-14)

On simulated Hulu, HBO Max, Paramount+ and Peacock players, an episode drawer that slides fully offscreen but stays mounted kept blocking Page Shortcuts, the mini-player and Picture in Picture. Both now release once the drawer is out of view and block again when it slides back. A zero-height modal wrapper still counts as open. Real drawer markup, signed-in playback and an Xcode build of the two Swift-embedded scripts are pending.

## QF-110 — Streaming panels after closing (2026-12-14)

On simulated Netflix, Prime Video and Disney+ players, an episode panel that the site hides with display:none while keeping its trailer video in the player hid the playback shortcuts. Shortcuts now come back when the panel closes and are dropped if it reopens before selection. The mini-player and Picture in Picture already skipped such a trailer and now have regression cases. Signed-in players, real panel markup and on-device checks are still pending.

## QF-109 — Social drafts and dialog return (2026-12-14)

X, Threads and LinkedIn fixtures showed that Page Shortcuts and a website search link could leave the page while an inline post, reply or message had text in it. A closed dialog that the site hides instead of removing also kept blocking the mini-player, Picture in Picture, music dock commands and shortcuts. Signed-in composers, real dialog markup and on-device media still need checking.

## QF-108 — Facebook Reels gestures and comments (2026-12-14)

Facebook Reels fixtures reproduced unintended Like presses after swipes and stale playback restoration after comments. Instagram and TikTok prompt and editor fixtures passed. Native gestures, signed-in playback and one-Reel snapping remain unverified.

## QF-107 — Search and navigation recovery (2026-12-14)

Simulated YouTube, YouTube Music and Reddit pages reproduced pending searches surviving history traversal or page hide. YouTube speed selection and Reddit comment dialogs also needed fixes. Native keyboard, page cache, signed-in pages and media behavior remain unverified.

## QF-106 — Chat and playback transitions (2026-12-14)

Simulated Twitch and Crunchyroll pages exposed search and shortcut conflicts inside chat logs. Playback checks also missed provider interruption markers. Live chat layouts, episode changes and native audio transitions still need device validation.

## QF-FB-REELS-002 — one Reel per snap (2026-12-14)

The full-height Facebook Reels fit now marks the actual direct snap items instead of inferring them from the taller viewer height. Each item occupies one viewport with mandatory one-at-a-time snapping, and the active Reel is realigned once when the layout changes. The focused synthetic 694/644-point regression passes; signed-in visual verification remains pending.

## QF-105 — Music dock controls (2026-12-14)

Pandora, Amazon Music, Spotify and YouTube Music fixtures reproduced stale commands after title link or skip control changes and on sensitive routes. Signed-in playback, provider limits, hardware controls and Facebook Reels remain unverified on device.

## QF-104 — Mini-player transitions (2026-12-14)

Apple TV, Tubi and Pluto TV fixtures reproduced mini mode overlapping WebKit presentation and stale controls during same-element playback changes. Search and guide fixtures passed after expansion. Native eligibility, live channels and signed-in Facebook Reels still need device checks.

## QF-FB-REELS-001 — Facebook Reels experience (2026-12-14)

- **Implemented:** Facebook reel pages run edge to edge under a compact glass Reels header, with no bottom navigation. A page coordinator keeps one reel playing, restores comment-sheet positions, carries the sound choice, and reports stalls, errors and offline for a Retry notice. A double tap presses Facebook's own Like and shows a heart only once Facebook confirms it.
- **Validation:** build, Swift (42/42) and JS (453/453) checks pass. All behaviour on real signed-in Facebook Reels, gestures, orientation, backgrounding and slow networks still need a physical device.
- **Restrictions:** Facebook's website decides which actions exist (saving, Not interested and reactions may be missing or redirect to the app). The double-tap Like recognises the English label only.

## QF-103 — Website search labels (2026-12-14)

On simulated aha, ETV Win, Sun NXT and ZEE5 pages, website search now opens controls named through referenced text and stops when a generic field changes to a profile label on focus. Live account and device behavior remains unverified.

## QF-102 — Referenced control labels (2026-12-14)

Simulated Hulu, HBO Max, Paramount+ and Peacock pages exposed missed library and subtitle shortcuts, list toggles offered as navigation and search handoff into a profile dialog. All twelve new cases pass after the fix. Live markup and account behavior remain unverified.

## QF-101 — Streaming shortcut selection (2026-12-14)

Netflix, Prime Video and Disney+ fixtures covered playback shortcut selection across episode changes and profile dialogs. Signed-in controls, provider playback and device transitions remain unverified.

## QF-100 — Social search and draft protection (2026-12-14)

X, Threads and LinkedIn fixtures covered draft protection, moved shortcut targets and website search. Search now rejects feed-local controls, offscreen duplicates and ambiguous dialogs. Signed-in provider markup and localized dialogs remain unverified.

## QF-099 — Social dialogs and navigation (2026-12-14)

Facebook, Instagram and TikTok prompt handling now preserves dialogs with editors or media and separates adjacent dialogs. Reddit rechecks header controls before navigation. Signed-in layouts, touch behavior and playback continuity remain pending on device.

## QF-098 — Video playback transitions (2026-12-14)

Playback reporting now ignores late events from another element while the current one plays. Mini-player commands recheck the selected session after asynchronous play. Background snapshots respect pinned video identity. Device transitions and live provider policies remain unverified.

## QF-097 — Music dock command stability (2026-12-14)

Music dock commands now require the latest observed player and track on the same document. Fixtures covered Spotify, Amazon Music, Pandora and YouTube Music. Account switching and real playback in WKWebView remain unverified.

## QF-096 — Phase 11 provider privacy (2026-12-14)

Website search, page shortcuts and the platform health check now share the same sensitive route and form exclusions. Synthetic checks covered all 28 registry hosts. Native validation, analyzer work and Phase 10 energy profiling remain pending.

## QF-095 — Phase 10 performance and battery (2026-12-14)

Phase 10 reduces repeated feed scans and shares a timer for fallback navigation checks. The nested jsdom fixture measured 55 then 5 subtree queries per batch and 8 then 6 idle callbacks over five seconds. See PERFORMANCE.md for scope and reproduction. Live WebKit and energy measurements remain pending.

## QF-094 — Phase 9 adaptive layout (2026-12-14)

The video mini-player now fits both window dimensions. The music dock, Home search scopes, provider search and navigation adapt to available space. Native compilation and visual validation remain pending under the no-build request.

## QF-093 — save-failure logging and self-hosted runner guard (2026-12-13)

- The 19 `try? context.save()` calls (saved library, favourites, filters, onboarding, platform state) now call `ModelContext.saveLoggingFailure()`: same behaviour, but a failed SwiftData save is logged (category `persistence`, file and line public, error text private) instead of vanishing. Other `try?` uses reviewed: encodes of plain values, decodes with an empty fallback, and best-effort cleanup deletes were left as they are.
- The repository is public, so the iOS CI job now refuses fork pull requests whenever `QUIETFEED_MACOS_RUNNER` points at a self-hosted runner; pushes, manual runs and same-repository pull requests still run.
- Validation: Swift not compiled here; pending owner ⌘U on a simulator together with QF-092.

## QF-092 — maintainability pass (2026-12-13)

- 15 page scripts moved from Swift literals in `WebModel.swift` to `QuietFeed/Web/Scripts/*.js`, loaded by `BundledScript.source` (synced folder, so they ship as resources). Each file was checked byte-for-byte against the string Swift compiled before the move. `WebModel.swift` 4,392 → 3,397 lines. The two YouTube style sheets keep Swift interpolation and stay inline. JS tests now read the shipped files; `bundled-scripts.test.js` guards loading, unique names and parsing.
- `ReliabilityAndPrivacyTests.swift` (2,284 lines, 35 suites) split by area into five files plus `TestDefaults.swift`; suite code unchanged apart from the shared helper's name.
- `StubScreens.swift` renamed `SettingsScreens.swift` (it holds the real Accounts and Settings screens).
- Docs: entries through 2026-12-11 moved unchanged to `docs/archive/`; Phase dates corrected from 2026-12-14 to 2026-12-13 (commit dates, owner's time zone); AGENTS.md gains Git/CI rules (no `[skip ci]`, pull before, push after) and the page-script rule. One screenshot re-saved losslessly without its unused alpha channel (2.2 → 1.6 MB).
- CI: every push since at least QF-PROVIDER-080 failed before compiling: GitHub-hosted macOS images ship Xcode 26.6 at most and QuietFeed needs Xcode/iOS SDK 27.2. On hosted runners the iOS job now skips its Swift steps with a warning annotation (a self-hosted runner set in `QUIETFEED_MACOS_RUNNER` still fails hard if it lacks 27.2), so a red check means a real failure again. Swift is therefore not checked in CI until GitHub ships Xcode 27.2 or a self-hosted runner is registered.
- Validation: JS 368/368. Swift build and tests pending owner ⌘U on a simulator.

## QF-091 — Phase 8 platform health (2026-12-13)

Platform Health now offers a manual, read-only check for the current page across all registered providers. Its transient observations are excluded from diagnostic exports. Device validation is still required. The capability grid remains unchanged.

## QF-090 — Phase 7 provider filters (2026-12-13)

The 11 providers that previously had only global ad and app-prompt protection now offer two more filters. Banner filtering defaults on and Hide recommendation rows defaults off. The engine restores reused sections and tracks each hidden element once. Live validation remains pending.

## QF-089 — Phase 6 system playback (2026-12-13)

YouTube Music can request system Picture in Picture for eligible visible music videos. Twitch can keep the audio session active when its stream remains audible in the background. The registry still requires device validation. No system playback behavior is guaranteed.

## QF-088 — Phase 5 streaming mini-player (2026-12-13)

The streaming registry now reports conditional in-app video minimization for 16 services. A compatible main-document player must be active. Confirm on signed-in devices before marking individual services verified. System PiP, DRM and background policies are unchanged.

## QF-087 — Phase 4 music controls (2026-12-13)

Pandora and Amazon Music now share the compact music bar with Spotify and YouTube Music. Track changes, sign-in, skip availability, artwork and page destinations need signed-in iPhone checks. The existing system media control and background policies are unchanged.

## QF-086 — Phase 3 streaming and social controls (2026-12-13)

The shared header offers explicit website search for providers without an enabled results URL. Page Shortcuts scans the current page on demand for streaming and social destinations. Device checks are pending for signed-in pages, alternate hosts, localization and player overlays.

## QF-085 — Phase 2 playback and search (2026-12-13)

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
