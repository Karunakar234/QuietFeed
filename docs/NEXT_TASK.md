# Next Task

## QF-SEARCH-082 — Search and media controls (2026-12-13)

With Xcode 27.2, run LocalSearchTests, PlatformSearchHistoryTests, CandidateSearchRouteTests and MediaPlaybackEngineTests. Check permission denial, on-device dictation, stopping after 15 seconds, app switching and restoration of audio routes on an iPhone. Confirm no query leaves the device before an explicit handoff or search. Test history disabled across relaunch, clear while disabled, offline and Focus. Verify the 11 experimental destinations signed in before promoting any route. Check video switching, speaker and headphone audio, paused tracks and app foreground recovery. Keep the existing validation list below.

## QF-SEARCH-081 — Validate Home and platform search

Run LocalSearchTests and PlatformSearchHistoryTests with Xcode 27.2. On Home, check YouTube, YouTube Music, Prime Video and Reddit, then disable one and verify its action disappears. Try offline, active Focus and a search shortcut. Confirm blocked searches do not enter history. Check keyboard and VoiceOver in landscape, switching providers mid-query, removing one recent item and clearing the list.

## QF-PROVIDER-080 — verify the switcher and scroll filters

On an iPhone simulator, run NavigationGuardTests including the new platform-switcher test. Check the normal menu and long-press Close in immersive mode. Try “Music YouTube”, clear the query, and verify the current checkmark, empty search result, VoiceOver, keyboard dismissal, Focus restrictions and account continuity. Confirm the five new streaming marks are legible on Home and in the capsule.

Verify on signed-in sites that scrolling leaves focused search, comment entry and media controls available. Check actual app prompts alongside ordinary account dialogs. Keep the signed-in route checks below pending until exercised.

## QF-SEARCH-003 — verify candidate search routes signed in

QF-SEARCH-001/002 compile and pass natively (276 tests, 0 failed, iPhone 17 simulator; see TEST_STATUS). Run native tests on a simulator: the physical iPhone hits the free-profile 3-app limit.

In a DEBUG build launched with `-QFCandidateSearch` (combine with `-QFCandidateFooters` for social providers), signed in: for each candidate in `PlatformSearchRoute.candidatePlatformIDs` (Facebook, X, Threads, TikTok, LinkedIn, Twitch, Netflix, Apple TV, Tubi, Crunchyroll, Amazon Music), search from page actions → Search, confirm the provider applies the query and a result opens inside QuietFeed with Back returning to results. Promote passing ones to `url(for:query:)`, update `PlatformSearchRouteTests`, `CandidateSearchRouteTests` and the grid in `docs/PROVIDER_FEATURE_PARITY.md`.

## QF-SOCIAL-074 — verify TikTok full-screen header

Open TikTok and confirm the shared header remains visible over its full-screen video feed, Back/Close remain usable, no second Back control appears, vertical swiping still advances videos, and TikTok's own bottom navigation clears the home indicator. Check signed-out and signed-in states, portrait, landscape and VoiceOver.

Preserve account data, provider navigation, Obsidian Glass and public Apple/provider APIs. Do not record private URLs or account data.
