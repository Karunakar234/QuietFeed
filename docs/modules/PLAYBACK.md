# Playback

## History metadata during YouTube navigation (2026-12-31)

`PlaybackStatus.js` remembers the YouTube video whose title and artwork it last sent. After the URL moves to another video, a title or artwork equal to the previous video's is sent empty until the page replaces it (checked per field). The native side already ignores an empty title, so a new history row keeps the platform name until a real title arrives. This complements the existing `og:url` staleness check, which only applies when the page declares a contradicting `og:url`.

## Portrait and landscape fullscreen alignment (2026-12-31)

InWindowFullscreen measures unzoomed viewport video and transport alignment, restoring offsets on exit. The native header reserves space before measured provider controls for QuietFeed queue autoplay and optional QuietFeedVideoRoutePicker. No recommendation preview. The CSS hides the separate fullscreen drawer while retaining primary controls.

## Up Next and fullscreen scrubbing (2026-12-31)

FullscreenPresentation sends a payload-free quietfeed-timeline-press event on the shared in-window player for primary seek input. PlaybackStatus revokes the matching token before the provider emits seeking. WebModel also clears pending completion and ignores new completion while the presentation reports a seek.

## Cancel Up Next when playback changes (2026-12-31)

PlaybackStatus revokes the completion locally before sending queueCancelled with the old token. WebModel clears only a matching YouTube completion from the same main-frame web view. Navigation start, owner seek or replay, same-player autoplay, resource reload and presentation changes can cancel the countdown without a new playbackStatus.

## Queue stalls and watch navigation (2026-12-31)

The first eligible pre-roll playing event establishes the source and position. Renewals require an increased playhead position for that source. A new source needs another playing event. Watch route changes invalidate the old return and completion, with WKWebView URL observation covering changes that do not start a navigation.

## Queue fullscreen timing during pre-roll (2026-12-31)

QueueFullscreenWindow uses a monotonic clock. The initial 15-second timeout renews only on eligible queuePreRoll messages before content starts, never past 90 seconds from navigation. Renewal cannot revive expired requests or trigger fullscreen. The normal queueFullscreenReady and final ownership checks still apply.

## Confirm queue playback before fullscreen return (2026-12-31)

PlaybackStatus reports queueFullscreenReady only for an eligible playing event. WebModel requires this flag before scheduling the single restoration attempt. The document retains the media source, watch key and weak player identity for completion checks. No source URL is sent to Swift.

## Fullscreen queue cancellation (2026-12-31)

The queue restore bridge permits one attempt per freshly navigated YouTube document and checks the source from actual playback. Fullscreen changes, PiP transitions, page hiding or backgrounding revoke restoration and the prior completion token. System audio interruption clears the native token and pending navigation restore. Normal manual fullscreen controls remain independent.

## YouTube comment availability (2026-12-31)

When no rows are loaded and a unique visible entry explicitly reports disabled, YouTubeComments returns a JSON object with disabled set to true. A read after re-enabling returns an array again. Busy controls and ambiguous targets receive no click. The reveal path revalidates the same entry after scrolling.

## Load YouTube comments in the panel (2026-12-31)

YouTubeDiscussion offers an explicit Load comments action when empty. It requests one reveal and up to five reads under the existing timeout, account, generation and watch-page checks. Refresh remains read-only. Show comments on YouTube still dismisses the panel on success.

## iPhone fullscreen queue (2026-12-30)

The queue accepts an ended video only inside its own iPhone in-window presentation or inline. A fullscreen change invalidates completion. Cancel, Play now and repeat use the existing countdown. New-video navigation gets one fullscreen return attempt within 15 seconds, after a matching WKNavigation commits and playback starts on the exact URL. No forced play. Screen lock, tools, PiP and system fullscreen are excluded.

## YouTube search and queue reliability (2026-12-30)

YouTube queue completion and the final readiness check both use shownModal. A closed sheet permits eligible completion. Opening a sheet during the countdown prevents advancement. The document-start wrapper scopes the shared helpers to the bridge.

## Fullscreen caption clearance (2026-12-30)

InWindowFullscreen.js checks YouTube .caption-window rectangles on the existing controls timer. The script accounts for its prior offset, leaves provider translations untouched and releases its own offset when controls hide or fullscreen ends. Embedded text and system caption tracks are unchanged.

## Fullscreen control insets (2026-12-30)

The in-window column uses transparent top and bottom borders inside its border-box. Absolute controls use the padding box as their containing block, so padding alone would let them occupy the area reserved for native actions. Video stays fixed to the viewport.

## Portrait fullscreen header and footer (2026-12-30)

InWindowFullscreen.js reserves a footer for the 44 pt SwiftUI action row in FullscreenInfoOverlay. Keep the picture viewport-fixed. Only YouTube shows the main timeline clock and chapter. Portrait Share lives inside Playback. Preserve the provider exit button and omit the recommendation thumbnail.

## Landscape fullscreen controls (2026-12-30)

The page reports the viewport width, the left edge of the first visible top control and `margin`, the left edge of the leftmost visible control. Controls 16 pt or smaller in both dimensions are not counted, because YouTube's screen-reader-only "Hide player controls" button sits at (0, 0). In landscape, `headerWidth` places the header in YouTube's top strip, centred on its row and ending `rowGap` (12 pt) before it. This needs the row to be right-anchored, the measurement current, and at least 160 pt of width. Otherwise the header sits below the provider band. Both overlay rows use `margin` as their leading inset. The provider owns the landscape clock. Elapsed and remaining time can be toggled inside the precision panel.

## Shared autoplay deadline (2026-12-30)

An emptied source and a replacement element share the recovery interval starting at the first loss. An empty placeholder cannot stop the clock. A single replacement with currentSrc, srcObject, an assigned src or a source child clears the pending recovery. Each subsequent independent loss starts a new interval. The initial presentation can precede source selection.

## Reused fullscreen video elements (2026-12-30)

A tracked video that emits emptied without a media resource gets five seconds to recover. The timer rechecks the same element and source assignments, including source children and srcObject. A recovered source, different player or fullscreen exit cancels the old deadline. Waiting and stalled events alone never start it. Other page videos cannot invalidate the fullscreen timeline or undo by loading.

## Bounded autoplay recovery (2026-12-30)

The first loss of video starts both recovery timers. At 1.5 seconds an empty player exits unless the fullscreen root has aria-busy set to true. At five seconds an unresolved player exits even if it remains busy or multiple candidates remain. DOM churn and repeated fullscreenchange notifications do not extend the interval. A single replacement or an exit clears both timers. These thresholds are provisional until device testing.

## Fullscreen autoplay recovery (2026-12-30)

During iPhone in-window presentation, a MutationObserver watches direct child changes along the player path. It follows reparenting and rebuilds wrapper sizing around a replacement video. If the player survives but video disappears, a 1.5-second grace period allows autoplay to replace it. During that gap the observer watches the player subtree. Ambiguous candidates keep transport unavailable until a single video remains. Exit disconnects the observer and cancels the timeout.

## Fullscreen panel lifetime (2026-12-30)

Each timeline uses a positive JavaScript-safe integer identifier independent of URL and document counters. Panel requests require a matching identifier and page. A missing eligible video, unavailable range, change of live status or nonoverlapping interval invalidates it. Overlapping DVR updates preserve the binding and Go Live uses the latest edge.

## Fullscreen playback changes during gestures (2026-12-30)

The precision panel consumes the current timeline identifier before assigning currentTime. Playback transitions and seeks invalidate the identifier even if the same video remains open. Temporary speed holds claim ownership before setting the rate, accept their own 2× event and yield if a different speed arrives. Horizontal seek feedback retains fractional seconds.

