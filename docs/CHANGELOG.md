# Development Changelog

## Quiet limits: three opt-in features (2026-12-28)

On branch `feature/quiet-limits`, all off by default:

- **Time Promise:** opening a chosen platform asks how long; at the end the media pauses, with 5 more minutes once.
- **A Feed That Ends:** Facebook, Instagram, X, Reddit, Threads and LinkedIn home feeds stop after 10, 20, 30 or 50 posts, with 10 more once.
- **Approved Channels:** YouTube plays only channels on a list that the device owner controls.

"Delete my data" resets all three, and asks for the device owner while Approved Channels is on.

## Adaptive Sapphire Home (2026-12-27)

Added a landscape phone split layout, portrait tablet audio history, a landscape tablet sidebar and a visible 3D Preview action. Minimized music shares the wide phone footer row and clears the tablet sidebar.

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

## Hero progress on the platform rim (2026-12-26)

With the live hero, the Home progress track and pearl scrubber now run along the glass platform's front rim, projected from the scene's camera, and only a 44 pt band along it takes drags. The still artwork keeps the shallow curve.

## Cloud-city islands (2026-12-26)

The Home hero's floating islands are now layered stone under domed green crowns with trees, white spired towers, domed halls, a glass bridge and visible waterfalls, tipped toward the camera so the city reads. They replace the pink cone "shards".

## Six-tab Sapphire dock (2026-12-26)

Library is a real dock tab again, matching the reference's six-item navigation. iOS hosts the six pages under the custom dock instead of a system `TabView`, so UIKit's "More" list cannot appear; the live whale pauses while Home is behind another tab. Home links and deep links still open Library as a sheet.

## Sapphire provider header contrast (2026-12-26)

Provider headers now keep a stable pearl backing over dark or saturated web content, restrict brand colour to restrained edge reflections, and omit the Back control when browser history has no destination. Search, account, Close and active Back behavior are unchanged.

## Sapphire provider music dock (2026-12-26)

The production music dock now has provider-tinted progress and reflections, a floating crystal capsule, and rounded-square cover artwork matching the music reference board. Existing WebKit playback ownership and controls are unchanged.

## Sapphire Home pass 2 (2026-12-26)

- **Progress orbit:** the unplayed part is a visible tinted groove (it was white on the pale sky) with a 20 pt pearl scrubber.
- **Metadata:** the line reads "YouTube • 2:11 left".
- **Continue, Explore and Library cards:** they tilt as an open book. The tilt was reversed, with the outer edges nearer. It is now 6°, with wider gaps.
- **Checked:** in the simulator with the in-memory `--obsidian-demo` data.

## Sapphire Home reference pass (2026-12-26)

Compared Home in the simulator against the 2045 master reference. The featured title now uses the reference's heavy uppercase style. The Explore cards keep 12 pt screen margins and no longer overlap. A single Explore card (Watch, Social) stays half width instead of running off screen. All 3D badges read "3D". The Focus Mode card is pale sapphire glass instead of a dark navy block.

## iPhone YouTube fullscreen stays in the app (2026-12-26)

The fullscreen scrub movement on iPhone was AVKit's swipe-to-dismiss, which YouTube's native video fullscreen opened. YouTube on iPhone now uses in-window fullscreen instead. Its controls fill the screen, the action row that covered the seek bar is hidden, and YouTube's own button exits. The screen turns to landscape, with a rotate button in YouTube's top row. Checked by the owner on device.

## Fullscreen displacement probe (2026-12-26)

DEBUG-only probe measures whether the presented web view moves on screen during fullscreen. Two more fixture drags were added: downward-drifting and fast leftward. All three drags pass in the simulator with no movement, so the iPhone report is not reproduced there and no fix was applied yet.

## Full JS suite run (2026-12-26)

Ran `prime-video-ads.test.js` to completion for the first time in this series: 153 of 153 passed in about 9 minutes, almost all of it real timer waits.

## Switch Control controls (2026-12-26)

Mini-player and Facebook Reels controls no longer auto-hide while Switch Control is on, as was already the case with VoiceOver.

## Home tap targets (2026-12-26)

- The "All apps"/"Close" link and the whole "Show highlights" bar are now tappable at 44 pt.
- Library shelves use scope-specific empty messages.

## Platform glass (2026-12-26)

