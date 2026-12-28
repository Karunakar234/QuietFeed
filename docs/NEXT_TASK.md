# Next Task

## Quiet limits, first build and device check (2026-12-28)

On `feature/quiet-limits`:

1. Build in Xcode, then run TimePromiseTests, FeedEndSettingsTests and ApprovedChannelsTests.
2. Approved Channels, live m.youtube.com, signed in and out: an approved video starts by itself, an unapproved one never plays, ads don't stall, and lists, search, Shorts and channel pages show only approved channels. The `getPlayerResponse()` and feed-data keys were not checked against the live site.
3. A Feed That Ends on each of the six providers: the count is right, loading stops, and the card sits well between rows. Check that Facebook's `data-tracking-duration-id` is unique and stable per post.
4. Time Promise from Home, a widget, a link and the mini-player; media stays silent under the cover, including in extra tabs and system fullscreen. If a QuietFeed sheet is open when time ends, the cover is behind it: decide whether to close the sheet.
5. VoiceOver, large text and iPad for all three.
6. Then decide on merging to `main`.

## Adaptive Sapphire Home (2026-12-27)

Run MediaPlaybackEngineTests and compare Home on iPhone landscape and both iPad orientations with the design references. Rotate during playback, resize Split View, test keyboard dismissal and check that the sidebar and dock yield to full-screen playback. Continue the layout audit below.


## Layout regression audit, continued (2026-12-27)

1. In the simulator (with approval), check LRA-001 on an iPhone in portrait and landscape and on an iPad: the header fade reaches both screen edges, with no seam at the status bar or below the header.
2. Measure LRA-101 (possible double WebView inset) on YouTube, Netflix and Reddit before changing `WebModel.setOverlayInsets`.
3. Continue the audit through fullscreen and rotation, gestures, mini-player position, search and Close, recording findings in `docs/LAYOUT_REGRESSION_AUDIT.md`.
4. Let the full `npm test` run finish (it takes longer than 5 minutes).

## Provider page fixes (2026-12-27)

- Verify media error dismissal without reload, toolbar search scrolling during playback, edge-to-edge Close, YouTube bottom clearance and fullscreen to mini-player to expanded transitions on iPhone. Run PlatformTabsTests.

0. Unified footer device verification: compare Home and provider footer global frames within one physical pixel in portrait, landscape and iPad Split View; cover 3–6 items, Dynamic Type, VoiceOver, Reduce Transparency, keyboard, fullscreen, provider switching, badges/profile artwork and music dock appearance/dismissal. Confirm the dock keeps an 8 pt gap and never moves the footer.
0. Compare Prime Video title pages with YouTube. Scroll, search, start inline playback and check that Close stays visible. Enter and exit fullscreen, then close the provider. Check landscape keyboard fit, Reels and mini-player transitions.
0. Unified integrated header (2026-12-27): compare Facebook, Instagram, Netflix, Prime Video and Disney+ against YouTube/YouTube Music. Confirm Facebook's corrected shared header has no capsule; wordmarks and controls fit; create, photo, notifications, profile, Search, Close and Groups filters work.
1. YouTube Music full player and Up next text. Both were seen in the simulator on 2026-12-27 and need their live selectors found first (YouTube Music loads them from a lazy stylesheet):
   - the artist name under the title is light grey on grey;
   - the Up next sheet's tab label, "Playing from" and Autoplay text are dark blue on near-black.

   Also: when scrolling hides the header on the home feed, page content runs under the status bar. Check status-bar readability there, and check that the hidden header's Close leaves the accessibility tree. The header did not hide on the full player.
2. Make Facebook, Paramount+, Peacock and Tubi visible in a signed-out pass (enable them in All apps) and check their headers.
3. Back button removal (2026-12-27): in the simulator, check that edge swipe goes back on a feed, a video page and Facebook Reels, and that Close-only floating controls look right.
4. Unified footer (2026-12-27): in the simulator, compare each provider footer with the Home dock (same height, width, position). Check that the generic footer (Home, Search, Save, Filters) does not cover provider bottom bars on TikTok, Spotify and streaming sites, and that YouTube pages still end above it.
5. Duplicate provider bars and Spotify's footer stay until each exposed control has a verified native replacement.

## Sapphire 2045 redesign: finish provider chrome verification (2026-12-26)

First free enough system-volume space for Xcode to write simulator interaction logs; do not delete user data without approval. Then:
- Re-capture YouTube, YouTube Music, Spotify, Netflix and Prime Video to verify the pearl header correction and that no Back control appears (removed 2026-12-27; Close-only floating controls should still sit well in their slots).
- Continue the signed-out pass through Facebook, Disney+, Hulu, HBO Max, Paramount+, Peacock and Tubi.
- Treat Prime's duplicate header and Spotify's provider-owned black footer as open evidence. Hide provider chrome only after every exposed action has a verified native replacement.
- Exercise the native music dock with real active YouTube Music or Spotify playback. Check artwork, tint, waveform, keyboard, compact width, large text, VoiceOver, Reduce Transparency and Close/expand/seek.
- Plex remains reference-only until supported; do not add a broken launcher.

## Owner iPhone checklist results (2026-12-26)

The build (751fff0 plus the Home tap-target fix) is installed on Karunakar's iPhone. When the owner reports results, record exactly what they say and fix the defects found. The checklist:
- fullscreen scrub (below);
- the live hero and the clear platform rim (QF-UI-029);
- Reduce Motion;
- VoiceOver, including QF-UI-027;
- QF-UI-026 and the new 44 pt "All apps" link;
- the Listen headphones.

Reinstall first if the owner wants the tap-target fix on the device.

## Fullscreen on other providers (2026-12-26)

iPhone YouTube is fixed: it uses in-window fullscreen, verified by the owner. Next:
- Scrub fullscreen on the other video providers with a Debug build: Netflix, Prime Video, Facebook, Instagram, TikTok, YouTube Music.
- Read `[QF-FULLSCREEN] mode=`. If a provider uses `native` and its player moves while scrubbing, it has the same AVKit cause. Ask the owner before moving that provider to in-window fullscreen, since AVKit controls go away.
- On YouTube, also check PiP, background and foreground, and VoiceOver during in-window fullscreen.

## Sapphire accessibility follow-up (2026-12-26)

On the next simulator or device pass, also look at the clear platform rim (QF-UI-029) in the running app.

The simulator pass is done. Still open:
- real VoiceOver over Home, Library (QF-UI-027), Blocking and Stats; the simulator's VoiceOver row did not open, so use a device;
- QF-UI-026 by hand on a device.

## Sapphire live Home hero (2026-12-26)

On an iPhone, run Home and check the live hero:

- frame rate in Instruments, and the pause when scrolled offscreen, backgrounded, or under a provider;
- Low Power, Reduce Motion and reduced effects;
- tilt parallax, tap ripple and Play pulse;
- rotation and memory.

Then tune the composition against docs/prompts/sapphire/home.jpg: whale scale, fin placement and extending behind the header. Also check the music dock waveform with live music and the tilted cards' tap areas.

## Sapphire 3D preview (2026-12-26)

Validate iPhone Home 3D Preview and Explore and Continue 3D badges on a device. Check rotation, a real thumbnail, offline fallback, VoiceOver, Reduce Motion, background, dismissal and normal playback. Continue the existing device checks below.

## Sapphire Home composition (2026-12-26)

Compare updated Home against docs/prompts/sapphire/home.jpg on iPhone with old highlights hidden and with empty and populated history. Check All apps, VoiceOver focus return, Profile notifications, collapsed artwork, rotation and minimized playback. Continue the existing validation below.

## Sapphire glass (2026-12-25)

Validate [Sapphire](prompts/SAPPHIRE.md) with Xcode and signed-in devices, including Library, progress, keyboard, reduced effects, dialogs and fullscreen restoration. Continue the existing device plan below.

## V6 completion: final validation and owner decisions (2026-12-25)

1. V6.16 on a signed-in iPhone: D01 (Standard) passed on 2026-12-25. Continue with D02–D15 in `docs/modules/PRIME_DEVICE_VALIDATION.md`. D11 (user pause), D05 (interruptions), D08 (PiP) and D15 (YouTube unchanged) need no special ad, so start there.
2. V6.18 device evidence per provider (Hulu, Peacock, Disney+, Max, Paramount+, Netflix, Spotify): a real Skip Ad press, no programme skips, no media writes, and the Spotify mute choice kept.

## V6.16 Real device validation (2026-12-25)

Needs a signed-in iPhone. Run `docs/modules/PRIME_DEVICE_VALIDATION.md` (D01–D15) and record results in TEST_STATUS. V6.17 and V6.18 remaining items are listed above.

## Prime Video playback safeguards (2026-12-25)

On a signed-in iPhone, check a Prime break without Skip, a late Skip, player replacement after Show Player, and Strict resume after the ad clears. Confirm original audio and speed on return to content. Keep the pending YouTube Music investigation below separate.

## QF-249 — YouTube Music track inspection on the live site (2026-12-25)

