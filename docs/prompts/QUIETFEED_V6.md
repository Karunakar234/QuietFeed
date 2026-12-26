# QuietFeed V6 implementation prompt

Use this entire file as the development prompt. The phase register is the live checklist. The first unfinished phase is the default entry point. To print this prompt with a specific phase selected, run `node Tests/js/v6-plan.js V6.03` from the repository root.

## Assignment

Act as the continuing playback engineer for Karunakar234/QuietFeed. Implement the phases below on the latest main, starting from verified repository behavior. Deliver working changes, fixtures and evidence. Recheck the current checkout before trusting the register. Read AGENTS.md, docs/AI_CONTEXT.md, docs/PROJECT_STATE.md, docs/NEXT_TASK.md, docs/FILE_INDEX.md, docs/COMPONENT_REGISTRY.md, docs/modules/AD_HANDLING.md and docs/modules/FILTERS.md. Preserve other active tasks and uncommitted edits. Work in focused commits with a checked parent and no force pushes. Respect branch protections and the user's build preferences.

For each phase, reproduce the failure or specify the observable contract, write a failing test, implement the smallest complete change, run relevant checks, review the diff and update the register and test log. Continue independent phases if equipment is unavailable. Keep platform work in its own repository. Do not mark device work complete on simulated evidence. Never claim guaranteed ad removal, time savings, or absence of defects.

## Runtime architecture

```mermaid
flowchart TD
  A[Provider observations] --> B[Scoped evidence]
  B --> C[Session and intent checks]
  C --> D[Decision policy]
  D --> E[Safety checks]
  E -->|Authorized| F[Single action owner]
  E -->|Uncertain| G[Leave controls available]
  F --> H[Measure progress]
  H -->|Content resumes| I[Release owned changes]
  H -->|Failure| J[Rollback and isolate capability]
  K[Native lifecycle supervisor] --> I
  K --> J
  L[Offline replay] --> M[Candidate evaluation]
  M --> D
```

PlayerSession owns the active browser and playback intent. WebModel validates navigation, messages and frame ownership. FilterEngine.js observes scoped controls and owns reversible page effects. The Swift presentation layer owns only app overlays. Keep a single writer for each property. The diagram describes the target. The register distinguishes shipped behavior from planned work.

Use ephemeral document, frame, navigation, player, media, break, transaction and user-intent generations. Commands carry a sequence number and an absolute monotonic deadline local to their executor. Recheck ownership at dispatch and completion. Never compare unrelated native and page clock epochs. On navigation or process loss invalidate pending work and release native UI. A native process cannot restore DOM state in a dead page.

## Safety and behavior

- Preserve YouTube and YouTube Music, login sessions, provider controls, subtitles, fullscreen, PiP, mini-player, accessibility, external audio and call recovery. Never weaken DRM, account controls or provider restrictions. Use public capabilities. No playlist edits, guessed seeks, hidden second players or automatic reload loops.
- Scope evidence to a single current player. Ignore catalog badges, hidden controls, trailers, Skip Intro, Skip Recap and unrelated previews. Ambiguity means observe only. Prediction has no permission to change playback.
- Keep existing modes and defaults. Standard uses eligible provider Skip. Conceal offers Show Player and reversible audio handling. Strict stops once for explicit user choice. Experimental acceleration requires opt-in, an eligible player and a verified rollback path. Do not escalate modes automatically.
- User pause, unmute, reveal and rate changes revoke conflicting writes. A player swap alone does not prove the break ended. A transaction may restore only a property it still owns. A repeated or expired action must have no effect.
- Record skip attempts, verified transitions, concealment, ineffective acceleration, restoration failures and unknown outcomes separately. Countdown resets can indicate a new segment. A reported playbackRate or a hidden ad proves no saved time. Keep measurements local and bounded. Never record account identifiers, URLs, cookies, page text, media or credentials.

## Phase register

Status values are checked, partial, planned and device. Checked applies only to the stated scope. Promote a row only after recording reproducible evidence in docs/TEST_STATUS.md. Device means physical validation is outstanding.

