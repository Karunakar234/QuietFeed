# Next Task

## QF-SEARCH-003 — verify candidate search routes signed in

QF-SEARCH-001/002 compile and pass natively (276 tests, 0 failed, iPhone 17 simulator; see TEST_STATUS). Run native tests on a simulator: the physical iPhone hits the free-profile 3-app limit.

In a DEBUG build launched with `-QFCandidateSearch` (combine with `-QFCandidateFooters` for social providers), signed in: for each candidate in `PlatformSearchRoute.candidatePlatformIDs` (Facebook, X, Threads, TikTok, LinkedIn, Twitch, Netflix, Apple TV, Tubi, Crunchyroll, Amazon Music), search from page actions → Search, confirm the provider applies the query and a result opens inside QuietFeed with Back returning to results. Promote passing ones to `url(for:query:)`, update `PlatformSearchRouteTests`, `CandidateSearchRouteTests` and the grid in `docs/PROVIDER_FEATURE_PARITY.md`.

## QF-SOCIAL-074 — verify TikTok full-screen header

## QF-SOCIAL-074 — verify TikTok full-screen header

Open TikTok and confirm the shared header remains visible over its full-screen video feed, Back/Close remain usable, no second Back control appears, vertical swiping still advances videos, and TikTok's own bottom navigation clears the home indicator. Check signed-out and signed-in states, portrait, landscape and VoiceOver.

Preserve account data, provider navigation, Obsidian Glass and public Apple/provider APIs. Do not record private URLs or account data.
