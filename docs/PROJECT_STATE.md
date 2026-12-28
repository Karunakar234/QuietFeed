# Project State

## Provider pages in landscape (2026-12-28)

Provider pages now use the full screen width in iPhone landscape. Before, a page stopped at the side safe areas and the app background showed as strips beside it and beside the footer band. The header and footer stay centred, and pages keep their own content clear of the Dynamic Island. Checked on the iPhone 18 Pro simulator (YouTube feed, Instagram, both landscape orientations, portrait). The YouTube watch page in landscape now hides the footer and narrows the page so YouTube's player, its seek bar and its full-screen button fit below the header. On playlists the player ends where YouTube's Next bar starts, and YouTube's playlist panel is collapsed once if it opens expanded. A Back button sits in the free side area. Single videos and Mixes were checked in the simulator; no physical device yet.

## Adaptive Sapphire Home (2026-12-27)

Home adapts to phone landscape and tablet windows. The existing session overlay remains mounted while the layout changes. Native layout and device verification are pending.

## Layout regression audit, first pass (2026-12-27)

Three issues fixed (LRA-001 to LRA-003 in `docs/LAYOUT_REGRESSION_AUDIT.md`): a single owner for the header backdrop, shared header metrics, and a test target that compiles again. The full Swift suite passes. Three findings remain open, including a possible double WebView inset (LRA-101). Fullscreen, gestures, playback, search and authentication were not re-audited. No visual verification yet.

## Samsung TV app (2026-12-27)

New `QuietFeedSamsungTizen/`: a Sapphire launcher for Tizen 4+ and a TizenBrew module that runs the Fire TV YouTube filters. Not yet run on a Samsung TV; app ids, launching and the module's injection need a device check.

## Fire TV Sapphire app (2026-12-27)

`QuietFeedFireTV` now matches the iPhone app's Sapphire look and six tabs, with 17 more platforms, Continue and Watch Later for YouTube, Focus sessions, usage stats and a sleep timer. The pinned December 5 filter assets and the YouTube and Instagram remote handling are unchanged. HBO Max, Disney+, Hulu, Paramount+ and Peacock now open their own Fire TV apps instead of a website that can't play DRM video. Not yet run on a Fire TV: playback, resume and the services' package names need a device check.

## Facebook integrated header correction (2026-12-27)

Facebook now renders the shared integrated `WebTopBar` used by YouTube and YouTube Music instead of its legacy capsule. Create, photo, notifications badge, profile artwork, Search, Close and Groups filters remain connected. The provider-wide policy has no remaining floating-header assignment; simulator/device appearance remains pending.

## Playback and navigation recovery (2026-12-27)

Media errors now leave provider navigation interactive. Search suggestions no longer resize the inline video viewport. Device reproduction and Swift tests remain pending.

## Single reusable footer implementation (2026-12-27)

Home, all six native tabs and every registered provider now render `UnifiedFooter`; the duplicated `ObsidianFloatingTabBar` and `PlatformNavigationBar` implementations are removed. One metrics type owns all footer geometry and mini-player clearance. Static Xcode diagnostics pass for the new footer and edited core files; manual builds, test execution, simulator and device checks were intentionally skipped per owner instruction.

## Pinned provider header (2026-12-27)

The shared header stays visible while scrolling and on inline video pages. Prime Video now uses the same WebTopBar as YouTube instead of the compact streaming overlay. Device verification is pending.

## Close on streaming pages (2026-12-27)

The compact streaming toolbar now includes Close when the regular header is hidden. Prime Video title pages still need simulator verification.

## One integrated header for every app (2026-12-27)

Every provider now uses the same integrated header treatment as YouTube and YouTube Music. The floating capsule exception for Netflix, Prime Video, Disney+, Facebook and Instagram is removed; provider-specific controls and header hiding rules are unchanged. Runtime appearance is pending simulator verification.


## One footer for every app (2026-12-27)

Every provider footer is now the Home dock's capsule, at the same position. Apps without verified tabs get Home, Search, Save and Filters. Builds and tests pass; the look on each provider (especially pages with their own bottom bar, such as TikTok and Spotify, now under a QuietFeed footer) is unchecked in the simulator.

## Back button removed (2026-12-27)

