# Fullscreen interaction rules

The outer view stops accepting scroll, page pinch, bounce, scroll-to-top, pull-to-refresh and history swipes throughout fullscreen. This also protects controls that cannot be inspected. The provider retains the original pointer stream and timeline.

On iPhone YouTube watch pages in in-window fullscreen, two short nearby taps on the same side within 330 ms schedule a ten-second skip. A passive listener waits 350 ms after release for YouTube to seek first. A provider seek, changed source or page, another touch, rotation or exit cancels the fallback. A very late provider response can still overlap it. The fallback requires one eligible video and clamps to the seekable interval containing its current position. The center, control regions, live and ad players are excluded. Feedback is brief and ignores pointer input.

The document tracks one pointer on known slider controls. Other fingers cannot end that interaction. Cancelling, losing capture, changing player, leaving the page, rotating or entering PiP releases it. Media seeking events alone do not indicate finger contact. Pointer movement never crosses the native bridge. The seek flag supports diagnostics and does not control whether the outer lock is engaged.

The temporary stylesheet limits touch-action to known scrubbers. It contains overscroll and hides document overflow only for YouTube faux fullscreen. Removing the stylesheet leaves original inline styles intact. Provider menus and other controls retain their own event handlers. The native video controller receives no CSS. In iPhone YouTube in-window fullscreen the stylesheet scope is `.quietfeed-in-window-fullscreen`, and SwiftUI defers the bottom system gesture so a drag near the home indicator reaches the seek bar first.

In DEBUG, compare [QF-FULLSCREEN], [QF-SCROLL-LOCK], [QF-SEEK] and [QF-FULLSCREEN-RECOVERY] with a recording. A native scrubber may produce no seek log. Check the app frame, document offset and rendered video separately. Do not collect URLs, titles or account details.
