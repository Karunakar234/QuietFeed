# Ad Handling

**Purpose:** Skip provider ads only through the provider's own Skip Ad control, when the user has enabled ad skipping for that platform. Keep normal playback, buffering, authentication, and navigation unchanged.

**Implementation:** `QuietFeed/Filtering/FilterEngine.js` runs both paths. `QuietFeed/Filtering/RuleSet.swift` defines the actions (`skip_ads`, `skip_ad_button`) and validates them. `QuietFeed/Filtering/rules.json` carries per-platform rules. `WebModel.swift` injects the engine in all frames for either action and passes the DEBUG-only diagnostics switch.

## Two modes

| Mode | Rule action | What it does | Used by |
|---|---|---|---|
| Skip-button (Option A) | `skip_ad_button` | Clicks only a visible, enabled control matched by the rule's own `selectors`, while a visible control matched by `ad_selectors` is present. Never seeks, changes speed, or mutes. | Approved for additional providers. No provider rule shipped yet (see matrix). |
| Generic playback (existing) | `skip_ads` | Clicks provider skip selectors and an exact "Skip" label; when an ad is detected, seeks to the end, sets speed to 16x, and mutes the ad media. | YouTube, YouTube Music, Spotify (see audit) |

Prime Video's `skip_ads` path uses its skip UI only, and does not seek, mute, or change speed (the engine returns before touching media).

## Provider capability matrix

Status meanings: **Built** = code path exists in the shipped rules; **Unverified live** = no live ad was observed in a signed-in session; **Pending capture** = no verified markup, so no rule is shipped.

| Platform | Mode in shipped rules | Seeks or changes speed | Live status (2026-12-06) |
|---|---|---|---|
| YouTube | Generic playback | Yes (seek to end, 16x, mute) | Unverified live. Logged-out simulator only. Compliance review needed (QF-024) |
| YouTube Music | Generic playback | Yes (same as YouTube) | Unverified live. Compliance review needed (QF-024) |
| Spotify | Generic playback + label detection | Seeks to end and mutes; no speed change | Unverified live. Reported ads not reproduced (QF-019) |
| Prime Video | Generic path, skip-UI only for media | No | Unverified live |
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

## Test results

- JavaScript suite (`Tests/js`, `npm test`): 69 of 69 pass. `ad-skip-button.test.js` adds 11 fixture tests: a visible skip clicked once; a delayed skip clicked once; a disabled skip never clicked; a visibility-hidden skip never clicked; an unrelated "Skip" button never clicked; no ad means no click; a repeat check does not repeat the click; media is untouched during an ad; media is unchanged with no ad; diagnostics contain no URLs or page text; diagnostics are silent unless enabled.
- Swift: `SkipAdButtonRuleTests` (2 tests) passes. `NavigationGuardTests` (19 cases) passes in the same run. Build passes.
- Not run: live provider sessions, physical-device playback, and any signed-in ad observation.

## Known limitations

- No provider rule has been shipped for Instagram, Netflix, HBO Max, Disney+, Hulu, Paramount+, or Peacock. Their markup has not been captured.
- The shipped rules for YouTube, YouTube Music, and Spotify have not been checked against live ads.
- Existing seek and speed behavior on YouTube, YouTube Music, and Spotify is not changed by this document. It needs a compliance decision (QF-024).
- Physical-device verification is pending. Simulator results are not device results.
