# Development Changelog

## Modes (2026-12-29)

On branch `feature/modes`, which builds on `feature/quiet-limits`. Work, Family, Night and Weekend, plus the person's own, switched from Home, Settings, Shortcuts or a schedule. No mode is on by default. A mode shows only its apps and can add calm filters, Time Promise and feeds that end. It never changes the person's own settings.

## Quiet limits: three opt-in features (2026-12-28)

On branch `feature/quiet-limits`, all off by default:

- **Time Promise:** opening a chosen platform asks how long; at the end the media pauses, with 5 more minutes once.
- **A Feed That Ends:** Facebook, Instagram, X, Reddit, Threads and LinkedIn home feeds stop after 10, 20, 30 or 50 posts, with 10 more once.
- **Approved Channels:** YouTube plays only channels on a list that the device owner controls.

"Delete my data" resets all three, and asks for the device owner while Approved Channels is on.

## Sapphire Home framing (2026-12-30)

Adjusted hero framing, launch controls, capsule colors, equalizer heights and speech bubble rims. Replaced the Watch tube with an open film mesh and bundled a sunset texture.

## Instagram feed card containment (2026-12-29)

Instagram feed posts are now one clipped card: 12px gutters, 22px corners, 14px spacing, a sapphire hairline and a pearl surface on light pages. The post's media frame is found by geometry and inset 8px with 16px corners. Media that Instagram laid out at a wider pixel width is scaled to the frame with CSS zoom instead of bleeding or cropping. The generic card, tile and artwork rules no longer stack inside these posts, and `__quietfeedInstagramCards.audit()` reports card and media bounds.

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
