# Platform Enhancement Backlog

Verified against the 11-platform registry in `QuietFeed/Filtering/rules.json` (version 14, 39 rules) and the shared browser/playback source on 2026-12-05. “Implemented” means source exists. Live sign-in, DRM playback, PiP, background audio, and provider UI compatibility remain UNVERIFIED until tested on a physical iPhone. QuietFeed stores references and page-exposed metadata only and does not bypass provider restrictions.

## Shared baseline

- All platforms use `PlayerSession`/`WebModel`, account-scoped persistent `WKWebsiteDataStore` instances, guarded HTTPS navigation (`NavigationGuard`, suffix host matching, main-frame-only bridge messages), bounded session reuse, typed routes, Watch Later validation, generic Open Graph and `navigator.mediaSession` metadata, and a crash-reload loop capped by `maxCrashReloads`.
- Platform start pages, search, and favorites use typed routes. `SearchPlatformIntent` is YouTube-only (`supportsSearch`); other platforms open their home page.
- Metadata is accepted only when its canonical URL matches the current validated media URL. Missing metadata stays partial.
- Video platforms (`WebModel.videoPlatformIDs`, nine services) get element fullscreen and `allowsPictureInPictureMediaPlayback`. Only YouTube has a QuietFeed PiP start path (`WebModel.startPictureInPicture` returns `false` for every other platform).
- Background audio is coded only for YouTube and YouTube Music (`playsInBackground`).
- Filter coverage is uneven: YouTube (5 switches), YouTube Music (4), Spotify (4), Instagram (6), and Prime Video (4) have provider-specific rules; Netflix has 2 chrome switches; HBO Max, Disney+, Hulu, Paramount+, and Peacock have one shared banner rule each.

## Corrections made in this audit

| Item | Earlier claim | Verified source | Status |
|---|---|---|---|
| Picture in Picture capability sheet | Marked PiP “Depends on the site” with “Starts when you leave QuietFeed during playback” for all nine video services | Only YouTube is marked available in `PlatformPlaybackCapabilities`; no code starts PiP on leaving the app | Fixed: sheet now derives PiP from the same table as the PiP control; regression test added |
| Scroll-chrome retry | Not previously recorded | `FilterEngine.js` `chromeScrolled` reruns `hideChrome()` on each scroll event past 30 px when no pinned bar matched (`chrome.hidden` stays false) | Candidate: measure before changing |
| Click-rule scan scope | Not previously recorded | `scheduleScan(null)` when any `click` rule exists made every hide/remove selector query the full document per mutation batch | Fixed 2026-12-05 (QF-013): only click and `:has()` text rules are document-wide |

- 2026-12-07 (QF-PLATFORM-SKIN-002): YouTube and YouTube Music moved to a visual-only skin. The provider's bottom navigation and YouTube Music search box are restored; QuietFeed's replacement navigation and native mini player are removed. See `modules/PLATFORM_SKIN.md`.
- 2026-12-07 (QF-OBSIDIAN-SKIN-003): QuietFeed's bottom navigation restored for both platforms; YouTube's own bar hidden; chips, cards, rows, and progress matched to captured markup.

## Per-platform audit

