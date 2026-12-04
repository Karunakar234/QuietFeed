# Roadmap

Statuses reflect code plus recorded verification, not desired scope.

| Phase | Objective | Status | Dependencies / acceptance / verification | Key files |
|---|---|---|---|---|
| 01 Obsidian Glass Home | Premium compact Home and floating navigation | DONE | Real data, preserved routing; build verified, current visual recheck pending | `HomeScreen.swift`, `HomeCards.swift`, `ObsidianGlass.swift`, `RootView.swift` |
| 02 Embedded Platform Experience | Shared native browser shell and provider-safe navigation | DONE | Authentication/session preservation; live provider checks UNVERIFIED | `PlatformScreen.swift`, `WebModel.swift`, `NavigationGuard.swift` |
| 03 Advanced Control Center | Filters, Blocking, Stats, Settings | DONE | Real local state only; build and focused tests recorded in history | `FiltersScreen.swift`, `ControlCenterScreens.swift`, `StubScreens.swift` |
| 04 Universal Media Library | Saved media, history, collections, search/import/export | DONE | Migration-safe optional metadata and relationship membership; unit coverage exists | `SavedLibrary.swift`, `UniversalLibraryScreen.swift`, `LibraryArchive.swift` |
| 05 Advanced Media Playback | One playback owner, mini-player, recovery, progress | DONE | Device PiP/background/route verification UNVERIFIED | `PlayerSession.swift`, `MediaPlaybackEngine.swift`, `PlatformScreen.swift` |
| 06 Intelligent Browser Sessions | Reuse, bounded pool, restoration, private sessions | DONE | Pure lifecycle/pool tests exist; memory profile PENDING | `BrowserSessionEngine.swift`, `PlayerSession.swift`, `BrowserSessionScreens.swift` |
| 07 Interactive iOS Widgets | Launchers, library/media, Lock Screen, controls | DONE | Extension builds; actual installation/configuration UNVERIFIED | `QuietFeedWidgets/`, `LauncherSnapshot.swift` |
| 08 Siri Shortcuts and App Intents | Typed intents, Spotlight, quick actions, automation UI | DONE | Unit coverage exists; Siri/Action Button/Control Center device verification UNVERIFIED | `AppIntents.swift`, `NativeIntegrations.swift`, `AutomationCenterScreen.swift` |
| 09 iPad and Adaptive Layout | Responsive window and orientation behavior | PENDING | Requires phases 01–08; verify compact/regular resizing without WebView recreation | UI screens and theme layout tokens |
| 10 Performance and Battery | Measure and fix confirmed bottlenecks | PENDING | Requires stable layouts; Instruments baseline and comparable post-run required | Web, image, filter, session modules |
| 11 Security and Stability Audit | Close hardening, privacy, recovery, dependency findings | IN_PROGRESS | Existing guards present; Enhanced Security rollout and final analyzer run pending | `NavigationGuard.swift`, project settings, `SECURITY.md` |
| 12 App Store Release Readiness | Device matrix, privacy, signing, screenshots, release build | BLOCKED | Depends on 09–11 and physical iPhone verification | `RELEASE_CHECKLIST.md` |
