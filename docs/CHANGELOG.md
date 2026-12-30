# Development Changelog

## Home category holograms (2026-12-29)

Kept the SceneKit environment mounted across Home category switches and matched the 3D preview to the selected sculpture. Added scene selection and interruption tests.

## Stalled interruption recovery (2026-12-29)

Added a four-second deadline to each interruption play attempt. An unresolved request cannot trigger a duplicate automatic retry.

## Interruption retries (2026-12-29)

Bound post-interruption retries to one recovery ID and consecutive attempts on the same media element. The final rejection clears the retry marker.

## Music dock restoration (2026-12-29)

Added visible recovery controls and a separate deadline for stalled track requests. Both tasks check the active player and playback generation before updating the UI.

## Stalled music skips (2026-12-29)

Open the provider page if a music skip or its first refresh hangs. QuietFeed does not repeat the skip.

## Music dock refresh after skips (2026-12-29)

Refresh the dock after Previous or Next and discard taps received during the skip transition.

## Seeking across track changes (2026-12-29)

Discard unfinished YouTube Music seeks when Previous or Next is pressed, even while the old track details remain visible.

## Compact music controls (2026-12-29)

Added track skipping to short and narrow music docks. Hold Play/Pause for skip actions when only three buttons fit.

## Adaptive mini-player (2026-12-29)

Keep floating video clear of the iPad sidebar and match footer clearance to rendered label visibility.

## Expanded provider navigation (2026-12-29)

Target Close when returning from the mini-player through Home or the player controls, including immersive layouts.

## Music dock recovery (2026-12-29)

Bound accessibility focus to the visible music controls and discarded stale restoration results after a session switch.

## Playback ownership fixes (2026-12-28)

Rejected ambiguous music dock metadata instead of issuing stale command tokens. Moved interruption recovery into a bundled script and cancelled superseded async results without changing replacement playback state. Bound delayed playlist collapse to its original page. Added cross-provider metadata, async recovery, playlist and shared-footer geometry regressions.

## Adaptive Sapphire Home (2026-12-27)

Added a landscape phone split layout, portrait tablet audio history, a landscape tablet sidebar and a visible 3D Preview action. Minimized music shares the wide phone footer row and clears the tablet sidebar.

## YouTube landscape fullscreen fills edge to edge (2026-12-27)

On iPhone, landscape in-window fullscreen now zooms the video to fill the screen (`object-fit: cover`), like YouTube's zoom to fill: no side bars, about 45 pt cropped from the top and bottom of a 16:9 video. Portrait still shows the whole picture.

## YouTube fullscreen fills the screen height (2026-12-27)

iPhone in-window fullscreen drew the picture at 672×378 with a 24 pt black strip below (874×402 screen), since the column's bottom padding for the controls also shrank the video. The video now fills the screen (`position: fixed`, 100vw×100vh) and the player wrappers no longer clip it; the controls keep their padding and draw on top. Verified in Simulator: 714×402 picture, controls usable, exit restores the inline player.

## YouTube fullscreen rotate button shows on tap (2026-12-27)

The in-window fullscreen rotate button no longer stays on screen. It follows YouTube's own controls: `InWindowFullscreen.js` reports the visibility of the player's fullscreen button (`fullscreenControls`) while presented. If the page has no such control, a tap (`fullscreenTap`) shows it for 3 s. With VoiceOver or Switch Control it stays. Several controls are checked (play/pause, top row, fullscreen button), since the portrait style hides YouTube's fullscreen row. In portrait the button sits below the status bar, which took its touches before (verified in Simulator: shows/hides with YouTube's controls and rotates both ways).

## TV remote control pass (2026-12-27)

Fire TV and Samsung TV: Home opens on the first app (or Resume) with the whole app row on screen, an options menu for apps and videos, page up/down keys, Play on Home, Back to the tabs, platforms as a three-column grid in Settings, and a key hint bar. Fire TV: holding Back leaves a platform; the web page highlight is now sapphire. Samsung: Channel up opens the YouTube module's menu.

## Header backdrop ownership and shared header metrics (2026-12-27)

The integrated provider header's area (status bar plus toolbar) is now painted by one full-width view, `IntegratedHeaderBackdrop`, instead of three overlapping layers with fixed −60 pt and −12 pt extensions, which were narrower than the screen on iPad and in landscape. Header geometry moved into `ProviderChromeLayout`, the counterpart of `UnifiedFooterMetrics`. The test target compiles again (`UnifiedFooterTests` was missing an import). See `docs/LAYOUT_REGRESSION_AUDIT.md`.