Owner request: no provider page shows a QuietFeed Back button; edge swipe is the only way back. Consequences to watch: Facebook Reels had Back as its only control (leave by swipe or the footer), and a single shared item no longer has "Back to chat". The floating controls are Close only, inside slots sized for two buttons; their look is unchecked in the simulator.

## Provider header pass (2026-12-27)

Signed-out simulator pass over nine providers: native headers and Close work everywhere; the header buttons' 14 pt targets are fixed. Open, not hidden because each exposes provider sign-in or menu controls without a native replacement: duplicate provider top bars on Spotify, Netflix, Prime Video (second search icon), Disney+, Hulu and HBO Max, and Spotify's black footer. The black band behind YouTube's search panel and the dark status-bar strip are fixed (2026-12-27). YouTube Music card text is readable (skin v14), and the row ⋮ buttons and the "We'll create an experience" line are readable too (skin v16). Still open on YouTube Music:
- uneven card heights;
- page content behind the status bar while the header is hidden;
- low-contrast artist name on the full player;
- dark-blue text on the near-black Up next sheet header (tab label, "Playing from", Autoplay).

Also open: a thin light-grey seam between our header and HBO Max's own bar, and Spotify's header has no account button.

## Simulator pass: six tabs, hero, hidden-tab accessibility (2026-12-27)

The six-tab dock, Library tab and sheet, scroll preservation, cloud-city islands and the rim progress track were checked in the simulator with demo data. Two defects were found and fixed: hidden tabs leaked into the accessibility tree, and long hero titles truncated. The Swift test runner cannot connect on this Mac (`testmanagerd` socket missing), so recent "passed" results are unconfirmed; see TEST_STATUS. Disk space was freed (about 33 GB) by removing outdated iOS DeviceSupport symbols, with owner approval.

## Cloud-city islands (2026-12-26)

The hero islands now read as green cloud cities in offscreen renders (layered stone, grass, trees, spired towers, waterfalls). The stone keeps a lavender haze cast. The progress track now follows the platform rim (offscreen composite). Still open on Home: the whale is stylized, and device-tilt parallax can shift the scene a few points off the static track. Simulator check pending.

## Six-tab dock (2026-12-26)

Owner reversed the five-tab decision: the dock now has Home, Filters, Blocking, Stats, Library and Settings as real tabs. The app builds; no automated test covers the tab host, and the simulator check is pending (about 2 GB free on the system volume after clearing DerivedData). The Focus row stays a link (owner choice).

## Sapphire provider header simulator audit (2026-12-26)

Signed-out simulator evidence covered YouTube, YouTube Music, Spotify, Netflix, Prime Video and Instagram. It found dark integrated headers, over-tinted floating capsules, a visible disabled Back slot, duplicate Prime search chrome and Spotify's provider-owned black footer. The shared native header now has a stable pearl backing, restrained provider edge colour and no disabled Back slot. Build and three header-policy tests pass; post-fix provider screenshots are pending because the simulator could not write another interaction log when the system volume filled. Prime duplication and Spotify's provider footer remain open and must not be hidden without verified working replacements.

## Sapphire provider music dock (2026-12-26)

The shared music dock now uses the active provider's accent for progress and optical reflections, a floating crystal capsule, and rounded-square cover art. Playback commands, tokens, seeking and provider metadata are unchanged. The app build and four mini-player geometry tests pass. Runtime comparison against YouTube Music, Spotify, Pandora and Amazon Music remains pending.

## Sapphire 2045 redesign, Home pass 2 (2026-12-26)

With demo history in the simulator, the hero progress orbit, the resume button, the bookmark and the metadata line all render. The Continue cards now open like a book. The Focus row stays a link: a Home switch would have to pick a session length, so it is not a real on/off toggle. The tilted cards' VoiceOver frames overlap by about 23 pt, while their visible gap is 8–10 pt. Still open: the orbit follows a curve below the whale rather than the pool rim, the whale is stylized, and provider and other screens are not started.

## Sapphire 2045 redesign, Home pass 1 (2026-12-26)

Simulator audit against the master reference. Fixed: the title style, Explore card clipping and overlap, matching 3D badges, and the dark Focus card. All were confirmed in the simulator. Deliberately not shown without real data: the curved progress track, Continue, and the waveform mini-player (they appear only with real playback). Still differs from the reference: the whale mesh is stylized, not photoreal, and the islands are crystal shards rather than green city islands. My apps shows only enabled providers. Provider screens and the other app screens are not started in this pass.

