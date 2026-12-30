# Fullscreen interaction rules

## Local movies and compatible web player gestures (2026-12-30)

Library → Library options → Fullscreen gestures enables optional HTML gestures, disabled by default for other sites. They apply on the next eligible presentation. Only a direct touch on a single accessible HTML video qualifies. The fallback yields to provider interaction and excludes native controls, protected media, dialogs, embedded frames and the separate YouTube adapter. In the iPhone YouTube panel, horizontal seeking and center double-tap are separate opt-ins. Horizontal seeking shows a local target, with finer sensitivity away from the origin. A competing seek cancels it.

## Fullscreen playback tools (2026-12-30)

On iPhone YouTube, native pan and pinch reject protected starting regions and yield if the isolated document later identifies a timeline or control touch. The playback panel supports 1×, 0.5×, 0.25× and 0.1× horizontal sensitivity at vertical offsets of 0, 48, 96 and 144 points. Dragging updates a local preview. Only release commits. Extra taps accumulate the chosen interval. Hold for 2× and left-edge brightness are opt-in. Volume uses the system slider.

The outer view stops accepting scroll, page pinch, bounce, scroll-to-top, pull-to-refresh and history swipes throughout fullscreen. This also protects controls that cannot be inspected. The provider retains the original pointer stream and timeline.

On iPhone YouTube watch pages in in-window fullscreen, two short nearby taps on the same side within 330 ms schedule a configurable skip (ten seconds by default). A passive listener waits 350 ms after release for YouTube to seek first. A provider seek, changed source or page, an unrelated touch, rotation or exit cancels the fallback. A very late provider response can still overlap it. The fallback requires one eligible video and clamps to the seekable interval containing its current position. The center, control regions, live and ad players are excluded. Feedback is brief and ignores pointer input.

The document tracks one pointer on known slider controls. Other fingers cannot end that interaction. Cancelling, losing capture, changing player, leaving the page, rotating or entering PiP releases it. Media seeking events alone do not indicate finger contact. Pointer movement never crosses the native bridge. The seek flag supports diagnostics and does not control whether the outer lock is engaged.

The temporary stylesheet limits touch-action to known scrubbers. It contains overscroll and hides document overflow only for YouTube faux fullscreen. Removing the stylesheet leaves original inline styles intact. Provider menus and other controls retain their own event handlers. The native video controller receives no CSS. In iPhone YouTube in-window fullscreen the stylesheet scope is `.quietfeed-in-window-fullscreen`, and SwiftUI defers the bottom system gesture so a drag near the home indicator reaches the seek bar first.

In DEBUG, compare [QF-FULLSCREEN], [QF-SCROLL-LOCK], [QF-SEEK] and [QF-FULLSCREEN-RECOVERY] with a recording. A native scrubber may produce no seek log. Check the app frame, document offset and rendered video separately. Do not collect URLs, titles or account details.