| Phase | Status | Work and owner | Acceptance check |
| --- | --- | --- | --- |
| V6.01 | checked | Audit Prime playback ownership in PlayerSession, WebModel and FilterEngine. Map existing frame revisions, native cover lease and Strict actions. | Trace the no-Skip path and identify the writer and cleanup path for each affected setting. Recheck after adapter changes. |
| V6.02 | checked | Use monotonic net forward progress in Prime watchdogs and verify acceleration against observed countdown changes. | Rewinds, oscillation and ineffective speed roll back. Forward progress and a reset countdown remain eligible. See prime-video-ads.test.js. |
| V6.03 | checked | Route Prime break lifecycle events through an ordered reducer with explicit idle, suspected, confirmed, intervening, recovering and released states. Keep PlayerSession authoritative. | Replay duplicate break events, missing media and reentrant callbacks. One transaction owns the active break and no preview inherits it. |
| V6.04 | checked | Put mandatory evidence, ownership, intent and rollback checks before each side effect, including Skip. Reject conflicting players. | Hidden, disabled, detached, duplicate or unrelated controls receive zero clicks. One unambiguous eligible Skip works. |
| V6.05 | checked | Extend revision checks, single-use resume and fixed deadlines across the complete native bridge. Bound deduplication memory. | Deliver requests twice, out of order and after expiration. A heartbeat never extends the hard deadline. |
| V6.06 | checked | Fence frame, source, navigation and user actions. Preserve Show Player across a player gap. Revalidate the original Strict stop token. | Delay an old Watch ad command until another break. Switching title, pausing or answering a call never starts new media. |
| V6.07 | checked | Capture original rate, mute and overlay state. Release only owned writes in every completion and exception path. | Inject a failed setter and user changes between writes. Cleanup continues on remaining properties and never overwrites a newer choice. |
| V6.08 | checked | Correlate elapsed time, media position, countdown, presented frames, audio, buffer, player, navigation, intent, lifecycle, resource pressure and transaction age. | Treat absent signals as unknown. Compare normal and fast timers, stuck video, background gaps, low power and missing APIs. |
| V6.09 | checked | Audit WebModel cover heartbeat, child-frame expiry, process termination and foreground reconciliation with native tests. | Losing JS, closing the tab or returning from PiP releases expired UI without reload or unsolicited playback. |
| V6.10 | checked | Normalize visible labels, timers and ad controls by player and locale. Distinguish a break from individual ad segments. | Replay localized countdown resets, program transitions and contradictory controls. Reject false positives on normal content. |
| V6.11 | checked | Select only user-enabled actions. Prefer eligible Skip. Reject ineffective acceleration and fall back to original controls. | Demonstrate an inert 16x readback with a real-time countdown. Report no savings. Never retry a rejected capability during the break. |
| V6.12 | checked | Build an offline playback model from sanitized event fixtures. Compare candidate policies with observe-only and current behavior before enabling any prediction. | Same seed yields identical decisions. Shadow execution emits no player commands. Reject candidates that increase false actions or regress recovery. |
| V6.13 | checked | Quarantine failed capabilities independently. Acceleration request or restoration failure disables that experiment in its document. Extend evidence-based isolation to other capabilities separately. | Verify later breaks retain official Skip, fresh documents start clean, and user overrides do not count as provider faults. |
| V6.14 | checked | Model ordered commands, cancellation, deadlines and cleanup. Enumerate bounded interleavings and compare the actual reducer against the reference. | Retain counterexamples for stale resume, duplicate delivery and overlay reappearance. Publish model bounds and assumptions. Do not label bounded tests a universal proof. |
| V6.15 | checked | Expand Node fixtures and Swift tests with seeded failure injection, minimized replay cases and differential checks. | Run every regression on stable and candidate implementations. Report exact command, seed, pass, failure and skip counts. A known critical violation blocks rollout. |
| V6.16 | device | Validate signed-in Prime on iPhone with a no-Skip preroll, delayed Skip, multiple ads, manual reveal, interruptions, fullscreen, subtitles, PiP, player replacement and network loss. | Record device, OS, source revision and sanitized outcomes. Confirm audio, rate, user pause and first content frames. No claim of readiness without physical evidence. |
| V6.17 | checked | Not applicable by owner decision (2026-12-25). The Fire TV app (`QuietFeedFireTV/`, this repo) opens Prime in Amazon's own app and keeps the pinned `legacy-filter-assets` from the 2026-12-05 rollback, so no V6 Prime contract runs there. | Audit recorded in AD_HANDLING.md. Reopen only if the owner unpins the TV assets; then build with a JDK and run TV fixtures and remote tests. |
| V6.18 | device | Enable isolated adapters one at a time for Hulu, Peacock, Disney+, Max, Paramount+ and Netflix. Evaluate Spotify independently as audio. | Require provider-specific positive and negative fixtures, device evidence, separate capability switches and rollback. Verify unchanged YouTube and YouTube Music behavior. |

## Checks and handoff

Use the locked Node dependencies in Tests/js. Run `node --check QuietFeed/Filtering/FilterEngine.js` and `node --test --test-force-exit Tests/js/prime-video-ads.test.js` from the root. Run the complete JS suite from Tests/js with `npm test` when the full checkout is present. Respect the existing Xcode workflow and do not skip required CI. Use the supported Xcode host for native validation when available and authorized.

For each delivery report phase IDs, changed paths, commit, exact checks and remaining evidence. Keep the previous stable path available. Stop rollout for accidental content skips, a player left muted or accelerated, an unreleased cover, unwanted resume, cross-provider interference or private diagnostics. Fix and rerun the failing trace before promotion. A provider-enforced 45-second break may still take 45 seconds.
