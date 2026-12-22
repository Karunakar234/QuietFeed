# Project State

## Search reliability follow-up — 2026-12-22

Following QF-246, the native Search action now submits independently of autocomplete, reuses the active provider WebView where available, and tracks search navigation for local history. Cancellation is request-scoped; the bridge rejects replaced fields and stale requests, retries transient unavailable/stale replies once, and uses text plus row identity to detect refreshed suggestions. Unchanged rows after a changed query are conservatively rejected. The YouTube skin recognizes current and legacy search-box markup, and recommendation shelf filtering protects /results as well as /search.

Regression fixtures cover multilingual URL encoding, empty/unavailable suggestions, late cancellation, search-route protection, identical refreshed rows and replaced search fields. Implementation commits include 072453b, d46699e, 282fbea, 5934101, 5fc7669, 7563666 and dffc96f. Builds and test execution were deferred during this implementation sequence; these changes are not a release-readiness claim.

### Verification gate

- On signed-in iPhone and simulator, test English, Telugu, Hindi and punctuation queries on both providers; confirm suggestions, direct results even when suggestions are empty, filters and pagination.
- Exercise rapid typing, retry, cancel, provider handoff, Back navigation, portrait/landscape, keyboard and VoiceOver.
- Confirm account isolation, local history preferences, no persisted suggestion text, and no unexpected navigation or playback resets. Continuous playback across provider navigation is provider-dependent.
- Run the existing JavaScript suite and Swift tests on a supported Xcode host; investigate failures before declaring search complete.
- DOM identity is a heuristic, not proof of response-query association; identical reused rows may be rejected. Signed-in WKWebView behavior remains unverified.

## QF-246 — Suggestions with QuietFeed's hidden YouTube header (2026-12-21)

The app still showed "No suggestions from YouTube" after QF-245. QuietFeed's YouTube skin sets `ytm-mobile-topbar-renderer { display: none !important; }`, and m.youtube.com's `yt-searchbox` renders no suggestions while it is not laid out. This was reproduced in headless Chrome with the same rule. `visibility:hidden` also fails, while `opacity:0` with `clip-path` works. `ProviderSuggestions.js` now adds `#quietfeed-suggest-header`, which keeps the header laid out but invisible and untouchable during a suggestion session. Both cancel paths remove it, so the skin, and the visible header used by the "Send query to website" hand-off, return unchanged. YouTube Music suggests even with its bar hidden, so it is unaffected. Not yet confirmed inside WKWebView.

## QF-245 — Live suggestion selectors fixed (2026-12-21)

On the simulator, the QF-244 panel showed "No suggestions from YouTube" for "Telugu". The live markup, captured with headless Chrome using an iPhone user agent while signed out, showed why: m.youtube.com now uses `yt-searchbox`, with `[role=listbox] [role=option]` rows, and fetches suggestions only after its header opens through `button.topbar-button-search-button` (`data-mode="searching"`). YouTube Music fetches only after "Initiate search" sets `ytmusic-search-box[opened]`. `ProviderSuggestions.js` now targets these, opens a box only when it is closed, and reads the provider's accessible text. Cancelling clears the field and closes either box through its single Back control. The shipped script returned live English, Telugu and Hindi suggestions on both sites, and cancelling restored both pages. Signed-in personalization and account-history markers were not observed (signed-out session).

## QF-244 — Live YouTube and YouTube Music search suggestions (2026-12-21)

Root cause of the search gap: the native search panel offered only on-device history while typing; provider suggestions appeared only after a manual hand-off to the site's own field. Results, ranking, filters, pagination and Shorts/channel/playlist/artist navigation already come from the provider's own results pages in the signed-in WebView (`PlatformSearchRoute`), and voice search, per-account local history, individual delete, clear-all and the private-history toggle already existed. Those were left unchanged.

New: `ProviderSuggestions.js` types the query into the provider's own header search box in the existing signed-in WebView (no second session, no private endpoint) and returns only the rows the provider rendered, marking rows the provider labels as account history. `ProviderSuggestionLoader` debounces by 300 ms, cancels the previous request and drops stale replies. `PlatformSearchBar` shows a labeled "<Provider> suggestions" section with bold highlighting of the typed text, tap-to-search, an arrow to edit a suggestion without searching, and loading/empty/offline/unavailable states with Retry. Local history is labeled "Recent on this device". Submitting or handing off does not clear the provider box; cancelling clears it, and a m.youtube.com search overlay opened by QuietFeed is closed through its single Back control. Suggestions stay in memory only.

Unverified: the live provider markup. The selectors (`ytmusic-search-suggestion`, `role=option` lists, `ytm-search` rows) are covered only by fixtures, so the feature may show "suggestions aren't available" until it has been checked on a signed-in device. Provider account history is shown but never edited.


## QF-243 — Unambiguous music track metadata (2026-12-21)

The music rotation reviewed YouTube Music, Spotify, Pandora and Amazon Music against shared transport, queue/library, search, metadata, background, mini-player and passive-health fixtures. During a track transition, two visible title rows inside one otherwise valid player bar were resolved with `find(visible)`, so the earlier DOM row could expose stale track metadata and receive a fresh control token. Metadata selection now keeps the existing single-node fallback for compact/hidden layouts, but with multiple nodes requires exactly one visible match. Ambiguous transitions return no dock state; once the stale row is hidden, inspection recovers the current title without clicking playback or altering provider media. No queues, accounts, filters, DRM, ads or Obsidian Glass UI changed. Live signed-in transitions, provider timing, background audio, mini-player, VoiceOver and CarPlay were not validated.

## QF-242 — Hidden social draft visibility (2026-12-21)

The social rotation reviewed Facebook, Instagram, X, Threads, Reddit, TikTok and LinkedIn against shared navigation, search, draft/privacy, playback, mini-player and passive-health fixtures. A dismissed composer retained inside a fully transparent ancestor was still classified as an active unsent draft because the helper checked only the field's own computed style. That unnecessarily hid Messages, Notifications, Saved and Following shortcuts. The shared draft boundary now rejects display-none, hidden/collapsed or zero-opacity ancestors after confirming nonempty text; it does not read more fields, clear text, click controls or modify provider content. If the same composer becomes visible before a pending selection, the shortcut is still cancelled and its draft remains intact. No provider playback, filters, accounts, DRM, ads or Obsidian Glass UI changed. Live signed-in navigation, composer lifecycle, feed/Reels playback, mini-player, VoiceOver, background/PiP and CarPlay were not validated.

## QF-241 — Stable global guide shortcut priority (2026-12-21)

The regional/free/creator rotation reviewed aha, ETV Win, Sun NXT, ZEE5, Apple TV, Crunchyroll, Tubi, Pluto TV and Twitch against the existing search, shortcut, playback, mini-player and passive-health fixtures. A reproducible shared shortcut defect remained on Tubi and Pluto TV: when a player-local Live TV control appeared before the provider's site-wide Live TV navigation, discovery retained the local player control solely because of DOM order. Shortcut discovery now replaces an earlier player-bound candidate with an eligible global navigation or heading; a later player-bound duplicate still cannot displace global navigation, and duplicate player controls retain their ambiguity protection. No provider content, playback, filters, account state, DRM, ads or Obsidian Glass UI changed. The other seven providers required no source change in this pass. Live signed-in navigation, provider controls, filtering, playback, mini-player, VoiceOver, background/PiP and CarPlay were not validated.

## QF-240 — Restorable automatic WebView eviction (2026-12-21)