## iPhone YouTube fullscreen fixed (2026-12-26)

The movement source was AVKit's swipe-to-dismiss, confirmed on the owner's iPhone. YouTube now plays fullscreen inside the web view on iPhone. Enter, scrub, rotate and exit were checked by the owner on device. Other providers and the 40 device cases are still pending.

## Home tap targets (2026-12-26)

Home's "All apps"/"Close" link and the collapsed "Show highlights" bar now have 44 pt hit areas. The Watch Later empty state no longer points to itself. The current build is installed on the owner's iPhone, and the device checklist results are pending.

## Platform rim fixed (2026-12-26)

QF-UI-029 is resolved in offscreen renders: the glass platform under the whale and the headphones is now a thin, clear rim instead of a white pedestal. Not yet seen in the simulator app.

## Headphones model fixed; platform rim open (2026-12-26)

The Listen headphones now have a smooth headband and solid ear cups, confirmed in the simulator. The bright white platform rim under the whale is still open (QF-UI-029). Two tuning attempts made no visible change and were reverted.

## Live hero rectangle fixed (2026-12-26)

QF-UI-028 is resolved: the live Home whale scene no longer shows a white rectangle, and the 3D Preview whale is no longer blown out. Both were confirmed in the simulator. Still open there: the angular headphones model and the bright portal pedestal (QF-UI-029).

## Sapphire Home simulator pass (2026-12-26)

Owner-approved simulator pass on a fresh install, signed out. The hero now holds still under Reduce Motion. Watch Later from Home has a Done button. Library smart-collection titles line up at AX3.

These were checked and pass:
- onboarding;
- the app icon;
- the AX3 Stats axis;
- the Tabs sheet with two tabs;
- QF-UI-026, which did not reproduce.

Open:
- VoiceOver could not be turned on in the simulator.
- The live hero shows a white rectangle (QF-UI-028).

## Fullscreen seeking (2026-12-26)

The iPhone player now freezes the outer browser during recognized fullscreen sessions. [Device acceptance](FULLSCREEN_TEST_PLAN.md) is pending.

## Live Sapphire Home (2026-12-26)

On iOS the existing liveWhale preference now defaults to true. Explicit preferences and reduced-effects fallbacks still apply. Listen and music previews share a SceneKit headphone model. The separate preview pauses the Home renderer. Drag the Home arc to stage a resume point for the displayed title, then press Play. Highlight options can reset the selection. This uses the existing provider restore path, so the provider must accept seeking. The five-tab decision stands.

Check on device with live and still preferences, VoiceOver, Reduce Motion, Low Power, a real history item including a restart at zero, and the Listen preview. Compare against the reference boards before claiming visual parity. The provider changes style existing controls and artwork. They do not supply custom cinematic scenes to every service.

## Sapphire accessibility pass (2026-12-26)

Simulator pass (owner-approved, iPhone 18 Pro) at Increase Contrast + AX3, in dark mode and with Reduce Visual Effects. Fixes:
- Library, Filters and Stats now reflow at accessibility sizes;
- the still hero no longer widens Home.

Not yet verified: Reduce Motion (the simulator setting could not be turned on), real VoiceOver, the AX3 day-only Stats axis, a fresh-install onboarding, the Tabs sheet with two or more tabs, and QF-UI-026.

## Cinematic Home (2026-12-26)

The cinematic whale is the default. The live scene is opt-in. Home keeps the five-tab navigation decision.

## Five-tab bar: Library leaves the tab bar (2026-12-26)

Owner decision for QF-UI-025: the main tab bar now has five tabs (Home, Filters, Blocking, Stats, Settings). On iPhone that ends the unstyled system "More" list that Library and Settings were inside. Library opens as a sheet over Home with its own Done, from Profile → Saved Library, Home's Library links, widgets and the library deep links (those already routed to the Home sheet). Verified in the simulator.

## Sapphire logo (2026-12-26)

Home and the iOS and Mac app icons now use the cinematic Sapphire artwork. Device appearance remains unverified.

## Sapphire simulator validation pass (2026-12-26)

With the owner's approval, the Sapphire screens were walked in the iPhone 18 Pro simulator (iOS 27.2, signed out). Defects found and fixed:

