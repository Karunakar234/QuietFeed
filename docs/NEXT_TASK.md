# Next Task

## QF-SOCIAL-060 — verify Instagram and Facebook Reels playback

Open the Instagram Reels tab, a shared Instagram Reel, Facebook Reels and a shared Facebook Reel. Confirm playback starts through each provider, vertical navigation works by default, Back returns to the prior feed position, full-screen/chrome transitions recover, and audio does not continue after Close. Then enable Instagram Hide Reels and One reel at a time separately and confirm each opt-in behavior without affecting Facebook.

## QF-SOCIAL-052 — verify Instagram full-screen header/footer behavior

When simulator/device validation is authorized, confirm Instagram opens with the unified header and live bottom navigation, both move away while scrolling down, the feed fills the screen, and both return after settling or reversing. Check account/Create/Activity, footer tabs, comments keyboard, Reels fullscreen, portrait, landscape and VoiceOver. Confirm Show Header remains reversible and stored.

## QF-SOCIAL-050 — verify Instagram's unified header

When simulator/device validation is authorized, confirm Instagram shows one header with account chevron, Create, Activity and Close. Check each button signed out and signed in, confirm dialogs/drawers remain interactive after the website row is hidden, and confirm incomplete or changed markup preserves Instagram's original row. Check portrait, landscape, VoiceOver and scrolling.

## QF-SCROLL-048 — measure scrolling after churn reduction

When simulator/device profiling is authorized, record the same long feed scroll before/after with the SwiftUI and Time Profiler instruments. Compare update-cycle stalls, main-thread samples in `WebModel.scrolled`/`markScrollActive`, and visible frame pacing. Confirm header/footer hide and return after the existing thresholds, including a nested Facebook/TikTok feed. Do not claim smoother scrolling from source inspection alone.

## QF-SOCIAL-046 — verify Reddit's unified header and capture remaining providers

When simulator validation is authorized, confirm Reddit shows one header with hamburger, Search and Close; hamburger opens Reddit's drawer; Search loads the query; and changed/missing website controls leave Reddit's own header visible. Then inspect other providers for duplicate headers and record sanitized tag/role/label/slot data only. Integrate another provider only after all essential controls have verified replacements.

## QF-SOCIAL-044 — verify provider headers without the ellipsis

When simulator validation is authorized, open representative standard and logo-only provider headers. Confirm no circular three-dot control appears, the platform logo/name menu still opens Page Actions, every previous action remains available, and VoiceOver identifies the combined menu. Confirm Facebook retains its three-line navigation Menu.

## QF-SOCIAL-042 — verify all-provider open-app promotion removal

When simulator/device validation is authorized, open representative signed-out pages for social, streaming, video, music and Indian providers. Confirm app-install/open-in-app controls are absent, normal sign-in/playback/navigation remain, and switching Stay in QuietFeed off restores the provider control. Capture only sanitized markup for any missed promotion, then add a narrow selector or exact label fixture. Do not broaden matching to posts, account controls or generic Open buttons.

## QF-SOCIAL-037 — fix floating chrome issues found in the QF-SOCIAL-036 simulator run

Simulator run 2026-12-11 (iOS 27.2, 402×874 pt; Facebook, YouTube, YouTube Music, Reddit) confirmed: full-screen pages, header below the clock, brand-colour glass borders, content starting below the header, bars hiding on scroll, Close → Home, Facebook's own header/tab row hidden, no crash. Fix, in order:
1. **Footer over the home indicator:** footer capsule spans y≈812–864 (indicator zone ≥ 840). Pad the floating footer by the bottom safe-area inset (measure it as for the header) and feed the new top to `setOverlayInsets`.
2. **Status bar unreadable on Facebook's white feed:** force light-content status bar style is wrong for white pages; give the top safe-area band a subtle dark glass/gradient scrim (or set preferred colour scheme per page luminance) so the clock stays legible.
3. ~~Header returns collapsed after scrolling~~ — fixed in QF-SOCIAL-038 (floating capsule never compacts); recheck on screen.
4. **Small hit targets** in the shared capsule (Close listed 13×13, Back 8×15): give each control a ≥44×44 `contentShape`/frame.
5. **Reddit's own top bar and search field** still show under our capsule (y≈122–218): hide them as done for Facebook, only with a reliable selector.
6. **Legibility:** header/footer icons low-contrast over bright media; consider a slightly stronger tint.
7. Unconfirmed: Facebook closed once on the first scroll after opening (no crash, not reproduced). QuietFeed's hidden tab bar stays in the accessibility tree while a platform is open.