Memory-pressure and cache-lifecycle review reproduced automatic LRU/memory eviction shutting down a parked WebView and deleting its session card even when restoration was enabled. It also reproduced an evicted card remaining in restored summaries after selection until the replacement page was later parked. Automatic cache-limit and memory-warning eviction now transition the cached summary to evicted, retain its sanitized restart card only when restoration is enabled and the key is nonprivate, then shut down the WebModel. Explicit Close, Close inactive, account cleanup and full cleanup retain destructive behavior and do not preserve cards. Restoring a card now consumes its evicted summary before opening the forced fresh visit; an exact-account cached WebView remains eligible for the normal take path. Partial account-deletion paths were rechecked and still preserve the account/local data when cleanup cannot fully commit. Shared behavior applies to all registered providers. No iOS build, Swift execution, real memory warning/relaunch, live account/provider, accessibility, background/PiP or CarPlay validation was performed.

## QF-239 — Immediate browser cache-limit enforcement (2026-12-21)

Session-lifecycle review reproduced the Cached sessions picker updating UserDefaults without applying the lower bound to already parked WebViews; excess pages stayed live until another page happened to be parked. PlayerSession now receives the new value immediately and repeatedly applies the existing LRU policy, shutting down only eligible unpinned, nonplaying cached models and refreshing summaries once. Active, pinned and playing sessions retain their prior protection, and increasing the limit does not create or preload pages. Account-deletion and full-reset source paths were also reviewed: they release the presented model, remove matching cached/restored sessions, block reopening during WebKit deletion and retain the account record on failure for explicit Retry; no independent defect was changed there. Shared behavior applies to every provider. No iOS build, Swift execution, real WebKit memory pressure, signed-in deletion/retry, accessibility, background/PiP or CarPlay validation was performed.

## QF-238 — Restoration opt-out and metadata privacy (2026-12-21)

Browser-session privacy review reproduced the restore toggle retaining prior restart cards and metadata, with later cache refreshes able to write the metadata again despite the opt-out. Disabling restoration now immediately removes evicted restart cards and the persisted metadata while leaving live cached pages usable for the current launch; every later refresh consults the preference and removes rather than rewrites restart data. Enabling again persists only current eligible summaries. Newly cached and decoded legacy restoration URLs are limited to HTTP(S) with a host and have user, password, query and fragment removed; website-controlled titles have control characters collapsed and are bounded to 160 characters. Corrupt encoded metadata is discarded. These changes do not delete cookies, provider accounts, live WebViews or saved media and do not alter navigation, DRM, playback or filters. Shared behavior applies to all registered providers. No iOS build, Swift execution, live provider/account, actual relaunch, accessibility, background/PiP or CarPlay validation was performed.

## QF-237 — Account-bound browser session restoration (2026-12-21)

Browser-session review reproduced a cross-account restore path: each parked card is keyed by provider and account data-store UUID, but restoring it opened whichever account was currently active. Restore now requires the exact persisted platform/account pair, selects and saves that account before opening, and removes an orphaned cached summary when its provider or account no longer exists. A forced-visit option bypasses the same-platform, nil-URL expand shortcut so a Home-page card cannot leave the previous account's WebModel presented; normal opens retain the shortcut. The new lookup does not expose account labels or page data and does not weaken account cleanup, provider navigation, DRM or authentication boundaries. Shared behavior applies to all registered providers where account/session caching is used. No iOS build, Swift execution, live account/provider, accessibility, background/PiP or CarPlay validation was performed.

## QF-236 — Async saved-page and playback owner validation (2026-12-20)

Shared account/session and library review reproduced two stale-owner paths. Save Current Page could finish metadata inspection after its WebModel or account had been replaced and insert the old page into the active library context. The metadata read now rejects cancellation, teardown, a native tab, or an exact WebView URL change after its await; the screen captures the source model/account and silently rejects a result unless both still own the active platform session before any duplicate check or insert. Separately, playbackStatus accepted main-frame messages from a non-owned WebView and could update playback progress/history against the active WebView URL. Playback status now requires the owned main WebView before any AirPlay, progress, metadata, diagnostics or phase mutation. No provider URL, title, account value or page data was added to messages or logs. The shared paths cover all registered providers where applicable; no iOS build or native/live account validation was performed.

## QF-235 — Unambiguous provider search handoff (2026-12-20)

Cross-provider search/session review reproduced WebsiteSearch writing into the first of two eligible global search fields, including a second field mounted synchronously during focus or after opening a launcher. It also clicked the first eligible launcher when more than one remained visible. The active bridge now requires a unique eligible field within the existing dialog/document scope and rechecks it after focus and each delayed poll; when no field exists it requires a unique eligible launcher. Ambiguous fields do not trigger another panel. Hidden/ineligible duplicates still allow the surviving control, and a sole search-dialog field retains priority. No query is written or submitted on ambiguity; the user can select the website’s search manually or retry after the transition. Passive PageCheck remains presence-only, not a promise of unique ownership. No account/session persistence, filtering, history policy or UI changes. Native explicit Save Current Page post-await ownership and history URL attribution, actual signed-in provider behavior and CarPlay remain pending.

## QF-234 — YouTube retained player and panel ownership (2026-12-20)

Phase-15/16 source review of YouTube and YouTube Music reproduced PlayerAction targeting the first duplicate watch-player ID for speed (or missing an eligible replacement when the first root is hidden), and pressing the first of multiple eligible queue/lyrics controls during retained-panel transitions. Speed now considers all watch roots, preserving primary-video preference and the existing feed fallback only when no watch root exists. Queue/lyrics require exactly one eligible control within the existing preferred button tier or fallback tab tier; ambiguous buttons do not fall through. Hidden, disabled, offscreen, ad/preview and form controls do not count as eligible panel actions. Already-selected controls remain no-ops. Search handoff, presentation, mini-player and account guards were inspected; no unrelated changes. Real provider DOM, account, native fullscreen/PiP, playback history and accessibility remain unverified.

## QF-233 — Social composer ellipsis draft protection (2026-12-20)

Phase-15/16 review across Facebook, Instagram, X, Threads, Reddit, TikTok and LinkedIn reproduced the shared PageDraft matcher failing to recognize an input recycled from search into a single-line composer with a bare label plus dots/ellipsis (Comment…, Reply ..., Message...). WebsiteSearch could overwrite its unsent value or re-target it after focus; SiteShortcut failed to block navigation while that draft existed, and passive PageCheck reported it as search. The matcher now recognizes bare composer labels followed only by whitespace, dots or ellipsis, retaining existing explicit action prompts and ordinary Message search semantics. No new text capture, logging, account changes, filter changes or provider submissions. Live site editor behavior, native search handoff, signed-in playback/history, accessibility, background/PiP and CarPlay remain pending.

## QF-232 — Retained player accessibility and failure-state ownership (2026-12-20)

Phase-15/16 review of aha, ETV Win, Sun NXT, ZEE5, Apple TV, Crunchyroll, Tubi, Pluto TV and Twitch reproduced two shared PlaybackStatus defects: an explicitly ARIA-hidden competing player could claim playback status despite other visibility checks, and delayed explicit playing/pause events could override an outstanding HTML MediaError (including a failed contender claiming ownership). The existing streaming/social takeover visibility check now rejects aria-hidden=true ancestors, while retained streaming owners, valid pins and sole hidden startup retain their existing status paths. Playing/paused status is suppressed while media.error is non-null, including delayed progress; clearing the error permits normal recovery. No playback calls, native history policy, provider controls, filters, account state, ad/DRM behavior or UI changes. Instagram compatibility also covered. Native real player lifecycle, provider guide/panel navigation, signed-in history, accessibility, background/PiP and CarPlay remain pending.