## Fullscreen seek and hold recovery (2026-12-30)

The in-window script retains the latest eligible jump for three seconds and accepts its original timestamp once. The video, resource and page must still match. A subsequent seek or presentation change invalidates the offer. Early pointer capture loss cancels an active hold. Implicit release after pointerup leaves completed taps intact.

## Local movies and compatible web player gestures (2026-12-30)

Library options on iOS let the user open one movie in Files. The local reader uses AVPlayer and AVAssetImageGenerator only for the selected file and releases security-scoped access at teardown. It refuses concurrent provider sessions and offline audio, pauses on scene inactivity and closes on Focus, app lock or another player. Frame controls follow the ready item’s capabilities. The user selects Inspect frames to scrub with a preview. Remote pages stay in WebKit. The YouTube panel uses available chapter cues and named media tracks. No media streams are extracted.

## Fullscreen playback tools (2026-12-30)

The sliders button opens a modal using the existing in-window player. Precision scrubbing previews locally and commits once to the same page, presentation, media source and seekable interval. Go Live uses the latest contiguous DVR range. The panel also exposes Fit, Fill, available playback tools, measured resolution and rate, screen brightness, system volume, gesture settings and orientation lock. Mini Player, eligible PiP and AirPlay, chapters and Up Next use existing actions after confirmed exit. Handoffs expire after two seconds and recheck session, page and active state. iPad and other providers keep system or site controls.

## Shape-aware YouTube full screen (2026-12-30)

iPhone YouTube only (`WebModel.keepsVideoFullscreenInWindow`); iPad keeps WebKit's native fullscreen and never forces rotation. The player is always the same page video in the same WKWebView; modes only change presentation.

- `PlayerStateMachine` (mini, inline, landscapeFullscreen, portraitFullscreen): mini and full screen pass through inline; one transition in flight; page truth reconciles and voids it.
- `OrientationManager` is the only orientation code. It owns the mask returned by the app delegate, calls `setNeedsUpdateOfSupportedInterfaceOrientations()`, then `requestGeometryUpdate` with an error handler. A refused rotation falls back to portrait full screen with a notice. Exit and dismissal restore portrait, holding the portrait mask until the phone is upright.
- `RotationPolicy`: after a button or swipe the phone's position is ignored until it matches.
- `GestureCoordinator`: priority seek bar > buttons > pinch > hold > double-tap > swipe > tap. Swipes are refused in the top 14% and bottom 22% bands, where the provider's buttons and seek bar sit.
- `FullscreenGestureBridge` adds a one-finger pan and a pinch to the web view, recognising alongside WebKit's own. The pan exits full screen past 30% or on a flick of 900 pt/s or more, and springs back otherwise. A new touch interrupts the spring. Pinch drives `VideoZoom` (PlayerPresentation.swift): continuous 1×–8× around the starting midpoint, with two-finger movement panning. The zoom is kept on release, and the zoomed picture is clipped (`clip-path`) to its own 1× frame, `VideoZoom.pictureFrame` (the video's shape fitted to the screen, 16:9 when unmeasured), so the visible box stays 16:9 with black bars. The offset is clamped so the picture always covers that frame. While zoomed, the one-finger pan moves the picture instead of swiping to exit. The coordinator sends `setZoom` coalesced (one call in flight). The page sets inline `!important` transform, transform-origin, clip-path and object-fit on the presented `<video>` only, re-applies it when YouTube rewrites the style attribute, restores the element's own transform on reset or exit, and reports the applied scale in `info().zoom`. The zoom resets on exit, a new picture, rotation, or a replaced element. Both orientations open on the whole picture (`object-fit: contain`); Fit and Fill stay as buttons in the ••• panel, saved under `fullscreenFillChoice`, and Reset Zoom heads its top row while zoomed.
- `InWindowVideoEngine` implements `PlayerEngine`: play, pause, relative seek and fill go through the standard media element; rate goes through the existing speed action. Quality and captions report unsupported because YouTube offers no page interface for them.
- `FullscreenInfoOverlay` (Phase 4, native extras only): a YouTube-style header at the top, with a bold title and the channel underneath as plain text with no buttons and no capsule. Above the timeline sit Undo Seek, the portrait time (tap toggles remaining, stored in `fullscreenShowsRemainingTime`) and the chapter. Below them is the floating translucent action bar:
  - Like, Dislike and Save press YouTube's own hidden `.fullscreen-action-menu` buttons. Like and dislike are the two `ytm-slim-metadata-toggle-button-renderer` toggles, with `aria-pressed` read back after a press. Save is matched by label, or is the second of exactly two plain buttons. These three show only when `ytcfg.get('LOGGED_IN') === true`. Save leaves full screen before pressing, so YouTube's playlist sheet is visible.
  - Comments leaves full screen (`leaveFullscreen(then:)`, shared with Save) and then opens `YouTubeDiscussion`, which only reads the inline watch page.
  - Share presents `UIActivityViewController` from UIKit with the clean `YouTubeShareTarget` link.
  - ••• opens the Playback panel. ••• opens the Playback panel (`toolsVisible`), which starts with Lock Screen and Rotate (when rotation is offered). There is no separate collapse, lock, adjustment or rotate button. The panel is an accessibility container with an escape action, and its Close button has the identifier `fullscreen-tools-close`. Exit goes through YouTube's button or swipe down. Values come from `info()`: `document.title`, the active chapter cue, and the watch page's owner channel name, falling back to `navigator.mediaSession.metadata.artist` because the landscape watch layout leaves the owner row out. The reply must match the current URL. Placement uses the bottom of YouTube's visible top controls and the top of its visible bottom controls. Without a measurement nothing is drawn. The overlay shows and hides with `showsRotateButton`. Channel and chapter selectors are unverified on live pages.