| Platform | Verified current implementation | Highest-value missing or unverified work | Priority / risk |
|---|---|---|---|
| YouTube | Mobile web URL; Google auth host; five switches (shorts, player clutter, ads, header, footer); throttled playback/progress metadata; Continue Watching; mini-player; PiP start control; Home/Search/Subscriptions start preference; bounded 500 ms ad check | Measure scroll and playback with filters on/off (device); decide on scroll-chrome retry only from measurements; validate title/channel/thumbnail extraction on feed, search, and watch routes; verify fullscreen and background behavior on device | **P0** performance and device acceptance. Source-level JSON hooks removed; live gain unmeasured. |
| YouTube Music | Web URL and Google auth; four switches; prompt dismissal; `mediaSession` metadata; next/play-pause selector fallback; background audio coded; session restoration; search route enabled | Simulator (2026-12-05): load, in-page search, deep-link search, mini-player title, next, and pause passed; no previous control in the mini-player; Premium card's "No thanks" was not dismissed (promo, not the open-app prompt). Still to verify on device: sign-in, audio continuity, Control Center ownership, background audio | **P1** audio compatibility and CPU during playback |
| Spotify | Web player/auth hosts; four switches; track-button selectors; generic metadata and history; session reuse. Simulator (2026-12-05): load and play without sign-in passed; audio-only minimize shows "Mini-player unavailable" (intended); Premium "Come back to Premium" card hidden after the text pattern accepted its "Spotify logo" prefix (QF-017, fixed 2026-12-05) | Click-rule full-document scan; global “dismiss”/“not now” click on any visible button (narrow to dialogs if it misfires); verify iPhone web playback for account tier, app-handoff prompts, background audio, external controls | **P1** provider compatibility and unintended clicks. Playback and subscription behavior are provider-controlled. |
| Instagram | Simulator (2026-12-05, logged out): the landing page loads with "Open Instagram" and "Log in or sign up"; the feed, Reels, Explore, and suggested-post rules are not reachable without signing in. Web/auth hosts; six distraction switches; Reels redirect and single-reel scroll lock; generic media metadata and recovery | Verify feed/search/messages keyboard and gesture compatibility; Reels/post canonicalization and video progress; refresh Suggested/Reels fixtures; confirm Facebook auth redirects stay scoped | **P1** navigation and filter safety. Broad text matching can regress on markup change. |
| Netflix | Website-first with official-app fallback; persistent session; two chrome switches; generic video recovery; PiP not claimed | Physical sign-in, DRM playback, and app-handoff matrix; supported canonical title URLs; provider-specific auth-required and error state | **P1** playback compatibility. DRM and WebKit support may require the official app. |
| Prime Video | Website-first fallback; regional Amazon auth hosts; four switches including “play here” and Skip Ad; generic playback recovery | Click-rule full-document scan; broad `button, [role=button], a` matching for “play here” and “continue”; verify regional redirects, DRM, fullscreen, and ad-state behavior | **P1** playback and selector safety |
| HBO Max | Simulator (2026-12-05, logged out): a "Legal Terms and Privacy" dialog requires "Agree" (expected; not auto-accepted). Website-first fallback; `hbomax.com`/`max.com`; one labeled-banner rule; generic playback and session support; PiP not claimed | Verify canonical domain and auth redirects, DRM playback, title URL validation, and error states; add only fixture-backed selectors; official-app fallback when WebKit refuses playback | **P2** compatibility. Filter depth is minimal by design. |
| Disney+ | Website-first fallback; Disney hosts; one labeled-banner rule; generic playback and session support | Verify sign-in redirects, profile selection, DRM playback, canonical media links, and unavailable-region handling | **P2** compatibility and regional behavior |
| Hulu | Website-first fallback; Hulu plus Disney auth hosts; one labeled-banner rule; generic playback and session support | Verify Disney-account authentication, plan-dependent web playback, DRM, canonical links, and app-handoff behavior | **P2** compatibility. Account migration and region restrictions are external. |
| Paramount+ | Website-first fallback; Paramount/CBS hosts; one labeled-banner rule; generic playback and session support | Verify CBS redirects, sign-in, live versus on-demand handling, DRM/fullscreen, canonical links, and live-stream progress exclusion | **P2** compatibility. Live streams must not receive fabricated duration or progress. |
| Peacock | Website-first fallback; Peacock/NBC/NBCU hosts; one labeled-banner rule; generic playback and session support | Verify NBC authentication redirects, DRM playback, entitlement errors, canonical links, and app fallback; provider-specific recovery text from observed failures | **P2** compatibility. Regional and subscription restrictions apply. |

## Cross-platform gaps (verified by search)

- **Native media controls:** no `MPNowPlayingInfoCenter` or `MPRemoteCommandCenter` usage exists in the app. Lock Screen and Control Center controls depend on WebKit publishing the page's media session, which is UNVERIFIED on device.
- **Platform-specific error recovery:** `webViewWebContentProcessDidTerminate` reloads up to a cap and shows one generic message. No auth-required, offline, unsupported-playback, or DRM classification exists.
- **Search shortcuts:** `SearchPlatformIntent` supports YouTube only. Other providers need stable, verified search URLs before adding shortcuts.
- **Accessibility:** `PlatformScreen.swift` declares only four explicit accessibility label or hint modifiers. A VoiceOver and Dynamic Type audit is pending.
- **Health diagnostics:** `PlaybackDiagnostics` records state transitions, but no sanitized per-provider health summary exists.

## Prioritized phases

Detailed phases are tracked in [ROADMAP](ROADMAP.md) (phases 14–21).

1. **YouTube performance:** measure scroll, playback, and repeated reopen on device before changing scroll, observer, or timer code. Candidate: scroll-chrome retry.
2. **Physical playback and PiP matrix:** YouTube first, then YouTube Music and one subscription provider. Record inline, fullscreen, mini, PiP, background, and interruption results without inference.
3. **Click-rule scoping (done 2026-12-05, QF-013):** click and `:has()` text rules stay document-wide; other hide/remove rules scan added subtrees. Device effect unmeasured.
4. **Provider recovery and health:** classify auth-required, offline, unsupported playback, DRM/app-handoff, and process termination from sanitized signals.
5. **Native media controls:** confirm WebKit's system Now Playing ownership on device before adding any explicit `MPRemoteCommandCenter` code.
6. **Metadata and library quality:** add provider adapters only for reliable page-exposed metadata; validate canonical identity.
7. **Filter release validation:** keep synthetic fixtures for every changed selector; treat unmatched selectors as inconclusive.
8. **Accessibility and release:** VoiceOver, Dynamic Type, PiP, and device system surfaces on physical hardware.