## QF-231 — Unambiguous streaming player shortcuts (2026-12-20)

Phase-15/16 review of Netflix, Prime Video, Disney+, Hulu, HBO Max, Paramount+ and Peacock reproduced SiteShortcut picking the first visible Next Episode/episode or caption panel control when a distinct eligible control with the same logical label remained mounted in the same or another recognized player. The bridge now checks duplicate player-bound candidates after the existing eligibility/visibility/ownership checks and removes the ambiguous key, both at discovery and before a pending tap. Additional aliases cannot restore that key during the same scan. Other distinct actions and first site-wide navigation/headings remain independent. Hidden, preview, disabled, offscreen, draft, modal, account and source checks are preserved. No provider content, playback, DRM or native storage changes. Actual transport, navigation, recovery, access, filtering, signed-in history and accessibility remain device validation, including music/CarPlay and explicit Save Current Page post-await ownership.

## QF-230 — Unambiguous music transport ownership (2026-12-20)

Phase-15 review of Spotify, Pandora, Amazon Music and YouTube Music PlayerAction transport snapshots reproduced commands targeting the first visible bar when a second bar, same-title player, duplicate toggle or open shadow transport stayed mounted. The bridge now requires one distinct eligible physical toggle across recognized roots, deduplicating nested root aliases; explicit previews/ad containers and form controls do not establish ownership, including through open shadow hosts. Ambiguous previous/next controls remain unavailable while an unambiguous toggle is usable. Losing unique ownership invalidates the local snapshot; the next unique inspection generates a fresh token. Existing metadata, controls, seek bounds and continuous catalog browsing are unchanged. No claim of stable track identity solely from text. Native signed-in queue transitions, opaque players, history attribution and explicit Save Current Page post-await ownership remain pending.

## QF-229 — Music catalog metadata and preview ownership (2026-12-20)

Phase-15 music review covered Spotify, Pandora, Amazon Music and YouTube Music via PlayerAction, PlaybackStatus and shared library identity. The first three providers accepted explicitly marked previews as playback owners, and their page metadata lacked the stale Open Graph identity comparison used for other providers. Reject marked previews and release recycled owners/pins, including an AirPlay route reset; no provider playback or catalog-navigation lock is introduced. Compare secure same-provider, same-kind catalog keys (Spotify ID, Pandora parent path, Amazon Music trackAsin or content ID) and suppress contradictory page descriptions until metadata catches up. YouTube Music retains its titled Media Session behavior and previous identity guard. A catalog key is not the identity of a continuously playing track; no Media Session title inference, new native history ownership policy, or change to saved media. Provider account/sign-in, navigation, filtering, playback, accessibility, background/PiP, actual persistent history and CarPlay still require device verification.

## QF-228 — YouTube video aliases and terminal identity (2026-12-20)

Phase-15/21 native history audit: PlatformScreen binds the playback owner generation and checks that generation, account data-store ID, platform and cleanup state before saving history; it requires a validated stable content link. Native WebModel still associates progress with its current URL and its playbackStatus branch only explicitly compares webView identity for AirPlay. Popup script controllers are empty; no independently reproducible native cross-view callback failure or Swift/Xcode execution here. Independent JS fixtures reproduced stale descriptions for recognized Shorts/live/embed/short-link identities and a retained YouTube/YouTube Music terminal event attributed to a different known video URL. The bridge now recognizes library-aligned video aliases under the secure content URL boundary and rejects explicit same-provider contradictory descriptions. Track a known identity at owner adoption or actual playing; withhold terminal completion when two known video IDs differ. Ordinary continuous playback/progress behavior, same-ID aliases, unknown and cross-provider metadata references remain intact. Nonterminal attribution and live auto-advance remain native/device gaps.

## QF-227 — Final playback position and completion reporting (2026-12-20)

Phase-21 PlaybackStatus previously only reset AirPlay on ended, so an owner’s final position could be lost to the five-second throttle or reported as playing when media.paused stayed false. An explicit ended state on the established owner now publishes the measured finite position and duration through the existing paused status, ahead of route reset, bypassing the progress throttle. Equal-position terminal pause/timeupdate/ended updates deduplicate after successful delivery; replay, seek away, owner change and reload reset the completion marker. No synthetic duration-as-position, adoption of unowned completion, marked ad/preview completion or stale recognized-route completion. Registry fixtures cover all 28 base URLs. Native audit: main view installs the handler and popups have empty script controllers; playbackStatus checks trusted main frame and shutdown, but only its AirPlay subsection explicitly checks webView identity. Native account/current-URL attribution and actual saved history remain pending; no unverified native guard change.

## QF-226 — Playback failure ownership and terminal event accuracy (2026-12-20)

Phase-16/21 PlaybackStatus reproduced ambiguous startup buffering/error from unowned competing media on all 28 registered provider base URLs, explicit ad/preview failure events attributed to programming, and late progress/buffering that could mask an owner error or report ended media as buffering. Startup failures now require a sole media element or valid pin when no connected owner exists, with existing established-owner/route checks retained. Explicit marked ad/preview failures are ignored. Error-state progress and terminal buffering are rejected before reporting/throttling; real recovery playing events still report. Standard numeric error codes 1–4 only are emitted, otherwise 0; no provider error text is read. These are conservative status changes, not playback or ad-control changes; ambiguous startup failure may remain unreported until ownership is established. Native/device validation pending.

## QF-225 — Explicit passive video state and isolated PiP evidence (2026-12-20)

Phase-16 PageCheck previously presented any nonplaying visible video as Paused or loading, including errored and ended media. It now reports one explicit coarse state: playing, ready paused, not ready, media error, or ended (or no visible video). A viable visible unmarked player takes precedence over an errored/ended secondary video; preview/ad/hidden exclusions remain. The fixed boolean-only payload adds four flags; native schema checks reject contradictory states and map to sanitized labels without reading provider error messages or inferring DRM/auth causes. Source review also found QF-224’s native PageCheck uses the isolated defaultClient world, unlike the page-world active PiP handoff; a DOM-marked pin without accessible ownership now withholds positive API evidence and the UI says Not confirmed rather than definitive unavailability. Actual WebKit isolation, presentation and Swift labels remain device/native pending.

## QF-224 — Passive PiP and handoff eligibility (2026-12-20)

Phase-16 PageCheck previously reported PiP from any visible playing video even when the active handoff would reject fullscreen/already-presented media, a stale or invalidated mini-player pin, the wrong music origin or the selected preferred player. A malformed or throwing WebKit capability probe could also abort the entire page check. Reuse the active handoff selection and callable capability probe in ClosedDialog.js; observation requires the selected player to be among the visible playing candidates. Session, source, pin, preview, disabled API and presentation guards remain; no substitute player is started. The existing API-evidence boolean remains advisory, not a successful presentation guarantee. Registry-wide fixtures cover shared health; native WebKit and signed-in provider checks remain pending.

## QF-223 — Passive filter evidence accuracy (2026-12-20)

Phase-16 shared page health now distinguishes a present filter stylesheet from evidence of a hidden banner or recommendation row. A stale marker, missing/disabled/empty/unrelated stylesheet, nonmatching media, inaccessible CSS rules or a display override cannot by itself produce a positive hidden-match observation. The engine’s actual marker rule and computed display are required; no viewport geometry, provider content changes or page actions are involved. The fixed boolean schema remains unchanged. Registry-wide synthetic checks cover all 28 providers; live WebKit and signed-in provider behavior remain unverified.

## QF-222 — Passive provider health search and audio accuracy (2026-12-20)

