# Development Changelog — archive for 2026-12-12

Moved from `docs/CHANGELOG.md` on 2026-12-14 (only the last two days stay in the main file). Entry text is unchanged.

## QF-SEARCH-002 (part 2) — native validation (2026-12-12)

Native suite on the merge passes on the iPhone 17 simulator: 276 tests, 0 failed, 1 skipped (live YouTube probe).

## QF-SEARCH-002 (part 1) — merge and store-link prompt fix (2026-12-12)

Merged local QF-SOCIAL-036…074 with QF-SEARCH-001. Fixed the in-progress open-app rule gap: App/Play Store hand-off links are now hidden on all 20 non-social providers through a separate selector-only rule under the existing Stay in QuietFeed switch. JS 283/283 (was 263/283).

## QF-SEARCH-001 — candidate search routes and parity inventory (2026-12-12)

Added DEBUG-only candidate search routes (`-QFCandidateSearch`) for 11 providers (Reddit since verified in QF-SOCIAL-045) so each can be checked signed in before promotion; release search is unchanged. Added `docs/PROVIDER_FEATURE_PARITY.md`, a capability inventory for all 28 providers, guarded by a JS test. JS suite passes locally; Swift not compiled (no toolchain here).

## QF-SOCIAL-073 — TikTok header restored (2026-12-12)

- TikTok full-screen video now keeps QuietFeed's shared header visible.
- Removed the separate full-screen Back overlay on TikTok so Back is not duplicated.
- Other full-screen video providers remain unchanged.
- Build and runtime validation are pending.

## QF-FILTER-069 — Hide Continue Watching filter (2026-12-12)

- Added Hide Continue Watching under Settings → Home Screen.
- It controls QuietFeed Home's existing persistent section preference, shared with Edit Home.
- Playback history, saved content and Watch Later remain unchanged; no provider website content is filtered.
- Xcode diagnostics pending; build and runtime validation were not run.

## QF-HOME-071 — hide every optional Home section from Settings (2026-12-12)

- Settings → Home Screen now offers hide switches for Continue Watching, Favorite Platforms, Saved Library, Recently Opened, Usage Insights, Focus Mode, Pick Up Where You Left Off and Recommended for a Quieter Feed.
- Switches reuse Home's existing persistent preferences and do not delete underlying data.
- Continue Watching, Favorites, Saved Library, Recently Opened and Usage Insights remain synchronized with Edit Home.
- Build and runtime validation are pending.

## QF-VIDEO-067 — all videos use the full screen (2026-12-12)

- Every registered video provider switches to the edge-to-edge video layout when its playback bridge reports actual media.
- Known Instagram/Facebook/TikTok Reel routes and YouTube watch/Shorts routes still switch immediately.
- Video home/catalog pages retain their navigation until media is detected; music-only services are excluded.
- Playback controls remain provider-owned on every full-screen video surface, avoiding duplicate play/pause, seeking and progress UI.
- Build, tests and simulator/device validation were not run.

## QF-SOCIAL-065 — provider-owned Reel controls (2026-12-12)

- Instagram, Facebook and TikTok video pages retain edge-to-edge provider playback and vertical swiping.
- Removed QuietFeed's playback overlay so each provider supplies the only play/pause, seeking and progress controls.
- Xcode live diagnostics report no issues in the two edited Swift files. Build, automated tests and simulator playback were not run.

## QF-SOCIAL-064 — Reels use the full screen (2026-12-12)

- **Reels, Shorts and TikTok:** they now run from the top edge, under the clock. Reels also run to the bottom edge. TikTok still ends above the home indicator so its tab bar stays on screen.
- **Instagram Reels:** full screen, with Instagram's own tab bar as in the app. The 45 pt gap is gone.
- **Facebook reels:** Facebook's mobile site sizes its reel viewer to a fixed 698 pt box with 648 pt reels, whatever the screen height (measured with a temporary DEBUG probe, since removed).
  - Forcing the box to full height broke Facebook's swiping: swipes were skipped, it jumped to the wrong reel, and the simulator hung. That approach was dropped.
  - The box is now centred on a black page instead. That removes the white band, and Facebook's top controls sit below QuietFeed's ‹.
- **‹ with no history** (a reel opened directly) now goes to the platform's feed instead of closing it.
- **Tests:** JS 21/21; PlatformTabs + NavigationGuard 36/36; build passed.
- **Simulator (iPhone 17, iOS 27.2, signed out):**
  - Facebook: the reel is centred on black, 2 of 2 swipes advanced, and ‹ returned to a normal feed.
  - Instagram: full screen with its tab bar; ‹ works.
  - TikTok: fine.
- **Open:**
  - The Facebook feed's status bar is invisible right after leaving Reels.
  - Facebook reels are letterboxed (648 pt) rather than full height.
  - In an earlier run, 1 of 3 Facebook swipes didn't advance.

## QF-SOCIAL-063 — Same-size bars everywhere; full-screen reels and videos with only Back (2026-12-12)

