# Media Library

## YouTube playlists and repeat (2026-12-30)

My Playlists stores ordered, deduplicated YouTube video IDs and display fields in Account.youtubePlaylistsData. URLs are rebuilt from validated IDs. A failed save restores the previous playlist data. This local collection is separate from provider playlists and the Watch Later archive.

## My Moments (2026-12-30)

My Moments reads the active YouTube account’s existing data field. It accepts the legacy key-to-seconds map and writes an array of keys, seconds, optional titles and labels on edit. Older app versions cannot read the new format. Search stays local. Missing titles fall back to Watch Later and permitted active-account history. Playback rebuilds and validates a YouTube watch URL from the key before passing the saved second to PlayerSession.

## YouTube chapters and bookmarks (2026-12-30)

Account.youtubeMomentsData is an optional SwiftData field containing canonical YouTube video keys and sorted whole-second offsets. Explicit bookmarks are independent of history and Watch Later. They leave with the account and are excluded from the Watch Later archive. Save failures restore just the previous bookmark data.

## QF-236 — Save Current Page async ownership (2026-12-20)

Save Current Page captures the source WebModel and account before awaiting page metadata. The metadata reader verifies cancellation, teardown, native-tab absence and the exact WebView URL after the JavaScript result returns. Before duplicate lookup or insertion, PlatformScreen requires the same model to remain presented and the same data-store account to own the active platform session. A superseded request returns silently so it cannot save stale content or display feedback over the replacement session. Existing canonical-link/title checks, duplicate behavior, SwiftData persistence and user-edited data are unchanged.

## QF-229 — Music catalog metadata and preview ownership (2026-12-20)

Spotify, Pandora and Amazon Music catalog identity comparisons use secure provider URLs and library-aligned ID/parent-path forms, including the Amazon Music trackAsin alias. Only a same-provider, same-kind contradiction blanks the outgoing page title, creator and artwork. A page/album key is not evidence of the active track; no title matching or new persisted track attribution is introduced. Native current-URL history attribution and explicit Save Current Page post-await ownership remain device-only gaps.

## QF-228 — YouTube video aliases and terminal identity (2026-12-20)

PlaybackStatus now aligns its secure YouTube video identity evidence with the library’s watch/shorts/live/embed/short-link keys. Only explicit same-provider contradictions suppress page description fields; titled Music Media Session metadata remains coherent and cross-provider or malformed references are inconclusive. A changed recognized video key prevents a retained owner’s stale completion report until refreshed by real playing or owner adoption. Native PlatformScreen history callbacks already guard owner generation, account, platform and stable content keys; current-URL attribution, actual persistence and explicit Save Current Page post-await ownership need native tests.

## QF-221 — Secure provider metadata identity evidence (2026-12-20)

Recognized playback identity URLs now share secure absolute HTTPS parsing (including rejection of malformed authority, credentialed/nonstandard-port URLs, known restricted paths/hosts and sensitive query names) before provider-specific IDs are considered. YouTube Music and YouTube retain distinct provider ownership, consistent with the native library validator; cross-provider references do not establish stale metadata. A valid same-provider mismatch still withholds page descriptors; missing/invalid/unrelated references preserve the existing page fallback. QF-166/167 regional and remaining streaming identity fixtures pass as part of the complete metadata suite. No persistence or explicit save changes; the native await/session ownership and title fallback remain separate checks.

## QF-165 — On-demand episode metadata ownership (2026-12-20)

PlaybackStatus extends the known streaming identity comparison to Hulu watch/movie/series and Paramount+ video/movies ID-after-last-marker shapes, plus HBO Max video/movie/episode/feature and Peacock watch/playback full validated content tails. The shared tail parser preserves Disney+ behavior and retains parent identity. HBO Max and Max are one provider; unrelated CBS/NBC/Disney affiliate domains are not newly classified as playback providers. Same recognized key preserves ongoing status across aliases while different recognized keys or unrecognized path changes retain existing late-event guards. Explicit same-provider same-kind og:url disagreement suppresses title/creator/artwork until matching descriptive metadata arrives. Different kinds, invalid or restricted links and unrelated hosts are inconclusive. No stored keys or native account boundaries change; explicit saving, real device metadata arrival and app history verification remain pending.

## QF-164 — Streaming metadata ownership and music continuity (2026-12-20)

PlaybackStatus uses the recognized Netflix watch/title ID, Prime episodeId or asin and detail/dp ID shape (with the existing detail slug heuristic), and Disney play/video/movies/series full content tail for route identity and explicit Open Graph comparisons. A matching key preserves progress across aliases; unrecognized routes use the existing path-based guard, with all identity query values retained locally for ambiguous Prime queries. Duplicate or malformed query identities are not evidence of a match. Explicit same-provider, same-kind mismatch with og:url withholds descriptive title/author/image but does not stop status/progress. A different kind, unrecognized or unrelated OG reference is inconclusive; Netflix watch/title share a key by the library validator convention. No stored keys or account schema change. The more-specific music.amazon.com ownership is excluded from Prime route classification, preserving continuous playback status while browsing. Same-path episode changes, actual provider metadata timing, native history URL attribution and explicit page saving remain independent device/native checks.