The hero platform glass is unlit, mostly clear blue and premultiplied, so it reads as a thin iridescent rim like the reference.

## Headphones model (2026-12-26)

The Listen hero's headphones now have a curved headband (finer path tessellation), rounded end yokes and filled ear cushions.

## Live hero rectangle (2026-12-26)

- Full-quality sun shafts and volumetric clouds now write premultiplied colour, which removes the white rectangle from the live hero.
- The 3D Preview whale and headphones now use the hero's lights.

## Sapphire Home simulator pass (2026-12-26)

- Under Reduce Motion, Low Power and serious heat, the hero shows one fixed render of the scene instead of a paused live view whose shaders kept moving the whale.
- The Watch Later sheet opened from Home has a Done button.
- Library smart-collection icons sit in a text-scaled column, so titles align at accessibility sizes. Item counts are inflected ("1 item").

## Fullscreen seeking (2026-12-26)

Connected the fullscreen scroll lock and isolated document observation. Added cancellation, restoration and gesture tests.

## Sapphire accessibility pass (2026-12-26)

- At accessibility sizes, Library smart collections and Stats metrics use one column, the Collections header wraps, Filters cards put the status under the name, and Stats axes use fewer, day-only labels.
- With Reduce Visual Effects on, the still hero artwork no longer makes Home wider than the screen.

## Cinematic Home (2026-12-26)

Switched Home to detailed whale artwork, tightened the header and media rows, and moved 3D controls into Highlight options.

## Five-tab bar (2026-12-26)

Removed Library from the main tab bar so iPhone no longer shows the system More list. Library is a sheet over Home with a Done button.

## Sapphire logo (2026-12-26)

Replaced the layered Home play symbol and shared iOS and Mac app icons with the cinematic Sapphire mark.

## Sapphire simulator validation pass (2026-12-26)

Fixed simulator-found defects on Home, Filters, Stats, Search, Focus and Automation. Logged the iPhone "More" tab issue (QF-UI-025) for an owner decision.

## Sapphire sheets (2026-12-26)

Restyled Focus quick start, Notifications, Profile, Facebook More and Automation & Shortcuts with crystal symbols, glass rows and Sapphire selected states.

## Sapphire Onboarding and Browser tabs (2026-12-26)

Added the Sapphire hero artwork to the welcome screen, crystal provider tiles to the platform picker, and glass tab cards with a selected state to the Tabs sheet.

## Sapphire All Platforms and Edit Home (2026-12-26)

Added crystal provider tiles and glass category groups to All Platforms. Restyled Edit Home with glass rows, provider marks and crystal preview tiles.

## Sapphire Search and Library (2026-12-26)

Added glass search result groups with crystal-edged thumbnails, tilted Recently Added cards, crystal shortcut and empty-state symbols, and glass Library shelf rows.

## Sapphire app screens (2026-12-26)

Retuned the legacy accent tokens to Sapphire. Added a dimensional shield hero to Blocking that follows the real Focus state, and a sapphire-to-violet daily chart with per-bar accessible values to Stats.

## Sapphire provider docks (2026-12-26)

Restyled provider bottom navigation as the Sapphire glass dock. Five stale palette tests were updated to the Sapphire palette.

## Sapphire provider headers (2026-12-26)

Added floating and integrated Sapphire header treatments, provider wordmarks and crystal circle buttons to the shared provider header.

## Sapphire waveform, crystal tiles and spatial cards (2026-12-26)

Added a holographic ribbon waveform to the music dock, crystal app tiles and open-book Continue and Explore cards on Home.

## Sapphire live Home hero (2026-12-26)

Replaced the static Home hero image with a live, paused-when-hidden 3D whale scene that has a water platform, orbit, islands and clouds. The static image remains the fallback.

## Sapphire 3D preview (2026-12-26)

Added the Sapphire whale model, touch rotation, accessible rotation buttons and a preview sheet for media artwork.

## Sapphire Home composition (2026-12-26)

Restored Sapphire artwork and status independently of previous Home widgets. Moved duplicate app lists into All apps, added Explore artwork and compact Continue cards.

## Sapphire glass (2026-12-25)

Added Sapphire Home, shared pearl styling, provider surface rules, the Library tab, visual references and regression fixtures.

## Facebook feed dialogs clear card clipping (2026-12-25)

