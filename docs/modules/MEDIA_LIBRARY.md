# Media Library

**Purpose:** Organize saved provider references, playback history, favorites, Watch Later, custom/smart collections, search, and archive transfer.

**Implementation:** SwiftData models and pure merge/search/smart logic live in `SavedLibrary.swift`; canonical URL/title logic in `WatchLater.swift`; versioned import/export in `LibraryArchive.swift`; UI in `UniversalLibraryScreen.swift` (legacy views remain in `SavedLibraryScreen.swift`). Memberships relate one item to many collections without duplicating media.

**Flow:** validated URL/media event → canonical key → upsert saved/history row → merge into `UniversalLibraryItem` → library/Home/widget views.

**Dependencies/interfaces:** PlayerSession typed playback routes, RuleStore platform names, Share inbox, LauncherSnapshot.

**Limits:** references only, no provider media downloads. Metadata is optional and applied only to matching canonical keys. iCloud sync is not implemented.

**Tests:** dedupe, membership/delete/undo, migration defaults, metadata, search, 10k synthetic search, archive security in `ReliabilityAndPrivacyTests`.

**Pending:** device Share/open flow, large-library UI profiling, optional iCloud prerequisites evaluation.
