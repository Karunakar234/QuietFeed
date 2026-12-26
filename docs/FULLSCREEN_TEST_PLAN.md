# Fullscreen verification

Run from the repository root.

    node --test Tests/js/fullscreen-presentation.test.js Tests/js/bundled-scripts.test.js

In Xcode run FullscreenPresentationTests and FullscreenGestureTests in a Debug iOS scheme. The UI test opens a local fixture via -QFTestFullscreen, drags diagonally and checks video bounds and scroll coordinates on animation frames. Run on a clean simulator. For a real timeline, open Tests/fixtures/fullscreen.html, choose a local video, enter fullscreen and drag. The standalone fixture exercises browser behavior only.

## Device acceptance

Use portrait and both landscapes. Record app build, device, OS, provider, display mode and result without account details. The following 40 checks are pending device validation. For each drag, require zero unintended frame displacement throughout, a changed time for seekable video, no accidental navigation or dismissal and no duplicate playback. Exclude deliberate rotation or zoom from the displacement measurement.

| Cases | Exercise | Pass condition |
|---|---|---|
| 1–2 | Enter, exit | Full display, then prior page and controls |
| 3–6 | Left, right, diagonal, rapid reverse | Stable video, accurate time |
| 7–10 | Left edge, right edge, home indicator, cancellation | No app navigation or stuck lock |
| 11–14 | Rotate while dragging, rotate while playing, enter and exit during buffering | Correct bounds and playback intent |
| 15–19 | Subtitles, speed, audio, double tap, pinch | Supported controls usable, menus scroll |
| 20–24 | Enter PiP, return, call, background/foreground, switch providers | No duplicate sound or unsolicited resume |
| 25–29 | Replace media, repeat transitions, browse, scroll short feeds, verify sign-in | No reload or stale UI policy |
| 30–34 | Teardown, overlapping signals, old callback, settings list, simultaneous audio | Correct owner, one audio source |
| 35–40 | VoiceOver, process loss, next title, cancelled recognizer, native controls, original settings | Recovery without trapped focus or leaked state |

Also test FaceTime, Siri, audio route removal, Control Center, lock/unlock, offline recovery, Switch Control, Reduce Motion, large text and iPad split view. Compare Instruments traces on 60 Hz and high-refresh devices. Confirm the screen returns to its original scroll position after every exit.
