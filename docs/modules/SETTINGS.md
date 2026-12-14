# Settings

**Purpose:** Manage app, playback, browser, content, Home, widgets, privacy/storage, accessibility, diagnostics, accounts, and native integrations.

**Implementation:** `SettingsScreen` and `AccountsScreen` are in legacy-named `SettingsScreens.swift`; browser settings/switcher live in `BrowserSessionScreens.swift`; automation UI in `AutomationCenterScreen.swift`. Destructive cleanup releases PlayerSession stores, uses `WebsiteDataCleaner`, records retry failures, and saves SwiftData errors.

**Flow:** native grouped controls → AppStorage/SwiftData/environment services → relevant coordinator. Confirmations guard deletion.

**Dependencies/interfaces:** PlayerSession, RuleStore, AppLock, Focus/Usage/OfflineAudio stores, LauncherSnapshot, native capability checks.

**Limits:** Obsidian Glass has no theme selector. Some system integrations require manual iOS Settings configuration. Offline audio is user-imported only.

**Tests:** cleanup/account/app-lock/focus tests in Swift suite; device testing required for Face ID, storage deletion, widgets, and system settings.

**Pending:** remove legacy filename/duplicate rows only with regression coverage; adaptive layout audit.