On live music.youtube.com (signed out and signed in), `PlayerAction` `inspect` returns no track while a song plays. As a result, "Shrink to Mini Player" shows "Mini-player unavailable", and restored music opens the full page instead of the dock (QF-248). Capture the live `ytmusic-player-bar` markup on the iPhone layout: the play/pause control, title and byline, and whether more than one toggle or bar is mounted. Then fix the `youtube_music` spec in `PlayerAction.js` with fixtures from that markup. Afterwards, re-check the restored dock's controls and tab-bar taps in the simulator. The device-only steps of the QF-247 checklist (calls, FaceTime, Siri, alarm, other apps, AirPods, Bluetooth, CarPlay, Lock Screen) remain open for a physical iPhone.

While the YouTube Music markup is unavailable, continue independent provider work. The previous rounded-content failures are resolved and a new regression covers Facebook card clipping around native dialogs. Next, reproduce the intermittent TikTok backdrop fixture with controlled timing. Check the Facebook dialog layout and the long-form Episodes shortcut alongside captions and mini-player on signed-in devices when available.


## QF-248 — Run the playback continuity device checklist (2026-12-24)

On a signed-in iPhone, run the 15-step checklist in `docs/modules/PLAYBACK.md` (QF-247) for YouTube Music and YouTube, in the foreground, background and locked. Record each result in `docs/TEST_STATUS.md`, including the Playback diagnostics entries (resume requested, succeeded, failed or blocked). If resume is rejected after a call while locked, capture the diagnostics before changing `resumeAttemptDelays` or the activation step. Decide separately whether concurrent music while browsing another provider is wanted: it needs two live WebViews and has memory and audio-ownership costs.


## Search integration verification gate — 2026-12-22

The search follow-up implementation is committed through e33fee2. Stop speculative search styling changes until a reproducible defect is identified. Verify the direct search route independently of autocomplete first, then provider suggestions, cancellation, handoff, retry, private history, Back/Forward and artwork. Use signed-in YouTube and YouTube Music on iPhone with English, Telugu and Hindi queries. Capture the failing step and sanitized diagnostic status if any; do not collect account tokens or search history.

Run JS regression tests and Swift tests on a supported host when build/test deferral is lifted. The new tests have not been executed in this implementation sequence. A successful source commit is not evidence of working provider search. See PROJECT_STATE.md for the verification gate. If device access is unavailable, retain the blocker and continue unrelated provider work only where independently reproducible defects exist.


## QF-247 — Verify live provider suggestions inside the app, signed in (2026-12-21)

On a signed-in iPhone or simulator, open YouTube and YouTube Music search and type "Telugu", "हिंदी" and an English query. Confirm that the selectors fixed in QF-245 and the hidden-header fix from QF-246 work in WKWebView while signed in, and that account-history rows get the history icon. Check that cancelling restores the page (provider search box closed, video still playing), that the mini-player and footer stay above the keyboard in portrait and landscape, and VoiceOver labels for suggestion rows and the edit arrow. Separately, triage the 7 JS failures that predate QF-244 (`rounded-content.test.js`, `reel-app-prompts.test.js`) on Node 24.15.


## QF-243 — Unambiguous music track metadata (2026-12-21)

Continue the detailed provider rotation with long-form streaming providers (Netflix, Prime Video, Disney+, Hulu, Max/HBO Max, Paramount+ and Peacock). Prioritize independently reproducible episode/control ownership, subtitle panels, navigation, retained players, mini-player, accessibility and privacy defects without repeating completed search, route identity or shortcut ambiguity work. On a signed-in iPhone, verify YouTube Music, Spotify, Pandora and Amazon Music during overlapping track-title transitions, queue/library navigation, background playback, mini-player and VoiceOver. Native background/PiP, real track timing, memory pressure/relaunch, account deletion/retry and CarPlay entitlement/signing/vehicle checks remain device-only gaps. No iOS build.

## QF-242 — Hidden social draft visibility (2026-12-21)

Continue the detailed provider rotation with music providers (YouTube Music, Spotify, Pandora and Amazon Music). Prioritize independently reproducible original-control, queue/library navigation, background ownership, mini-player, accessibility and privacy defects without repeating completed search or transport ambiguity work. On a signed-in iPhone, verify Facebook, Instagram, X, Threads, Reddit, TikTok and LinkedIn after dismissing and reopening composers, including navigation, draft preservation, Reels/feed playback, filtering and VoiceOver. Native background/PiP, memory pressure/relaunch, account deletion/retry and CarPlay entitlement/signing/vehicle checks remain device-only gaps. No iOS build.

## QF-241 — Stable global guide shortcut priority (2026-12-21)

Continue the detailed provider rotation with the social group (Facebook, Instagram, X, Threads, Reddit, TikTok and LinkedIn). Prioritize independently reproducible navigation, original-control, accessibility, privacy and retained-player defects without repeating completed search/player ownership work. On a signed-in iPhone, verify the Tubi and Pluto TV global Live TV shortcut when a player-local guide control is also mounted, plus the remaining regional/free/creator providers' navigation, playback, filters, mini-player and VoiceOver. Native memory pressure/relaunch, account deletion/retry, background/PiP and CarPlay entitlement/signing/vehicle checks remain device-only gaps. No iOS build.

## QF-240 — Restorable automatic WebView eviction (2026-12-21)

The shared browser/account lifecycle pass is complete at source level. Resume detailed provider rotation using the current registry and prior coverage reports, prioritizing independently reproducible navigation, original-control, accessibility and mini-player defects without repeating search/player ownership work. Start with regional/free/creator streaming providers, then social, music and long-form groups as evidence warrants. Native memory pressure/relaunch, signed-in deletion/retry, accessibility, background/PiP and CarPlay entitlement/signing/vehicle checks remain device-only gaps. No iOS build.

## QF-239 — Immediate browser cache-limit enforcement (2026-12-21)

Continue the shared lifecycle review with memory-warning eviction and account deletion after partial success, especially WebKit deletion followed by SwiftData fetch/save failure or relaunch retry. Implement only independently reproducible stale-owner, stale-summary or data-loss defects; preserve the account record and user data whenever deletion has not fully committed. Avoid repeating cache-limit wiring, restoration privacy and exact-account restore. Native memory pressure, signed-in deletion/retry, relaunch, accessibility, background/PiP and CarPlay entitlement/signing/vehicle checks remain pending. No iOS build.

## QF-238 — Restoration opt-out and metadata privacy (2026-12-21)

Continue the shared session lifecycle with cached/preloaded WebModel eviction and account-deletion cleanup retries. Verify that cache-limit changes, memory warnings and failed/retried account cleanup cannot retain or revive the wrong WebView, restart card or account identity. Preserve live provider sessions unless the person explicitly closes/deletes them; avoid repeating restore opt-out, metadata sanitization and exact-account restore. Native relaunch, signed-in account deletion, real WebKit memory pressure, accessibility, background/PiP and CarPlay entitlement/signing/vehicle checks remain pending. No iOS build.

## QF-237 — Account-bound browser session restoration (2026-12-21)

Continue the shared browser-session lifecycle review: inspect restoration metadata sanitization, restoration-disable cleanup, cached/preloaded WebModel eviction and account-deletion retry paths for independently reproducible defects. Then resume provider rotation only when the shared lifecycle is sound. Preserve provider content, user data, authentication and Obsidian Glass; avoid repeating exact-account restore, async save/message ownership and provider search fixes. Native signed-in account switching, real cached WebView reuse, background/PiP, accessibility and CarPlay entitlement/signing/vehicle checks remain pending. No iOS build.

## QF-236 — Async saved-page and playback owner validation (2026-12-20)

Continue the shared browser-session and account lifecycle review: inspect restoration metadata, cached/preloaded WebModel ownership, account deletion/cleanup and library repair for independently reproducible defects. Preserve sessions and user data; avoid repeating search, retained-player and async save/message-owner fixes. Native signed-in provider behavior, current-URL history accuracy, background/PiP, accessibility and CarPlay entitlement/signing/vehicle checks remain pending. No iOS build.

## QF-235 — Unambiguous provider search handoff (2026-12-20)

Continue the shared account/session and library review: inspect stale native Save Current Page and playback URL attribution ownership for source-level or independently testable improvements, plus other concrete session restore defects. Keep device-only signed-in account behavior, native current-URL history and explicit save validation, background/PiP, accessibility and CarPlay entitlement/signing/vehicle checks pending. Avoid repeating provider search uniqueness and retained player fixes. No iOS build.

## QF-234 — YouTube retained player and panel ownership (2026-12-20)

The detailed provider rotation is complete for this pass. Revisit shared provider account/search/session lifecycle, especially async ownership checks around search focus and saved-page/history routing. Prioritize independently reproducible defects and avoid repeating previous ownership fixes. Native current-URL history attribution, explicit Save Current Page post-await ownership, signed-in provider search/filtering, background/PiP, accessibility and CarPlay entitlement/signing/vehicle checks remain pending. No iOS build.