- Every app's header capsule is 40 pt (Facebook was 38 pt). Every footer is the same ~48 pt capsule.
- Video pages (`PlatformTabs.holdsVideoStill`: TikTok, Facebook/Instagram reels and single Facebook videos, YouTube watch/Shorts) hide QuietFeed's header and footer, as Facebook's own reel viewer does.
  - Reels and TikTok run from the top edge, under the clock, to the home indicator.
  - YouTube's watch page stays below the clock so the Dynamic Island doesn't cover its player.
  - The only control is a plain white floating ‹ at top-left. It goes back, or closes the platform when there is no history.
- Build passed; PlatformTabs + NavigationGuard 36/36.
- Simulator (iPhone 17, iOS 27.2, signed out):
  - TikTok, YouTube /watch, Facebook reels and Instagram Reels: QuietFeed's bars are hidden, the ‹ is present and one tap goes back with the bars restored.
  - Problems found: on Facebook the ‹ covered the "Reels" title and the unmute pill. Facebook's reel ended at y 648 with a black and white band below it. Instagram's reels were 45 pt short, so the next reel peeked in.
  - YouTube Shorts were not reachable.
- Follow-up fixes:
  - Facebook video pages start below a 44 pt Back row.
  - On /reels, Instagram keeps its own tab bar, as in the app, which fills that gap.
  - JS 10/10; build passed.
  - Not re-checked: the simulator connection dropped.
- Open: Facebook's black and white band below the reel; the cause is unknown.

## QF-SOCIAL-062 — Header and footer placement across the app (2026-12-12)

- Simulator measurement (iPhone 17, iOS 27.2, signed out). Home, Filters, Blocking, Stats and Settings: the footer sits 14 pt above the screen bottom and content clears it. YouTube, YouTube Music, Facebook, Instagram, Reddit and TikTok: the header starts 12 pt below the status bar.
- Platform footers now stop 14 pt above the screen bottom, like Home's (before: 4 pt, over the home indicator).
- QuietFeed's tab bar is no longer built under a full-screen platform page. Before, its buttons stayed tappable and reachable by VoiceOver over the provider's bottom bar.
- Video pages (TikTok, reels) end above the home indicator, so TikTok's own bottom bar no longer runs off the screen.
- The labelled footer (YouTube, YouTube Music) matches the capsule footer height (~48 pt, was ~58 pt).
- Build passed; PlatformTabs 14/14. The last three fixes are not re-measured on the simulator.
- Open:
  - The Facebook status bar is invisible on its white page.
  - Reddit has no QuietFeed footer, and its own top bar and search repeat the header. TikTok's own top bar repeats the header.
  - The Filters search field and the YouTube Music footer glass let text show through.

## QF-SOCIAL-061 — Smaller header and footer capsules (2026-12-12)

Header capsule 48 → 40 pt (Facebook 44 → 38 pt; landscape 40 → 36 pt); Facebook header controls 38 pt with a 28 pt composer avatar. Capsule footer ~62 → ~48 pt (40 pt tabs, 19 pt icons, 24 pt profile picture); labelled footer 52 → 44 pt tabs. At accessibility text sizes footer tabs keep 44 pt. Build passed; PlatformTabs 14/14. Not yet checked on the simulator.

Home's tab bar now matches the platform capsule footer: icon-only 40 pt tabs (19 pt icons, 44 pt at accessibility sizes) with the white selected pill, the same tinted capsule glass, and titles kept as VoiceOver labels (was 56 pt icon-over-label tabs). It now sits down at the bottom, 14 pt above the screen edge (inside the home-indicator area) instead of above it. Build passed; not yet checked on the simulator.

## QF-SOCIAL-060 — Reels/TikTok watchable: pop-ups closed, full-height video, video holds still (2026-12-12)

- **Pop-ups:** TikTok's and Facebook/Instagram's "Get the full (app) experience" pop-ups are closed with the site's own Close / Not now (full pointer/mouse press). If there is no dismiss control (Facebook's reel Log in sheet) or the press is ignored for 1.5 s, the pop-up's whole fixed layer (backdrop and X included) is hidden, never a wrapper holding the video.
- **Video pages** (`PlatformTabs.isVideoPage`: TikTok, Facebook/Instagram reels, Facebook single videos): page starts below the header at full height, no QuietFeed footer, no auto-hide.
- **Holds still** (`PlatformTabs.holdsVideoStill`, adds YouTube watch/Shorts): the web view never pans sideways or bounces.
- **Tests:** JS `reel-app-prompts.test.js` 7/7 (+ instagram-header, scroll-chrome: 20/20); Swift PlatformTabs + NavigationGuard 36/36; build passed.
- **Simulator** (signed out, earlier builds): TikTok layout passed (below header, no footer), but its tab bar sits ~13 pt past the bottom edge; the TikTok pop-up's backdrop/X stayed and blocked swipes. The layer fix that followed, the Facebook sheet fix and hold-still are not yet verified on the simulator: device sessions kept dropping (host unreachable). Instagram wasn't reachable without changing settings.

Older entries (2026-12-11 and earlier) are in `docs/archive/CHANGELOG-through-2026-12-11.md`.