Phase-15 explicit Save Current Page native callback review confirms the captured link is compared after WebKit returns but live URL/model/session generation are not revalidated. Native Swift/Xcode testing is unavailable in this environment and builds remain prohibited; defer this path rather than claim validation, and continue independent phase-16 fixtures. QF-222 reproduced passive health reporting local playlist/queue, guide, language, chat, comment and recycled composer searches as global search, missing supported launchers, and counting explicitly marked preview/ad media as audible playback. PageDraft now supplies the same read-only search scope and selector helper to WebsiteSearch and PageCheck. Native script composition includes the existing shared navigation source; the active search behavior, modal restrictions and safe navigation checks remain. PageCheck excludes marked preview/ad media from audio observations without requiring genuine background audio to be visible. Returns fixed booleans only, no field values or provider actions. No native account, UI, persistence or DRM changes. Actual WebKit page health accuracy and signed-in providers remain unverified.

## QF-221 — Secure provider metadata identity evidence (2026-12-20)

Rechecked latest main after concurrent QF-166–220 changes. QF-166/167 already extended regional and remaining streaming metadata ownership; their 20 added fixtures are included in the passing suite, so no duplicate implementation. QF-221 reproduced inappropriate descriptive metadata suppression from credentialed/nonstandard-port/auth/sensitive-query YouTube and social references, YouTube versus YouTube Music cross-provider references, and malformed extra-slash HTTPS references. PlaybackStatus now shares the secure identity URL boundary across YouTube, social and existing streaming parsers, checks the more-specific Music identity separately, and still withholds descriptive fields for definite same-provider contradictions. No provider media controls, DRM, stored keys, account data or appearance changes. Native history attribution and explicit Save Current Page callback ownership remain pending; the latter currently compares the returned page against the captured link, but needs a post-await current-session/URL guard and independently testable coverage.

## QF-166 — Regional streaming metadata ownership (2026-12-20)

PlaybackStatus now recognizes aha, ETV Win, Sun NXT and ZEE5 using the existing SharedWatchLaterValidator full-tail content shapes. Same-provider, same-kind explicit Open Graph identity contradictions suppress descriptive metadata while leaving status reporting independent. Source commit de8ea3a; regression fixtures now pass in QF-221 (see TEST_STATUS); native history attribution and signed-in device verification remain pending. No build executed or provider controls, authentication, DRM or filters changed.

## QF-165 — On-demand episode metadata ownership (2026-12-20)

Phase-15 Hulu, HBO Max/Max, Paramount+ and Peacock review reproduced playback progress being dropped across recognized same-content URL aliases and descriptive fields from a different explicit Open Graph content ID being attached to the current episode. PlaybackStatus now recognizes Hulu watch/movie/series and Paramount+ video/movies ID-after-marker shapes; HBO Max and Peacock retain the full validated content tail, including series parents. HBO Max and Max domains share a provider key. A different recognized same-provider, same-kind OG ID withholds title/creator/artwork until metadata catches up; unrelated hosts, affiliated non-content hosts, unresolved IDs and different kinds remain inconclusive. Existing preview, retained-player, catalog and visibility guards remain; invalid paths fall back to pathname. Disney+ shares the same unchanged tail rule. No account storage, provider controls, UI, DRM or filter changes. Native page-save and history attribution, same-path episode changes and live metadata timing remain unverified.

## QF-164 — Streaming metadata ownership and music continuity (2026-12-20)

Phase-15 Netflix, Prime Video and Disney+ source/fixture review reproduced current playback losing progress on recognized same-content aliases, different Open Graph content IDs attaching old descriptive fields, ambiguous repeated Prime episode queries masking route changes, and music.amazon.com incorrectly inheriting the Prime episode route guard. PlaybackStatus now uses recognized Netflix watch/title, Prime episode/ASIN/detail/dp, and Disney full content-tail keys, including localized/slug aliases where the keys agree. Unrecognized routes retain pathname guards; ambiguous Prime queries compare their full identity-query shape. Explicit different recognized same-provider, same-kind OG IDs suppress page title/creator/artwork until they agree, not playback status. Different media kinds (e.g. series versus episode), unavailable IDs and unrelated links remain inconclusive. Amazon Music is excluded from Prime ownership to preserve playback status during browsing. Native history attribution, actual signed-in episode transitions, same-path episode changes, and explicit Save Current Page remain unverified; no persistence schema, DRM, account, provider controls, filters or UI changes.

## QF-163 — Coherent music dock metadata (2026-12-19)

Spotify, Pandora and Amazon Music phase-15 source review, plus the shared YouTube Music dock, reproduced a new player title borrowing stale Media Session artist/artwork, an untitled session supplying unrelated details, a session fallback borrowing old DOM fields, blank artwork slots and conflicting artists on same-title tracks. PlayerAction keeps titled DOM fields together, supplements missing details only when nonblank titles agree and any two available artists agree, uses session-only fields when the DOM title is absent, and skips blank session artwork entries. Complete DOM snapshots and transport tokens retain continuity during catalog browsing. This is a metadata heuristic, not proof of identity for same-title tracks. No provider controls, filters, sign-in, DRM, design or playback behavior changed. Native history still associates progress with the current recognized page URL; a browsing URL need not identify the continuously playing music item. Do not persist an inferred track ID from title alone. Explicit save, native history attribution, actual signed-in track transitions and accessibility remain pending.

## QF-162 — Social post aliases and metadata ownership (2026-12-19)

X, Threads, Reddit, TikTok and LinkedIn phase-15 source/fixture review reproduced retained Reddit and TikTok status being attributed to new post/video identities (including video versus photo and catalog return), hidden replacement contenders, and X/Threads/LinkedIn same-ID path aliases unnecessarily losing status. On all five providers, explicitly different recognized same-provider Open Graph IDs could attach old descriptive fields to new content. PlaybackStatus now resolves these known identities using the existing saved-library validator shapes: X status/statuses, Threads post, Reddit comments/redd.it post, TikTok video/photo, LinkedIn activity URN/posts. Recognized aliases retain status; identity/path changes require fresh playback and visible contender checks. Explicit same-provider OG mismatch suppresses title/creator/artwork without touching provider playback. Cross-provider/unresolved OG references remain inconclusive. Existing native account-scoped history guards, explicit save path, filters and library schema unchanged. Actual signed-in route timing, controls, metadata/history, accessibility and native callback ordering remain unverified.

## QF-161 — Social content identity and metadata ownership (2026-12-19)

Facebook and Instagram phase-15 source/fixture review reproduced old playback status being attributed to new Facebook watch/video.php query IDs and Instagram post/Reels/TV routes, including a hidden retained player taking ownership. Facebook video aliases also unnecessarily interrupted status at the same canonical ID. Explicit mismatched Open Graph content IDs could attach old titles, creators and thumbnails to new content. PlaybackStatus now compares recognized Facebook video/post and Instagram post/reel/TV keys aligned with the library validator, falls back to path for unrecognized routes, and requires fresh playback on identity changes. Same-ID aliases preserve status; explicit same-provider OG mismatch suppresses descriptive fields until metadata catches up. Cross-provider and unresolved OG links are not treated as evidence. Native account-scoped history guards, saved-library schema, provider playback controls and filters are unchanged. Explicit Save Current Page and native callback ordering need separate native verification; signed-in Reels navigation, real metadata timing, history, filtering and VoiceOver remain pending.

## QF-160 — Coherent playback metadata snapshots (2026-12-19)