- teal on Home's Weekly Insights, Recommended, Saved Library and Recently Used (`Neon.glow` is now the Sapphire blue);
- preset rows showing through Filters' pinned search field (hard top scroll edge);
- Automation & Shortcuts title truncation and its missing Done;
- the Focus quick start sheet's missing Done and drag indicator;
- the Stats daily chart stretching one day into an hourly axis (the date domain is now the whole range);
- "1 sessions" (inflected);
- plain symbols in Search's Platforms rows (now provider marks).

A re-check in the simulator confirmed the fixes; the insight sentence plural is build-verified only.

Open: QF-UI-025 (Library and Settings inside the system "More" tab, an owner decision) and QF-UI-026 (suspected stray "Social" taps).

## Sapphire sheets (2026-12-26)

Home's sheets, Facebook More and Automation now share the Sapphire look:

- **Focus quick start:** shows the Blocking shield hero, driven by the real session state, and a sapphire countdown.
- **Notifications:** provider marks on crystal tiles in a glass section, and a glass empty state.
- **Profile:** crystal symbols on glass rows.
- **Facebook More:** destination tiles use crystal symbols on drawn glass, and the open destination is the selected card. "No results" uses a glass empty state.
- **Automation & Shortcuts:** crystal symbols, with "Setup required" in the palette's warning colour instead of system orange.

Focus timing, notification routes, Facebook destinations and pins, and automation settings are unchanged. Checked in Xcode previews (Profile and Notifications) only.

## Sapphire Onboarding and Browser tabs (2026-12-26)

- **Welcome:** the screen shows the static Sapphire hero artwork above the welcome card.
- **Choose your platforms:** tiles show each provider's mark on a brand-tinted crystal tile, through a new optional `platformID` on the shared `PlatformTile`; selected tiles get a sapphire edge.
- **Browser Tabs sheet:** rows are glass cards with a selected state for the shown tab.

Onboarding steps, stored choices, sessions and tab behaviour are unchanged. Checked in Xcode previews only; the Tabs sheet has no preview.

## Sapphire All Platforms and Edit Home (2026-12-26)

All Platforms grid tiles now sit on brand-tinted crystal tiles with the crystal press response, and each category is a glass group. Edit Home uses glass rows on the Sapphire background, with provider marks, a crystal-tile preview strip and a glass empty state. The stored layout, reordering, favourites and routing are unchanged. Checked in Xcode previews only.

## Sapphire Search and Library (2026-12-26)

Search and Library now use the Sapphire look:

- **Search:**
  - Result groups sit on the drawn glass surface, with sapphire section icons.
  - Real thumbnails (only from allow-listed provider image hosts, and only with online artwork enabled) get a static spectral crystal edge. Rows are not tilted, so they stay aligned.
  - "No Local Results" uses the glass empty state.
- **Library:**
  - Quick-access cards show their symbol on a crystal tile.
  - Recently Added cards float in the open-book tilt used by Home's Continue row.
  - Shelf and Library Search rows are glass, with sapphire progress and favourites.
- **Empty states:** every `GlassEmptyState` in the app now shows its symbol on a crystal tile.

Stored items, search routing and playback are unchanged. Checked in Xcode previews only; Search results have no preview.

## Sapphire app screens (2026-12-26)

Blocking, Stats, Settings and Filters now share the Sapphire look:

- The legacy `Theme.color` accent tokens (accent, accentSoft, focus, shieldBg and their on-colours) now carry the Sapphire blue, so switches, selections and tint in older screens match.
- Blocking's status ring is replaced by `SapphireShieldHero`: a gradient shield inside tilted orbit rings, with a progress arc driven by the real Focus state. The rings turn only while a session is active, and stay still under Reduce Motion or Reduced effects. Scope checkmarks are sapphire.
- Stats' daily chart uses a sapphire-to-violet bar fill, with an accessible date and duration on each bar and sapphire-toned axes. It still shows only recorded rows and keeps the empty state.

Stored settings and behaviour are unchanged. Checked in Xcode previews only; the Stats chart with real data has not been seen.

## Sapphire provider docks (2026-12-26)

