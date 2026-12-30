# Fullscreen verification

## Fullscreen playback tools (2026-12-30)

On iPhone YouTube, start a diagonal drag on a timeline above the usual bottom band. Add and remove a second finger. Confirm zero displacement and no dismissal. Repeat during a spring and with VoiceOver. Open Playback, wait for provider controls to fade and test all four precision levels, cancellation, buffered progress, paused seek, a moving DVR window and Go Live. Test 2× hold with interruptions and rate changes, repeated taps, orientation lock, brightness restoration and volume. Check Fit and Fill after relaunch. Exit to Mini Player, eligible PiP, AirPlay, chapters and queue. Switch page or account mid-exit and verify no stale handoff.

Run from the repository root.

    node --test Tests/js/fullscreen-presentation.test.js Tests/js/bundled-scripts.test.js

In Xcode run FullscreenPresentationTests and FullscreenGestureTests in a Debug iOS scheme. The UI test opens a local fixture via -QFTestFullscreen, drags diagonally and checks video bounds and scroll coordinates on animation frames. Run on a clean simulator. The three drags (diagonal, downward-drifting, fast leftward) start on the slider thumb, because iOS range inputs move only when the press starts there. In DEBUG on iOS, `FullscreenDisplacementProbe` samples the web view's on-screen frame every display frame while fullscreen is showing, re-baselining only on window-size changes. It logs `[QF-FULLSCREEN] container moved Npt while presented` when the frame moves more than 1 pt, and the fixture then reports "Native moved". On a device, reproduce with a Debug build and read that line in the Xcode console. For a real timeline, open Tests/fixtures/fullscreen.html, choose a local video, enter fullscreen and drag. The standalone fixture exercises browser behavior only.

JS: `node --test Tests/js/in-window-fullscreen.test.js` covers the iPhone in-window path (video redirect, seek-holder choice, wrapper stretch, toggle read-back, YouTube's button, Mac unchanged).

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