YouTube and YouTube Music phase-15 source/fixture review reproduced new Music track metadata borrowing a previous page’s author/artwork, untitled sessions mixing unrelated fields, trailing blank artwork hiding available art, literal separators colliding in metadata deduplication, and transient bridge failures dropping a fresh update. Explicit mismatched YouTube watch IDs in Open Graph metadata could also attach an old title/creator/image to a new ID. PlaybackStatus now keeps titled Music session fields together, uses page fallback when there is no usable session title, ignores empty artwork slots, suppresses descriptive page fields while two recognized watch IDs disagree, uses structured signatures and remembers them only after a successful bridge post. Playback status/progress and intentional same-element continuity are unchanged. Saved-library schema, account isolation, provider controls and filters are unchanged. Explicit Save Current Page metadata and native callback ordering remain separate review topics; live page timing, playback, metadata/history, background audio, mini-player and VoiceOver require signed-in device validation.

## QF-159 — Discussion search and parked shortcut ownership (2026-12-19)

Twitch and Crunchyroll primary-host source/fixture review reproduced catalog search overwriting local search in named discussion sidebars, a local launcher winning over the header and a sidebar scope changing during focus. Horizontally parked navigation links could mask the visible shortcut or still receive a pending tap; post-local searches also produced positive PageCheck flags. WebsiteSearch recognizes complementary landmarks and named asides with exact host-specific discussion labels; SiteShortcut excludes horizontally parked actions (vertically scrolled navigation and headings remain reachable); PageCheck ignores post-local inputs and launchers without reading their values. The existing provider filters, sign-in boundaries, media ownership and mini-player paths remain unchanged. This closes the current 28-provider search/navigation source rotation (QF-152–159), not live provider acceptance. Actual signed-in search, chat/comments, original playback and controls, background audio, filtering, mini-player, VoiceOver and WebKit timing remain pending.

## QF-158 — Named guide and language search scopes (2026-12-19)

Tubi, Pluto TV and Apple TV primary-host source/fixture review reproduced catalog queries and launchers incorrectly targeting local guide or audio/subtitle filters inside implicitly named HTML sections, including a section retargeted during focus. The exact “Search this guide” label also received catalog text. WebsiteSearch now recognizes named sections alongside explicit regions and tabpanels, protects exact guide labels, and rechecks local scope after focus. PageCheck rejects unsafe search anchors and form-owned launchers without reading drafts. Existing shortcut panel ownership, sign-in guards, filters, original media controls and mini-player paths were reviewed and unchanged. No live-provider, native or device validation; actual guide/catalog behavior, Apple TV playback restrictions, sign-in, filters, mini-player, VoiceOver and WebKit timing remain device checks.

## QF-157 — Regional catalog search readiness (2026-12-19)

aha, ETV Win, Sun NXT and ZEE5 source/fixture review reproduced expanded search toggles closing a still-mounting field, searchboxes with unresolved accessible names receiving queries instead of the valid catalog field, and ARIA read-only fields accepting writes or producing positive page health search flags. WebsiteSearch now waits for an already expanded launcher, requires an explicit referenced name to resolve, and rechecks ARIA read-only state before and after focus. Nonempty localized names on explicit searchboxes still work. PageCheck excludes ARIA read-only candidates without reading field values. Existing account/modal guards, episode shortcuts, filters and playback remain unchanged. Signed-in catalog search, regional playback, user interface accessibility, filtering, mini-player and device behavior remain pending.

## QF-156 — Streaming panel ownership and page health (2026-12-19)

Hulu, HBO Max, Paramount+ and Peacock primary-host source/fixture review reproduced pending episode controls accepting a replaced panel with the same aria-controls ID, a heading recycled as a clickable shortcut, and page health reporting regular controls behind entering or role-only dialogs. Transparent controls and explicitly marked preview videos also produced false positive health flags. SiteShortcut now binds referenced panel elements weakly and rechecks heading versus action behavior. PageCheck shares ClosedDialog rendered-media and modal checks, including role-only dialogs and zero-size entering wrappers, and excludes test-ID-marked previews. Native bridge remains read-only in the isolated client world; no new routes or provider actions, no media/account changes. Actual signed-in search, navigation, account, media, filtering, mini-player, VoiceOver and Max redirects remain device checks.

## QF-155 — Streaming search launchers and shortcut media ownership (2026-12-19)

Netflix, Prime Video and Disney+ source/fixture review reproduced a safe search overlay being masked by an earlier link that opens a new window or would abandon a draft. A retained visibility-hidden video or trailer in an offscreen closed episode dialog also prevented a valid playback shortcut. WebsiteSearch now filters unsafe links during launcher selection rather than aborting after selection; SiteShortcut uses the existing rendered-media and closed-dialog rules when identifying the player owner. Multiple eligible videos, changed ownership, blank referenced names and reopened dialogs remain conservative obstructions. Existing provider restrictions, native presentation, session state and media are unchanged. Signed-in catalog and control behavior, account flows, filters, mini-player, native timing and VoiceOver still require device validation.

## QF-154 — Music search scope and dock visibility (2026-12-19)

Spotify, Pandora and Amazon Music source/fixture review reproduced local playlist/queue filters receiving global search text, fully transparent retained players or library buttons winning over visible controls, and another provider’s delayed bridge invocation invalidating a valid dock token. An Amazon Music open shadow transport also won when its host was transparent. WebsiteSearch now excludes explicitly scoped playlist, queue, library or collection searches on these hosts, including after focus; PlayerAction checks visibility across open shadow hosts and rejects a mismatched provider before mutating the current dock. Existing global search, modal guards, track tokens and provider restrictions remain intact. No new site routes or playback entitlements; signed-in catalog, actual controls and queues, filtering, background audio, mini-player, accessibility and account flows require device checks.

## QF-153 — Social provider search scope and shortcut ownership (2026-12-19)

X, Threads, Reddit, TikTok and LinkedIn source/fixture review reproduced global search overwriting nested local comment fields, clicking nested reply search launchers, accepting a conversation field retargeted during focus, and a mismatched-origin shortcut scan clearing the active menu. WebsiteSearch now walks explicit enclosing search/region/tab-panel labels before and after focus; SiteShortcut rejects wrong-origin requests before any menu mutation. Normal global people search, route checks and draft/modal guards remain intact. No new provider routes, capability claims, or native changes; actual signed-in provider UI, authentication and navigation, WebKit callback timing, filtering, media behavior, VoiceOver and CarPlay remain device checks.

## QF-152 — Search and shortcut ownership (2026-12-19)

YouTube, YouTube Music, Facebook and Instagram fixtures reproduced search writing into fully transparent retained fields, clicking transparent launchers, and mismatched-host requests cancelling a current search. YouTube/Music also retained the temporary provider search header when a subsequent same-host request encountered a restricted page. Facebook/Instagram shortcuts could select invisible links, and a delayed tap for an older menu could consume a newer menu during a temporary dialog. The shared bridges now reject invisible candidates, scope search request ownership before mutation and reject mismatched selection IDs before clearing menu state. Conservative dialog obstruction and draft safeguards remain unchanged. WebModel/PlatformScreen callback guards were reviewed without native changes; WebKit scheduling, actual signed-in search, navigation and VoiceOver remain device checks.

## QF-151 — Twitch live, VOD and clip playback ownership (2026-12-19)

Twitch fixtures reproduced stale status and AirPlay signals across live channel changes, VOD, channel and standalone clips, and catalog return; marked/hidden preview takeovers and recycled pin suppression were also reproduced. Its registered host now uses streaming status ownership. VOD/channel-clip routes compare the recognized videos/clip marker and ID; live channel, standalone clips and browsing use the pathname. Same-ID and query/fragment/trailing-slash changes preserve owner status, including chat overlay and hidden current owner. Provider media is unchanged; the existing provider-owned background audio policy remains intact. Actual background audio, chat route timing, history, PiP/mini-player, sign-in and VoiceOver still need device validation. This completes the QF-141–151 provider playback review rotation at source/fixture level, not live parity verification.

