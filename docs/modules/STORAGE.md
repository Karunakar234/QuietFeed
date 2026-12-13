# Storage

## QF-084 — Phase 1 media identity and profile isolation (2026-12-13)

Local profiles have separate website stores, recent searches and playback history. Account switching releases the previous playback owner and opens the provider home. Removing a profile requires confirmation before clearing its local data. Saved titles and collections are shared across profiles. Unowned legacy history is hidden when a platform has accounts. The inbox matches equivalent content links and refreshes saved identities when the library changes.

**Purpose:** Persist user-owned configuration/media safely while isolating provider website sessions and extension data.

**Implementation:** `StillfeedApp` creates SwiftData for `PlatformSetting`, `Account`, `WatchLaterItem`, `SavedCollection`, `SavedCollectionMembership`, and `PlaybackHistoryItem`. Optional/defaulted fields support lightweight migration. UserDefaults stores small preferences and sanitized restoration. Account UUIDs identify persistent WKWebsiteDataStores. App Group stores versioned widget snapshots and a durable Share inbox.

**Flow:** UI/provider event → validated model update → `ModelContext.save` → derived Home/library/widget state. Cleanup closes relevant WebModels before data-store removal and records failures in `CleanupRetryLedger`.

**Dependencies/interfaces:** library logic/archive, PlayerSession cleanup, LauncherSnapshot, WatchLaterHandoff, AppLock.

**Limits:** no CloudKit/iCloud sync is configured; authentication cookies never enter SwiftData/widget payloads. Essential persistence cannot depend on termination callbacks.

**Tests:** migration-safe defaults, cleanup retry, account isolation, inbox retry/deduplication, archive validation, reset tests.

**Pending:** file-protection review, destructive-flow device testing, optional iCloud prerequisite assessment.