Provider bottom bars now use the floating Sapphire dock, with a filled sapphire selected icon. Instagram's bar stays icon-only. Destinations and behaviour are unchanged. Five web-token tests that still expected the dark Obsidian palette now follow the current Sapphire palette. Checked in Xcode previews only.

## Sapphire provider headers (2026-12-26)

Provider headers now follow the reference boards:

- a floating capsule for Netflix, Prime Video, Disney+, Facebook and Instagram, and an integrated bar for the rest;
- the provider's name as a wordmark next to its mark;
- crystal Search, profile and Close buttons.

Controls, their order, account access and YouTube's classic graphite chrome are unchanged. Checked in Xcode previews only.

## Sapphire waveform, crystal tiles and spatial cards (2026-12-26)

Music dock:

- The dock shows a procedural `HolographicWaveform` that rises on play and settles on pause.
- On docks at least 400 pt wide it sits inline. On narrower single-row docks it sits behind the track text, so all four controls keep their room.
- It is not audio analysis, because WebKit exposes no audio samples.

Home:

- My apps uses drawn crystal tiles with a press response.
- Continue and Explore cards float in an open-book perspective with spectral edges, a light sweep and ground reflections.

Checked in Xcode previews only.

## Sapphire live Home hero (2026-12-26)

The Home hero on iOS is now a live SceneKit scene (`SapphireHeroScene.swift`). It replaces the static image and includes:

- the local whale mesh, arched by a GPU deformer, with a swimming tail, hinged fins and a crystal Fresnel shell;
- a glass ring platform with rippling water, tap and Play ripples, and a splash;
- a depth-tested orbit, islands, cloud billboards, sparkles and tilt parallax.

The static artwork is still used for reduced effects and critical heat. Reduce Motion, Low Power and serious heat show a still frame. The scene pauses offscreen, in the background or under a provider. The scene was checked only in Xcode previews; nothing has run on a device. Visual parity with the reference is partial.

## Sapphire 3D preview (2026-12-26)

Home has separate iPhone 3D buttons on the whale, Explore and Continue. The viewer renders a local whale mesh or an artwork panel. It does not extract or play provider videos. Native rendering is pending device validation.

## Sapphire Home composition (2026-12-26)

Fixed the Home composition seen with hidden legacy highlights and status cards. Sapphire has independent defaults. The grid opens only on request. Two landscape tiles cover the empty-history state. Device confirmation pending.

## Sapphire glass (2026-12-25)

Sapphire glass now uses a light native shell, whale hero with local resume data, filtered quick launch, Library tab and provider-specific surface styling. [Implementation brief and design boards](prompts/SAPPHIRE.md). Xcode and live provider parity are pending.

## Facebook feed dialogs clear card clipping (2026-12-25)

An open native dialog without an explicit ARIA role kept both fixed-width and marked feed rows clipped. The rounded-content stylesheet now uses the same open-content selector for both layouts, including `dialog[open]`. The fixture verifies clipping before opening, while open, and after closing. Signed-in layout and VoiceOver validation are pending.

## V6.17 closed by owner decision (2026-12-25)

V6.17 is closed as not applicable by owner decision. The Fire TV app keeps its pinned legacy filter assets and opens Prime in Amazon's own app.

## V6 validation and rounded-content triage (2026-12-25)

The complete Swift suite and the full JS suite are green. The six long-standing `rounded-content.test.js` failures were stale fixtures, not product defects: QF-175 (flush short video), QF-185 (18px LinkedIn cards), and QF-218, which defers Facebook fitting while the document is hidden while jsdom reported a hidden document. What remains is device work and the Fire TV decision.

## V6.17 Fire TV audit and V6.18 provider adapters (2026-12-25)

V6.17 is blocked on an owner decision; no Fire TV code changed. `Karunakar234/QuietFeedFireTV` does not resolve on GitHub, and the Fire TV app lives in this repo under `QuietFeedFireTV/`. The TV build copies `legacy-filter-assets/FilterEngine.js` (pinned by the 2026-12-05 rollback at owner request), and Prime Video, Netflix and Spotify open their own Fire TV apps (`com.amazon.avod` for Prime). None of the V6 Prime contracts run on Fire TV, and porting the new engine would undo the requested pinning. This Mac also has no Java runtime, so the Kotlin project cannot be built here.