## QF-150 — Apple TV, ZEE5 and Crunchyroll playback ownership (2026-12-19)

Fixtures for Apple TV, ZEE5 and Crunchyroll reproduced stale title/episode and AirPlay status on navigation, catalog return, preview/hidden takeover and replacement suppression by a recycled preview pin. Their registered primary hosts now use the streaming ownership guard. Apple TV is scoped to tv.apple.com, not unrelated Apple services; ZEE5 and Apple TV retain full pathname identity. Crunchyroll follows the shared WatchLaterHandoff watch/series ID markers, preserving same-ID display slug changes and distinguishing watch from series. Tubi and Pluto guide behavior is unchanged by extracting the shared parser. Actual provider route timing, same-path episode changes, sign-in, provider controls, native history, mini-player recovery and VoiceOver remain unverified.

## QF-149 — Regional on-demand playback ownership (2026-12-19)

aha, ETV Win and Sun NXT fixtures reproduced stale episode and AirPlay signals after path changes, stale status on catalog return, takeover by hidden/marked preview players and replacement progress suppressed by a recycled preview pin. Their registered primary domains now use the existing streaming ownership guard. Full pathname retains parent series identity even when episode slugs match. Tracking, fragment and trailing-slash changes, current-owner control panels, reused-player playback and detached-player startup diagnostics remain covered. Native route timing, same-path episode changes, region-dependent sign-in/search, actual history, provider controls, mini-player recovery and VoiceOver remain unverified. CarPlay appearance remains blocked on unverified approval/signing and device installation, not resolved by this playback update.

## QF-148 — Live guide and on-demand playback ownership (2026-12-19)

Tubi and Pluto TV fixtures reproduced stale playback and AirPlay status being sent against different recognized content IDs, marked preview/hidden competitors taking ownership, and recycled preview pins blocking replacement progress. Extend the streaming guard to their primary hosts, using the existing WatchLaterHandoff content markers rather than arbitrary pathname changes. A guide or catalog without a recognized ID does not invalidate an active player or erase its last known identity; same-ID slug, tracking and fragment changes remain eligible. Native live-channel timing, unrecognized routes, episode changes under the same series ID, history accuracy, mini-player recovery and VoiceOver remain unverified.

## QF-147 — Streaming preview and pin recovery (2026-12-19)

Hulu, HBO Max (including max.com), Paramount+ and Peacock fixtures reproduced late episode events being attributed to new paths, hidden or explicitly marked previews taking playback ownership, and a valid-looking mini-player pin blocking a replacement after the old player was recycled into a preview without emitting an event. The shared status bridge extends the streaming route guard to those primary provider domains and checks retained preview ownership before considering replacement progress. Netflix reproduces the pin defect too and is covered. Subtitle-dialog owner updates, legitimate pins, tracking/fragment changes and detached-player diagnostics remain covered. Native signed-in playback, actual subtitle controls, episode history metadata, mini-player recovery and VoiceOver remain unverified.

## QF-146 — Streaming episode playback ownership (2026-12-19)

Netflix, Prime Video and Disney+ fixtures reproduced old episode playback status being attributed to a new route, explicit preview or hidden retained players taking over status, and a current player recycled into a preview still reporting episode progress. Prime query-based episode/ASIN changes are now recognized locally. The bridge rejects stale route events while the old player is retained and releases explicitly recycled preview ownership. Detached-player startup diagnostics, ongoing hidden owner status, tracking/fragment changes and sole-player startup remain covered. Native provider playback, episode metadata timing, history accuracy and VoiceOver remain unverified.

## QF-145 — YouTube and Music retained-player ownership (2026-12-19)

YouTube Music dock fixtures reproduced seeking the first retained video instead of the current track, including hidden and marked preview copies, and ambiguous concurrent candidates. The dock now resolves a single eligible candidate or leaves seek unavailable while keeping provider transport controls. YouTube and Music status fixtures reproduced marked previews taking playback ownership and expired mini-player pins suppressing a replacement owner. The shared bridge now validates the pin identity and ignores marked preview takeovers on YouTube hosts. Native queue transitions, audio mode, history metadata timing, background audio and VoiceOver remain unverified.

## QF-144 — Facebook Reels transition ownership (2026-12-19)

Facebook Reels fixtures reproduced delayed autoplay rejection restarting or muting a retained player after Home navigation, source recycling or a comments sheet, stale Retry position restores after route/source/player replacement, and early Home video playback being paused before asynchronous Reels teardown. The coordinator now guards these callbacks and cancels pending retry restoration. The shared playback status route/visibility guard also covers Facebook feed-to-Reels and Reels-to-Home path changes. Signed-in Facebook playback, provider DOM behavior, history accuracy, metadata timing and VoiceOver remain unverified.

## QF-143 — Social post playback ownership (2026-12-19)

X, Threads and LinkedIn fixtures reproduced retained-player status being attributed to a new post after same-document path changes, and hidden retained players taking over visible playback. The shared bridge now requires fresh playback following a post path change and rejects hidden/inert takeover candidates on those hosts. Existing owner updates, reused-player playback, fragment navigation and YouTube continuity remain covered. Live post routing, dialogs, metadata timing, saved history and VoiceOver require signed-in iPhone validation.

## QF-142 — Feed playback status ownership (2026-12-19)

Instagram, TikTok and Reddit fixtures reproduced stale sibling pause/buffering/error/progress events after the owning video paused, missed progress-only takeover by a running replacement, and stale metadata/throttling on same-element reloads. The shared bridge now keeps ownership until real playback or eligible recovery, refreshes the reporting interval and metadata, and preserves sole-player startup/seek diagnostics. Signed-in feed scrolling, WebKit event timing, history accuracy and VoiceOver remain unverified.

## QF-141 — Music dock and background audio ownership (2026-12-19)

Spotify, Pandora and Amazon Music fixtures reproduced stale dock commands after exposed audio source changes, same-source reloads and identical-source element replacement, plus stale background playback snapshots. Dock ownership now includes observable media identity and reload events, without requiring an exposed element or replacing provider controls. Background capture expires only the reloaded media's snapshot. Signed-in playback, opaque players, queue transitions, background timing and VoiceOver remain unverified.

## QF-140 — Retained players and PiP recovery (2026-12-18)

Twitch and Crunchyroll fixtures reproduced an invisible retained parent video winning mini-player selection. Twitch also reproduced premature PiP close reporting and destructive delayed/foreground cleanup after same-source reloads or a new presentation. The shared visibility and request-owner changes pass fixture tests. Native PiP remains provider-dependent (Crunchyroll remains provider restricted); actual iPhone playback, event timing, VoiceOver and background behavior are unverified.

## QF-139 — Mini-player ownership during media reloads (2026-12-18)

ZEE5 and Apple TV simulated same-element, same-source reloads allowed stale mini-player transport and PiP. A pinned video now expires on its own loadstart/emptied events; pending play and background snapshots reject the expired pin. Other media events do not expire it. Existing foreground recovery can return to the full page; signed-in playback, reload timing and VoiceOver remain unverified.

## QF-CARPLAY-003 — Imported audio voice actions (2026-12-18)

Two background AudioPlaybackIntent actions let user-created Siri shortcuts search imported audio by unique title and control the current CarPlay-owned imported track. No connected scene, multiple scenes, App Lock, Focus blocking, web-session ownership and video-only mode fail closed. No automatic shortcut slots, provider catalogs or signing changes. Source and seven static checks only; native and Siri execution pending.