## Samsung TV app (2026-12-27)

Added `QuietFeedSamsungTizen/` and its YouTube module. `History.js` (shared with Fire TV) now waits for the player to switch before crediting a new video with a position.

## Fire TV Sapphire app (2026-12-27)

Rebuilt the Fire TV screens in Sapphire glass (Theme, Icons, Ui, one file per tab), restyled the player menu, loading and error screens, and added History.js, platforms-extra.json, new launcher icons and a TV banner.

## Facebook header capsule removed (2026-12-27)

Routed Facebook through the shared integrated provider header and retained its verified create, photo, notification, profile and Groups actions. Extended shared provider-header buttons to render optional badges and profile artwork without a Facebook-specific visible header.

## Playback and navigation recovery (2026-12-27)

Kept edge-to-edge Close available, separated toolbar measurement from search results, cleared minimized insets, corrected double YouTube bottom clearance and replaced blocking media errors with a dismissible notice.

## Single reusable footer implementation (2026-12-27)

Replaced the separate Home and provider footer renderers with `UnifiedFooter`, backed by one item model, metrics policy and Sapphire style. All registered providers retain their routes, badges and profile artwork; future providers inherit the fallback actions. Mini-player width and its 8 pt footer gap now use the same metrics.

## Pinned provider header (2026-12-27)

Kept Close and Search available on streaming title pages and inline playback. Scrolling only hides the footer. Fullscreen and mini-player presentation remain independent.

## Close on streaming pages (2026-12-27)

Added a trailing × to the streaming shortcuts so a single tap closes the provider even before playback starts.

## One integrated header for every app (2026-12-27)

Every provider header now uses the integrated YouTube/YouTube Music treatment. The floating capsule exception for Netflix, Prime Video, Disney+, Facebook and Instagram is removed while their provider controls remain unchanged.


## Every app's footer matches the Home dock (2026-12-27)

Owner request: `PlatformNavigationBar` now has one style, the Home dock's (`ObsidianFloatingTabBar`): Sapphire capsule (radius 32, 27 without labels), icon over label, gradient selected pill, plain panel under Reduce Transparency, Increase Contrast or reduced effects, 640 pt max width. It also sits at the same height on every app, 14 pt above the screen's bottom edge, including YouTube and YouTube Music. The Facebook glass and Instagram icon-only styles are gone. Apps without verified provider tabs (X, Reddit, Threads, LinkedIn, TikTok, Spotify and the streaming services) now get QuietFeed's own footer: Home (start page), Search (QuietFeed's search panel), Save and Filters (`PlatformTabs.FooterAction`). The footer still hides on video pages, while typing, and in the opt-in immersive layout.

## No Back button in provider pages (2026-12-27)

Owner request: QuietFeed no longer draws a Back control in any provider page. The shared header capsule (`WebTopBar`), `FacebookHeader`, the floating controls (`FloatingControls`, now Close only) and the chevron over video pages and Facebook Reels are gone. Going back uses the web view's edge-swipe gesture (`allowsBackForwardNavigationGestures`). Forward and every other control are unchanged.

## YouTube Music row buttons and sign-in prompt (2026-12-27)

The YouTube Music skin (version 16) colours song-row ⋮ buttons, the row save button and the signed-out "We'll create an experience just for you" line with QuietFeed's secondary text colour. Before, they used YouTube Music's hard-coded `#aaa` and were faint on the pearl rows. The white ⋮ buttons over card artwork are unchanged.

## YouTube Music card text (2026-12-27)

The YouTube Music skin (version 14) colours card subtitles and song-row secondary text with QuietFeed's secondary text colour, replacing YouTube Music's light grey that was nearly unreadable on the light cards.

## Provider search panel and status strip (2026-12-27)

Provider search opens in a pearl rounded panel, and full-width provider headers (and any header while search is open) now have a pearl backdrop up through the status bar, replacing the black band from the web view's under-page colour.

## Provider header button targets (2026-12-27)

The provider header's Search, account and Close crystal buttons now carry their circle and 44 pt frame inside the button, so VoiceOver frames and tap areas match what is drawn instead of the 14 pt glyph.

## Hidden tabs and long hero titles (2026-12-27)

Tabs kept alive behind the active one no longer reach VoiceOver: each tab's navigation stack is hidden and vends no accessibility children while inactive. Long featured titles on Home step down in size and wrap to two lines instead of truncating.
