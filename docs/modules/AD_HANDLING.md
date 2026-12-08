# Ad Handling

**Purpose:** Skip provider ads only through the provider's own Skip Ad control, when the user has enabled ad skipping for that platform. Keep normal playback, buffering, authentication, and navigation unchanged.

**Implementation:** `QuietFeed/Filtering/FilterEngine.js` runs both paths. `QuietFeed/Filtering/RuleSet.swift` defines the actions (`skip_ads`, `skip_ad_button`) and validates them. `QuietFeed/Filtering/rules.json` carries per-platform rules. `WebModel.swift` injects the engine in all frames for either action and passes the DEBUG-only diagnostics switch.

## Two modes

| Mode | Rule action | What it does | Used by |
|---|---|---|---|
| Skip-button (Option A) | `skip_ad_button` | Clicks only a visible, enabled control matched by the rule's own `selectors`, while a visible control matched by `ad_selectors` is present. Checks run only on pages with a video or audio element. If an ad shows no visible skip control, it falls back to the fast-forward below until the ad ends, then restores the media. While an ad is detected, the engine sets `data-stillfeed-ad` on `<html>`, and `ad_hide_selectors` apply `visibility:hidden` to the player video and ad overlay under that marker (never `display:none`), so the ad is not on screen and the layout and playback are unchanged. Ad detection uses layout rather than visibility, so the hiding does not switch detection off. | YouTube, YouTube Music (QF-024, 2026-12-06). Other providers: no rule shipped yet (see matrix). |
| Generic playback (existing) | `skip_ads` | Clicks provider skip selectors and an exact "Skip" label; when an ad is detected, seeks to the end, sets speed to 16x, and mutes the ad media. | Spotify only, until a verified ad indicator exists (QF-019, blocked) |

**Schedule removal (YouTube, YouTube Music).** A rule may list `ad_response_keys` (`adPlacements`, `playerAds`, `adSlots`). While the rule is on, the engine deletes those keys from the player response before the player reads it, so no ad is scheduled. Hooked: the `ytInitialPlayerResponse` global on first load, and `fetch` and `XMLHttpRequest` responses from the `player` and `get_watch` endpoints (`get_watch` may be a list of parts; each part and its `playerResponse` are pruned). Other requests pass through, and `JSON.parse` is not replaced. On mobile YouTube the ad schedule arrives in `get_watch`, not `player`: simulator 2026-12-06 logged `endpoint=get_watch` then `adKeys=playerAds+adPlacements+adSlots+adBreakHeartbeatParams removed=3`, no `ad=yes` followed, and the video played (`docs/artifacts/screenshots/ad-handling/youtube-get-watch-no-ad.png`). Two earlier runs without `get_watch` coverage each showed an ad about 20 seconds in. Hiding, Skip Ad, and fast-forward remain as fallbacks for any ad that still plays.

Prime Video's `skip_ads` path uses its skip UI only, and does not seek, mute, or change speed (the engine returns before touching media).

**Prime Video audit (QF-PRIME-AD-001, 2026-12-07).**
- Fixed in the generic path, so Spotify gets the same fixes:
  - Each skip control is pressed once (3 s suppression, as in button mode). Before, it was pressed on every check.
  - Disabled controls are not pressed.
  - Controls labelled intro, recap, credits, opening, preview, or next episode are never pressed. Prime's Skip Intro and Skip Recap share the `skipelement` classes, so an ad detected while one was on screen would jump the episode.
  - Diagnostics add `recovery=ad-ended` after a press and `reason=skip-disabled` or `duplicate-suppressed`.
- Detection is unchanged and still not seen live: the player classes, ad timer classes, and exact "Ad", "Ad 1 of 2 0:15" style labels.
- Promotional filtering: no Prime promotion rule is shipped. Signed out, the whole page is sign-up content, and signed-in promotions (channel upsells, "ad-free" offers) have not been captured.
- Statistics: ad skips are not counted. The weekly total counts hidden items only, and click actions never add to it (fixture-tested). Counting skips would need a new statistic.
- Cost: on Prime, each check walks shadow roots, and checks run only while a `video` element exists (at most every 0.5 s after page changes, plus a 1 s safety timer). Not measured.
- Not done: no live Prime ad has been seen in QuietFeed. Signed-in device playback is needed to confirm the selectors, the Skip control, and stream quality and stability during ads.

## Provider capability matrix

Status meanings: **Built** = code path exists in the shipped rules; **Unverified live** = no live ad was observed in a signed-in session; **Pending capture** = no verified markup, so no rule is shipped.

| Platform | Mode in shipped rules | Seeks or changes speed | Live status (2026-12-06) |
|---|---|---|---|
| YouTube | Skip-button (`skip_ad_button`) with fast-forward fallback and visual hiding | Only when no Skip Ad control is visible (seek to end, 16x, mute) | Unverified live. Simulator fixtures only. Selectors come from the existing skip-control and ad-overlay classes |
| YouTube Music | Skip-button (`skip_ad_button`) with fast-forward fallback and visual hiding | Only when no Skip Ad control is visible (same as YouTube) | Unverified live. Shares YouTube's skip-control selectors |
| Spotify | Generic playback + label detection | Seeks to end and mutes; no speed change | Unverified live. Still generic: no verified structural ad indicator, so it cannot move to skip-button mode yet (QF-019) |
| Prime Video | Generic path, skip-UI only for media; one press per control; never intro/recap | No | Unverified live; 6 fixture tests (2026-12-07) |
| Instagram | None | — | Pending capture |
| Netflix | None | — | Pending capture |
| HBO Max | None | — | Pending capture |
| Disney+ | None | — | Pending capture |
| Hulu | None | — | Pending capture (the promo modal is QF-020, not an ad) |
| Paramount+ | None | — | Pending capture |
| Peacock | None | — | Pending capture |

