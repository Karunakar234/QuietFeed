# Next Task

## QF-SEARCH-002 — compile QF-SEARCH-001 and verify candidate search routes signed in

QF-SEARCH-001 Swift changes (`PlatformCapabilities.swift`, `PlatformScreen.swift`, `CandidateSearchRouteTests`) were written without a Swift toolchain. First: Xcode build for testing, then `PlatformSearchRouteTests`, `CandidateSearchRouteTests`, `PlatformSearchHistoryTests` and the `everyPlatformInheritsTheLogoOnlyCapsule` test. Fix any compile errors before other work.

Then, in a DEBUG build launched with `-QFCandidateSearch` (combine with `-QFCandidateFooters` for social providers), signed in: for each candidate in `PlatformSearchRoute.candidatePlatformIDs`, search from page actions → Search, confirm the provider applies the query and a result opens inside QuietFeed with Back returning to results. Promote passing ones to `url(for:query:)`, update `PlatformSearchRouteTests` and the grid in `docs/PROVIDER_FEATURE_PARITY.md`.

## QF-SOCIAL-074 — verify TikTok full-screen header

## QF-SOCIAL-074 — verify TikTok full-screen header

Open TikTok and confirm the shared header remains visible over its full-screen video feed, Back/Close remain usable, no second Back control appears, vertical swiping still advances videos, and TikTok's own bottom navigation clears the home indicator. Check signed-out and signed-in states, portrait, landscape and VoiceOver.

Preserve account data, provider navigation, Obsidian Glass and public Apple/provider APIs. Do not record private URLs or account data.
