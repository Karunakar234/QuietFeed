# Next Fire TV task — device validation

Install the latest verified main APK on Fire OS 6/API 25. Run connectedDebugAndroidTest, then check cold launch, D-pad focus, Back, fullscreen, YouTube sign-in, saved media, and settings retention. Audit the 11 new experimental providers separately; do not claim provider playback or ad removal without evidence. Mini-player, isolated accounts and automatic resume remain open. Preserve shared iOS assets and existing sessions.

## QF-FIRETV-011
Adaptive launcher and scrollable onboarding implemented; fixed malformed release workflow quote escaping. Next: verify CI, then run API 25 instrumentation and physical remote layout checks. Preserve all pending device gates above.

## QF-FIRETV-012
Provider action capsule added inside the remote menu; account/search help returns to provider without guessing routes. Next: API 25 runtime instrumentation and provider-by-provider evidence. Actual provider top bars and fullscreen controls remain untouched. Phase 11 CI succeeded (48233158697).

## QF-FIRETV-013
Added provider capability labels and API 25 emulator instrumentation workflow. Next: inspect actual runtime results and fix failures; physical Amazon hardware and live providers remain distinct gates.

## QF-FIRETV-014
Experimental compact custom-view presentation and 3 geometry tests added. Not a browse-while-playing mini-player or system PiP. Next: verify CI and provider surface resize on hardware; investigate supported browse-while-playing presentation and automatic resume without cloning playback or guessing provider state.

## QF-FIRETV-015
Recorded timestamps and individual history removal added; resume remains provider-controlled because a verified content identity and seek capability are unavailable. Next: validate CI and physical compact view, then investigate provider-supported resume and browse-while-playing. Phase 14 APK workflow passed (48235073263).

## QF-FIRETV-016
Unified local search across enabled platform names, library titles/collections, and history titles. Direct provider content search remains unverified; use provider UI. Next: verify CI and device keyboard, audit supported provider routes. Phase 15 APK run was cancelled by a newer push; do not claim a pass for that commit.

## APK archive request
Main release workflow now commits verified APK bytes and metadata to `QuietFeedFireTV/releases/`. Verify the bot commit and checksum before claiming the file is present. Phase 16 APK workflow succeeded; next feature remains QF-FIRETV-017 Focus controls.

## QF-FIRETV-018
Per-platform Focus exceptions, custom duration, countdown, and local daily launch quotas added. APK archive confirmed in main at ef8c5c5; APK and API 25 workflows passed (48235707009, 48235706903). Next: verify new CI, add scheduled Focus and foreground usage accounting only where observable. Existing launch quotas are not time limits.

## QF-FIRETV-019 — Owner direction: no Focus controls
Removed timers, quotas, launch restrictions and obsolete policy tests. Blocking is now content-filter controls only. Do not reintroduce Focus or usage restrictions. Next: verify new APK and API 25 runtime, audit existing filter capabilities and improve provider compatibility without promising ad removal. Phase 18 APK passed (48236679967).

## QF-FIRETV-020
Added per-provider reported-filter counters and explicit external-app capability disclosure; preserved aggregate statistics and filter settings. Phase 19 APK passed (48237013226). Next: test new counters and audit live provider filtering, without Focus controls or unsupported guarantees.

## QF-FIRETV-021 — Remote-first launcher
Added adaptive 2/3/4-column cards, fixed remote hints, menu quick actions, explicit horizontal tab links, and return-to-platform focus restoration. Next: verify APK and API 25 CI, then exercise D-pad navigation on actual Fire TV. No Focus restriction features.

## QF-FIRETV-022
Home now has D-pad horizontal Favorites, Recently opened and All apps shelves with explicit left/right boundaries and automatic native focus scrolling. Existing launch path and settings preserved; no Focus controls. Next: verify CI and actual horizontal/vertical navigation, improve provider icon artwork.