## QF-233 — Social composer ellipsis draft protection (2026-12-20)

Rotate phase-15/16 detailed review to YouTube and YouTube Music: inspect search surface handoff, retained provider navigation/controls, mini-player/fullscreen and status recovery for independently reproducible defects. Then revisit shared cross-provider gaps rather than repeat prior fixes. Preserve original provider controls, Obsidian Glass, account data, supported media APIs and user drafts. Native current-URL history attribution, explicit Save Current Page post-await ownership, actual signed-in provider behavior/search/filtering, background/PiP, accessibility and CarPlay entitlement/signing/vehicle checks remain pending. No iOS build.

## QF-232 — Retained player accessibility and failure-state ownership (2026-12-20)

Rotate phase-15/16 review to Facebook, Instagram, X, Threads, Reddit, TikTok and LinkedIn: inspect shared search/navigation shortcuts, retained social video panels and draft/account guards for independently reproducible defects. Preserve provider content, native controls, user data and Obsidian Glass. Retain device-only gaps for current-URL history attribution, explicit Save Current Page post-await ownership, signed-in provider playback, search, filtering, accessibility, background/PiP and CarPlay entitlement/signing/vehicle checks. No iOS build.

## QF-231 — Unambiguous streaming player shortcuts (2026-12-20)

Rotate phase-15/16 detailed review to regional and free/creator streaming providers (aha, ETV Win, Sun NXT, ZEE5, Apple TV, Crunchyroll, Tubi, Pluto TV, Twitch). Inspect independently reproducible retained player, guide/panel navigation and visible playback/recovery defects using shared script fixtures and existing provider boundaries. Preserve provider DRM, account data and legitimate background playback. Keep native current-URL history attribution, explicit Save Current Page post-await ownership, real signed-in player and queue transitions, background/PiP, VoiceOver and CarPlay entitlement/signing/vehicle checks pending. No iOS build.

## QF-230 — Unambiguous music transport ownership (2026-12-20)

Rotate phase-15/16 detailed review to long-form streaming providers (Netflix, Prime Video, Disney+, Hulu, HBO Max, Paramount+, Peacock): review provider player/shortcut ownership during visible duplicate controls, modal transitions and retained playback, focusing on independently reproducible regressions and preserving provider DRM and account boundaries. Keep the prior native current-URL history and explicit Save Current Page post-await ownership gaps recorded. On signed-in iPhone verify the four music providers' actual transport ambiguity/transition behavior, queues, background continuity, account separation, VoiceOver and saved history, as well as CarPlay entitlement/signing/vehicle checks. No iOS build.

## QF-229 — Music catalog metadata and preview ownership (2026-12-20)

Continue phase-15 music dock review: inspect PlayerAction's transport snapshot freshness during provider player replacement, retained shadow DOM, and track transition (including identical titles). Reproduce independent faults with fixture tests; do not infer stable track identity solely from title/artist or modify provider controls. Keep the explicit Save Current Page post-await ownership and native current-URL history attribution gaps in scope for later native validation. On signed-in iPhone verify Spotify, Pandora, Amazon Music, YouTube Music actual queues, search, playback controls, account separation, background continuity, VoiceOver, PiP where supported, saved media/history and CarPlay entitlement/signing/vehicle checks. No iOS build.

## QF-228 — YouTube video aliases and terminal identity (2026-12-20)

Continue phase-15 detailed music-provider review (Spotify, Pandora, Amazon Music, YouTube Music): compare live player/session metadata and recognized catalog identity, especially background continuous playback while browsing; reproduce independent defects without assuming title text proves track identity or altering provider controls. Native history audit found generation/account/platform/stable-link guards but current URL attribution and exact WebView/frame/navigation callback timing remain unverified; retain explicit Save Current Page post-await gap. On signed-in iPhone validate YouTube watch/shorts/live aliases, actual auto-advance and completion, ongoing music progress/history, earlier playback recovery, PiP, accessibility and CarPlay entitlement/signing/vehicle checks. No iOS build.

## QF-227 — Final playback position and completion reporting (2026-12-20)

Continue phase-21/15 native playback message and library ownership review: inspect WebModel.handleMessage playbackStatus current webView/frame/navigation/account identity and PlayerSession history handler generation. The main configuration installs scripts and popups use empty script controllers; do not suppress legitimate retained-page audio merely because another tab is visible. Reproduce independent defects and add tests where possible; if native-only, document and continue provider fixture work. Validate completed media final measured position in actual history, replay and provider auto-advance on signed-in iPhone, plus earlier failure/recovery, WebKit, PiP, background playback, accessibility and CarPlay entitlement/signing/vehicle checks. Explicit Save Current Page post-await identity remains native pending. No iOS build.

## QF-226 — Playback failure ownership and terminal event accuracy (2026-12-20)

Continue phase-21 playback diagnostics: review ended timeupdate/paused state and final position/history preservation, and audit native playbackStatus message ownership (webView, active account/session, main-frame and current URL) plus recovery hint ordering. Reproduce independently testable defects; avoid dropping valid final progress or falsely clearing errors. Native Swift/device gaps remain for explicit Save Current Page post-await identity, actual live provider failures, buffering and recovery, mixed/pinned playback, WebKit/PiP, accessibility and CarPlay approval, signing, installation and vehicle validation. Do not run an iOS build.

## QF-225 — Explicit passive video state and isolated PiP evidence (2026-12-20)

Continue phase-16/21 explicit diagnostics: inspect PlaybackStatus error/buffering events, owner/source transitions and recovery hints for stale or non-owner observations; reproduce concrete defects with playback-status fixtures, and never infer DRM/auth from generic provider text. Review explicit Save Current Page post-await URL/model/session generation if independently testable; otherwise retain native gap. On signed-in iPhone validate coarse video states, native labels, actual defaultClient/page world isolation, PiP and pinned handoff, mixed players, filter/search observations, playback/history, VoiceOver and CarPlay approval, signing, installation and vehicle tests. No iOS build.

## QF-224 — Passive PiP and handoff eligibility (2026-12-20)

Continue phase-16 provider failure classification: review visible errored/ended/loading player observations and sanitized native health labels, and only classify explicit provider or media evidence; never infer DRM or sign-in failure from generic text. Reproduce independent defects before changing source; add JS fixtures and native test coverage where possible, record Swift/Xcode/device gaps. On signed-in iPhone verify actual PiP handoff/close, pinned and competing players, provider capability denial, WebKit fullscreen, filter evidence, search and background audio. Explicit Save Current Page post-await ownership, native history and accessibility, CarPlay entitlement approval, signing, installation and vehicle validation remain pending. Do not run an iOS build.

## QF-223 — Passive filter evidence accuracy (2026-12-20)

Continue phase-16 passive health: examine provider error, player availability and PiP availability classification, including unsupported or throwing optional capability methods; reproduce concrete failures with fixtures and preserve existing provider controls. Recheck on signed-in iPhone across all provider groups for actual computed filter style/markers, recycled containers, search/launchers, previews versus background audio and player failures. Explicit Save Current Page post-await URL/model/generation and title ownership, native playback/history, accessibility and CarPlay approval, signing, installation and vehicle validation remain device/native pending. Do not run an iOS build.

## QF-222 — Passive provider health search and audio accuracy (2026-12-20)

Continue phase-16 passive health/filter review: inspect stale filter-marker evidence, actual hidden shelves/banners, provider error and player availability classification; reproduce concrete defects in bundled-script fixtures and preserve existing filters. Explicit Save Current Page post-await URL/model/generation and title ownership remains native-test pending; do not claim it fixed or run an iOS build. On signed-in iPhone test page health and actual provider search/launchers on music providers, Tubi/Pluto, Apple TV, Twitch, Crunchyroll, Facebook/Instagram, Netflix and other streaming providers; check marked preview/ad versus legitimate background audio observations, native diagnostics, VoiceOver, earlier playback/history/device checks and CarPlay entitlement approval, signing, installation and vehicle validation.

## QF-221 — Secure provider metadata identity evidence (2026-12-20)

Phase-15 follow-up: review explicit Save Current Page ownership across a suspended WebKit call and account/session switch; inspect current URL/model/generation after await and safe fallback title when declared content identity conflicts. Add regression coverage only where independently testable; do not claim native validation. If Swift/device tests are unavailable, record that gap and continue phase-16 passive provider health/filter fixtures. On signed-in iPhone validate all regional providers (aha, ETV Win, Sun NXT, ZEE5), Apple TV, Crunchyroll, Tubi, Pluto and Twitch metadata/history, content aliases, live-guide continuity, controls, sign-in, filter, mini-player and VoiceOver; verify the secure identity fallback on YouTube/Music/social. Earlier device checks, native history attribution, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-165 — On-demand episode metadata ownership (2026-12-20)

