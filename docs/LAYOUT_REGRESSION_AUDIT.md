# Layout Regression Audit

Started 2026-12-27 on `main` after `c560739`. "Verified" means checked by an automated test or a recorded simulator/device run. Everything else is listed as unverified.

Earlier fixes kept: `b448681` (no gradient below the toolbar) and `c560739` (status-bar scrim limited to the safe area and skipped for integrated headers). Their intent now lives in `ProviderChromeLayout`, which owns this behaviour.

## Corrected

### LRA-001: header backdrop painted by three layers, narrower than the screen

- **Providers:** all (every registered provider uses the integrated header treatment).
- **Severity:** medium (visual).
- **Root cause:** the status bar and header region was painted by three layers:
  - `PlatformScreen`'s opaque `ObsidianGlass.background`;
  - `HeaderSurface`'s linear fade, extended upward by a fixed 60 pt;
  - an accent glow extended upward and sideways by a fixed 12 pt.

  The fade and glow sat inside `WebTopBar`'s 720 pt (560 pt landscape) maximum width. Wherever the screen is wider than the bar plus 24 pt (iPad, iPhone landscape), the fade stopped short of the edges and the flat base colour showed beside it. On devices whose status bar is not about 60 pt, the fade's colour stops sat in a different place relative to the bar.
- **Fix:**
  - New `IntegratedHeaderBackdrop` (`Theme/Primitives.swift`): one opaque, full-width view, sized by `PlatformScreen` to the measured status bar plus toolbar (`pinnedHeaderHeight`).
  - `HeaderSurface` paints nothing for integrated headers.
  - No fixed extensions remain.
  - The search panel and Facebook's Groups chips sit on the plain base, as before.
- **Files:** `QuietFeed/Theme/Primitives.swift`, `QuietFeed/Screens/PlatformScreen.swift`.
- **Tests:** `ProviderChromeLayoutTests.statusBarRegionHasASingleOwner` and `everyProviderHeaderOwnsItsBackdrop`, which reads the real registry plus an unknown future ID.
- **Status:** builds; unit tests pass. Not yet checked visually (simulator or device).

### LRA-002: header geometry constants spread across files

- **Providers:** all.
- **Severity:** low (maintainability and regression risk).
- **Root cause:** the header's top inset, row height (52/44), top padding (4), margins (12/72) and maximum widths (720/560) were literals in `WebTopBar` and `PlatformScreen`. `pinnedHeaderHeight` and the backdrop could therefore drift apart.
- **Fix:** new `ProviderChromeLayout` (`Theme/ProviderChromeLayout.swift`), the header counterpart of `UnifiedFooterMetrics`.
  - It holds the header metrics, `headerTopInset` (the larger of the measured and window insets, never their sum) and `pinnedHeight`.
  - It also holds the backdrop and scrim ownership policy. `WebTopBar` and `PlatformScreen` read from it.
- **Tests:** `headerTopInsetCountsTheStatusBarOnce`, `pinnedHeightIsStatusBarPlusMeasuredToolbar`, `toolbarHeightsMatchTheSharedDesign`, `headerAndFooterShareHorizontalMargins`.
- **Status:** verified by unit tests.

### LRA-003: test target did not compile

- **Severity:** high (blocked every Swift test run).
- **Root cause:** `QuietFeedTests/UnifiedFooterTests.swift` (from `1c5fdff`) compares `CGFloat`/`CGSize` values inside `#expect` without importing the module that defines them. There were 174 errors, all from the `#expect` macro expansion.
- **Fix:** added `import CoreGraphics`.
- **Status:** verified; the full suite runs (below).

## Open: found, not changed (needs evidence first)

| ID | Area | Finding | Why not changed |
| --- | --- | --- | --- |
| LRA-101 | WebView insets | `WebModel.setOverlayInsets` writes the same insets to `scrollView.contentInset` and `webView.obscuredContentInsets`. If WebKit already applies obscured insets to scrolling, content is inset twice. | Apple's documentation could not be checked in this session (the documentation tool had no database). A wrong change would shift every provider's content. Check in the simulator: with the header pinned, compare the first item's top with the header's bottom on YouTube, Netflix and Reddit. |
| LRA-102 | Dead code | `FacebookHeader` in `PlatformScreen.swift` is no longer used (Facebook uses `browserTopBar` since `e7fa327`) but still draws a capsule. | Harmless at runtime; remove when nobody else is editing `PlatformScreen.swift`. |
| LRA-103 | Status-bar scrim | The white scrim is now reachable only for a floating header, and no provider uses one. | Kept for a future floating treatment; covered by the ownership test. |

## Not audited in this pass

Not audited: fullscreen entry, exit and rotation; gesture conflicts; playback continuity; mini-player position; authentication preservation; search behaviour; Dynamic Type, VoiceOver and Reduce Transparency rendering; iPad Split View. The existing suites cover parts of these (`FullscreenPresentationTests`, `PlaybackContinuityTests`, `MiniPlayer*`, `AccountSelectionTests`, `UnifiedFooterMetricsTests`) and pass. No new behaviour was verified for them, and none is claimed.

## Provider verification

| Provider | Header backdrop | Footer | Visual check |
| --- | --- | --- | --- |
| Every provider in `rules.json` (28) | Integrated, single owner (unit test) | `UnifiedFooter` (existing tests) | Not done |

The simulator pass started on 2026-12-27 stopped early (the agent run hit an API rate limit) and produced no results.

## Device checks still required

- iPhone with Dynamic Island, a notch iPhone and an iPhone SE-class device, portrait and landscape: the header fade reaches both screen edges and has no seam at the status bar or below the header.
- iPad full screen and Split View: the same.
- Reduce Transparency and Increase Contrast: the header is solid, with no glow.
- Scroll each provider: content never shows through the header region.
- LRA-101 measurement (above).
