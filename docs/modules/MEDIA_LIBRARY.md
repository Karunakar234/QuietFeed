# Media Library

## QF-084 — Phase 1 media identity and profile isolation (2026-12-13)

The app and Share extension use SharedWatchLaterValidator. Content hosts exclude unrelated authentication domains. A provider-specific identifier is required to record playback. A supported ordinary link can still be bookmarked. Rules reflect known URL shapes and need testing with real regional links.

PlaybackHistoryItem.canonicalKey remains the unique SwiftData storage column. Account-scoped rows include an internal owner prefix. Use contentKey outside storage and visible(_:accounts:) before displaying, exporting, publishing or merging rows. A shared saved title is never a fallback source of another profile’s position.

MediaIdentityRepair updates recognizable legacy keys and collection membership identifiers together. Repeated launches are safe. Unresolved or conflicting rows remain stored. Never assign a mismatched provider’s account to another service. Previously overwritten positions cannot be reconstructed.

**Purpose:** Organize saved provider references, playback history, favorites, Watch Later, custom/smart collections, search, and archive transfer.

**Implementation:** SwiftData models and pure merge/search/smart logic live in `SavedLibrary.swift`; canonical URL/title logic in `WatchLater.swift`; versioned import/export in `LibraryArchive.swift`; UI in `UniversalLibraryScreen.swift` (legacy views remain in `SavedLibraryScreen.swift`). Memberships relate one item to many collections without duplicating media.

**Flow:** validated URL/media event → canonical key → upsert saved/history row → merge into `UniversalLibraryItem` → library/Home/widget views.

**Dependencies/interfaces:** PlayerSession typed playback routes, RuleStore platform names, Share inbox, LauncherSnapshot.

**Limits:** references only, no provider media downloads. Metadata is optional and applied only to matching canonical keys. iCloud sync is not implemented.

**Tests:** dedupe, membership/delete/undo, migration defaults, metadata, search, 10k synthetic search, archive security in `LibraryTests` (SavedLibraryTests) and `SearchTests`.

**Pending:** device Share/open flow, large-library UI profiling, optional iCloud prerequisites evaluation.
