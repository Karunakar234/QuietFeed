# Next Task

## QF-SOCIAL-036 — verify the floating app chrome on a stable simulator or a signed-in iPhone

QF-SOCIAL-021…035 are built and the focused source tests pass (latest: PlatformTabs + NavigationGuard 33/33; with MediaPlaybackEngine 44/44). None of it has been seen on screen.

Next, with approval, run on a stable simulator or physical signed-in iPhone. Do not reset website data or account stores. If the app exits, capture an actual crash report/termination reason before changing source. Check:
- **Every app:** page fills the screen; the floating clear-glass header sits below the clock and the footer above the home indicator, each with the app's brand-colour border; the first content starts below the header and the last item is reachable above the footer; both bars slide away while scrolling down and return when scrolling settles (not under VoiceOver, not while searching); keyboard hides the footer; fullscreen video hides both.
- **Facebook:** one-line header (avatar + "What's on your mind?", Photos, Search, Menu, Close; long-press Close for page actions); Facebook's own top bar, tab row and composer row are hidden and stay hidden; the six-tab capsule footer navigates and highlights; floating Back appears above the footer when history exists; Search focuses Facebook's field.
- **YouTube / YouTube Music:** header shows symbol, Search, provider profile (opens YouTube's own account/sign-in) and Close.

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