Continue phase-15 metadata and library review for aha, ETV Win, Sun NXT and ZEE5. Compare full parent-path content keys, route ownership and explicit same-provider same-kind OG contradictions, reproduce defects, and preserve provider playback and DRM. On signed-in iPhone validate Hulu, HBO Max/Max, Paramount+ and Peacock content aliases, real episode transitions, metadata/history, provider controls, sign-in, filters, mini-player and VoiceOver. Native explicit Save Current Page, account-scoped history attribution, same-path episode changes, earlier provider/device acceptance, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-164 — Streaming metadata ownership and music continuity (2026-12-20)

Continue phase-15 metadata and library review for Hulu, HBO Max/Max, Paramount+ and Peacock. Inspect recognized content keys, explicit same-provider metadata contradictions, retained playback, full parent identity and account-scoped history. Reproduce before modifying; preserve provider playback and DRM. On signed-in iPhone validate Netflix, Prime Video and Disney+ same-ID aliases, actual episode/series metadata arrival, controls, filters, mini-player, watch history and VoiceOver, plus Amazon Music continuous playback across catalog navigation. Native explicit Save Current Page, music history attribution, same-path transitions, earlier provider/device acceptance, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-163 — Coherent music dock metadata (2026-12-19)

Continue phase-15 metadata and library review for Netflix, Prime Video and Disney+. Inspect recognized title/episode keys, descriptive page metadata ownership across playback transitions, explicit Open Graph contradictions and account-scoped history; reproduce before modifying. Preserve continuous playback, provider controls and DRM. Native explicit Save Current Page and music history attribution while browsing remain separate device/native checks; do not infer track identity from display text. On signed-in iPhone verify Spotify, Pandora, Amazon Music and YouTube Music dock title/artist/artwork, same-title transitions, browsing with continuous audio, original controls, sign-in, filters, background playback, history and VoiceOver. Earlier provider checks, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-162 — Social post aliases and metadata ownership (2026-12-19)

Continue phase-15 metadata and library review with Spotify, Pandora and Amazon Music. Inspect recognized music/episode identities, continuous playback during browsing, source-coherent metadata and account-scoped history; reproduce defects before changing code and avoid interrupting actual continuous music. Revisit explicit Save Current Page/native callback ownership separately when independently testable. On signed-in iPhone verify X, Threads, Reddit, TikTok and LinkedIn route aliases, post/video transitions, real metadata arrival, history, original controls, sign-in, filters and VoiceOver. Keep earlier provider device checks, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation pending (modules/CARPLAY.md).

## QF-161 — Social content identity and metadata ownership (2026-12-19)

Continue phase-15 metadata and library review with X, Threads, Reddit, TikTok and LinkedIn. Compare recognized post/video identities with history keys, explicit page metadata identity and retained-player behavior; reproduce defects before changing code. Revisit explicit Save Current Page and native callback ownership when independently testable; do not claim native validation. On signed-in iPhone verify Facebook/Instagram post and Reels transitions, watch query IDs, true metadata arrival, saved/history entries, original controls, sign-in, filtering and VoiceOver. Keep earlier provider device checks, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation pending (modules/CARPLAY.md).

## QF-160 — Coherent playback metadata snapshots (2026-12-19)

Continue phase-15 provider metadata review with Facebook and Instagram. Review recognized post/Reels identities, page metadata ownership across route changes, saved references and account-scoped history; reproduce defects before changing code. Revisit explicit Save Current Page metadata and native callback ownership separately where testable without an iOS build. On a signed-in iPhone verify YouTube/Music now-playing title, artist, artwork, album, track changes, history and saved metadata, provider controls, filters, mini-player, background audio and VoiceOver. Keep earlier provider device checks, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation pending (modules/CARPLAY.md).

## QF-159 — Discussion search and parked shortcut ownership (2026-12-19)

Start the next independent roadmap pass (phase 15, metadata and library): review recognized provider title/episode identities, app-owned saved media/history and privacy-safe metadata handoff. Prioritize YouTube and YouTube Music before rotating across the registry; reproduce defects, avoid fabricated metadata and preserve stored user data. On signed-in iPhone verify Twitch and Crunchyroll catalog versus discussion search, shortcut behavior, live/VOD/episode playback, original controls, filters, mini-player, Twitch background audio and VoiceOver. The previous search/navigation source rotation covered 28 registered providers; live acceptance, earlier device checks, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-158 — Named guide and language search scopes (2026-12-19)

Continue the search/navigation rotation with Twitch and Crunchyroll. Review catalog versus chat/local search, launcher and shortcut ownership, route transitions and read-only page health; reproduce defects before changing shared bridges. On signed-in iPhone verify Tubi, Pluto TV and Apple TV guide versus catalog search, original player/episode/subtitle controls, account flows, filters, mini-player and VoiceOver. Earlier provider device checks, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-157 — Regional catalog search readiness (2026-12-19)

Continue the search/navigation rotation with Tubi, Pluto TV and Apple TV. Inspect guide versus catalog handoff, shortcut and panel ownership, isolated page health, sensitive surfaces and retained controls; reproduce defects before changing bridges. On signed-in iPhone verify aha, ETV Win, Sun NXT and ZEE5 catalog search, localization, signed-in regional playback, original episode controls, filters, mini-player and VoiceOver. Earlier provider device checks, WebKit timing and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-156 — Streaming panel ownership and page health (2026-12-19)

Continue search/navigation review with aha, ETV Win, Sun NXT and ZEE5. Inspect catalog search handoff, explicit labels and launcher eligibility, episodic shortcuts, modality and read-only page diagnostics; reproduce defects before changing shared bridges. On signed-in iPhone verify Hulu, HBO Max/Max redirects, Paramount+ and Peacock catalog/search, panel recycling, page health in isolated WebKit, account, filtering, mini-player and VoiceOver. Prior provider and native invocation timing checks, CarPlay entitlement approval, signing, installation and vehicle verification remain pending (modules/CARPLAY.md).

## QF-155 — Streaming search launchers and shortcut media ownership (2026-12-19)

Continue the search/navigation rotation with Hulu, HBO Max/Max, Paramount+ and Peacock, focusing on catalog handoff, player and episode panel shortcuts, authentication/modal boundaries, and retained controls. Reproduce defects before changing shared bridges and preserve site-owned media and restrictions. On a signed-in iPhone verify Netflix, Prime Video and Disney+ catalog search, draft/overlay behavior, episode controls, actual playback, filtering, account flows, mini-player and VoiceOver. Prior social/music/streaming device checks, WebKit invocation ordering and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-154 — Music search scope and dock visibility (2026-12-19)

Continue cross-provider search/navigation with Netflix, Prime Video and Disney+. Review catalog search, delayed launchers, navigation recovery, restricted pages and playback-control ownership with focused fixtures; avoid guessing site routes or interfering with DRM. On a signed-in iPhone verify Spotify, Pandora and Amazon Music catalog versus local library search, native dock, original queue/collection controls, sign-in, filters, mini-player, background audio and VoiceOver. Earlier social and streaming checks, WebKit invocation ordering and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-153 — Social provider search scope and shortcut ownership (2026-12-19)

Continue the provider search/navigation review with Spotify, Pandora and Amazon Music. Reproduce any search scope, delayed launcher, route change or shortcut/control ownership defect before extending shared bridges; preserve provider queues, existing account sessions and native player state. On signed-in iPhone verify X, Threads, Reddit, TikTok and LinkedIn search, comments/messages, drafts, Back/Close, navigation shortcuts, filtering, media and VoiceOver. Earlier provider playback checks, native WebKit invocation ordering and CarPlay entitlement approval, signing, installation and vehicle validation remain pending (modules/CARPLAY.md).

## QF-152 — Search and shortcut ownership (2026-12-19)

Continue the cross-provider search/navigation pass with X, Threads, Reddit, TikTok and LinkedIn: review explicit handoff to provider search, post/composer boundaries, route changes, and delayed selection callbacks. Reproduce any defect before extending the shared bridge; do not promote unverified provider routes. On signed-in iPhone verify YouTube/YouTube Music and Facebook/Instagram search, cancellation, Back/Close, provider field visibility, dialogs, drafts, and VoiceOver. Native WebKit invocation order, earlier provider playback and CarPlay entitlement/signing/vehicle checks remain pending.

## QF-151 — Twitch live, VOD and clip playback ownership (2026-12-19)

Start the next cross-provider pass with native search handoff and navigation recovery: review shared WebsiteSearch, SiteShortcut and WebModel callback ownership for provider changes, Back/Close and cancellation, and add focused regressions only for reproduced defects. Prioritize YouTube/YouTube Music and Facebook/Instagram before rotating through the remaining registry. On a signed-in iPhone verify Twitch live channel/VOD/clip switching, continuous background audio and chat, browse return, history, PiP/mini-player and VoiceOver. Keep all prior provider checks and CarPlay entitlement approval, signing, installation and vehicle validation pending (modules/CARPLAY.md).

## QF-150 — Apple TV, ZEE5 and Crunchyroll playback ownership (2026-12-19)