## QF-CARPLAY-002 — Eligible video routing (2026-12-18)

QF-CARPLAY-002 adds an AirPlay picker for eligible active video pages and a system CarPlay video row for an already-routed video in compatible sessions. Video-only signing opt-in; combined mode requires matching Apple approval. No native builds, receiver, vehicle or live provider checks.

## QF-CARPLAY-001 — CarPlay audio (2026-12-18)

QF-CARPLAY-001 implements an audio-only CarPlay foundation. Apple entitlement approval and signed iPhone/vehicle validation are pending. Default signing is unchanged. Offline audio uses the existing library; eligible website sessions use system Now Playing without creating WebViews.

## QF-138 — Media reloads (2026-12-18)

Aha, ETV Win and Sun NXT simulations reproduced stale episode and subtitle shortcuts across media reloads. Live markup, signed-in playback and WebKit event timing remain unverified.

## QF-137 — Live guide search (2026-12-18)

Simulated Tubi and Pluto TV guides exposed channel filters to catalog queries. Live guide markup, localization and actual playback continuity remain unverified.

## QF-136 — Catalog search and subtitle tabs (2026-12-18)

Hulu, HBO Max, Paramount+ and Peacock simulations reproduced catalog queries entering language filters and duplicate taps on selected subtitle tabs. Signed-in playback, localized panel labels and VoiceOver remain unverified.

## QF-135 — Shortcut navigation (2026-12-18)

Netflix, Prime Video and Disney+ simulations reproduced stale Next Episode actions after history traversal or page suspension. Signed-in playback and actual WebKit restoration still need device verification. YouTube card and Music layout checks remain pending on iPhone.

## YouTube card polish (2026-12-18)

YouTube and Music v11 use continuous artwork edges, compact metadata and measured native footer clearance. Live WebKit checks pending.

## Facebook feed rows and search (2026-12-18)

Facebook Home uses inset composer and Stories rows. Check swipes, Photo and the rounded search field on iPhone in both themes.

## YouTube and Music graphite surfaces (2026-12-18)

YouTube and Music use v10 graphite cards and neutral capsules. Verify thumbnails, Shorts and dock placement in WKWebView.

## QF-134 — Search cancellation and music controls (2026-12-18)

Simulations reproduced false search success after cancellation and stale YouTube Music controls. Signed-in playback and keyboard behavior need device checks. QF-FB-REELS-003 and QF-HOME-202 remain pending because their Swift, simulator and device checks were outside this no-build pass.

## Facebook mobile card sizing (2026-12-18)

The iPhone screenshot showed a left inset and a clipped right edge. The mobile feed now sizes inline pixel-width cards using the list width. Verify right-side controls, long-press reactions, text size and photo grids on a signed-in iPhone.

## Rounded provider content (2026-12-18)

RoundedContent runs in provider main frames. Sample markup passed DOM checks. Verify signed-in layouts, especially virtualized Facebook cards, embedded media, and streaming artwork on iPhone. Provider markup varies and unmatched elements retain their original styling.

## QF-FB-REELS-002 — Full-screen Facebook Reels (2026-12-18)

Root causes:
- Reels used to show QuietFeed's header and tab bar on every tap. Each time they appeared, the page's viewport changed size, so the reels re-snapped partway between items.
- Playback switched on every scroll frame at a 50% visible threshold.
- Snap rules existed only when Facebook's viewer was shorter than the screen.

All three are fixed in `FacebookReels.js` and `PlatformScreen.swift`. The JS suite passes 929/929, and 8 of the 15 new Reels cases fail against the previous script. Native builds were skipped by request: the Swift files pass a syntax-only parse, Xcode's live diagnostics timed out, and the new Swift test has not run.

Needs a signed-in device or simulator check:
- live markup for the snap list and title bar
- snapping feel at 120 Hz
- whether a single tap pauses Facebook's own player
- Back from Groups, Search, a profile and a shared link
- the home-indicator margin under captions
- Picture in Picture

## QF-HOME-201 — Home visual refinement (2026-12-18)

Implemented and checked on the iPhone 17 simulator at the default, XXL and AX Large text sizes. The bottom content clears the dock by 39 pt, the status bar stays clean, and no dashboard text is truncated. Screenshots are in `docs/artifacts/screenshots/home-refinement-2026-12-18/`. Provider marks are drawn by QuietFeed, because no licensed logo files are in the repository. Adding `ProviderLogo-<id>` image sets to the asset catalog replaces them. Not verified: a smaller iPhone width (17e or SE), landscape, the mini-player clearance during real playback, drag reordering by touch, Reduce Transparency and a physical device. Deferred: accent colour choice, section reordering, an Explore tab and an unread notification badge (QuietFeed stores no provider counts).

## QF-HOME-200 — Obsidian Liquid Glass Home (2026-12-18)

Phases 2–4 of the Home redesign are implemented: palette, header, Highlights carousel, status dashboard, category capsules and the tab bar. The build passed and the targeted Swift tests passed 35/35. The Home preview was checked in the Xcode canvas, but not in a simulator or on a device. The reference image named in the brief was not attached, so the layout follows the written specification. Deferred: notifications centre (no notification source yet), Explore tab (still five tabs), Continue Watching and Favorites card redesign with reordering, platform directory, mini-player restyle, secondary screen restyle and appearance controls. Downloads is replaced by Watchlist because provider downloads are not supported.

## QF-133 — Conversation search and Messages shortcuts (2026-12-18)

X, Threads and LinkedIn simulations reproduced misdirected queries and Messages shortcuts that closed or switched panels. Live signed-in layouts, localized labels and native focus remain unverified.

## QF-FB-APP-018b — Facebook live markup (2026-12-18)

A temporary probe on the signed-in iPhone 17 simulator showed that the live site has no article, feed or main roles. Its tabs append ", N of 6" to their labels, and its theme is declared by `data-theme-color`. After the fix, simulator screenshots show the duplicate strip gone, the bell badge, rounded stories with cyan unseen rings, the composer pill and dark post surfaces. Posts stay full width because Facebook sets widths inline. Not yet checked: Reels, Groups, Dynamic Type and landscape.

## QF-FB-APP-018 — Facebook reference design (2026-12-18)

The Xcode build passed and PlatformTabsTests passed 22/22. The JS suite passed 899/899. No simulator or device run. Verify the header, chips, bar height, dark cards and the Reels fade on a signed-in iPhone, and check the Your groups and Discover fallback paths against the live site.

## QF-FB-APP-017 — Facebook Pages and Events (2026-12-18)

Pages and Events routing, card styling, drafts and Back pass in simulated pages. Script-only change; native builds skipped by request. Live markup, RSVP and calendar export and the native header title on individual pages need verification on a signed-in iPhone.

## QF-FB-APP-016 — Facebook Menu and Saved (2026-12-18)

The More sheet searches navigation actions and Saved descriptions. Verify the Swift layout, VoiceOver, pinned Saved search results and collection navigation on iPhone when builds resume.

## QF-FB-APP-015 — Facebook Video and fullscreen (2026-12-18)

Facebook Watch and Reel controls handle both document fullscreen and native WebKit video events. The Swift changes to safe area spacing and returning controls need iPhone verification when builds resume.

## QF-FB-APP-014 — Facebook Marketplace (2026-12-18)

Marketplace search preserves the provider query and avoids sending users to a blank global search from filtered results. Check the signed-in layout, seller drafts and Back on iPhone when native builds resume.

## QF-132 — Post and comment search (2026-12-18)