V6.18 is fixture-checked and needs device evidence. Hulu, Peacock, Disney+, Max, Paramount+ and Netflix keep the isolated global press-only adapter, each with its own Filters switch. Fixtures now confirm, per provider, one explicit Skip Ad press, no programme skips and no media writes. Spotify (audio) now keeps the person's mute choice during and after an ad. YouTube and YouTube Music are unchanged.

## V6.16 Prime device validation suite (2026-12-25)

V6.16 is prepared, not run. docs/modules/PRIME_DEVICE_VALIDATION.md lists D01–D15 with expected diagnostics and a sanitized results template. No physical device was available in this session, so no device results exist. Conceal, Strict, Show player and Watch ad have no native caller, so their rows are page-only and not applicable on a device. The V6.16 register row stays `device`.

## V6.15 Prime testing laboratory (2026-12-25)

V6.15 is fixture-checked. The twin now injects seven seeded provider faults. A delta-debugging minimizer and a git-ref differential runner were added. Fault injection found an engine defect, now fixed: a throwing provider getter escaped `primeHandleAd` on every check. Swift coverage for V6 is `PrimeUILeaseTests` (V6.09), which has not run yet; it is scheduled for the final Xcode run.

## V6.14 Prime bounded model check (2026-12-25)

V6.14 is checked within stated bounds. Tests/js/twin/prime-model.js enumerates every Strict and Conceal event sequence up to a given depth through the shipped engine and compares each step with a reference model. It found one engine defect, now fixed: after Watch ad or a user takeover, a player gap let the same break pause a second time. Depth 5 is clean (32,768 Conceal and 59,049 Strict sequences). This is bounded testing, not a proof.

## V6.13 Prime failure quarantine (2026-12-25)

V6.13 is fixture-checked. Conceal mute and the Strict pause now have their own per-document quarantine, alongside acceleration. A provider fault (a thrown or ignored write, or a mute that freezes the ad) disables only that capability. Skip and the cover keep working. User overrides are not faults, and a fresh document starts clean.

## V6.12 Prime digital twin (2026-12-25)

V6.12 is checked as an offline tool. Tests/js/twin/prime-twin.js replays the shipped FilterEngine.js against a simulated Prime player on a virtual clock. Scripts are seeded and sanitized. Results include each policy's commands and violations of the zero-tolerance invariants. No predictive policy is enabled in the app. The twin is a simulation; it does not replace device evidence.

## V6.11 Prime adaptive strategy (2026-12-25)

V6.11 is fixture-checked. An acceleration rejected during a break now stays rejected across player gaps in that break. A new break may try once. Fixtures confirm that Skip takes precedence over the experiment, that nothing acts while ad handling is off, and that an inert 16x readback is rolled back without being counted as savings.

## V6.10 Prime ad classification (2026-12-25)

V6.10 is fixture-checked. Prime ad labels and Skip Ad controls are recognized in 13 locales, but only inside a recognized Prime player. Localized Skip Intro, Recap, Credits and Next Episode controls are excluded on Prime only. "Ad N of M" segment changes stay within one break. YouTube, YouTube Music and other providers keep the English rules unchanged. The locale strings are not confirmed against live localized Prime pages.

## V6.09 Native watchdog (2026-12-25)

V6.09: the JS side is fixture-checked. The native side is checked only by Xcode live diagnostics (no new issues); the Swift lease tests have not run. "Playback stuck" is now a 12-second native lease that the page renews every 5 s, and it is cleared when the media is removed, on pagehide and on a title change. `adNoticeActive` now resets on process termination, a navigation commit and shutdown. WebModel has no native Prime cover or Strict UI, so there is no cover lease to expire.

## V6.08 Prime monitoring (2026-12-25)

V6.08 is fixture-checked. The Prime engine samples twelve enum signals on each handled ad check. A hidden page starts no new intervention. A background gap restarts the acceleration countdown sample. A position that advances with no presented frames for 6 s releases Conceal or acceleration. Pressure and Low Power Mode are always `unknown` because WebKit exposes neither. No device check of `getVideoPlaybackQuality` on WKWebView.

## V6.07 Prime transactions and compensation (2026-12-25)

V6.07 is fixture-checked. Prime Conceal and acceleration now give up ownership of a property when a media event shows a newer user or provider value. Cleanup restores only properties that are still owned and continues past setter failures. No Xcode build or device check for this phase.