## QF-FIRETV-023
Added provider accent palette, native installed app icons with local glyph fallback, favorite markers, and a selected-app detail panel driven by D-pad focus. No remote image fetches, fabricated content recommendations or Focus restrictions. Next: CI, physical screenshot verification and TV player controls.

## QF-FIRETV-024
Fixed Phase 23 compile errors (named onClick argument in three call sites; failed run 48237998570). Added larger fullscreen transport status, visible remote hints, unknown-duration handling, paused control persistence and four presentation tests. Next: confirm new APK and runtime CI, then Settings redesign. No provider takeover or new Focus restrictions.

## QF-FIRETV-025
Settings is categorized into Manage apps, Favorites, Accounts and sessions, History and privacy, and About and compatibility. Back returns to categories with selection restoration; Home shortcuts open relevant categories. Existing confirmations and preferences preserved. Next: CI and device navigation checks, then simplified onboarding.

## QF-FIRETV-026
Owner requested no intermediate builds. Both Fire TV workflows are now manual-only; do not dispatch until phases 26–30 are complete. Simplified welcome and app selection, select all/skip, restored in-progress selections, accessible selection labels and direct provider account launch entries. Phase 25 APK archived at 50e5304 (run 35). Next: remote keyboard and input usability, no build.

## QF-FIRETV-027
Added local D-pad search keyboard with letters/digits, space/delete/clear, system keyboard fallback, recent query shortcuts and enabled-app suggestions. Query editing preserves text when retrying. No voice permissions or unsupported provider search routes. Both Fire TV workflows remain manual-only; no build dispatched. Next: startup and memory optimization.

## QF-FIRETV-028
Reduced repeated icon package lookups with a per-screen constant-state cache, cached recents timestamps during sorting, and bounded player splash/initial-highlight callbacks with lifecycle cancellation and destroyed-renderer guards. No performance benchmark or build executed. Next: add launcher/remote instrumentation tests (no build), then final validation.

## QF-FIRETV-029
Added five local Android instrumentation cases for tab D-pad links, shelf movement, settings Back restoration, onboarding recreation/skip, and keyboard editing/submission. Fixed disabled-view focus search and keyboard deletion cursor. Tests use isolated seeded preferences restored afterward. No builds or tests executed per owner direction. Next: Phase 30 final manual validation and verified APK publication.

## QF-FIRETV-030 — Final validation
All planned feature phases 21–29 implemented. A deliberately gated workflow-file push starts the final validation once; ordinary source commits do not build. API 25 runtime must pass before APK build, JVM tests, signature/shared-assets checks and publication. Manual dispatch remains available. Results and physical Fire TV validation are pending; do not mark them passed without evidence.

## QF-FIRETV-031 — unintended external YouTube launch
Owner reported YouTube opening the installed app. TV-interface routes now cancel untrusted top-level destinations rather than dispatching external intents. Other embedded routes require a user gesture and confirmation before external HTTPS launch. Allowed YouTube and Google sign-in hosts unchanged. Added route policy tests. Device reproduction and release verification pending; no changes to ad filtering or provider restrictions.

## QF-FIRETV-032 — shelf navigation regression
Run 48369519322 failed one of 13 API 25 tests (shelfCardsHaveBoundariesAndSelectionDetails); last archived APK 1.1.36. Exact failing assertion was not exposed in job logs. Explicit shelf-only horizontal D-pad dispatch, edge retention and scrolling added. Strengthened test to verify exact card IDs, both boundaries and actual selected-title view instead of a generic label. One gated release-validation run requested; runtime must pass before APK publication. Physical Fire TV validation pending.

## APK rollback — owner request
Restored exact archived v1.1.35 APK, checksum and build metadata from 50e5304 (source 2c0726b, run 48238423990). User reported newer builds did not work. Current source retained; no build dispatched. Raw main APK is the rollback; GitHub release assets are not changed by this commit. Physical verification remains user-side.