Review Twitch live channel, VOD and clips ownership (including return to browsing, retained previews and background audio). Preserve continuous playback when only guide/chat overlays or tracking change; use existing recognized route identities rather than guessing. Then revisit cross-provider navigation, search and recovery gaps against the provider matrix and previous reports. On a signed-in iPhone verify Apple TV, ZEE5 and Crunchyroll title/episode changes, catalog return, actual provider playback/controls, mini-player recovery, history and VoiceOver. Keep prior device checks and CarPlay approval/signing/installation/vehicle validation pending (modules/CARPLAY.md).

## QF-149 — Regional on-demand playback ownership (2026-12-19)

Review ZEE5, Apple TV and Crunchyroll playback ownership during title/episode changes, catalog return, retained previews and mini-player recovery. On a signed-in iPhone verify aha, ETV Win and Sun NXT playback, provider controls, history, region-dependent sign-in/search and VoiceOver. CarPlay is reported not appearing on the vehicle: default signing still lacks a CarPlay entitlement; Apple approval for the app ID and matching provisioning profile, installed signed build and vehicle checks are pending. Do not enable an unapproved entitlement; see modules/CARPLAY.md. Keep earlier device gaps pending.

## QF-148 — Live guide and on-demand playback ownership (2026-12-19)

Review aha, ETV Win and Sun NXT playback ownership and history across recognized title and episode transitions, retained players, provider controls and mini-player recovery. On a signed-in iPhone verify Tubi and Pluto TV continuous live playback through guide navigation, channel/title switching (including reused media elements), history accuracy, actual provider controls, mini-player and VoiceOver. Keep all earlier provider and CarPlay entitlement/Siri/vehicle checks pending.

## QF-147 — Streaming preview and pin recovery (2026-12-19)

Review Tubi and Pluto TV playback state and history across live-channel and on-demand transitions, retained previews and guide overlays; preserve legitimate continuous live playback and actual provider controls. On a signed-in iPhone verify Hulu, HBO Max, Paramount+ and Peacock episode transitions, subtitle panels, mini-player recovery, history accuracy and VoiceOver. Keep prior provider and CarPlay entitlement/Siri/vehicle checks pending.

## QF-146 — Streaming episode playback ownership (2026-12-19)

Review Hulu, HBO Max, Paramount+ and Peacock playback ownership during episode changes, subtitle panels, retained previews and native mini-player recovery. On a signed-in iPhone verify Netflix, Prime Video and Disney+ rapid Back, episode changes, preview transitions, history metadata, DRM/provider restrictions and VoiceOver. Keep all prior provider and CarPlay entitlement/Siri/vehicle checks pending.

## QF-145 — YouTube and Music retained-player ownership (2026-12-19)

Revisit Netflix, Prime Video and Disney+ playback status across retained previews, episode changes and back navigation; prioritize confirmed history/ownership defects without changing DRM or ad handling. On a signed-in iPhone verify YouTube/Music rapid Back, track transitions, audio-only mode, native dock seek, pinned mini-player recovery, actual playback history and VoiceOver. Keep prior provider and CarPlay entitlement/Siri/vehicle checks pending.

## QF-144 — Facebook Reels transition ownership (2026-12-19)

Review YouTube and YouTube Music watch/track metadata and playback ownership across same-document watch URLs, player recycling, queue transitions and rapid Back. Preserve uninterrupted audio and mini-player behavior. On a signed-in iPhone verify Facebook inline video, Reels swipes, Retry, comments, feed return, history accuracy and VoiceOver. Keep earlier provider and CarPlay entitlement/Siri/vehicle checks pending.

## QF-143 — Social post playback ownership (2026-12-19)

Review Facebook Reels and inline video status during feed-to-Reels navigation, pager replacement and return to Home; then revisit YouTube/YouTube Music playback metadata and route changes. On a signed-in iPhone verify X, Threads and LinkedIn post navigation, visible dialogs, feed return, history accuracy, actual playback and VoiceOver. Keep earlier provider and CarPlay entitlement/Siri/vehicle checks pending.

## QF-142 — Feed playback status ownership (2026-12-19)

Review X, Threads and LinkedIn inline video status across post navigation, dialogs and retained players, including stale page metadata after same-document routing. On a signed-in iPhone verify Instagram, TikTok and Reddit feed scrolling, rapid video replacement, playback history and VoiceOver. Keep earlier provider and CarPlay signing/Siri/vehicle checks pending.

## QF-141 — Music dock and background audio ownership (2026-12-19)

Review Instagram, TikTok and Reddit playback status ownership when feed videos are retained, recycled or replaced during scrolling. On a signed-in iPhone verify Spotify, Pandora and Amazon Music track transitions, queue controls, background audio and VoiceOver. Keep earlier provider checks and CarPlay signing/Siri/vehicle validation pending.

## QF-140 — Retained players and PiP recovery (2026-12-18)

Review Spotify, Pandora and Amazon Music background playback snapshots and music dock ownership when the provider reuses its audio element or switches tracks. On a signed-in iPhone, verify Twitch and Crunchyroll retained-player selection, Twitch PiP reopen/close and foreground recovery, and VoiceOver. Keep earlier provider and CarPlay signing/Siri/vehicle checks open.

## QF-139 — Mini-player ownership during media reloads (2026-12-18)

Review Twitch and Crunchyroll mini-player and Picture in Picture recovery when the page retains multiple video elements. On a signed-in iPhone verify ZEE5 and Apple TV reloads, safe expansion, resumed playback and VoiceOver. Keep CarPlay device/entitlement/Siri checks and earlier provider checks pending; do not launch provider catalogs without verified eligibility.

## QF-CARPLAY-003 — Imported audio voice actions (2026-12-18)

Verify action discovery in Shortcuts and Siri on an approved signed CarPlay audio build: title prompt, unique/ambiguous/missing matches, pause/resume/next/previous, disconnected/reconnected scenes, App Lock, blocking Focus, video-only mode and phone-owned or website playback. Do not claim provider voice search. Until builds and vehicle access are permitted, continue ZEE5/Apple TV mini-player review (QF-138). Saved website items, provider catalog and native media-domain Siri intents remain pending.

## QF-CARPLAY-002 — Eligible video routing (2026-12-18)

Validate the video route picker, routed-video row, vehicle-controlled audio fallback and signing modes once an approved Apple profile and iPhone/head unit are available. Continue the independent provider rotation (ZEE5 and Apple TV) until then. Siri media intents and saved-media/catalog browsing remain pending.

## QF-CARPLAY-001 — CarPlay audio (2026-12-18)

Continue the existing provider rotation (ZEE5 and Apple TV mini-player controls during media reloads). For CarPlay, when Apple approves the audio entitlement and builds are allowed, follow [CARPLAY](modules/CARPLAY.md) to verify signed launch, search, controls, scene lifetime and phone behavior. Defer parked video and provider catalog launch until capability and account constraints can be verified.

## QF-138 — Media reloads (2026-12-18)

Review ZEE5 and Apple TV mini-player controls during media reloads. On iPhone check Aha, ETV Win and Sun NXT during language and episode changes, including website search and VoiceOver. Keep earlier device checks open.

## QF-137 — Live guide search (2026-12-18)

Review Aha, ETV Win and Sun NXT search and playback when switching languages or episodes. On iPhone verify Tubi and Pluto TV guide filters, keyboard and VoiceOver focus, and playback continuity during catalog search. Keep earlier device checks open.

## QF-136 — Catalog search and subtitle tabs (2026-12-18)

Review Tubi and Pluto TV guide and channel search during live playback. On iPhone check Hulu, HBO Max, Paramount+ and Peacock catalog search with subtitle panels open, language switching, keyboard dismissal and VoiceOver. Retain earlier device checks.

## QF-135 — Shortcut navigation (2026-12-18)

Review Hulu, HBO Max, Paramount+ and Peacock for search and subtitle controls during playback transitions. On iPhone check Netflix, Prime Video and Disney+ after Back and episode changes, including VoiceOver focus and reopening the shortcuts menu. Retain the earlier device checks below.

## YouTube card polish (2026-12-18)

On iPhone, verify inline preview corners and the seam below playback on the current YouTube feed. Check captions, menu taps, scroll transitions, landscape, fullscreen exit and Music player clearance. Inspect the DOM if the live preview is outside the card.

## YouTube and Music graphite surfaces (2026-12-18)

Check YouTube and Music on iPhone in both orientations. Inspect currentSrc, naturalWidth and computed visibility for the blank thumbnail if reproducible. Check loaded and empty Shorts, search, playlist menus, queue, progress, rotation and fullscreen exit.

## QF-134 — Search cancellation and music controls (2026-12-18)

Review Netflix, Prime Video and Disney+ after Back navigation and episode changes. On iPhone verify YouTube search dismissal, YouTube Music rapid track changes, seeking and VoiceOver. Keep the Reels and Home checks below open.

## QF-FB-REELS-003 — Verify full-screen Reels on a signed-in iPhone (2026-12-18)