Rounded Facebook cards release clipping while a native dialog inside the card is open and restore it when the dialog closes.

## V6.16 D01 Prime live ad detection (2026-12-25)

Live Prime ads were not detected: the ad label and timer sit in an overlay nested under `#dv-web-player`. Ownership now accepts Prime's own media-less overlay. Badges outside the player, nested players and inverted nesting stay rejected.

## V6 validation and rounded-content triage (2026-12-25)

Test fixtures for rounded provider content now match the current design. No app behavior changed.

## V6.17 Fire TV audit and V6.18 provider adapters (2026-12-25)

Spotify no longer re-mutes an ad you unmuted, and keeps your mute choice after the ad. Hulu, Peacock, Disney+, Max, Paramount+ and Netflix are covered by per-provider safety tests.

## V6.16 Prime device validation suite (2026-12-25)

Added the Prime Video iPhone validation checklist for the V6 playback safeguards. It has not been run yet.

## V6.15 Prime testing laboratory (2026-12-25)

Prime Video ad handling now recovers cleanly if the player reports an error mid-ad, instead of leaving the break half-handled.

## V6.14 Prime bounded model check (2026-12-25)

In Prime Video's Strict mode, an ad break is never paused a second time after you resume it, even if the player reloads.

## V6.13 Prime failure quarantine (2026-12-25)

If Prime Video rejects muting or pausing during an ad, QuietFeed stops trying that action on later ads on the page, and Skip keeps working.

## V6.12 Prime digital twin (2026-12-25)

Added a local, offline Prime Video playback simulator for comparing ad-handling policies before any change ships.

## V6.11 Prime adaptive strategy (2026-12-25)

Prime Video no longer retries a speed-up that failed earlier in the same ad break after the player briefly reloads.

## V6.10 Prime ad classification (2026-12-25)

Prime Video ads are recognized in more languages, and localized "Skip Intro" or "Skip Recap" controls are never pressed.

## V6.09 Native watchdog (2026-12-25)

"Playback stuck" on Prime Video no longer stays on screen after the player closes, the page goes away, or the page stops reporting.

## V6.08 Prime monitoring (2026-12-25)

Prime Video ad handling now pauses new actions while the app is in the background, and gives the screen back if the picture freezes during a handled ad.

## V6.07 Prime transactions and compensation (2026-12-25)

If you change mute or speed during a Prime ad that QuietFeed is handling, your choice is kept when the ad ends, even if you change it back and forth between checks.

## V6.06 Prime session fencing and user intent (2026-12-25)

Prime Video commands are now fenced per break and per title. A delayed Show player or Watch ad from an earlier break, an earlier title, or a stop the person already took over by playing never changes current playback.

## V6.05 Prime settings delivery (2026-12-25)

Prime settings now use one revisioned delivery path for the main document and child frames. Delayed, replayed and superseded commands are rejected. Returning from the page cache requests current settings.

## V6.04 Prime action validation (2026-12-25)

Prime Video defers ambiguous Skip actions, ignores unrelated ad labels and releases temporary effects when two players compete.

## Reddit menu recovery after comments close (2026-12-25)

Restore the Reddit menu shortcut after a faded comments sheet stops accepting taps.

## V6.03 Prime break coordination (2026-12-25)

Prime break ownership now follows one transition function. A Skip that immediately clears the ad releases concealment in the same turn. An old Strict resume cannot start a later break on the same video.

## Prime Video V6 plan and acceleration isolation (2026-12-25)

Added the 18-phase V6 implementation prompt and selector. Prime Video stops retrying experimental acceleration after failed settings writes or restoration, while leaving official Skip available.

## Prime Video playback safeguards (2026-12-25)

Prime Video respects Show Player during a player swap, rejects duplicate resume and settings commands, and backs out of ineffective acceleration when the visible countdown confirms normal speed.

## QF-250 — Keep episode section shortcuts available (2026-12-25)

Keep the provider’s Episodes section reachable when duplicate player controls make the in-player action unavailable. Previously discovered controls still require the original target.

## QF-248 — Restored music no longer blocks the tab bar (2026-12-25)

Music restored after closing another provider no longer blocks taps on the tab bar or Home. If its mini-player can't read the track, the full YouTube Music page opens instead of a strip with no controls.