Simulated Instagram, TikTok and Reddit pages accepted site-wide queries in post and comment search controls. The website search bridge now skips recognized local controls. Live markup, localization and playback continuity still need device checks.

## Facebook feed styling (2026-12-18)

Facebook feed styling targets semantic articles, Story links and labeled post controls. Verify the selectors against the signed-in mobile feed on iPhone, including Story images, comment actions, dark mode and narrow screens.

## Facebook screenshot review (2026-12-18)

The iPhone screenshots showed background content behind the Facebook bars and a short Reel. Changes address bar contrast and portrait video sizing. Verify actual WKWebView layout and caption legibility when native builds resume.

## QF-FB-APP-013 — Facebook Groups and feed navigation (2026-12-18)

Groups navigation now rechecks links that change into filtered feeds. On a signed-in iPhone check the Groups badge, post navigation, comments and Back when builds resume.

## QF-FB-APP-012 — Facebook Friends and requests (2026-12-18)

Friends and Profile use section links when a secondary control appears first. Signed-in iPhone checks remain for the request count, opening a profile and returning to the request list.

## QF-FB-APP-011 — Facebook Messages and unsent replies (2026-12-18)

Facebook uses inbox links for Messages and checks visible conversation drafts before tab, Search and Create actions. Verify signed-in inbox routing and draft retention on iPhone when builds resume.

## QF-FB-APP-010 — Facebook notifications and Back (2026-12-18)

Facebook notification routing uses the existing history and tab handlers. Simulated Back covers both list URLs. Signed-in iPhone navigation and scroll restoration still need verification.

## QF-FB-APP-009 — Facebook unread badges (2026-12-18)

Facebook now retains the last confirmed unread counts during temporary overlays on the same page. Verify counts and tab taps on a signed-in iPhone when builds resume.

## QF-FB-APP-008 — Facebook Create and Photo (2026-12-18)

Facebook Create and Photo checks pass in simulated pages. Native builds remain paused. Actual iPhone picker presentation, cancellation and return to the composer still need validation.

## QF-131 — Music dock track changes (2026-12-18)

Simulated Spotify, Pandora, Amazon Music and YouTube Music players accepted stale commands when a hidden old title preceded the current title. The shared dock now checks duplicate metadata for visibility. Live provider transitions and native controls remain unverified.

## QF-130 — Drafts in reused search fields (2026-12-18)

Twitch and Crunchyroll simulations reproduced draft replacement and navigation away from a reused search input. Live markup, localized prompts and keyboard focus remain unverified.

## QF-129 — Mini-player handoff (2026-12-18)

Apple TV and ZEE5 simulations reproduced stale mini-player controls when another video took over presentation. WebKit event timing and signed-in playback still need device checks.

## QF-128 — Episode and subtitle panels (2026-12-18)

Aha, ETV Win and Sun NXT simulations reproduced stale episode actions and panel toggles. Actual provider markup, signed-in playback and native focus remain unverified.

## QF-127 — Live TV guide shortcuts (2026-12-18)

Simulated Tubi and Pluto TV guide buttons could activate after a channel change or close an expanded panel. The shortcut now checks the player and intended panel. Actual provider markup, channel switching and native playback remain unverified.

## QF-126 — Streaming shortcuts and Facebook Create (2026-12-18)

Simulated Facebook Create and Photo controls could activate after becoming unavailable or taking on a submit action. Twitch and Crunchyroll fixtures also reproduced navigation with unsent text and stale labels. Live account behavior, the system picker and VoiceOver remain unverified.

## QF-FB-APP-007 — Facebook Search focus and return (2026-12-17)

Four Facebook Search failures reproduced in jsdom before the fix. Eight new tests cover focus, dismissal, stale labels and navigation. Physical keyboard presentation, suggestions and live site markup remain unverified.

## QF-FB-APP-006 — Facebook section navigation (2026-12-17)

Facebook section reselect now checks drafts, dialogs and the live URL before requesting native scrolling. The JS fixtures passed. Native scroll behavior, shared links and Video highlighting still need iOS validation.

## QF-FB-APP-005 — Facebook tab customization (2026-12-17)

More reads the current pinned order directly, scales the grid and exposes pin actions to accessibility tools. Swift tests added for replacement, ordering and last-tab protection. Native checks deferred by request.

## QF-125 — Music navigation during edits (2026-12-17)

Spotify, Amazon Music and Pandora simulations reproduced 16 cases of navigation behind playlist or account dialogs. Navigation now waits for dismissal. Signed-in controls and draft retention still need an iPhone.

## QF-FB-APP-004 — Facebook draft protection (2026-12-17)

Focused Facebook fixtures pass for drafts, modal transitions, replacement navigation and search controls. Native build deferred by request. Signed-in iOS validation and the refresh band and Menu spacing checks remain open.

## QF-FB-APP-003 — Facebook shortcuts and Reel controls (2026-12-17)

Facebook shortcuts and playback guards have focused JS coverage. Swift compilation, signed-in layout and live actions are pending. The Groups/Profile refresh band and Menu spacing need live inspection.

## QF-FB-APP-002 — Facebook glass navigation and Reels controls (2026-12-17)

Facebook's app-style surface now uses short labelled glass tabs (Feed, Video, Friends, Alerts, More), a Discover segment for Friends/Groups, an expanded ordered More sheet, and a one-time route to Facebook's own Dark mode. Reels expose bounded glass play/pause, ±10-second, seek and mute controls that act only on the visible provider video. Build for testing passed; focused Swift tests pass 3/3 and Facebook Reels JS tests pass 38/38. Device validation remains pending.

## QF-FB-APP-001 — Facebook app-style chrome (2026-12-17)

The Facebook header, configurable tab bar, Menu sheet, unread badges, Messenger handoff and profile route work on the signed-in iPhone 17 simulator. Still unverified:
- Physical device, iPad, landscape and Dynamic Type at accessibility sizes.
- Non-English labels for badges, Reels and Video, which match English only.
- Facebook's pull-to-refresh band stuck on Groups and Profile, and the empty gap above Menu, both seen before this change.

## QF-124 — Single-line message drafts (2026-12-17)

X, Threads and LinkedIn simulations reproduced navigation away from single-line drafts and search overwriting a reused reply field. Live signed-in pages, localized labels and native resource loading remain unverified.

## QF-123 — Reddit and Threads dialog transitions (2026-12-17)

Seven Reddit and Threads simulations reproduced background navigation or search during dialog transitions. Shared dialog checks now block these actions and allow recovery after dismissal. Live sign-in, keyboard focus and VoiceOver remain unverified.

## QF-122 — App prompt dismissal (2026-12-17)

Instagram, TikTok and Facebook simulations reproduced presses on repurposed controls and dismissal inside editors. Prompt tests cover these transitions and restoring reused dialogs. Live sign-in, comment drafts and VoiceOver remain unverified.

## QF-121 — Facebook Reels Like confirmation (2026-12-17)

Facebook Reels fixtures exposed duplicate Like presses, hidden and repurposed targets and stale confirmations. Eight new cases cover these paths and button replacement. Live Facebook interaction and YouTube fullscreen continuity still require a device.

## QF-120 — YouTube fullscreen exit (2026-12-17)

Three simulated YouTube transitions left QuietFeed bars hidden when the native exit event was missing. The bridge now recovers on player removal, inline playback and PiP. Native exit, playback continuity and scroll position remain unverified.

## QF-119 — Picture in Picture handoff (2026-12-17)

YouTube, Twitch and Netflix fixtures reproduced Picture in Picture targeting a secondary video and overlapping WebKit presentation. Native Home, Control Center and return transitions and actual provider eligibility remain unverified.
