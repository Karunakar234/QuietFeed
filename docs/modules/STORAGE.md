# Storage

**Purpose:** Persist user-owned configuration/media safely while isolating provider website sessions and extension data.

**Implementation:** `StillfeedApp` creates SwiftData for `PlatformSetting`, `Account`, `WatchLaterItem`, `SavedCollection`, `SavedCollectionMembership`, and `PlaybackHistoryItem`. Optional/defaulted fields support lightweight migration. UserDefaults stores small preferences and sanitized restoration. Account UUIDs identify persistent WKWebsiteDataStores. App Group stores versioned widget snapshots and a durable Share inbox.

**Flow:** UI/provider event → validated model update → `ModelContext.save` → derived Home/library/widget state. Cleanup closes relevant WebModels before data-store removal and records failures in `CleanupRetryLedger`.

**Dependencies/interfaces:** library logic/archive, PlayerSession cleanup, LauncherSnapshot, WatchLaterHandoff, AppLock.

**Limits:** no CloudKit/iCloud sync is configured; authentication cookies never enter SwiftData/widget payloads. Essential persistence cannot depend on termination callbacks.

**Tests:** migration-safe defaults, cleanup retry, account isolation, inbox retry/deduplication, archive validation, reset tests.

**Pending:** file-protection review, destructive-flow device testing, optional iCloud prerequisite assessment.