## V6.06 Prime session fencing and user intent (2026-12-25)

V6.06 is fixture-checked. Show player now names its break's coverID. Playing the provider's own player after a Strict stop spends that stop's Watch ad. A Prime pathname change ends the break and clears Show player, while query-only updates keep it. Prime still has no automatic interruption resume (`PlaybackContinuity.supportsInterruptionResume`). The live WebModel still selects only Standard or experimental acceleration. No native caller, Xcode build or device check for this phase.

## V6.05 Prime settings delivery (2026-12-25)

V6.05 settings delivery is checked in JS fixtures. WebModel and the injected engine use two-step delivery with separate monotonic deadlines, one reservation per document and a 16-child registry. The active Standard and experimental modes are unchanged. Native compilation and physical WebKit delivery remain unverified.

## V6.04 Prime action validation (2026-12-25)

Prime page actions now require one media owner, scoped ad evidence and an unambiguous eligible control for Skip. V6.04 is fixture-checked. Live Prime behavior, including CPU cost of repeated ownership checks, remains unverified. Native bridge ordering is next.

## Reddit menu recovery after comments close (2026-12-25)

The Reddit header used a local dialog check that kept a fully transparent, noninteractive comments sheet blocking the menu. The shortcut now uses the shared dialog check while retaining its existing layout checks. The jsdom fixtures cover both a fading sheet and its wrapper. Signed-in iPhone and VoiceOver checks remain open.

## V6.03 Prime break coordination (2026-12-25)

V6.03 page-level break transitions are in FilterEngine.js. The active WebModel selects Standard or opt-in experimental acceleration. Strict and Conceal are script paths tested in fixtures. This change does not expose new controls on iOS. Next is V6.04 action validation.

## Prime Video V6 plan and acceleration isolation (2026-12-25)

[V6 architecture and implementation prompt](prompts/QUIETFEED_V6.md) tracks implementation and validation separately. Prime experimental acceleration now stops for the current document after rejected rate or mute writes or a failed restoration. Official Skip remains eligible. The full V6 rollout is outstanding.

## Prime Video playback safeguards (2026-12-25)

Prime Video now checks net forward progress and the visible countdown during experimental acceleration. It restores owned settings when the countdown stays near real time. Show Player survives temporary media loss. Strict resume is single-use and requires the original connected player, media source and current ad evidence. Equal or older frame settings revisions are ignored. Signed-in WebKit behavior remains unverified.

## QF-250 — Keep episode section shortcuts available (2026-12-25)

Fixtures for Netflix, Prime Video, Disney+, Hulu, HBO Max, Paramount+ and Peacock reproduced duplicate Episodes controls suppressing a later catalog heading with the same label. Shortcut discovery now confines that ambiguity to player controls. A fresh shortcut can scroll to the catalog heading, and a pending shortcut tied to a player control expires if the target changes. Live provider layout, captions, mini-player and VoiceOver still need signed-in checks.

## QF-248 — Continuity simulator checks and restored-dock fixes (2026-12-25)

The simulator subset of the QF-247 checklist ran on an iPhone 17 simulator, iOS 27.2, signed out. Passed: the Playback Continuity settings (shown, on by default, persisted); YouTube Music playback; music restored and resumed after closing Instagram; no restore with the setting off; background playback continuing for 28 s.

Defects found and fixed:
- The restored music dock left the full-size web view able to receive touches outside the dock, so tab-bar and Home taps did nothing. `WebViewContainer` now sets `isUserInteractionEnabled = false` while docked and re-enables it on dismantle.
- A restored dock never received track state and showed a clipped artwork slice with no controls. `adoptRestoredMusicDock` now tries 5 times about 600 ms apart. If no track is reported, it opens the full page, the same rule "Shrink to Mini Player" follows. The dock stays invisible while it waits.

Simulator re-check after the fix: the full page opened about 3 s after closing Instagram, music kept playing (0:11 → 0:41), and the tab bar worked after closing it. The invisible-while-waiting change is build-verified only.

Still open: `PlayerAction` `inspect` returns no track on live signed-out YouTube Music, so "Shrink to Mini Player" reports "Mini-player unavailable" while a song plays, and the dock's own controls stay unverified. The checklist steps for calls, Siri, other apps, routes, CarPlay and the Lock Screen need a physical device.