Then rerun the same simulator check. Signed-in device checks below remain pending.

### Candidate footer verification (DEBUG build launched with `-QFCandidateFooters`, signed in)
For each tab, tap it from the feed, confirm the page is the intended signed-in destination, the tab highlights, and Back returns to the previous page. Then mark the tab `isVerified` in `PlatformTabs` (and hide the provider's own duplicate bar if it has one) before shipping it.
- **Facebook:** Feed `/`, Watch `/watch/` (Reels highlight it too), Notifications `/notifications/`, Menu `/bookmarks/`. Facebook's own top tab row stays; decide whether QuietFeed's footer replaces it.
- **X:** Home `/home`, Search `/explore`, Notifications `/notifications`, Messages `/messages`. X has its own bottom bar: duplicate until resolved.
- **Reddit:** Home `/`, Popular `/r/popular/`, Inbox `/notifications`.
- **Threads:** Home `/`, Search `/search`, Activity `/activity`. Threads has its own bottom bar.
- **LinkedIn:** Home `/feed/`, Network `/mynetwork/`, Jobs `/jobs/` (saved jobs under `/my-items/saved-jobs`), Notifications `/notifications/`. LinkedIn has its own bottom bar.
- **Header (all social):** capsule by default; Page actions → Immersive Layout switches to full screen with movable Back/Close; the pill's long-press → Show Header returns. VoiceOver reaches Back, page actions and Close in both. Comment composer + keyboard: footer hides, capsule stays at the top. Video fullscreen hides and restores both.

### Signed-in iPhone checks (DEBUG build, one account per provider)

**Facebook**
- In the default layout, check the compact header, the glass footer, each discovered destination and selection after Back. Confirm the site row stays available when its controls cannot all be matched.
- Check the footer and safe area in portrait and landscape, while typing a comment, and during and after fullscreen playback. Verify the last feed item remains reachable. Check VoiceOver.
- With Stay in QuietFeed enabled, confirm the blue Open app promotion is hidden. Navigate between Feed and another section and confirm any reused container remains visible when it carries ordinary content. If the promotion is still visible, inspect its anchor and fixed/sticky container without recording account data.
1. Feed → open a post's comments → Back: feed returns at the same position. Repeat for a profile, a photo, Watch, and a Reel.
2. Close Facebook (X), reopen from Home: same account, same feed position (parked WebView reused).
3. Share a post, a photo and a Reel link (Copy Link) into QuietFeed (Saved/Watch Later or a launcher link): each opens its own destination; Back returns to the feed. Repeat once while signed out: sign in, then confirm the destination.
4. `fb.watch/…` link opens in QuietFeed, not Safari. An external link in a post opens outside the app. Messenger hands off explicitly.
5. Comment composer: with the pill dragged to a bottom corner, tap Write a comment: pill moves to the top corner while typing, returns after. Check portrait and landscape; video controls on an inline video are not covered.
6. Search, Notifications, Groups, Marketplace through Facebook's own bar. Report whether each works in the mobile site before any QuietFeed shortcut is added.
7. Hide sponsored posts (on): scroll until a "Sponsored" post shows; confirm only that post is hidden, Reels/Watch/regular posts remain; send `mode=label-probe` lines if a Sponsored post stays visible.

**Instagram** — Stories, DMs, comments, Back to feed position; existing filters (Hide Reels/Explore/suggested) unchanged.
**TikTok** — confirm the “Get the full app experience” modal dismisses with Stay in QuietFeed enabled; shared video swipes to the next video by default; pill drag avoids ☰/search.
**X / Threads** — open a conversation, Back: timeline position kept; Search, Notifications, reply.
**Reddit** — subreddit with a non-default sort → comments → Back: subreddit and sort kept; shared comment link (`/comments/…/<id>/`) and `redd.it` link open the comment.
**LinkedIn** — Jobs, saved jobs, profiles, messaging through LinkedIn's own navigation.

### Still pending from earlier
Prime device checks (QF-PRIME-ADS-019, QF-GLOBAL-SKIPPER-009); simulator UI items (keyboard, VoiceOver over covered tabs, landscape Platforms sheet); media error codes (QF-015); upstream non-YouTube audit (scoped Skip fallback and restoration).

Validation rule (owner, 2026-12-11): skip manual builds and test runs until authorized. Simulator UI runs, device runs and pushes need approval; automatic CI may run on pushes.

Preserve account data, Obsidian Glass, Prime DEBUG-only experimental behavior and dedicated YouTube/YouTube Music paths. Do not claim runtime fixes or universal ad removal without evidence.
