# Next Task

## Modes, first build and device check (2026-12-29)

Build `feature/modes` in Xcode; it contains the quiet limits below, so one build covers both. Run QuietModeTests. Then check:

1. Home: the Modes menu beside "My apps" fits on small iPhones and at large text, and the apps change at once.
2. An app outside the mode, opened from a widget or link, shows "Not part of …"; Open anyway loads the page.
3. A mode starting by schedule while a video plays pauses it under the cover; leaving the mode restores filters on the open page.
4. "Turn On Mode" and "Turn Off Mode" appear in Shortcuts and list the person's modes.

## Quiet limits, first build and device check (2026-12-28)

On `feature/quiet-limits`:

1. Build in Xcode, then run TimePromiseTests, FeedEndSettingsTests and ApprovedChannelsTests.
2. Approved Channels, live m.youtube.com, signed in and out: an approved video starts by itself, an unapproved one never plays, ads don't stall, and lists, search, Shorts and channel pages show only approved channels. The `getPlayerResponse()` and feed-data keys were not checked against the live site.
3. A Feed That Ends on each of the six providers: the count is right, loading stops, and the card sits well between rows. Check that Facebook's `data-tracking-duration-id` is unique and stable per post.
4. Time Promise from Home, a widget, a link and the mini-player; media stays silent under the cover, including in extra tabs and system fullscreen. If a QuietFeed sheet is open when time ends, the cover is behind it: decide whether to close the sheet.
5. VoiceOver, large text and iPad for all three.
6. Then decide on merging to `main`.

## Verify the playback ownership fixes and current landscape release (2026-12-28)

1. Done 2026-12-28 at `d08b302`: the five native suites passed 68/68 on the Xcode host (see TEST_STATUS.md).
2. Simulator pass recorded 2026-12-28 at `57dd5f0` (TEST_STATUS.md); still needed on a physical iPhone with video playing. On iPhone, verify YouTube single-video and Mix/playlist landscape controls after a33a4e4 and d792427, including portrait return, fullscreen, Back and a panel the person reopens. During delayed panel load, navigate to another video/playlist and confirm the old request does not collapse the new panel.
3. QF-249 remains partially verified: the signed-out public desktop structure is captured and matches the current selectors, with a sanitized bridge fixture passing. Capture the corresponding iPhone WKWebView structure, signed out and signed in, then check minimize, restore after closing another provider, play/pause and expand. The ambiguous-title ownership fix and desktop fixture are not proof that the iOS live inspection now works.
4. Run the QF-247 physical-device checklist in modules/PLAYBACK.md: calls, Siri, alarms, headphones, background/locked playback, deliberate pause and settings. Verify superseded recovery does not report a failure or pause a replacement player.
5. Check shared music/footer geometry on iPhone landscape, both iPad orientations and Split View with keyboard, Dynamic Type, RTL, VoiceOver and Reduce Transparency. Keep the current native geometry tests and visual acceptance separate.
6. Measure LRA-101 on YouTube, Netflix and Reddit before changing WebView inset ownership. Continue unresolved YouTube Music contrast, provider-header parity, Search and Close acceptance. Preserve provider menus and account controls until replacements are verified.

Record commit, device and actual results in TEST_STATUS.md. Do not treat fixture or source checks as live provider or physical-device verification. The full prior backlog is preserved in [the previous task list](archive/NEXT_TASK-before-playback-review-2026-12-28.md).