Build and run the new Swift test `backFromReelsSkipsPerReelHistoryToTheScreenBeforeReels`. Then, on a signed-in iPhone or simulator, check:
- one reel per screen after slow, fast and repeated swipes, with no visible neighbour
- Facebook's title bar is gone and only the Back button shows
- whether a single tap pauses Facebook's own player
- caption spacing above the home indicator
- comments and share keep the reel and its position
- Back from the Reels tab, Home, Groups, Search, a profile and a shared link
- system fullscreen, PiP, rotation and background return

If Facebook's markup differs from the fixtures, adjust the pager or title-bar detection with a probe.

## QF-HOME-202 — Home verification and remaining customization (2026-12-18)

Check Home on the iPhone 17e simulator and in landscape. With a video and then music minimized, confirm the last row clears the mini-player. Test drag reordering of Favorites by touch and Reduce Transparency. If licensed provider logos are supplied, add them as `ProviderLogo-<id>` image sets. Then decide on Home section reordering and an Explore tab, and add each only with real functionality.
## QF-133 — Conversation search and Messages shortcuts (2026-12-18)

Review YouTube and YouTube Music search cancellation and player controls after Back and track changes. On iPhone check X, Threads and LinkedIn with localized conversation search, recipient selection, Messages panels, keyboard focus and VoiceOver. Retain earlier device checks.

## QF-132 — Post and comment search (2026-12-18)

Review X, Threads and LinkedIn search and navigation during post and message transitions. On iPhone check Instagram, TikTok and Reddit with comments open, localized labels, VoiceOver and video playback across posts. Retain earlier device checks.

## QF-131 — Music dock track changes (2026-12-18)

Review Instagram, TikTok and Reddit search and playback when switching posts. On iPhone verify Spotify, Pandora, Amazon Music and YouTube Music during track changes with search open, compact layouts, VoiceOver and signed-in queues. Retain earlier device checks.

## QF-130 — Drafts in reused search fields (2026-12-18)

Review Spotify, Pandora and Amazon Music search and transport controls during track changes. On iPhone verify Twitch chat and Crunchyroll comments during search, stream or episode changes and VoiceOver focus. Retain earlier device checks.

## QF-129 — Mini-player handoff (2026-12-18)

Review Twitch and Crunchyroll search and player controls when switching streams or episodes. On iPhone check ZEE5 and Apple TV search, subtitle selection, VoiceOver and mini-player recovery after fullscreen or Picture in Picture on another video. Retain earlier device checks.

## QF-128 — Episode and subtitle panels (2026-12-18)

Review ZEE5 and Apple TV search, subtitles and mini-player transitions. On iPhone check Aha, ETV Win and Sun NXT during episode changes, including website search, language selection and VoiceOver. Retain earlier device checks.

## QF-127 — Live TV guide shortcuts (2026-12-18)

Review Aha, ETV Win and Sun NXT search and player controls during episode transitions. On iPhone open a Tubi or Pluto TV guide, change channels, then retry the shortcut. Verify the guide stays open, playback continues and VoiceOver focus returns. Retain earlier device checks.

## QF-126 — Streaming shortcuts and Facebook Create (2026-12-18)

Review Tubi and Pluto TV live guide and channel shortcuts during player changes. On iPhone verify Twitch draft retention and Crunchyroll episode navigation with subtitles. The Facebook composer checks below now have fixture coverage. Verify the real photo picker and dismissal without posting.

## QF-FB-APP-019 — Facebook Profile and Settings

First, on a signed-in iPhone, compare QF-FB-APP-018 with the tri-screen reference. Check header opacity over bright posts, the Groups chips (including whether /groups/joins and /groups/discover exist on m.facebook.com), dark cards with Facebook Dark mode on and off, bar height on compact and large iPhones, landscape and accessibility sizes. Then Phase 19: audit the remaining Facebook destinations: the signed-in Profile (including the redirect from `/profile.php`), Memories and Settings & Privacy. Keep their shortcuts separate from profile tabs, photo and post links, and individual settings panels. Protect drafts in profile composers and bios, and check Back to the profile root. Add jsdom regressions without building natively. On iPhone verify Pages and Events: Follow, Like, RSVP (Going/Interested), Add to calendar (QuietFeed's navigation guard allows only https links, so check whether Facebook uses webcal or .ics), event discussion drafts, the header title on individual pages and events, and Back to the list position. On iPhone check whether the live feed exposes semantic post cards, Stories and reaction buttons. Check spacing, long presses, selected reactions and media visibility. When builds resume, compare the Facebook bars over bright posts and portrait Reel framing on iPhone 17 with the December 18 screenshots. Check compact header width, caption contrast, comments and rotation. On iPhone verify More search for collections, Menu and Customize Tabs, plus Back from Saved collections. On iPhone verify Watch and Reel fullscreen entry, rotation, playback position, safe areas and controls after exit. On iPhone verify Marketplace search, filters, seller drafts, listing cards and Back to results. On iPhone verify the Groups badge and Back from individual posts. On iPhone verify Friends badges and Back from a profile to the request list. On iPhone check Messages from a conversation and verify unsent text survives a tab tap after dismissing the keyboard. On iPhone open a notification and check Back, list position and unread counts. On a signed-in iPhone verify unread counts while typing, dismissing a dialog and switching tabs. On iPhone check opening and cancelling the photo picker, then reopening without publishing. On iOS verify search keyboard presentation, suggestions, Back, dismissal and query retention. On iOS verify tab reselect from Marketplace listings, group posts, shared links and the feed root. Check Watch and Reels selection. When builds resume, run the Facebook pinning tests and check More search, long press, VoiceOver actions, replacement, reordering and persistence at narrow widths. When native testing resumes, verify a blurred comment survives tapping Friends, Search, Create and an unpinned destination. Close the draft and retry. Check the real photo picker without submitting. Check compact header sizing, Create and Photo without submitting, Discover, More search including pinned tabs, VoiceOver, feed contrast in both site themes and returning from Reel comments. Retain these outstanding device checks.

1. **Device and layout checks:** on a signed-in iPhone, check the Facebook header, labelled Feed/Video/Friends/Alerts/More bar, Friends/Groups segment, More sheet, Dark mode note and Reels controls. Confirm seek/skip/mute act on only the visible Reel. Also check landscape, an iPad, and Dynamic Type at accessibility sizes.
2. **Refresh band:** find the DOM node behind Facebook's stuck refresh band on Groups and Profile. Hide it only if it can be identified without guessing at Facebook's class names.
3. **Gap above Menu:** close the empty gap above Facebook's Menu page.
4. **Translated labels:** verify the new translated badge and video patterns on real pages and collect remaining label variants.

Record results in TEST_STATUS and PROVIDER_FEATURE_PARITY.

## QF-125 — Music navigation during edits (2026-12-17)

Review Twitch and Crunchyroll player shortcuts during chat, profile and episode selection. On device check Spotify, Amazon Music and Pandora with an open playlist editor and account sheet, then dismiss and retry the available destinations. Keep the Facebook accessibility and device checks above open.

## QF-124 — Single-line message drafts (2026-12-17)

Review Spotify and Amazon Music search and queue controls around account dialogs and playlist editors. On device verify PageDraft.js packaging, X, Threads and LinkedIn inline drafts, keyboard focus and VoiceOver. Retain earlier checks below.

## QF-123 — Reddit and Threads dialog transitions (2026-12-17)

Review LinkedIn and X search and shortcuts around message drafts, account sheets and search suggestions. On iPhone check Reddit and Threads with sign-in and comment sheets, then dismiss and retry the menu and search. Keep the device checklist below.

## QF-122 — App prompt dismissal (2026-12-17)

Review Reddit and Threads website navigation and search when sign-in or comment sheets are open. On iPhone check Instagram, TikTok and Facebook app prompts, sign-in transitions and comment drafts with Stay in QuietFeed enabled. Retain the device checks below.

## QF-121 — Facebook Reels Like confirmation (2026-12-17)

Review Instagram and TikTok app prompts around comments and sign-in. On a signed-in iPhone, verify one Like after rapid double taps on a test Reel, no toggle on an already liked Reel and no stale confirmation after swiping. Keep YouTube exit and PiP checks below open.

## QF-120 — YouTube fullscreen exit (2026-12-17)

Retest a YouTube watch page on iPhone. Record playback time and vertical offset before fullscreen, exit once and compare position, scroll and bars. Check rotation and PiP separately. The reported repeated Close taps and playback restart still need native diagnosis. Continue the pinned-player and signed-in Reels checks below.

## Device: Picture in Picture on leaving (2026-12-15)

On a physical iPhone, play a YouTube video and press Home: it should continue in a PiP window, and reopening QuietFeed should put it back inline and playing. Also check: a paused video starts no PiP; pulling Control Center over a playing video (it may flash PiP); Twitch and a streaming provider; music apps (no PiP, audio continues). Record the results in TEST_STATUS.md.

## Facebook Reels follow-up and the device checklist (2026-12-14)

⌘B and ⌘U are green after QF-118 (301 of 302 Swift tests passed, 1 skipped; 581 of 581 JS; see TEST_STATUS). Reels was checked on the simulator: full height, tap-to-show header, swipes, comments layer and Back all work. 1) On a signed-in physical iPhone, run the QF-FB-REELS-001 checklist below: rotation, background and return, offline and slow-network notices, double-tap Like, sound carry-over, and provider actions. Then run the QF-107 to QF-116 checklist. Record results in TEST_STATUS.md and PROVIDER_FEATURE_PARITY.md.