## Selector strategy

- Provider-specific selectors only. A rule names its own skip control (`selectors`) and its ad indicator (`ad_selectors`).
- The skip-button mode never matches by text. The generic path's exact-text "Skip" match is kept for the existing providers and is listed as a compliance item.
- Visible means: rendered client rects and `visibility` not hidden. Disabled means: `disabled` or `aria-disabled="true"`. Disabled and hidden controls are never clicked.
- A control is clicked once. A repeat check within 3 seconds for the same element is suppressed.

## Diagnostics (`[QF-AD]`)

- Enabled only in DEBUG builds. Release builds have `WebModel.adDiagnosticsEnabled == false`, so no `[QF-AD]` line is posted.
- One line per state change, only short codes. Fields: `platform`, `mode` (`button` or `generic`), `ad` (yes or no), `skip` (none, visible, or hidden), `enabled`, `attempted`, `outcome` (none or clicked), `recovery` (none, ad-ended, or ad-continues), `reason`.
- Never logged: URLs, page text, control labels, media sources, cookies, tokens, or account data.
- How to read: run a DEBUG build, open the platform, and filter the Xcode console for `[QF-AD]`. Example shape: `[QF-AD] platform=<id> mode=button ad=yes skip=visible enabled=yes attempted=yes outcome=clicked reason=clicked`.
- The earlier Spotify dump (which logged link URLs and media sources) has been removed.

## Ad probe (Spotify, Instagram; DEBUG only)

Purpose: find where these providers deliver ads, so a removal rule can be written from evidence, as `get_watch` was found for YouTube.

- Runs only when `WebModel.adDiagnosticsEnabled` is true (DEBUG) and the platform is `spotify` or `instagram`. Release builds do not wrap `fetch` or XHR.
- Logs one `[QF-AD] ... mode=probe` line per distinct request type: `source` (fetch or xhr), `host` (label under the provider domain, or the third-party host name), `endpoint` (up to 5 path segments; IDs replaced by `:id`), `op` (Spotify `operationName` or Instagram `fb_api_req_friendly_name`), `body` (json, text, or media), and `adKeys` (up to 12 ad-related key names from a JSON response).
- Never logged: URLs, query strings, variables, IDs, hashes, response values, captions, or account data.
- Simulator smoke (Spotify, logged out, 2026-12-06): 26 lines, all sanitized. No ad played.

How to run (needs your signed-in session):
1. Run a DEBUG build on your device from Xcode.
2. Spotify: sign in, play music until an ad plays, and let it finish. Instagram: sign in and scroll the feed until a sponsored post appears.
3. In the Xcode console, filter `mode=probe` and copy the lines. Send them, with roughly when the ad played.

## Test results

- JavaScript suite (`Tests/js`, `npm test`): 71 of 71 pass. The YouTube fixtures assert that Skip Ad is pressed with no seek, mute, or speed change; that an unskippable ad is fast-forwarded and restored when it ends; and that turning the switch on or off takes effect. `ad-skip-button.test.js` adds 11 fixture tests: a visible skip clicked once; a delayed skip clicked once; a disabled skip never clicked; a visibility-hidden skip never clicked; an unrelated "Skip" button never clicked; no ad means no click; a repeat check does not repeat the click; media is untouched during an ad; media is unchanged with no ad; diagnostics contain no URLs or page text; diagnostics are silent unless enabled.
- Swift: build (`buildForTesting`) passes. `RunSomeTests` passes 6 of 6: `RuleStoreTests` bundled-rule load and release validation, `SkipAdButtonRuleTests` (2), `NavigationGuardTests/platformPagesLoadInTheApp()`, and `PerformanceBenchmarks/testBundledRulesDecode()`. The full suite was not rerun for this change.
- Not run: live provider sessions, physical-device playback, and any signed-in ad observation.

## Known limitations

- No provider rule has been shipped for Instagram, Netflix, HBO Max, Disney+, Hulu, Paramount+, or Peacock. Their markup has not been captured.
- The YouTube and YouTube Music rules have not been checked against a live ad. Their selectors come from existing classes and have not been seen on a live page.
- Visual hiding depends on the engine detecting the ad through `ad_selectors` (confirmed in the simulator log as `ad=yes`). The hidden video and overlay have not been seen on screen during a live ad: the simulator run caught no ad frame.
- Hiding ads is a cosmetic change to a provider page. `AI_CONTEXT.md` says "no DRM/ad/auth bypass". The owner has chosen this behavior; that line should be reviewed against it and against the provider terms before release.
- Schedule removal is verified on one simulator watch page (logged out). Not checked on a device, signed in, or on YouTube Music.
- DEBUG diagnostics now also log the YouTube API endpoint name (for example `player`, `get_watch`) and ad key names. No query strings, IDs, or values are logged.
- YouTube may detect ad removal and show an ad-blocker warning or limit playback. Not observed yet.
- Restoring media after an ad depends on a child-list change or the one-second safety check. On a page with no DOM change, restoring can take up to about two seconds after the ad ends.
- Spotify keeps the generic seek-and-mute path (QF-024 decision "a" applies to it only once a verified indicator exists). Its live ads have not been reproduced (QF-019).
- Physical-device verification is pending. Simulator results are not device results.
