# QuietFeed for Fire TV

The Fire TV version of QuietFeed, built to work like TV apps: everything is driven by the remote, and there is no pointer anywhere.

| Platform | On Fire TV |
|---|---|
| YouTube, YouTube Music | **YouTube's own TV interface** (youtube.com/tv): the interface YouTube's TV apps use, so it looks and drives like the YouTube app, with sign-in by code on your phone. QuietFeed skips ads and removes Shorts. On Fire TV, YouTube Music lives inside it, as in the official app |
| Instagram | Filtered in QuietFeed. Arrows move a highlight between posts and buttons; videos play full screen with native controls |
| Netflix, Prime Video, Spotify | Opens their Fire TV app (their websites' DRM players won't run inside an app on Android), as the Apple TV version does |

How the filtering works on each:

- **YouTube's TV interface** has a different page structure from the mobile site the shared rules describe, so `YtTv.js` removes Shorts from YouTube's data before anything is drawn (every Short carries the same markers in YouTube's data on every client), and `FilterEngine.js` runs only its ad skipping, which already works on that data. Switches: Hide Shorts, Remove ads.
- **Instagram** runs the **same `rules.json` and `FilterEngine.js`** as iPhone, copied in from `../QuietFeed/Filtering` at build time, plus `TvNav.js`, which moves the highlight in the direction pressed (staying in the same row or column), scrolls to keep it in view, and skips anything the filters hid. Selecting is a real native tap.
- `NavigationGuard` is ported to Kotlin with main's hardening (https only, no top-level `blob:`/`data:`), and only the platform's own top-level page can report to the app, as on iOS.

## Using the remote

- **YouTube / YouTube Music**: exactly as the YouTube app. **Back** goes back; on YouTube's home it asks to exit.
- **Instagram**: arrows move between posts, tabs and buttons, **OK** selects, **Back** goes to the previous page, then home. In a full-screen video, **OK** plays/pauses, **left/right** skip 10 seconds.
- **Menu (≡)**, everywhere: QuietFeed's menu with Home, Reload, **Size** (Standard, Larger or Smaller, saved per platform), this platform's Filters (they apply immediately) and Close.

YouTube's TV interface is designed for a 1920-wide screen, but Fire TV's web view reports half the real width to pages, which drew everything at double size. `Viewport.js` pins its layout width to 1920 (or the Size setting's width) and the web view fits that to the screen.

Not ported: multiple accounts per platform (Android's web view shares one cookie store), background audio, the mini-player, widgets, and the Blocking and Stats tabs.

## Install without a computer

Every push that changes the Fire TV app or the shared filters rebuilds it on GitHub and publishes it at:

`https://github.com/Karunakar234/QuietFeed/releases/download/firetv-latest/QuietFeed-FireTV.apk`

On the Fire TV, install **Downloader**, allow it under **Settings → My Fire TV → Developer options → Install unknown apps**, open that link in it and choose **Install**. Updates install over the old version.

## Build and install

You need Android Studio (or the Android SDK and JDK 17).

1. Open the `QuietFeedFireTV` folder in Android Studio and let Gradle sync.
2. On the Fire TV: **Settings → My Fire TV → Developer options**, turn on **ADB debugging**. (If Developer options is hidden, go to **My Fire TV → About** and click the device name seven times.)
3. Find the TV's IP address under **My Fire TV → About → Network**.
4. Connect and install:

   ```sh
   adb connect <fire-tv-ip>:5555
   ./gradlew installDebug
   ```

   Or build an APK with `./gradlew assembleDebug` and install `app/build/outputs/apk/debug/app-debug.apk` with `adb install`.

To publish on the Amazon Appstore, build a signed release (`./gradlew assembleRelease` with your keystore) and upload it in the Amazon Developer Console.

## Supported devices

Fire OS 6 and newer (Android 7.1+, `minSdk 25`): every Fire TV Stick, Cube and Fire TV Edition TV that still gets updates.

## iOS parity — first port

Ports the iOS Obsidian Glass palette, favorite-first Home ordering, four recently requested platform launches, Monday–Sunday filter statistics. Launch recents record requests, not successful playback. Search routes, media library, account isolation, mini-player, and detailed usage remain pending. Android build and physical-device validation are required before claiming parity.

### Launcher search

Home now searches enabled platform names, with a ten-query local history and a Settings clear action. History records a selected launch request (not confirmed playback). Provider content search remains in the provider UI: iOS mobile YouTube and Prime routes are not assumed compatible with Fire TV's TV interface or external apps. No provider query URLs are stored. Device keyboard and remote validation pending.

### Saved library

Save a supported media page from the remote Menu, then open, move to a named collection, or remove it from Home > Saved library. Stores at most 200 local canonical YouTube TV or Instagram media links, strips unrelated query parameters, deduplicates per platform, and honors enabled-platform checks when reopening. No external app media capture, automatic metadata, or playback progress. Live TV URL and remote behavior need device verification.

### Continue Watching

Menu > Remember playback records a canonical media link and, for a non-TV embedded page with exactly one HTML video and finite duration, its exposed position. YouTube TV records links only because the active media element cannot reliably be distinguished from advertising or other content. Home > Continue Watching reopens the link, showing recorded percentage when available; it does not seek automatically. Up to 100 local entries, removable via Settings. This is opt-in history, not automatic background tracking. Device verification pending.

### Provider capability alignment

HBO Max, Disney+, Hulu, Paramount+ and Peacock now route to candidate native Android TV package IDs with an Appstore fallback, rather than claiming embedded DRM playback. Package availability and launch behavior on Amazon hardware remain unverified and may vary by region/device. All native-app providers explicitly show that QuietFeed cannot filter their content. The shared iOS filter assets remain the sole registry; TV-interface toggles reload the page to apply document-start settings. No new ad bypass or DRM changes. Existing filtering effectiveness remains provider-dependent.

### Playback lifecycle alignment

Separate play and pause remote commands now work for the non-TV embedded media controller. Fullscreen controls use one lifecycle-scoped status poll (one second, no overlapping status requests), ignore stale page/lifecycle callbacks, and clear controls when exiting or pausing. YouTube TV retains its provider-owned controls without a redundant QuietFeed overlay. No second WebView or system PiP has been added; video-only mini-player remains pending, especially on API 25. Physical remote/fullscreen testing is required.

### Session security

Embedded provider cookies persist through the existing WebView store; no account identity or credential inspection is added. Settings can clear shared embedded cookies and website storage independently of saved items. External apps are unaffected. File/content access and mixed content are disabled, document-start injection is origin-scoped, and old WebViews without an origin-aware bridge no longer report native filter counts. Filtering itself may still run. Account status is explicitly unknown. Per-provider isolation and live authentication tests remain pending.

### Performance and recovery

Remote selection now allows one activation request at a time, rejects stale/invalid coordinates, and avoids delayed taps across pages. The selection ring tracks only during short movement windows, resuming on scroll/resize; pending delayed navigation scans are cancelled on new input or hidden documents. Renderer loss closes the affected player rather than auto-recreating it, avoiding a crash loop. No measured CPU, memory, latency or device results are claimed. Phase 7 APK build passed (run 48231828751); Phase 8 requires CI and physical Fire TV validation.

### API 25 regression gates

CI now builds the instrumentation APK and executes JVM playback-progress tests before publishing the debug APK. Instrumentation tests cover registry loading, canonical media links, navigation and external-provider filter capabilities. Run `./gradlew connectedDebugAndroidTest` on an API 25 device or emulator; compiling the test APK is not execution. Physical Fire OS validation and all live provider checks remain pending. The 11 new registry entries are experimental embedded routes, not verified TV integrations.

### Release verification

Main-branch CI assigns version 1.1.<run number> and versionCode 100 + run number, validates the APK signature for API 25, checks application ID/minimum SDK, and compares bundled shared filter assets byte-for-byte. The fixed release link also publishes SHA-256 and build-info sidecars identifying the source commit. The public debug signing key is retained for in-place upgrades, not production distribution. Branch builds cannot replace the main release. Phase 9 build step succeeded in run 48232569068; instrumentation tests were compiled, not executed. Phase 10 CI and physical-device verification remain pending.

### Adaptive TV launcher

The onboarding picker now scrolls with a fixed Continue action, and Home cards use equal-weight rows instead of fixed widths. Compact header and shortcuts reduce overflow. Glass gradients use the existing palette. Release workflow quote syntax corrected after Phase 10 CI failure. Screenshot and physical remote validation remain pending.

### Provider action capsule

Remote Menu now keeps a compact provider glyph, Account and Close actions above a scrollable action list. Search help directs users to provider-owned search rather than an unverified route. WebView focus is disabled while the menu is open and restored on close. Provider page headers are unchanged; glyphs are text identifiers rather than official logo assets. Phase 11 APK workflow succeeded (48233158697); device validation pending.

### Provider compatibility audit

22 registry entries: 2 TV web routes (YouTube and YouTube Music), 1 embedded Instagram route, 8 external app routes, 11 experimental web routes (aha, ETV Win, Sun NXT, Apple TV, Tubi, Pluto TV, ZEE5, Pandora, Amazon Music, Twitch, Crunchyroll). Settings exposes these classifications. API 25 emulator CI executes instrumentation tests independently from APK publication. Generic Android emulator is not Fire OS hardware. Phase 12 APK workflow passed (48233727682).

### Experimental video-only compact presentation

For non-YouTube embedded providers that supply a WebChromeClient custom fullscreen view, press Menu while fullscreen to resize that same surface to the bottom-right of the player activity; Menu or Back restores fullscreen. No metadata, second player, overlay permission or background playback is added. The underlying WebView remains hidden, so this is a compact presentation over a blank activity, not browsing with a floating mini-player. Provider rendering and uninterrupted playback require device verification. YouTube TV retains its own controls. Phase 13 API 25 emulator and APK workflows both passed (48234344516, 48234344494).

### Playback continuity

Continue Watching shows recorded time, offers explicit reopening and individual record removal, and the player menu exposes the last recorded position for the current canonical media page. Async history capture rejects stale lifecycle callbacks. No automatic seek or background tracking is added: the user resumes through provider controls after identifying the intended video. Phase 14 APK workflow passed (48235073263); Phase 15 CI and hardware validation pending.

### Unified local search

Home Search now matches enabled platforms, saved titles/collections and playback history titles using case-insensitive multiword matching. Results reopen through the existing launcher. Recent queries remain bounded and stored only after a launch request. No network search or voice permission is added; use provider-owned search for online content. Three JVM tests cover normalization and matching. Phase 16 CI pending.

### APK in Git

Successful main-branch APK builds also commit the verified binary, SHA-256 checksum and source build metadata to `QuietFeedFireTV/releases/`. The workflow excludes that directory from its push trigger; the bot push is non-force and fails safely if main has advanced. Git history will retain older APK versions. Phase 16 APK workflow succeeded (48235520573); the first archive commit requires the new workflow to finish.

### Content blocking (current)

Focus timers, per-platform launch restrictions and daily quotas are removed at the owner's request. Legacy restriction keys are cleared without deleting filter preferences, favorites, history or cookies. Blocking now exposes existing compatible ad/content filter toggles using the same preferences as Filters. No new ad interception, system-wide filtering or guaranteed removal of provider-enforced ads is introduced.

### Filter reporting

New bridge reports are attributed to the current embedded provider and stored in weekly per-provider counters. Historical totals remain intact; older reports are not retroactively assigned. Counts describe reported filtered items, not verified ads removed. External native apps remain unfiltered. Phase 19 APK passed; Phase 20 CI pending.

### Remote-first TV interface

Home uses adaptive 2/3/4-column app cards, a persistent remote hint row, large buttons, and a Menu quick-action dialog. Tab navigation has explicit horizontal focus links and the last opened platform is selected again when returning to Home. Existing media and filtering settings are preserved. Three layout-boundary tests added; real remote behavior and screenshots remain unverified.

### TV app shelves

Home now organizes enabled platforms into horizontal Favorites, Recently opened (up to eight), and All apps shelves. Left/right navigation stays within each shelf; up/down uses native focus search and scrolling. Empty state links to Settings, and returning from a provider restores its All apps card. Card widths adapt to logical TV width. No new remote data, content recommendations or provider restrictions are added. Physical D-pad testing remains pending.

### Provider artwork and selection

Native app icons are loaded from the installed package when available; otherwise local glyphs and provider accent colors are used. Home shelves update a selected-app detail panel on focus, with capability text and an OK-to-open hint. Favorite cards show a star. This is not official artwork for every provider, and no network image downloads are required. Phase 22 APK archive is present at c95a92e; Phase 23 device and build checks pending.

### TV transport controls

Compatible non-YouTube fullscreen custom views display larger elapsed/total time, progress, playback state and remote shortcuts. The overlay remains while reported paused and hides after inactivity during playback. Missing duration or position is displayed as unknown. The shortcuts are labels for remote keys, not clickable buttons. Provider-owned YouTube and external native players are unchanged. Fixed the Phase 23 compile regression caused by positional callback arguments; new CI and physical verification pending.

### TV Settings categories

Settings opens a five-category menu instead of one long list. Each category has a breadcrumb and back action; remote Back returns to the originating category row. App and favorite settings remain persistent. Account actions use existing provider session management and destructive data actions retain confirmation dialogs. About shows the installed package version and provider compatibility. No Focus controls added.

### Setup and release policy

First launch now has TV remote instructions, app selection count, Select all and Skip for now; selection survives activity recreation. Settings > Accounts opens enabled providers for their own sign-in. No credentials are collected or device-code flows invented. Both Fire TV workflows are manual-only during phases 26–30 per owner request. Preserve the last verified APK (run 35) and dispatch final validation only after all phases are implemented.

### Remote search keyboard

Local search now offers a remote-operated character grid, editing actions, recent searches, quick app search and an optional system keyboard. The existing local search engine and launch path remain unchanged. No microphone permission or network search is added. Build and runtime testing deferred to Phase 30.

### Performance and lifecycle

Launcher icon lookup is reused within a screen render, without sharing mutable drawable instances. Recents sorting reads each timestamp once. Player splash and initial highlight work uses a dedicated main-thread handler with cleanup on destruction/renderer failure and pause-aware highlight scheduling. JavaScript callbacks reject destroyed or finishing activities. Actual startup latency, memory and Fire Stick responsiveness are not yet measured. No intermediate Fire TV builds dispatched.

### Remote regression coverage

Five emulator instrumentation cases cover tabs, horizontal shelves, settings Back, onboarding selection restoration and local keyboard editing. These tests do not verify physical Fire TV remote behavior, live provider playback or sign-in. Phase 29 tests are authored but not executed; both Fire TV workflows remain manual-only until final validation.

### Final release validation

The final release workflow runs API 25 instrumentation before the APK build and publication. Normal source commits do not trigger a build. The explicitly named Phase 30 workflow-file commit triggers this final run; later releases can be manually dispatched. Until the new run succeeds, the previously published APK remains the verified build. Physical device and provider playback remain separate checks.

### Embedded navigation safety

YouTube and YouTube Music remain in the TV web player for allowed HTTPS destinations. External redirects and app-specific URI schemes are refused, rather than handed to the system resolver. Other embedded sites require an explicit gesture and confirmation to open an external HTTPS link. Provider sign-in allowlists and native-app launcher entries are unchanged. Provider availability and device behavior still require physical testing.

Shelf cards explicitly handle left/right remote navigation within the current shelf and scroll the selected card into view. Up/down and provider player controls remain unchanged. Release validation checks actual card selection and the selected-app detail heading. Physical Fire TV checks remain necessary.
