# Fullscreen interaction rules

The outer view stops accepting scroll, page pinch, bounce, scroll-to-top, pull-to-refresh and history swipes throughout fullscreen. This also protects controls that cannot be inspected. The app does not install a competing seek, tap, pan or dismissal recognizer.

The document tracks one pointer on known slider controls. Other fingers cannot end that interaction. Cancelling, losing capture, changing player, leaving the page, rotating or entering PiP releases it. Media seeking events alone do not indicate finger contact. Pointer movement never crosses the native bridge. The seek flag supports diagnostics and does not control whether the outer lock is engaged.

The temporary stylesheet limits touch-action to known scrubbers. It contains overscroll and hides document overflow only for YouTube faux fullscreen. Removing the stylesheet leaves original inline styles intact. Provider menus and other controls retain their own event handlers. The native video controller receives no CSS. In iPhone YouTube in-window fullscreen the stylesheet scope is `.quietfeed-in-window-fullscreen`, and SwiftUI defers the bottom system gesture so a drag near the home indicator reaches the seek bar first.

In DEBUG, compare [QF-FULLSCREEN], [QF-SCROLL-LOCK], [QF-SEEK] and [QF-FULLSCREEN-RECOVERY] with a recording. A native scrubber may produce no seek log. Check the app frame, document offset and rendered video separately. Do not collect URLs, titles or account details.