- Undo seek: the page reports a `seeked` more than 60 s from the last steady `timeupdate` on the same source (ads and live excluded). The chip lasts 3 s and `undoSeek` suppresses the next report.
- Screen lock: `FullscreenLockOverlay` takes every touch. The pan and pinch recognizers are disabled and physical rotation is ignored. Tap to Unlock shows on a tap for 2.5 s, or always with VoiceOver or Switch Control. Leaving full screen or dismissing the player clears the lock.
- Sleep timer audio fade: not possible. iOS ignores scripted `volume` on page media, and Apple's Safari media guide states that volume is always under the user's physical control. Rerouting YouTube's audio through Web Audio would risk background playback and AirPlay, so the existing timer pauses without a fade.
- Speed per channel: deferred until the watch page's channel reader (the full screen channel label) is verified live. A stale channel during same-document navigation would save speeds under the wrong creator.
- Not provided: native duplicate controls (YouTube's in-page controls are the player UI and must not be covered), inline swipes on the page, swipe up for related videos, right-edge volume swipes or frame stepping.

## YouTube playlists and repeat (2026-12-30)

My Playlists starts a session queue from saved watch IDs. Shuffle changes the playback copy only. Repeat All rotates selected cards to the tail. Repeat One rechecks the completed video and seekable start, consumes the completion token once and asks the same player to restart. Automatic actions keep the five-second foreground countdown, sleep deadline, owner and page checks. Provider autoplay may win and playback may require a tap.

## YouTube Creators (2026-12-30)

Creators reads rendered links on supported YouTube pages when opened or refreshed. Channel shortcuts rebuild mobile URLs from validated handles or channel IDs. Provider subscriptions open in the existing web view. Pins use the active account’s optional pinnedCreatorsData field and never issue subscription commands. For You promotes matches by handle or ID among the current page’s eligible videos. A handle and a channel ID for the same creator may remain distinct.

## YouTube chapters and bookmarks (2026-12-30)

Speed & Seek reads up to 50 unique chapter starts from a loaded chapter track or same-video YouTube marker cards. No track is enabled and no link is opened. A bookmark refresh checks the previous player token, page and source. Jump actions use the current seekable range and preserve pause state.

## YouTube Speed & Seek (2026-12-30)

The mobile watch sheet reads the current rate and seekable interval. Moving the slider or stepper changes only the preview. Jump submits a whole-second target inside the current interval. Each edit checks the inspected player, source, page and single-use token. Only inspection is retried after a jump. A four-second deadline discards late UI responses. Provider-handled gestures keep their own feedback. QuietFeed’s fullscreen fallback displays the signed skip and target time.

## YouTube Shorts transitions (2026-12-30)

With Hide Shorts off, the Shorts feed uses the fixed header and no app footer. The outer scroll view suppresses bounce while YouTube handles vertical swipes. After a recognized clip ID changes, stale progress and pause events wait for a fresh playing event. Native fullscreen recovery checks the original page path and source before replaying, and skips hidden Shorts or competing playback. Hide Shorts remains on by default.

## YouTube For You picks (2026-12-30)

For You ranks only the current page’s validated cards. It compares up to 12 queued titles and 12 My Videos matches from the latest 40 saves and 40 eligible active-account history rows. Both history preferences must allow history. Exact normalized channel matches outrank title overlaps of two or more distinct filtered words. Ties retain page order. Queued and matched library items are excluded. Play next inserts at the front without changing autoplay.

## YouTube queue autoplay (2026-12-30)

A completed YouTube watch player can supply a random token to the main-frame playback bridge. The page retains source and player identity. With autoplay enabled, the foreground inline view checks the same account session, queue head and page before and after WebKit validation. Cancel, timer expiry and a four-second validation timeout leave the entry queued. YouTube may navigate first or require a playback tap.

## Continue Watching (2026-12-30)

Explicit positions bypass preloaded pages. WebModel separates the initial request from live telemetry. YouTube watch restores validate the canonical link, generation and URL, then wait up to 20 attempts at 250 ms intervals for one eligible video. Hidden media, competing players, live streams, user interaction reported by the browser and navigation prevent a seek. Longer load delays may leave the provider position in place.

## YouTube mini-player controls (2026-12-30)

YouTube mini controls use two rows when at least 148 points wide and 96 high, otherwise a menu. Progress comes from PlaybackSnapshot. Ten-second skips require the same pinned watch video and stay inside its current seekable interval. They preserve pause state. Failed skips leave the mini-player open. All mini-video transport commands use one pending request, with a four-second fallback to the full page. Changing player, presentation or scene invalidates the pending UI response. The provider may still complete a dispatched action.

## YouTube fullscreen gestures (2026-12-30)

In-window iPhone YouTube watch pages support a passive double-tap fallback. The existing provider timeline handles precision scrubbing. The outer scroll lock remains active throughout fullscreen. See FULLSCREEN_GESTURES.md for gesture limits.

## YouTube Up Next (2026-12-30)

YouTube Up Next reads rendered cards on demand in the isolated WebKit world. It starts near the scroll position and offers up to 12 unique watch videos. Native code validates IDs, reconstructs mobile watch URLs and checks ownership before presenting results. The existing artwork setting gates thumbnail downloads. Adding a card leaves playback untouched. The queue is session-local with optional automatic advance.

## Dropped page connections (2026-12-30)

PlatformScreen supplies the current path when a WebModel attaches and on network changes. LoadFailurePolicy treats a lost URL connection with a known online path as transient, using the existing two- and six-second delays. An offline path suppresses transient retries. Explicit data restrictions retain offline handling. The pending task checks cancellation, generation, loading state and path before reloading. New provisional navigation invalidates old retries. This applies to failed page loads only.

## Foreground mini-video recovery (2026-12-30)

WebModel requests PiP exit on foreground entry. PlatformScreen owns the only passive mini-video check, sampling once per second and expanding after two consecutive misses. A valid response resets the count. Scene inactivity, PiP, fullscreen, an active tab or a different player or generation invalidates the monitor. Manual transport actions remain separate.

## Stalled interruption recovery (2026-12-29)

InterruptionResume.js races each play promise against a four-second page timer. It clears the timer and checks ownership before reporting a result. A still-paused timeout follows the existing manual Play fallback. An unpaused pending request leaves updates to provider events. Neither path arms a retry. The timer cannot cancel the original provider command and can be delayed by WebKit suspension.

## Interruption retries (2026-12-29)

WebModel passes one UUID per recovery and the attempt index to InterruptionResume.js. A rejected play permits only the next scheduled attempt on that element, source and page. Missing or competing players during a retry return superseded. The marker is held on the element and cleared on success or final rejection. A first attempt still selects the sole eligible player.

## Stalled music skips (2026-12-29)

One four-second foreground timer spans the skip and the following inspection. Returning to the foreground starts a fresh interval. A timeout checks request identity, player, session generation and minimized state before expanding. Late responses cannot update the expired dock. The original provider action may still finish.

## Music dock refresh after skips (2026-12-29)

The dock blocks token-bearing commands while sending a skip and awaiting the next successful inspection. A revision restarts the existing polling task after the result and discards older reads. Failed skips release the gate immediately. Expansion clears the gate. A provider may still report unchanged metadata.

## Seeking across track changes (2026-12-29)

A YouTube Music dock skip invalidates the current snapshot immediately before the provider click. This rejects outstanding commands until the next inspection. Missing or disabled skip controls leave the current token intact. The Swift slider displays and commits a drag only for its own token. A fresh inspection does not establish that the provider finished loading a new track.

## Playback ownership fixes (2026-12-28)

`PlayerAction.js` distinguishes missing title nodes from competing title nodes: only missing metadata can use Media Session fallback. `InterruptionResume.js` is the shipped resume attempt; after play resolves or rejects it rechecks page/source/eligible-player ownership. A `superseded` result returns from WebModel recovery without retry, failure diagnostics or a paused callback. Initial unavailable-player and ordinary rejected-play handling remain unchanged. This does not establish physical-device interruption recovery or resolve QF-249 live inspection.

## Fullscreen seeking (2026-12-26)

[Fullscreen architecture](../FULLSCREEN_ARCHITECTURE.md) covers presentation ownership, reversible scrolling restrictions and device checks.

## QF-248 — Restored music dock (2026-12-25)

Leaving minimized mode requests focus on the mounted header or immersive Close button. The request counter changes only for the current provider while active and outside fullscreen and search. Initial page presentation and layout changes do not increment it.

Recovery checks cancellation, session generation and model identity after inspection. The dock requests focus on appearance using Play/Pause or, at narrow widths, the Music controls menu. Ordinary metadata refreshes leave focus alone.

Music restored by `PlayerSession.close(restorePreviousMusic:)` arrives minimized without `dockState`. The recovery panel offers Expand and Close while `PlatformScreen.adoptRestoredMusicDock` fetches the track (five attempts, 600 ms between requests). The page expands after the final miss or after four uninterrupted foreground seconds, whichever comes first. A separate task enforces the deadline even if WebKit never replies. Both tasks restart when the owner or playback generation changes and stop when the panel disappears or the scene becomes inactive. The full-size docked `WebViewContainer` has interaction disabled so it cannot take taps outside the dock.

## QF-247 — Playback continuity after interruptions (2026-12-24)

**Ownership.** `WebModel` observes the audio session and resumes its own page; `PlayerSession` owns the retained-music stack (`suspendedMusic` → `close(restorePreviousMusic:)` → `unpark(resumeMusic:)`); `PlaybackStateMachine` holds phases. `PlaybackContinuity` (Web/PlaybackContinuity.swift) contains only the pure decisions and settings keys. No second coordinator was added.

**Flow.** `didBecomeInactive` (system source) / legacy interruption began → latch, remember whether media was playing and on which page. `resumptionRecommendation` / legacy ended → `PlaybackContinuity.decision`, whose order is: was playing → system recommends resume → setting on → YouTube or YouTube Music → not parked or tab → same page. Then `resumeAfterInterruption` runs `interruptionResumeScript`, up to three times. Only `rejected` permits another attempt. `playing`, `pending`, `timedOut`, `unavailable` and `superseded` end the loop. The native completion guard rechecks shutdown, parking, active-tab handoff, a new interruption, generation and URL after the asynchronous `play()` result, so a late success cannot be attributed to a replacement page. `didBecomeActive` clears a stale latch. Headphone removal (`oldDeviceUnavailable`) still pauses through `pauseForListeningBreak`, which invalidates every pending resume. Nothing resumes on the speaker by itself.

**Limits (by design or platform).**
- iOS does not report when another app merely closes. Without a resume recommendation, playback stays paused with the session intact (tap Play).
- Other providers own their transport and are not auto-resumed.
- Only one provider page is active: music pauses while another provider is open and returns when it is closed (setting on).
- No silent audio, polling or private call APIs. DRM, autoplay and provider restrictions are respected (a rejected `play()` is final after the bounded attempts).

**Physical-device checklist.** Simulator results for steps 9 (background only), 10 and the settings are in TEST_STATUS QF-248; all other steps are not yet run. Run on a signed-in iPhone, with YouTube Music, then YouTube, playing in the mini-player and also with the app in the background or locked:

1. Incoming call, declined: resumes from the same position.
2. Answered call, then ended: resumes.
3. Two calls back to back: resumes once, after the last one.
4. Paused by you before the call: stays paused.
5. FaceTime audio call: resumes.
6. Siri request: resumes.
7. Alarm or timer: resumes.
8. Spotify or Apple Music plays, then stops: stays paused. Play in the mini-player continues from the same position.
9. Voice search used, then back to background: playback continues in the background (regression for the latch).
10. Facebook opened from the music, then closed: music resumes in the mini-player. With the setting off: stays paused.
11. AirPods removed: pauses and does not resume on the speaker.
12. Bluetooth speaker or car connected: playback continues on the new route.
13. CarPlay connected or disconnected: audio follows the route, and no video appears in CarPlay.
14. Lock Screen and Control Center play/pause stay in sync with the mini-player.
15. Settings → Playback Continuity → Resume After Calls off: stays paused after a call.

## QF-243 — Unambiguous music track metadata (2026-12-21)

Music dock metadata no longer chooses the first DOM node when multiple title candidates are visible inside the selected player bar. A single candidate remains usable even when a compact provider layout hides it; multiple candidates require exactly one visible node. Ambiguous overlap invalidates inspection and control ownership until the provider retires or hides the stale row.

## QF-236 — Playback message WebView ownership (2026-12-20)

The playbackStatus bridge now requires both the owned WebModel WebView and its main frame before updating AirPlay state, playback position, metadata/album, persistence callbacks, diagnostics or coordinator phase. A stale or auxiliary WebView cannot attribute its media event to the active page URL. The page message payload and privacy boundary are unchanged; live WebKit/navigation timing and native history accuracy still require device validation.

## QF-234 — YouTube retained player and panel ownership (2026-12-20)

YouTube speed enumerates distinct videos under every recognized watch-player ID rather than the first matching root. The existing primary-video preference, preview/ad filtering, visibility and media readiness remain in force; the generic player fallback is used only when no watch root exists. YouTube queue and YouTube Music queue/lyrics require a unique eligible visible button; only when no such button exists may Music use a unique matching provider tab. Ambiguous actions return unavailable without clicking; selected/expanded controls are not clicked again. This is a local DOM ownership guard, not native or live provider verification.

## QF-232 — Retained player accessibility and failure-state ownership (2026-12-20)

The existing new-player visibility guard includes aria-hidden=true on a player or ancestor; it does not newly gate ordinary retained-owner updates, sole streaming startup or valid pins. Delayed explicit playing/pause events and progress cannot publish playing/paused when the media element still carries an error, so a failed contender cannot take over and the existing error report is not overwritten. Recovery after the error clears uses the existing public media events. No inferred cause, playback manipulation, new diagnostics payload or native state machine change.

## QF-230 — Unambiguous music transport ownership (2026-12-20)

The music dock selects one unique shown, eligible toggle across its recognized player roots and accessible open shadow controls. Marked previews, ads and form controls are excluded. Nested root aliases with the same control count once; distinct simultaneous controls invalidate the snapshot and reject commands until unique ownership returns. Within that owner, duplicate eligible skip controls are unavailable, without blocking a unique toggle. Provider controls and native navigation remain untouched. This is a local ownership guard, not a stable track identifier or live provider validation.

## QF-229 — Music catalog metadata and preview ownership (2026-12-20)

Spotify, Pandora and Amazon Music now share the existing explicit preview marker exclusion and recycled-owner/pin release logic with reviewed streaming providers. A recycled owner resets AirPlay availability; unrelated marked previews do not take ownership. Real unmarked replacements still take over and music audio can continue while browsing. No changes to player controls, user data, route binding, or YouTube Music Media Session snapshot behavior.

## QF-228 — YouTube video aliases and terminal identity (2026-12-20)

For YouTube and YouTube Music, keep the last recognized video key associated with an adopted owner or actual playing event. A final ended/paused/timeupdate report is suppressed only when that key and the current recognized key explicitly differ. Same-ID aliases and ordinary continuous progress remain valid; unknown routes do not imply an identity mismatch. No page URL parsing on ordinary retained-owner timeupdate for this guard. This is conservative completion attribution, not proof of source identity or correction of nonterminal history attribution.

## QF-227 — Final playback position and completion reporting (2026-12-20)

An ended media owner can report terminal timeupdate/pause/ended even when media.paused is false. PlaybackStatus uses the existing paused message with paused=true, actual finite position and duration, never a synthetic completion percentage. It bypasses regular progress throttling and deduplicates successful equal-position terminal reports; replay/seek, reload and owner changes reset the marker. A failed delivery can be retried. An explicit end event also resets AirPlay as before. Ownership, recognized route and ad/preview guards prevent wrong-player completion; unrecognized route changes and actual library persistence still require native verification. No new native playback phase or storage behavior was introduced.

## QF-226 — Playback failure ownership and terminal event accuracy (2026-12-20)

PlaybackStatus failure/buffering events before a connected owner exists require a sole player or valid pinned player. Competing elements have no established ownership, so their startup failure is not attributed to the programme. Established-owner and route logic remains intact, including hidden sole startup and detached-owner replacement. Explicit preview/ad-marked buffering or failure is ignored across providers, error-state progress is rejected, and ended/errored media cannot be reported as buffering. A true playing event after recovery still reports. Error detail is whitelisted to numeric HTML MediaError 1–4, otherwise 0; provider error messages remain unread. No provider media actions, storage or DRM changes.

## QF-225 — Explicit passive video state and isolated PiP evidence (2026-12-20)

Passive video health now differentiates ended/errored media from ready paused and not-ready states, with viable visible media taking precedence. It does not infer provider DRM, credentials or causes from text and does not modify playback or active diagnostic events. The isolated page check cannot assume page-world pin ownership; marked mini-player DOM without accessible ownership yields no positive PiP evidence. Active handoff behavior is unchanged.

## QF-224 — Passive PiP and handoff eligibility (2026-12-20)

The active PiP bridge reuses its existing selection logic in ClosedDialog.js with PageCheck. Only the selected player is evaluated for a callable public WebKit/standard API; actual WebKit mode support must return true. A throwing capability probe fails closed, and unsupported selection does not detach or set up presentation ownership. Supported handoff still verifies the presentation result, source/session pin and lifecycle events. Native WebKit behavior is unverified.

## QF-163 — Coherent music dock metadata (2026-12-19)

The shared PlayerAction dock (Spotify, Pandora, Amazon Music, YouTube Music) prefers the DOM player title and its fields. A trimmed nonblank matching session title, with no explicit conflict between available artists, permits filling missing artist/artwork; a missing DOM title uses session-only fields. Blank artwork entries are skipped; missing data remains empty. Matching strings are a compatibility heuristic and cannot disambiguate all same-title tracks. The token still follows the existing player/control/media identity checks, and navigation alone does not stop continuous music. No media commands, route policy, credentials or history storage changed. Native history can still associate playback with a browsed recognized page rather than a continuously playing item; accurate track identity and callback ordering require further evidence and device validation.

## QF-151 — Twitch live, VOD and clip playback ownership (2026-12-19)

Twitch now shares the streaming route/preview/visibility and recycled-pin status guards. On its registered domain compare recognized videos/clip marker plus ID (as in WatchLaterHandoff) or fall back to the pathname; clips.twitch.tv uses the standalone clip pathname. The guard ignores query, fragment and trailing slash changes, including same-page chat presentation, while requiring fresh playing after switching known content or browsing paths if the old player remains connected. A current hidden owner remains eligible to report progress. This does not pause, start or reroute media. Actual path-based chat navigation and continuous live changes without a new playing event may defer status; the provider-owned background audio policy is unchanged and live behavior remains unverified.

## QF-150 — Apple TV, ZEE5 and Crunchyroll playback ownership (2026-12-19)

Extend streaming preview/visibility, route and recycled-pin guards to zee5.com, tv.apple.com and crunchyroll.com. Apple TV and ZEE5 compare full path; Crunchyroll compares the last recognized watch/series marker plus ID using the same ID parser as Tubi/Pluto and falls back to the full path on catalog or unrecognized routes. A display slug change for a matched ID does not require a new playing event; changing watch to series or changing ID does. Tubi/Pluto retain their unknown-guide exception. No new authentication, DRM, controls or routing capabilities are introduced. Actual provider navigation/event timing and same-path episode transitions still require device checks.

## QF-149 — Regional on-demand playback ownership (2026-12-19)

The registered aha.video, etvwin.com and sunnxt.com hosts now use the shared streaming route/preview/visibility and recycled-pin guards. Use the complete pathname rather than the final episode slug, since WatchLaterHandoff also retains parent identity for these providers. A catalog path change receives the same stale-status guard as an episode change; ordinary query, fragment and trailing-slash changes do not. Actual fresh playing can establish a reused or replacement owner. The bridge does not modify media, account state or provider controls. Same-path episode navigation and native route/metadata timing remain device-dependent.

## QF-148 — Live guide and on-demand playback ownership (2026-12-19)

Tubi and Pluto TV use the streaming preview/visibility and recycled-pin guards. Their local route key follows the existing WatchLaterHandoff markers (Tubi movies/tv-shows; Pluto live-tv/movies/episodes) with a recognized ID, ignoring slug, query and fragment changes. A URL with no recognized ID permits a retained owner's status and does not clear its last known key; a different recognized ID requires fresh playing when the old owner remains connected. The bridge never changes the provider's media or controls. Unknown live paths and same-series episode IDs cannot establish distinct ownership; a continuous channel change without a fresh playing event may defer status until the provider emits one. Actual provider route/event timing and native history remain device checks.

## QF-147 — Streaming preview and pin recovery (2026-12-19)

Hulu, HBO Max/max.com, Paramount+ and Peacock primary playback domains now share the QF-146 route and preview ownership guard. Broader affiliated account/content domains are not newly classified as episode playback hosts. If an active owner becomes an explicitly marked preview, status processing releases it and clears its routed-video flags once before inspecting replacement events; a pin on that preview no longer suppresses replacement status, consistent with the existing MiniVideoStatus preview rejection. The bridge does not change the pin object, media, subtitle panels or provider controls. This permits progress-only recovery when the old preview remains connected and emits no event. Active subtitle-dialog playback updates, ordinary URL tracking/fragment changes and startup diagnostics remain covered. Same-path/source unmarked recycling and actual WebKit recovery remain unverified.

## QF-146 — Streaming episode playback ownership (2026-12-19)

For Netflix, Prime Video (including registered Amazon domains) and Disney+ streaming hosts, PlaybackStatus extends the existing pathname ownership guard; Prime includes the episodeId or asin query value and its kind in the local route key, ignoring other query parameters and fragments. While an old owner remains connected, non-playing/progress events cannot report against a changed route; fresh playing establishes ownership and refreshes the reporting interval. A detached old owner still permits existing replacement startup diagnostics. Explicitly marked previews cannot report episode status; when the current owner is recycled into a marked preview the bridge clears its route once and releases its reference. Hidden competing takeover candidates are rejected without rejecting sole startup or current owner updates. No provider video is paused, restarted, sought or modified by these guards. Unmarked previews, same-path/same-source recycling and actual metadata timing remain device-dependent.

## QF-145 — YouTube and Music retained-player ownership (2026-12-19)

YouTube Music PlayerAction enumerates the existing main-player selectors, excluding marked preview and ad candidates from native dock seeking. A sole candidate remains eligible in hidden audio mode; for multiple candidates use a unique running/rendered candidate where unambiguous, and refuse direct seeks when hidden running and visible paused players conflict or multiple candidates remain. Existing provider-button transport is still available. PlaybackStatus checks the pin against its invalidation flag, connected element, original page URL and exposed source before suppressing sibling events; a stale pin no longer blocks replacement status. YouTube hosts reject marked preview takeover without touching media playback. These guards do not prove identity of unmarked players or solve stale provider metadata timing on same-source/same-URL recycling; device checks remain necessary.

## QF-144 — Facebook Reels transition ownership (2026-12-19)

Facebook Reels now binds autoplay-rejection fallback and deferred pause classification to the current session, video node, exposed source and pathname. Fallback additionally requires a visible active reel, no sheet/fullscreen and no user pause; late rejection cannot restart a retained Home or replacement reel. Retry installs one cancellable metadata listener before load, validates the same ownership/visibility before restoring, and removes it on replacement, another retry, load failure or teardown. The Reels play listener and status reporter reject events off the Reels path even before delayed history sync. PlaybackStatus also includes facebook.com in its post-path and takeover visibility guard. These are fixture-backed safeguards, not proof of per-item identity within a same-path/same-source recycled player or live WebKit behavior.

## QF-143 — Social post playback ownership (2026-12-19)

For X/Twitter, Threads and LinkedIn hosts, PlaybackStatus remembers the post pathname locally (trailing slash normalized; query/fragment changes do not invalidate ownership). After a path change, only a fresh playing event can establish the new route; delayed progress, pause, buffering, error and non-reset wireless events from retained players cannot report against the new post. On takeover, reject explicitly hidden/inert, display-none, visibility-hidden/collapsed and fully transparent ancestors unless the media is the existing mini-player pin. The current owner can still report pause/error on its own path. This does not establish per-post identity within a single feed URL or prove live provider metadata timing. No content, playback commands, account sessions or source URLs are changed. Six regression and four compatibility fixtures pass.

## QF-142 — Feed playback status ownership (2026-12-19)

PlaybackStatus ignores nonowner pause, buffering, error and paused-progress events while an established player is connected, even when paused. A playing event can take over; an unpaused progress event can recover ownership only when the previous player is not running. Initial sole-player seeks and startup diagnostics for a sole replacement after removal are preserved. Ownership changes and loadstart/emptied on the current element refresh the five-second progress interval and page metadata signature. The bridge rejects disconnected targets, uses local weak references, and does not start or stop provider videos. Nine new Instagram/TikTok/Reddit fixtures and two compatibility cases pass; actual feed behavior and history accuracy require signed-in device checks.

## QF-141 — Music dock and background audio ownership (2026-12-19)

Music dock transport remains provider-owned. When audio is exposed in the document, compare observed element references and source URLs locally, preferring active audio and falling back to a sole candidate. Explicit previews and ad containers are excluded from this ownership signal. Same-source loadstart/emptied on an observed element invalidates the token. Providers with detached or opaque media retain the existing DOM-control and metadata checks. One per-document background resource event guard deletes only the reloaded media's snapshot; fresh captures can observe current playback. No provider playback is forced, and source URLs are not returned to Swift. The nine regressions cover Spotify, Pandora and Amazon Music; live provider behavior remains unverified.

## QF-FB-REELS-002 — Full-screen Reels pager (2026-12-18)

`FacebookReels.js` marks Facebook's nearest y-snapping ancestor of the active video with `data-quietfeed-reel-pager`. It uses `scroll-snap-type: y mandatory`, children `start`/`always` with border-box sizing, `overscroll-behavior-y: contain`, `scroll-behavior: auto`, no horizontal overflow and `touch-action: pan-y`. `data-quietfeed-reel-sheet-open` stops the list scrolling while a provider dialog is visible.

Height comes from `visualViewport.height`, falling back to `innerHeight`, and is recomputed on window and visual-viewport resize.

Choosing the active reel:
- During a swipe (140 ms after the last scroll event, or until `scrollend`), the current reel holds while at least 20% visible.
- A new reel takes over at 60% visible while a swipe is still settling, and at more than 50% once it has settled.
- An open sheet always holds the current reel.

IntersectionObserver (thresholds 0, 0.2, 0.5, 0.6, 1) observes each video once and only schedules the same rAF-batched choice. Facebook's Reels title bar is hidden whether or not the height fit applies, measured once per frame shape. Stopping pauses the active reel, disconnects observers, clears timers and removes every mark and style.

Swift side:
- On Reels, `PlatformScreen` never shows the header or tab bar. A tap toggles `FacebookReelControls` for 3 s.
- Back calls `WebModel.leaveFacebookReels()`, which goes to `FacebookReels.exitIndex(in:)`, the latest non-reel Facebook entry, or loads Home. A shared single item still uses `goBack()`.

## QF-125 — Music navigation during edits (2026-12-17)

PlayerAction uses shownDialog for queue, library, playlists and stations where supported by Spotify, Amazon Music and Pandora. This covers dialog and alertdialog roles without aria-modal. A sheet fading in still blocks navigation. A fully faded, untappable sheet releases it. The additional check does not run during track inspection or transport commands.

## QF-121 — Facebook Reels Like confirmation (2026-12-17)

Before a double-tap Like, the Facebook bridge checks for one visible, enabled button. It rechecks after synthetic pointer and mouse events and stops if the control changes. During the 2.5-second confirmation window it suppresses duplicate presses on the pending Reel. A replacement button may confirm only within the same active item, video, source and path. A loose Unlike label cannot confirm.

## QF-120 — YouTube fullscreen exit (2026-12-17)

The mobile YouTube bridge observes DOM removal only during native fullscreen. It checks the current video after synchronous DOM moves and ignores presentation events from other videos. HTML fullscreen still keeps the bars hidden independently. The bridge does not seek, reload, change scroll position or close native controls.

## QF-119 — Picture in Picture handoff (2026-12-17)

Picture in Picture checks all document videos for WebKit fullscreen and existing Picture in Picture before requesting presentation. A mini-player handoff requires the original connected video, source, page URL and marker. If the player pauses, disappears or becomes ineligible, no other feed video is substituted. Provider permission checks remain in effect.

## QF-108 — Facebook Reels gestures and comments (2026-12-14)

Facebook Reels requires two short single-touch taps on the same video, source and path. Movement beyond 32 CSS pixels, cancellation, a dialog transition or a new active Reel clears tap state. Comment recovery checks the same identity and requires more than half the video area in the viewport. Hidden, inert and aria-hidden items are excluded. Source and path stay in page memory. Reuse with identical source, path and element may be indistinguishable.

## QF-107 — Search and navigation recovery (2026-12-14)

YouTube speed changes prefer the movie_player container over feed players. Only a single eligible main video or a single unambiguous fallback receives a speed change. Marked previews and ad containers are excluded. Real player transitions need device verification.

## QF-106 — Chat and playback transitions (2026-12-14)

Twitch excludes .ad-interrupting as well as .ad-showing when taking and consuming a background playback snapshot. Streaming shortcuts recheck these markers on the control and associated video before acting. These checks do not pause, resume, seek or skip provider media.

## QF-FB-REELS-002 — full-height snap alignment (2026-12-14)

`FacebookReels.js` identifies the direct child of Facebook's vertical snap list for every Reel and sizes those items—not only same-height descendants—to the current viewport. It applies mandatory start/always snapping and, after a fit change, aligns the list to the active item's offset once. The normal scroll path returns early and does not force `scrollTop` during a person's swipe. Synthetic layout fixture passes; signed-in device behavior remains pending.

## QF-105 — Music dock controls (2026-12-14)

PlayerAction checks the title link locally, including query and hash changes, without sending the destination to Swift. Previous and Next use weak references alongside the play button. Changes in availability or button replacement require a new inspection. Encoded account paths, hash routes and credential or payment fields invalidate pending commands. Hidden credential fields may also suppress controls. Indistinguishable track changes between checks remain possible.

## QF-104 — Mini-player transitions (2026-12-14)

Mini mode declines entry if any document video reports fullscreen or Picture in Picture through WebKit, including when the document flags lag. Streaming sessions recheck loop, .ad-showing and .ad-interrupting on the pinned element during status and toggle checks. Invalid checks return false without skipping or seeking. Non-streaming loops remain eligible. URL eligibility is unchanged.

## QF-098 — Video playback transitions (2026-12-14)

PlaybackStatus tracks the latest playing element weakly. Late pause, progress, error and buffering events from another element cannot supersede a still-playing owner. A connected pinned video takes priority. Rejected progress events leave the reporting interval available for the active element. MiniVideoStatus rechecks the same selection after play resolves and declines controls during fullscreen, PiP or marked previews. Background entry discards snapshots after a mini-player session change and checks Twitch preview markers again. Instagram keeps its own controls. No provider gained new background playback eligibility.

## QF-097 — Music dock command stability (2026-12-14)

PlayerAction generates an opaque token on inspection and retains one snapshot with weak references to the player bar, toggle and applicable video. A new document, pagehide, observed missing player, restricted route, changed track identity or replacement player invalidates the old command. Ordinary clock progress keeps the token stable. An observed transition from song A to B and back to A produces a fresh token. Changes that happen entirely between observations with identical elements and metadata cannot be distinguished. This check prevents stale UI actions within the page and does not authenticate a provider account.

## QF-094 — Phase 9 adaptive layout (2026-12-14)

MiniPlayerLayout.Window uses the current bounds to constrain a 16:9 video and the drag limits. Music controls stack in narrow windows or at accessibility sizes. A compact fallback keeps expand, play or pause, and close available when space is limited. Native resize testing remains pending.

## QF-091 — Phase 8 platform health (2026-12-13)

Open Platform Health and choose Check current page. WebModel inspects the current main frame in an isolated WebKit content world. It returns only fixed boolean signals for visible controls, media state and filter markers. It skips recognized sensitive pages and obstructed states. No actions are invoked. Page observations do not enter the ledger or exported summary. Hidden players, cross-origin frames and custom controls may be missed. A detected PiP API does not establish permission. Recovery suggestions stop at a later navigation or successful playback event.

## QF-089 — Phase 6 system playback (2026-12-13)

System PiP requires a playing, visible video, a supported provider and an observed presentation change. YouTube Music targets its main video player. The request ID scopes callbacks to one presentation. Closing PiP in the background pauses only the same video after a short delay. Foreground return detaches the observer and restores the inline player. Twitch background entry checks a recognized channel or video URL and a still-playing audible source. QuietFeed does not restart Twitch playback or take over its interruption recovery.

## QF-088 — Phase 5 streaming mini-player (2026-12-13)

PlatformPlaybackCapabilities.streamingVideoIDs lists the 16 streaming services. Use validated title URLs or a Twitch channel URL for in-app minimization. Live channel eligibility does not create resume history. The bridge keeps a weak reference to the selected video and checks its source, document URL, visibility and playback state before acting. Two consecutive failed foreground checks restore the full page. A rejected playback command expands immediately. The app never clones a video or requests a stream URL.

## QF-087 — Phase 4 music controls (2026-12-13)

PlatformPlaybackCapabilities.musicDockIDs controls in-app music presentation. WebModel looks for a supported transport and title on the configured host. The bar uses provider buttons for track changes and respects disabled skips. The time display is read-only on Pandora and Amazon Music. Missing times leave the clock hidden. Only YouTube Music has a seek slider. The lock-screen fallback remains separate.

## QF-086 — Phase 3 streaming and social controls (2026-12-13)

On streaming video pages with hidden navigation, the top-right Page Shortcuts button remains available outside native fullscreen. It can locate Continue Watching, Watchlist, Episodes and Live TV. Audio & Subtitles, Skip Intro, Skip Recap and Next Episode require matching site controls. Discovery alone never clicks or changes playback. New documents and replaced controls require a fresh scan.

## QF-085 — Phase 2 playback and search (2026-12-13)

MusicDock reads the active provider page while minimized in the foreground. Track commands carry the observed track token. YouTube Music seeking requires an active seekable range. Spotify uses website controls and a read-only clock. YouTube Up Next is an in-memory list with optional automatic advance. Selecting an item navigates to its page. The queue stays separate from YouTube’s own queue.

## QF-083 — Search privacy, library and playback (2026-12-13)

Set a 5–90 minute sleep timer in the platform filters or Settings. It pauses the current web session. Switching pages or accounts cancels it and iOS suspension can delay it. Losing an audio output pauses web playback. Voice input preserves active playback when restoring the audio category.
YouTube, Tubi, Pluto TV and Twitch can request Picture in Picture for an eligible visible playing video. Provider permission and iOS support are required. Device testing remains pending.

## QF-SEARCH-082 — Search and media controls (2026-12-13)

The in-app mini-player chooses visible video using playback state, audibility and viewport overlap. A delayed result cannot minimize a different session. Returning without eligible video restores the full page. YouTube and YouTube Music retain their existing continuation path with single-use, source-matched snapshots. Spotify, Pandora and Amazon Music can keep an active audio session only while the provider continues audible playback. No new system Picture in Picture path is claimed.

## QF-VIDEO-067 — universal full-screen video surface (2026-12-12)

All providers in `WebModel.videoPlatformIDs`, plus Instagram, Facebook and TikTok, use the edge-to-edge video layout after the playback bridge reports active or paused media. Known Reel/watch URLs still transition before the first playback event. Provider home/catalog pages remain normal until actual media is detected. Playback controls remain provider-owned so QuietFeed does not duplicate play/pause, seeking or progress UI; music-only providers are excluded. Runtime behavior remains pending.

## QF-SOCIAL-065 — Reel playback overlay (2026-12-12)

Social video pages for Instagram, Facebook and TikTok keep their provider-owned full-screen media, swipe navigation and playback controls. QuietFeed adds no duplicate play/pause, seeking or progress overlay. Runtime behavior remains pending.

## QF-GLOBAL-SKIPPER-021 — terminal shutdown regression fixture

Fixture `978a510` exercises repeated shutdown, rejected new authentication tabs and popups, late removed-tab callbacks and pending auth-check cleanup. Existing production code unchanged. Fixture not compiled or executed; signed-in device validation remains pending.

## QF-GLOBAL-SKIPPER-013 — media error code capture (QF-015 groundwork, 2026-12-10)

The native playback bridge now sends the standard `MediaError.code` (1-4, never the message) with `error` status. `WebModel` records the existing `provider playback failed` outcome plus one detail outcome (`media error: aborted/network/decode/source not supported (n)`); other codes are ignored. Details appear in the copyable diagnostics summary but are not error outcomes, so Platform Health counts are unchanged, and user-facing text is unchanged until device signals justify classification. DRM refusals (EME) and provider-specific states are not captured by this. New `MediaErrorDiagnosticsTests` (9 cases). Validated (QF-GLOBAL-SKIPPER-014): build passed; MediaErrorDiagnosticsTests 9/9 and Platform Health suites pass (22/22).

## QF-GLOBAL-SKIPPER-009 — Prime stall recovery strip (2026-12-10)

The engine's existing Prime `deadlock-suspect` check (media playing but not advancing for 10 s) now also posts `primeStall` from the main frame, and `deadlock-cleared` posts it inactive. `WebModel.primePlaybackStalled` accepts it only from the main frame on Prime and resets on navigation, shutdown and process termination. The expanded Prime player shows the existing recovery strip ("Playback stuck": Reload page, Safari) for a stall as well as native buffering. Motivated by a simulator log with `stalled` but no `waiting`, where no recovery was offered. Nothing reloads, seeks or resumes automatically; the stall itself is not fixed. One JS fixture added; 4 related Prime fixtures pass locally. Xcode live diagnostics clean; no native build or test run (not authorized). Device behavior unverified.

## QF-GLOBAL-SKIPPER-007 — auth probe lifecycle test seam (2026-12-10)

`WebModel` exposes a read-only `hasPendingAuthCheck`, a `private(set)` `authCheckGeneration`, and an internal (was private) `checkProviderAuthStatus` so tests can schedule a sign-in check without a live page load. Probe behavior is unchanged. New Swift Testing suite `AuthenticationProbeLifecycleTests` (5 tests, synchronous, YouTube Music probe) covers supersession, navigation start, shutdown, web content process termination and a platform without a probe. Xcode live diagnostics report no issues in both files; no build or test run (not authorized), so the suite has never executed.

## QF-GLOBAL-SKIPPER-006 — asynchronous lifecycle review (2026-12-10)

Static review of `WebModel` delayed work after `3141dbe`. Auth probe, load watchdog, retry, Prime PiP close and Prime frame sync tasks are each cancelled in `shutdown()` or guarded by a generation/revision that shutdown advances; none can write state after teardown. Diagnostics stay bounded (status word, fixed outcome names). Residual: `startPictureInPicture` (YouTube, user-initiated) has no teardown guard but only evaluates JavaScript and reports to its caller. No native fixture added: the probe path is private and reached only via WebKit navigation callbacks, so coverage needs an injectable probe trigger. No source change; no builds or tests run for this phase.
## QF-GLOBAL-SKIPPER-009 — PiP session identity and regression fixtures

Source `90ffd45` guards PiP request completions by WebView identity and playback generation. Fixtures `4cb4448` cover stale presentation events after closure and replacement in the existing playback state machine; they do not exercise the SwiftUI callback directly. No builds or tests manually executed; native compilation and device behavior unverified.

## QF-GLOBAL-SKIPPER-008 — observer and PiP shutdown guards

Source `eabfed2` rejects post-shutdown KVO and notification updates, foreground/background entry points and delayed PiP results (completion reports false), and prevents late background audio-session activation. Existing provider filtering and account stores unchanged. Static review only; native compilation, fixtures and device validation pending.

## QF-GLOBAL-SKIPPER-007 — authentication tab callback guards

Source `0979af3` rejects new tabs and popups after shutdown, popups from removed parent tabs, and finish/close callbacks from removed tabs. Sign-in rechecks cannot start after shutdown. Existing website data stores and provider filtering are unchanged. Static review only; no builds/tests manually executed; native regression fixtures and device verification pending.

## QF-GLOBAL-SKIPPER-005 — authentication probe lifecycle

Source `3141dbe` tracks the delayed authentication probe task, cancels and invalidates superseded work on navigation, process termination and shutdown, checks cancellation after JavaScript evaluation, and closes outstanding load signposts on shutdown. Account data and provider filter paths are unchanged. Static review only; no builds or tests manually executed. Native compilation and cancellation behavior remain unverified; no dedicated native fixture added in this phase.

## QF-PRIME-STALL-015 — regression preparation

Consolidated the three Prime launch-flag checks in one nonisolated, pure provider-scoped helper and added a Swift regression covering absent/exact flags, provider isolation and Release behavior. Existing lifecycle/recovery checks remain device-validation items; no new runtime results. Reviewed cumulative source paths; no build or tests executed, CI deferred per owner. Prior JS result 186/186 applies only to f4d1ae2, not this head. Native Xcode compatibility and signed-in device playback remain pending.


## QF-PRIME-STALL-014 — physical-device comparison protocol (prepared, not executed)

Use the same signed-in Prime account, title, network and device; ad creatives and durations may vary, so record actual break duration and repeat inconclusive cases. Preserve the account store and do not clear website data. Start a fresh app process for each configuration. Record device versus simulator, OS, app commit, engine fingerprint when available, QF-PRIME-CONFIG settings, whether the ad completes, whether content begins, stall position, buffering fields when available, and UI responsiveness. Never record account data, tokens, or private URLs.

| Case | Debug launch argument | Expected configuration | Actual result |
| --- | --- | --- | --- |
| A | None | Standard production-equivalent filtering, network rules and playback bridge | Not run |
| B | -QFPrimeNoNetworkRules | Native network rules absent; scripts retained | Not run |
| C | -QFPrimeNoPlaybackBridge | Native playback bridge absent; filter engine retained | Not run |
| D | -QFPrimeUnfiltered | No document-start scripts or native network rules; navigation/account protections retained | Not run |
| E | Safari, same physical device | External browser control, provider support may differ | Not run |

Run A–D independently; remove previous launch flags before each case. If D also stalls, filtering alone is less likely to explain the issue; WebKit, native configuration, provider and device remain candidates. If D succeeds and A fails repeatedly, compare B/C and investigate remaining hooks. Missing QF-ENGINE or playback diagnostics in D/C can be expected because their scripts are omitted. No automatic reload or forced playback during measurement. After observing a stall, optionally test the manual Reload page or Safari action separately; reload can restart advertisements. Verify the app remains responsive, closing silences playback, reopening preserves sign-in, and normal content plays after a completed break. Do not assert ad removal or recovery without observation. Restore standard launch arguments afterward.

Physical iPhone and simulator results must remain separate. No builds or tests run for this phase per owner request. Hosted agent has no physical-device access.



## QF-PRIME-STALL-012 — manual recovery

Prime expanded non-fullscreen player now offers a compact Playback waiting recovery strip when the existing native state reports buffering. Reload page and Safari reuse existing user-controlled actions. Reload may restart playback or an ad; no automatic reload, media seeking, or speed changes. The strip is not a deadlock detector and may not appear for stalls without a native buffering event, including Debug bridge isolation. Other providers unchanged. Build/tests deferred.


## QF-PRIME-STALL-011 — playback bridge isolation

Added Prime Debug launch argument `-QFPrimeNoPlaybackBridge` to omit native playbackStatus injection, including metadata DOM reads and five-second progress messages. Filter engine, play hook, Skip detection, network configuration and account store remain unchanged. Use a fresh app launch, compare separately from the network-rule argument. During isolation native playback state/history/progress can be incomplete; this is not a production mode. Other providers and Release unchanged. No native compile or device validation performed.


## QF-PRIME-STALL-010 — suspension callback safeguards

Prime does not support app-initiated PiP. Its presentation-stop callback now leaves playback to the provider instead of scheduling the generic delayed pause of every video. Park and unpark cancel any pending Prime PiP close task; explicit park/shutdown suspension is retained. The observed foreground stall preceded park, so this is a defensive lifecycle change, not a confirmed fix. Other providers unchanged. Build/tests deferred.


**Purpose:** Coordinate WebKit playback state, progress, presentation, recovery, and history without duplicate audio.

**Implementation:** `PlayerSession.swift` owns the active session; `MediaPlaybackEngine.swift` defines generation-checked `PlaybackStateMachine`, presentations, capabilities, persistence policy, and mini-player geometry. `WebModel` emits validated media events; `PlaybackHistoryItem` persists optional metadata/progress; `PlaybackDiagnostics.swift` stores sanitized outcomes.

`MiniPlayerLayout.Window` derives its bottom clearance and maximum dock width from `UnifiedFooterMetrics`. The music dock remains horizontally aligned with the footer and sits 8 pt above it; showing or dismissing the mini-player does not move the footer.

**Flow:** bridge event → generation validation → playback snapshot → throttled persistence → Home/library/widget snapshot. Presentation changes reuse the same WebView.

**Dependencies/interfaces:** `PlatformPlaybackCapabilities`, `PlatformCapabilities`, `PlatformScreen`, library models, app lifecycle.

**Limits:** PiP, background audio, seeking, metadata, remote controls, AirPlay, and interruptions depend on provider/WebKit and are physically UNVERIFIED. No protected-stream extraction.

**Tests:** `MediaPlaybackEngineTests`, playback/history cases in `PlaybackReliabilityTests`; device flow required for real media.

**Pending:** capability matrix, interruption/PiP/device verification, Instruments profiling.

## QF-FB-REELS-001 — Facebook Reels coordinator (2026-12-14)

`Scripts/FacebookReels.js` (Facebook only, inert outside `/reel` and `/reels`) coordinates Facebook's own web player. It never replaces it.

- **What it does:**
  - **Active reel:** the most visible video (over half on screen, from layout boxes, recomputed on scroll, resize and DOM batches) is the only one playing.
  - **Pausing:** others are paused, and a pause QuietFeed makes is never mistaken for the person's.
  - **Resuming:** resumes after swipes, sheets and backgrounding, unless the person paused.
  - **Sound:** the sound choice carries to the next reel.
  - **Replay:** a reel still on screen and still ended after 700 ms is replayed.
  - **Preload:** the next reel gets `preload="auto"`.
  - **Comments:** a comment or other sheet saves the position and playback, which are restored if Facebook reset them when it closes.
- **Bridge:**
  - Reports are `{type: "facebookReels", active, state, muted}` or `{…, event: "liked"}`, validated by `FacebookReels.report`; extra keys are rejected.
  - `WebModel.facebookReels` drives the Retry and offline notice; `facebookReelsLikes` drives the heart.
  - `retryFacebookReel()` calls `window.__quietfeedFacebookReels.command('retry')`, which reloads only the reel's video element.
- **Lifecycle:** history changes, `popstate`, `pagehide` and `pageshow` start or stop it, and stopping removes every listener, the observer and the timers.
- **Limits:** English "Like" label for the double tap; signed-in device behaviour unverified.

