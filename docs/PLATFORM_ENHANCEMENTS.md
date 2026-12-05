# Platform Enhancement Backlog

Verified against the 11-platform registry in `Filtering/rules.json` version 14 and the shared browser/playback architecture on 2026-12-04. “Implemented” means source exists; live authentication, DRM playback, PiP, background audio, and provider UI compatibility remain unverified until tested on a physical iPhone. QuietFeed stores references and page-exposed metadata only and does not bypass provider restrictions.

## Shared baseline

- All platforms use `PlayerSession`/`WebModel`, persistent account-specific `WKWebsiteDataStore` instances, guarded HTTPS navigation, bounded session reuse, typed platform routes, Watch Later validation, generic Open Graph/media-element metadata, and bounded recovery.
- Widgets, App Intents, Spotlight, Home search, and quick actions use the common registry and typed routes; only YouTube has a configurable Home/Search/Subscriptions start page.
- WebKit metadata is accepted only when its canonical URL matches the current validated media URL. Missing metadata remains partial rather than fabricated.
- System PiP is explicitly requested only for YouTube. Other video providers expose provider-controlled inline/fullscreen behavior but no QuietFeed PiP claim.
- Filter coverage is uneven: YouTube, YouTube Music, Instagram, Spotify, and Prime Video have provider-specific rules; the subscription-video services mostly have generic banner selectors.

## Per-platform audit

| Platform | Verified current implementation | Highest-value missing or unverified work | Priority / risk |
|---|---|---|---|
| YouTube | Mobile web URL; Google auth host; five filter switches; event-throttled playback/progress metadata; Continue Watching; mini-player; YouTube-only PiP request; Home/Search/Subscriptions start preference | Reproduce long-session scrolling/playback with filters on/off; physical PiP/fullscreen/background verification; validate title/thumbnail/channel extraction on feed, search, and watch routes; selector fixtures against current mobile markup | **P0** performance and device acceptance. Provider markup and WebKit media policy are external risks. |
| YouTube Music | Web URL and Google auth; four switches; prompt dismissal; page media events; next/previous/play-pause selector fallback; session restoration | Verify sign-in, search, audio continuity, Control Center ownership, background audio, and prompt selectors on device; add synthetic fixtures for navigation/player-bar revisions; improve artist/artwork extraction only from exposed metadata | **P1** audio compatibility. Avoid competing with the website's `MediaSession`. |
| Spotify | Web player/auth hosts; four switches; track-button selectors; generic metadata/history and session reuse | Verify whether iPhone web playback is offered for account tier; confirm route changes, app-handoff prompts, background audio, and external controls; remove or narrow selectors that no longer match; never claim ad skipping without live evidence | **P1** provider compatibility. Playback and subscription behavior are provider-controlled. |
| Instagram | Web/auth hosts; six distraction filters; Reels redirect/scroll lock; generic media metadata and recovery | Verify feed/search/messages keyboard and gesture compatibility; test Reels/post canonicalization and video progress; refresh Suggested/Reels fixtures; confirm Facebook auth redirects remain necessary and scoped | **P1** navigation/filter safety. Broad text/container matching can regress when markup changes. |
| Netflix | Website-first with official-app fallback; persistent session; two chrome filters; generic video/media recovery | Physical sign-in/DRM playback and app-handoff matrix; identify supported canonical title URLs; provider-specific error/auth-required state; do not expose PiP/mini controls until eligibility is observed | **P1** playback compatibility. DRM/WebKit support may require the official app. |
| Prime Video | Website-first fallback; regional Amazon auth hosts; four rules including “play here”; generic playback recovery | Verify regional redirects, web-player choice, DRM, full screen, and ad-state behavior; replace broad button text matching if it affects unrelated controls; add provider-specific failure guidance | **P1** playback and selector safety. Broad regional host allowance requires continued navigation tests. |
| HBO Max | Website-first fallback; `hbomax.com`/`max.com`; one conservative labeled-banner rule; generic playback/session support | Verify current canonical domain and auth redirects, DRM playback, title URL validation, and error states; add only fixture-backed selectors; show official-app fallback when WebKit refuses playback | **P2** compatibility. Current filter depth is minimal by design. |
| Disney+ | Website-first fallback; Disney hosts; one conservative labeled-banner rule; generic playback/session support | Verify sign-in redirects, profile selection, DRM playback, canonical media links, and unavailable-region handling; add provider-specific recovery only after reproduction | **P2** compatibility and regional behavior. |
| Hulu | Website-first fallback; Hulu plus Disney auth hosts; one conservative labeled-banner rule; generic playback/session support | Verify Disney-account authentication, plan-dependent web playback, DRM, canonical links, and app-handoff behavior; fixture-test any new selectors | **P2** compatibility. Account migration and region restrictions are external. |
| Paramount+ | Website-first fallback; Paramount/CBS hosts; one conservative labeled-banner rule; generic playback/session support | Verify CBS redirects, sign-in, live versus on-demand handling, DRM/fullscreen, canonical links, and live-stream progress exclusion | **P2** compatibility. Live streams must not receive fabricated duration/progress. |
| Peacock | Website-first fallback; Peacock/NBC/NBCU hosts; one conservative labeled-banner rule; generic playback/session support | Verify NBC authentication redirects, DRM playback, entitlement errors, canonical links, and app fallback; add provider-specific recovery text from observed failures | **P2** compatibility. Regional and subscription restrictions apply. |

## Prioritized implementation phases

1. **YouTube performance and filters:** remove document-wide hooks, profile real scrolling/playback, bound observer and bridge work, maintain fixture coverage.
2. **Physical playback matrix:** YouTube first, then YouTube Music and one subscription-video provider; record inline/fullscreen/mini/PiP/background/interruption results without inference.
3. **Provider recovery and health:** classify auth-required, offline, unsupported playback, DRM/app-handoff, and process termination using sanitized diagnostics.
4. **Metadata and library quality:** add provider adapters only for reliable page-exposed metadata; validate canonical identity; improve unavailable/live handling and library grouping.
5. **Filter release validation:** maintain synthetic fixtures for every changed selector, preserve search/sign-in/player controls, and treat unmatched selectors as inconclusive.
6. **Native integrations and accessibility:** keep generic typed routes; add provider-specific search/start shortcuts only when URLs are stable; verify VoiceOver, Dynamic Type, and device system surfaces.

## Completed in this audit

`FilterEngine.js` no longer replaces global `JSON.parse`, `Response.json`, or `ytInitialPlayerResponse` for YouTube. The default filter retains its bounded DOM/player-state checks, while unrelated provider JSON remains untouched. Fixture coverage verifies both native JSON behavior and existing ad-state behavior. Live performance impact is not claimed until Instruments/Web Inspector measurements are available.