## QF-162 — Social post aliases and metadata ownership (2026-12-19)

PlaybackStatus expands the recognized social identity comparison to X status/statuses, Threads post, Reddit comments and exact redd.it post links, TikTok video/photo (distinct kinds), and LinkedIn activity URNs including encoded colons and posts. These follow known SharedWatchLaterValidator shapes without changing stored keys. Identical keys preserve status across author/slug/query aliases. Reddit and TikTok use the existing social route-ownership and visibility checks; new content or catalog path requires fresh playback. Explicit same-provider og:url disagreement with a recognized current ID suppresses title/creator/artwork until it resolves, with unresolved/cross-provider identities inconclusive. No provider media actions, account schema or explicit Save Current Page changes. Real WebKit timing and native history updates remain pending.

## QF-161 — Social content identity and metadata ownership (2026-12-19)

PlaybackStatus now uses recognized Facebook keys for watch/video.php v queries, reel/videos aliases and posts; Instagram p/reel/tv kinds remain distinct, matching the saved-library validator’s known identity shapes. Identity changes require new playback while same-ID host/path/query aliases preserve continuity; unrecognized routes retain pathname guards. On these two provider domains, an explicitly different recognized same-provider og:url suppresses title/creator/artwork until it matches; missing/unresolved or cross-provider OG references do not establish staleness. Account-scoped native persistence and explicit Save Current Page are unchanged. This is fixture-backed bridge behavior, not a guarantee of live provider metadata timing or native history correctness.

## QF-160 — Coherent playback metadata snapshots (2026-12-19)

PlaybackStatus treats a nonblank YouTube Music Media Session title as the source of one coherent track snapshot; missing artist/art/album remain absent rather than being taken from unrelated page fields. Untitled sessions fall back to page metadata. Artwork selection keeps the last nonblank entry. For page fallback on YouTube hosts, only explicit valid HTTPS /watch IDs are compared with og:url; disagreement suppresses descriptive fields, while progress/status continue. The same ID across host/query variants stays valid. Missing or unrecognized OG identity does not prove staleness; other routes and the explicit Save Current Page path are unchanged. Structured signatures avoid delimiter collisions and are committed only after a successful bridge post. Existing native canonical-key and account ownership checks remain in place. Native callback timing and actual saved/history updates remain device-only verification.

## QF-084 — Phase 1 media identity and profile isolation (2026-12-13)

The app and Share extension use SharedWatchLaterValidator. Content hosts exclude unrelated authentication domains. A provider-specific identifier is required to record playback. A supported ordinary link can still be bookmarked. Rules reflect known URL shapes and need testing with real regional links.

PlaybackHistoryItem.canonicalKey remains the unique SwiftData storage column. Account-scoped rows include an internal owner prefix. Use contentKey outside storage and visible(_:accounts:) before displaying, exporting, publishing or merging rows. A shared saved title is never a fallback source of another profile’s position.

MediaIdentityRepair updates recognizable legacy keys and collection membership identifiers together. Repeated launches are safe. Unresolved or conflicting rows remain stored. Never assign a mismatched provider’s account to another service. Previously overwritten positions cannot be reconstructed.

**Purpose:** Organize saved provider references, playback history, favorites, Watch Later, custom/smart collections, search, and archive transfer.

**Implementation:** SwiftData models and pure merge/search/smart logic live in `SavedLibrary.swift`; canonical URL/title logic in `WatchLater.swift`; versioned import/export in `LibraryArchive.swift`; UI in `UniversalLibraryScreen.swift` (legacy views remain in `SavedLibraryScreen.swift`). Memberships relate one item to many collections without duplicating media.

**Sapphire look:**
- Quick-access cards show their symbol on a `CrystalSymbol` tile.
- Recently Added cards use `spatialCard` (open-book tilt, provider-tinted reflection), with scroll clipping disabled so the tilt isn't cut.
- Shelf and Library Search rows sit on drawn glass with clear list backgrounds, and progress and favourites are sapphire.
- Empty shelves use `GlassEmptyState`.
- A DEBUG-only "Sapphire Library" preview seeds clearly labelled sample titles in an in-memory store.

**Flow:** validated URL/media event → canonical key → upsert saved/history row → merge into `UniversalLibraryItem` → library/Home/widget views.

**Dependencies/interfaces:** PlayerSession typed playback routes, RuleStore platform names, Share inbox, LauncherSnapshot.

**Limits:** references only, no provider media downloads. Metadata is optional and applied only to matching canonical keys. iCloud sync is not implemented.

**Tests:** dedupe, membership/delete/undo, migration defaults, metadata, search, 10k synthetic search, archive security in `LibraryTests` (SavedLibraryTests) and `SearchTests`.

**Pending:** device Share/open flow, large-library UI profiling, optional iCloud prerequisites evaluation.