## QF-118 — One closed-dialog rule (2026-12-14)

1) Run ⌘B and ⌘U again: QF-118 changed WebModel.swift (one new static, three prefixed script loads, two interpolations). 2) On a signed-in iPhone, work through the device checklist (QF-107 to QF-116), and record results in TEST_STATUS.md and PROVIDER_FEATURE_PARITY.md. Fix any failure before new work.

## QF-118 — Single source for the closed-dialog rule (2026-12-14)

⌘U passed on the iOS 27.2 simulator (281 of 281; see TEST_STATUS), so the Swift from QF-109 to QF-117 compiles. Move `shownModal()` into a bundled `ClosedDialog.js`. Load it ahead of SiteShortcut, PlayerAction and MiniVideoStatus, and in the two WebModel.swift scripts. Behaviour must not change: the contract tests and the 580-test JS suite are the guard. Then build again. Still open: the device checklist (QF-107 to QF-116) on a signed-in iPhone.

## QF-117 — Closed-dialog contract (2026-12-14)

1) In Xcode, run ⌘B and ⌘U on a simulator. CI's green iOS job does not count, because it skips Swift on hosted runners (see TEST_STATUS). Setting QUIETFEED_MACOS_RUNNER to a Mac with Xcode 27.2 would make every push compile. The Swift-embedded mini-player and Picture in Picture scripts changed in QF-109 and QF-111 to QF-113 and have not been compiled. 2) On a signed-in iPhone, work through the device checklist (QF-107 to QF-116). Record results in TEST_STATUS.md and PROVIDER_FEATURE_PARITY.md, and fix any failure first. 3) Only after a green build: move `shownModal()` into a bundled `ClosedDialog.js`, prepend it where the five copies live, and keep the contract tests green.

## QF-116 — Reels sheets that close without leaving (2026-12-14)

Stop adding fixture-only fixes until native validation catches up. 1) Build in Xcode and run ⌘U; the Swift-embedded mini-player and Picture in Picture scripts changed in QF-109 and QF-111 to QF-113. 2) Work through the device checklist (QF-107 to QF-116) on a signed-in iPhone, and record results in TEST_STATUS.md and PROVIDER_FEATURE_PARITY.md. 3) Then consolidate the closed-dialog rule into one source: a bundled `ClosedDialog.js` that is prepended to SiteShortcut, PlayerAction, MiniVideoStatus, WebsiteSearch, PageCheck and FacebookReels, and that is also used to build the two WebModel.swift literals. Behaviour must not change, and the existing suite is the guard.

## QF-115 — Search after sheets close (2026-12-14)

Build in Xcode and run ⌘U first; the Swift-embedded mini-player and Picture in Picture scripts changed in QF-109 and QF-111 to QF-113. Then review Facebook, Instagram and TikTok for search, Page Check, shortcuts and the mini-player after comment and share sheets close but stay mounted (hidden, offscreen, faded or visibility), including Facebook Reels comment recovery. On a signed-in iPhone, close the YouTube comments and description sheets, the Twitch chat sheet and the Reddit comment sheet. Run a QuietFeed search and confirm that it uses the header field. Keep the earlier device checklist and native checks open.

## QF-114 — Music controls after closing panels (2026-12-14)

Build in Xcode and run ⌘U first; the Swift-embedded mini-player and Picture in Picture scripts changed in QF-109 and QF-111 to QF-113. Then review YouTube, Twitch and Reddit for search, shortcuts, the mini-player and Picture in Picture after comment, description and chat sheets close but stay in the page (hidden, offscreen, faded or visibility). On a signed-in iPhone, open and close the queue, lyrics and device panels on Spotify, YouTube Music, Pandora and Amazon Music. Confirm that the music dock shows the current track, and that its controls act on the live player. Keep the earlier device checklist and native checks open.

## QF-113 — Panels closed with visibility (2026-12-14)

Build in Xcode and run ⌘U first; setMiniPlayerMode and startPictureInPicture changed in QF-111 to QF-113. Then review Spotify, Pandora, Amazon Music and YouTube Music for music dock commands, the mini-player and background playback after queue, lyrics and device panels close but stay in the page. On a signed-in iPhone, minimize Apple TV, Tubi, Pluto TV and Crunchyroll after closing an episode panel. Confirm that mini mode stays up, and that reopening the panel hands control back. Keep the earlier device checklist and native checks open.

## QF-112 — Faded sheets after closing (2026-12-14)

Build in Xcode and run ⌘U first, because setMiniPlayerMode and startPictureInPicture changed in QF-111 and QF-112. Then review Apple TV, Tubi, Pluto TV and Crunchyroll for playback shortcuts, the mini-player and Picture in Picture after episode, language and profile panels close, including panels that are hidden, slid offscreen or faded out. On a signed-in iPhone, open and close the aha, ETV Win, Sun NXT and ZEE5 audio-language sheets during playback. Confirm that shortcuts, the mini-player and Picture in Picture return. Keep the earlier device checklist and native checks open.

## QF-111 — Offscreen drawers after closing (2026-12-14)

Review aha, ETV Win, Sun NXT and ZEE5 for playback shortcuts, the mini-player and Picture in Picture after language, episode and profile panels close, including panels that slide offscreen or stay hidden. Build in Xcode first, because setMiniPlayerMode and startPictureInPicture changed. On a signed-in iPhone, open and close the Hulu, HBO Max, Paramount+ and Peacock episode and audio drawers during playback. Confirm that shortcuts, the mini-player and Picture in Picture return, and that a half-open drawer still blocks them. Keep the earlier device checklist and native checks open.

## QF-110 — Streaming panels after closing (2026-12-14)

Review Hulu, HBO Max, Paramount+ and Peacock for playback shortcuts, the mini-player and Picture in Picture after episode, audio and profile panels close but stay in the page. On a signed-in iPhone, open and close the Netflix, Prime Video and Disney+ episode panels during playback. Confirm that Next Episode, Skip Intro and Audio & Subtitles return, and that the mini-player and Picture in Picture keep the main video. Keep the QF-107 to QF-109 device checklist and prior native checks open.

## QF-109 — Social drafts and dialog return (2026-12-14)

Review Netflix, Prime Video and Disney+ for player shortcuts, the mini-player and Picture in Picture after profile pickers and episode dialogs close but stay hidden in the page. On a signed-in iPhone, type an unsent X, Threads and LinkedIn post, reply and message. Confirm that shortcuts hide and that a search keeps the draft. After closing a media viewer, confirm the mini-player, Picture in Picture and shortcuts recover. The device checklist covers QF-107 to QF-109; keep prior native checks open.

## QF-108 — Facebook Reels gestures and comments (2026-12-14)

Review X, Threads and LinkedIn for draft preservation, feed navigation and media after returning from dialogs. On a signed-in iPhone, check Facebook Reels snapping, swipe then tap, double tap, comments, rotation and video recycling. Verify Instagram and TikTok comment scrolling after app prompts. Keep prior native checks open.

## QF-107 — Search and navigation recovery (2026-12-14)

Review Facebook, Instagram and TikTok for scrolling, comment sheets and playback after returning to a short video. Keep signed-in Facebook Reels snap checks open. On device, verify YouTube and YouTube Music keyboard dismissal, Back and page restoration, YouTube playback speed and Reddit drawer recovery.

## QF-106 — Chat and playback transitions (2026-12-14)

Review YouTube and Reddit for search focus, back navigation and media controls after route changes. On device, check Twitch chat and background transitions and Crunchyroll episode controls across provider breaks. Signed-in Facebook Reels snap validation below remains pending.

## QF-FB-REELS-002 — verify one-Reel snapping on device (2026-12-14)

Rebuild and open signed-in Facebook Reels. Swipe slowly and quickly in both directions and confirm the view always settles on exactly one Reel with no black gap or adjacent Reel visible. Repeat after rotation, comments, loading more Reels and returning from background. Confirm aspect ratio, controls, sound choice and one-active-video behavior remain intact.

## QF-105 — Music dock controls (2026-12-14)

Review Twitch and Crunchyroll for live versus episode navigation, search and playback transitions. On device, check Pandora skip limits, Amazon Music and Spotify track changes and YouTube Music queue changes, including sign-in recovery. Keep prior device checks open.

## QF-104 — Mini-player transitions (2026-12-14)

Review Pandora, Amazon Music and Spotify for stale dock controls and track changes. On device, verify Apple TV, Tubi and Pluto TV on eligible titles during fullscreen, Picture in Picture, guide navigation and return from provider breaks. Signed-in Facebook Reels validation below remains pending.

## QF-FB-REELS-001 — Validate Facebook Reels on a signed-in iPhone (2026-12-14)

