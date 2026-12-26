# Prime Video device validation (V6.16)

Status: in progress. D01 passed on Karunakar's iPhone (see TEST_STATUS): Standard on 2026-12-25 (runs 1–5) and acceleration rollback on 2026-12-26 (run 8; Prime reset the rate, so acceleration does not shorten Prime ads). D11 (Standard) passed on 2026-12-26. D02–D10 and D12–D15 have not been run. Do not mark any row passed without observing it on a signed-in iPhone.

## Setup

- Build the Debug scheme from the revision under test and record `git rev-parse --short HEAD`.
- Record the device model and iOS version. Do not record the Apple ID, Prime account, profile names, titles or URLs.
- Settings → Filters → Prime Video: keep "Skip ads" on. The app selects Standard, or experimental acceleration when launched with `-QFPrimeExperimentalAcceleration` (`WebModel.primeRequestedAdMode`). No native caller selects Conceal or Strict, or delivers Show player or Watch ad, so rows marked page-only cannot run on a device until one exists. Record them as not-applicable.
- Turn on ad diagnostics. Read only `[QF-PRIME-ADS]` and `[QF-AD]` lines from the Xcode console. These lines carry event names, whole seconds and enums; copy only those fields.

## Checklist

Each row lists the setup, the action, and what must be observed. Record pass, fail or not-run with the diagnostic events seen.

| ID | Scenario | Action | Expected |
| --- | --- | --- | --- |
| D01 | no-skip-preroll | Start a title that opens with an ad without Skip | Standard leaves it untouched. Acceleration requests 16x once and rolls back if the countdown runs at real time. Audio and speed are original on the first content frames. |
| D02 | delayed-skip | An ad whose Skip appears after a few seconds | Skip is pressed once (`attempted=yes`). Skip Intro and Skip Recap are never pressed. |
| D03 | multiple-ads | A break with "Ad 1 of 2" then "Ad 2 of 2" | One break (`ad-start` once, `ad-segment segment=2`). No second cover or experiment. |
| D04 | manual-reveal | Page-only (Conceal): Show player during a covered ad | The cover goes and audio returns for this break only. A media gap does not re-cover it. The next break is covered again. |
| D05 | interruptions | Phone call, Siri or an alarm during an ad and during content | Nothing resumes automatically on Prime. Audio and speed are original afterwards. No pause beyond the one Strict stop. |
| D06 | fullscreen | Enter and leave fullscreen during an ad | No duplicate commands. Cover and diagnostics follow the same break. |
| D07 | subtitles | Turn subtitles on during an ad and after it | Subtitles are unaffected and no setting changes. |
| D08 | pip | Start PiP during an ad, return to the app | No intervention while hidden (`lifecycle=hidden`). Any lapsed "Playback stuck" banner clears on return. |
| D09 | player-replacement | Change episode or title during an ad | The break ends (`handling-end reason=navigation`). Nothing plays automatically and nothing carries over to the new title. |
| D10 | network-loss | Airplane Mode for 15 s during an ad, then back | No seek or reload. "Playback stuck" shows only while stalled and clears when playback moves or the player closes. |
| D11 | user-pause | Pause manually during and after a handled ad | Playback is never resumed automatically. Page-only part (Strict): a late Watch ad after you played and paused does nothing. |
| D12 | user-audio-speed | Unmute, mute again, or change speed during a handled ad | Your newer choice is kept after the ad. |
| D13 | frame-counter | During acceleration, check that `getVideoPlaybackQuality` advances in WKWebView | Record whether `frames=advancing` or `unknown` appears. A frozen picture releases the break. |
| D14 | localized | A localized Prime storefront or language, if available | The localized ad label is detected and the localized Skip Intro is not pressed. |
| D15 | youtube-unchanged | Play YouTube and YouTube Music after the Prime run | Ads, search, mini-player, PiP and interruption resume behave as before. |

## Result template

```text
Revision:
Device / iOS:
Mode:
D01: not-run | pass | fail — events:
...
D15:
Notes (no titles, URLs or account data):
```

Record results in `docs/TEST_STATUS.md` under a dated V6.16 entry. Promote V6.16 in `docs/prompts/QUIETFEED_V6.md` only when every row has physical evidence.