Open a reel from Facebook Home, from the Video tab and from a shared link (no history, so Back goes to the feed).

- **Swiping:** swipe up and down at speed. Confirm one reel plays at a time, an off-screen reel never plays, the switching delay is acceptable, and aspect ratios are kept.
- **Playback:** tap to pause and check it stays paused after swipes and sheets. Unmute and check the next reel keeps sound.
- **Comments:** open them, reply, close, and check the position and playback resume.
- **Double tap:** on an unliked reel the heart shows only after Facebook marks Like; on a liked reel nothing toggles.
- **Provider actions:** exercise reactions, share, copy link, follow, save, the creator profile, hashtags, the audio page, More, Hide, Report and Not interested. Record which Facebook's website offers.
- **Device conditions:** rotate the phone, background and return, and try airplane mode (offline notice) and a slow network (stalled notice and Retry).
- **Regression:** afterwards check Home, Watch, Marketplace, Notifications, Search and Settings, and login persistence after relaunch.
- **Recording:** record results per item in PROVIDER_FEATURE_PARITY.md (facebook) and TEST_STATUS.md before promoting anything to V.

## QF-103 — Website search labels (2026-12-14)

Review Apple TV, Tubi and Pluto TV for search, live navigation and mini-player transitions. On device, verify localized launchers, keyboard focus, sign-in, playback and VoiceOver on aha, ETV Win, Sun NXT and ZEE5. Keep previous native checks open.

## QF-102 — Referenced control labels (2026-12-14)

Review aha, ETV Win, Sun NXT and ZEE5 for search handoff, navigation and playback controls. On device, check signed-in library links, profile dialogs, subtitle menus and VoiceOver labels on Hulu, HBO Max, Paramount+ and Peacock. Prior native checks remain open.

## QF-101 — Streaming shortcut selection (2026-12-14)

Review Hulu, HBO Max, Paramount+ and Peacock for library actions, search and subtitle shortcuts. On device, check Netflix, Prime Video and Disney+ during autoplay, profile switching and player overlays. Verify shortcut recovery after dismissing a profile picker or selecting a new episode. Keep previous native checks open.

## QF-100 — Social search and draft protection (2026-12-14)

Review Netflix, Prime Video and Disney+ for player shortcut selection, episode changes and profile dialogs. On device, verify X, Threads and LinkedIn with a draft open, localized search, keyboard transitions, recipient pickers and normal navigation after dismissal. Preserve previous device and profiling checks.

## QF-099 — Social dialogs and navigation (2026-12-14)

Review X, Threads and LinkedIn for feed navigation, search, composer safety and shortcut selection. On device, verify Facebook and Instagram comments after a promotion, TikTok scrolling after dismissal and the Reddit drawer after a route change. Check that video continues through these transitions. Keep earlier device and analyzer checks pending.

## QF-098 — Video playback transitions (2026-12-14)

Review Facebook, TikTok and Reddit for playback transitions, dialogs and provider navigation during feed changes. On device, switch Instagram Reels quickly, minimize and restore YouTube during buffering, and move Twitch between the mini-player, PiP and the background. Confirm lock-screen state, player recovery and session continuity. Keep prior device and analyzer checks open.

## QF-097 — Music dock command stability (2026-12-14)

Review Twitch, YouTube and Instagram for stale video selection during minimize, restore and background transitions. On device, switch tracks and accounts with the music dock open on Spotify, Amazon Music, Pandora and YouTube Music. Confirm interrupted commands do not affect the new player and fresh controls recover after a refresh. Native profiling and analyzer checks remain pending.

## QF-096 — Phase 11 provider privacy (2026-12-14)

Next review Spotify, Amazon Music and Pandora for session changes during playback controls and stale commands. When device testing resumes, verify ordinary signed-in search and shortcut availability, including sites that preload hidden sign-in fields. Check account transitions on Netflix, YouTube and Instagram without recording account details. Keep the analyzer and profiling checks below pending.

## QF-095 — Phase 10 performance and battery (2026-12-14)

When native testing resumes, profile 996544a and QF-095 on the same device using the flow in PERFORMANCE.md. Compare idle and scrolling traces, memory after session churn, background playback and responsiveness after navigation. Check iPad resizing and the pending simulator validations below.

## QF-094 — Phase 9 adaptive layout (2026-12-14)

When builds resume, run MediaPlaybackEngineTests and the pending checks below. Rotate an iPhone in both playback modes and resize an iPad through narrow Split View and wide windows. Check all four drag corners, seek during resize, expand and close, and confirm playback continuity. With accessibility text and the keyboard visible, verify provider search scrolling, dismissal and recent search deletion. Resize Home search with an active scope and verify selection and results persist.

## QF-092/093 validation — build and test the maintainability pass and save logging

On an iPhone simulator (the physical iPhone hits the free-profile app limit): Product › Test. Expect the same Swift test count as before the split; any failure loading a page script shows as an `assertionFailure` naming `Scripts/<Name>.js`. Then a quick simulator smoke check: open YouTube, Instagram and Reddit, use Search and the mini-player, confirm the provider headers and app-prompt hiding still work.

## QF-091 — Phase 8 platform health (2026-12-13)

When builds resume, run PlatformHealthReportTests. On an iPhone check the Platform Health menu, VoiceOver, large text, playback errors and the streaming Page Shortcuts long press. Test a login page, offline mode, provider navigation, profile changes and dismissal during a check. Verify that copied and shared summaries contain no check results. Validate actual playback and search separately before promoting any provider matrix status.

## QF-090 — Phase 7 provider filters (2026-12-13)

When builds resume, run NavigationGuardTests and expansionPlatformsAreRegisteredOnceOverHTTPS. Check banner and recommendation switches on signed-in devices for all 11 expansion services. Verify library, search, profile switching, VoiceOver, live channels and subscription pages. Capture provider-specific misses before expanding the label list.

## QF-089 — Phase 6 system playback (2026-12-13)

When native testing resumes, run MediaPlaybackEngineTests and PlatformCapabilitiesTests. Verify YouTube Music audio-only and video modes, provider denial and inline return. Check Twitch live, VOD, pause, backgrounding, interruption recovery and media changes after PiP closes. Record actual iPhone results separately from fixture coverage.

## QF-088 — Phase 5 streaming mini-player (2026-12-13)

When native validation resumes, run MediaPlaybackEngineTests and check streaming playback on a signed-in iPhone. Exercise Twitch live, Tubi, Pluto TV and a subscription service. Test failed minimization, landscape, VoiceOver, background return, player replacement, close and expand. Confirm provider restrictions leave the original page usable. Record results per service.

## QF-087 — Phase 4 music controls (2026-12-13)

When builds resume, run MediaPlaybackEngineTests. On signed-in devices check Pandora radio with a disabled skip, Amazon Music queue and playlist navigation, missing artwork, player replacement, station changes and background return. Confirm switching accounts clears the compact player. Retest Spotify and YouTube Music on narrow screens.

## QF-086 — Phase 3 streaming and social controls (2026-12-13)

Check Page Shortcuts and search on signed-in iPhones. Start with Prime Video, Netflix, Disney+, Instagram, Facebook and Reddit. Verify search field focus, playback overlays, sign-in redirects, different profile sessions, VoiceOver and landscape. Confirm a replaced player action cannot run from an old menu. Record representative device evidence before marking any provider verified.

## QF-085 — Phase 2 playback and search (2026-12-13)

When builds resume, run MediaPlaybackEngineTests and the suites in PlaybackReliabilityTests, SearchTests, PlatformBehaviorTests, AccountPrivacyTests and LibraryTests (formerly ReliabilityAndPrivacyTests). On signed-in iPhones check YouTube suggestions, speed, queue edits and fullscreen rotation. Check track changes during dragging, missing artwork, background return and disabled controls in both music players. Verify YouTube Music lyrics and website queue access, Spotify search and playlists, and small-screen layouts.

When native builds resume, run MediaIdentityTests, WatchLaterLinkTests, SavedLibraryTests, AccountSelectionTests and PlayerSessionRecoveryTests. Exercise Share while QuietFeed is active and suspended. Verify save, delete, reshare, old HBO Max links, redirects, conflicting keys and membership preservation on an upgraded test store. Switch profiles while playing the same item at different positions. Verify Home, Library, widgets, Spotlight, shortcuts and exports update without crossing profiles. Test removal and failure recovery. Verify live link shapes for all 28 services before promoting support claims.

Validate QF-083 with Xcode and iOS Simulator SDK 27.2 or newer when builds resume. Run PlayerSessionRecoveryTests, LocalSearchTests, PlatformSearchHistoryTests, PlatformCapabilitiesTests and MediaPlaybackEngineTests. Verify Cancel during delayed search, offline shortcuts, account switching, failed-load Retry, large libraries, playlist pinning, VoiceOver and landscape. On a device, check Bluetooth disconnection during voice input, timer expiry, PiP denial, fullscreen transitions and returning from background. Verify signed-in provider destinations before promoting any experimental routes.
