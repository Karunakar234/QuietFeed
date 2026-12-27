import SwiftData
import SwiftUI
#if canImport(UIKit)
import UIKit
#endif
#if os(macOS)
import AppKit
#endif

struct RootView: View {
    @Environment(RuleStore.self) private var ruleStore
    @Environment(\.modelContext) private var context
    @Environment(WeeklyInsightsStore.self) private var insights
    @Environment(\.scenePhase) private var scenePhase
    @Environment(AppLock.self) private var appLock
    @Environment(IntentRouter.self) private var intentRouter
    @Environment(FocusSessionStore.self) private var focus
    @Query private var settings: [PlatformSetting]
    @Query private var watchLaterItems: [WatchLaterItem]
    @Query private var accounts: [Account]
    @Query private var allHistory: [PlaybackHistoryItem]
    private var playbackHistory: [PlaybackHistoryItem] {
        PlaybackHistoryItem.visible(allHistory, accounts: accounts)
    }
    @Query private var savedCollections: [SavedCollection]
    @Query private var collectionMemberships: [SavedCollectionMembership]
    @AppStorage("didOnboard") private var didOnboard = false
    @AppStorage(NativeIntegrationPreferences.spotlightEnabled) private var spotlightEnabled = true
    @AppStorage(NativeIntegrationPreferences.indexPlaybackHistory) private var indexPlaybackHistory = false
    @State private var session = PlayerSession()
    @Environment(ConnectivityMonitor.self) private var connectivity
    @State private var offlineSearch = false
    @State private var showFocusBlocked = false
    @State private var showSessionSwitcher = false

    var body: some View {
        VStack(spacing: 0) {
            #if os(macOS)
            if !session.isVideoFullscreen {
                HStack {
                    MacWindowControlBar(onToggleFullScreen: {
                        session.expand()
                    })
                    Spacer()
                }
                .padding(.horizontal, Space.s4)
                .frame(height: 28)
                .accessibilityElement(children: .contain)
            }
            #endif

            Group {
                if !ruleStore.isLoaded {
                    VStack(spacing: Space.s12) {
                        ProgressView()
                        Text("Preparing your quieter feed")
                            .font(TypeRole.footnote)
                            .foregroundStyle(Theme.color.textMuted)
                    }
                    .padding(Space.s24)
                    .glassEffect(.regular, in: .rect(cornerRadius: Radius.lg))
                    .background { ObsidianGlassBackground() }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Loading")
                } else if didOnboard {
                    // A full-screen platform covers the tabs; VoiceOver must not reach them through it.
                    // The mini-player leaves the tabs usable, so they stay accessible then.
                    MainTabs(isCovered: session.platform != nil && !session.isMinimized)
                        #if DEBUG && os(iOS)
                        .onAppear {
                            if ProcessInfo.processInfo.arguments.contains("-QFTestFullscreen") {
                                session.open(FullscreenFixture.platform)
                            }
                        }
                        #endif
                        // The open platform sits above the tabs, full screen or as the mini-player.
                        // It lives here rather than in a cover so shrinking it keeps the same web view playing.
                        .overlay {
                            if let platform = session.platform {
                                PlatformScreen(platform: platform, startURL: session.startURL,
                                               resumePosition: session.resumePosition,
                                               resumeShouldPlay: session.resumeShouldPlay).id(session.openID)
                            }
                        }
                        .environment(session)
                } else {
                    OnboardingFlow { didOnboard = true }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ObsidianGlass.background)
        #if os(iOS)
        .statusBarHidden(session.isVideoFullscreen)
        .persistentSystemOverlays(session.isVideoFullscreen ? .hidden : .automatic)
        #endif
        .preferredColorScheme(.light)
        // With the lock on, the cover also hides the screen whenever the app isn't active,
        // so the app switcher's snapshot doesn't show the open feed.
        .overlay {
            if appLock.isLocked || (appLock.isEnabled && scenePhase != .active) {
                LockCover()
            }
        }
        #if os(iOS) && canImport(CarPlay)
        .onAppear {
            QuietFeedCarPlayServices.shared.register(session: session)
            QuietFeedCarPlayServices.shared.onboarded = didOnboard
        }
        #endif
        .task {
            await ruleStore.load()
            await AdBlocker.prepare()
            repairMediaKeys()
            seedSettings()
            publishLauncher()
            updateNativeIntegrations()
            takeWidgetRequest()
            takeQuickAction()
            openRequestedPlatform()
            openRequestedDeepLink()
            importWatchLaterInbox()
            await appLock.promptIfNeeded()
        }
        #if canImport(UIKit)
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIApplication.didReceiveMemoryWarningNotification) {
                session.handleMemoryWarning()
            }
        }
        #endif
        .onChange(of: intentRouter.pendingPlatformID) { _, _ in openRequestedPlatform() }
        .onChange(of: intentRouter.pendingDeepLink) { _, _ in openRequestedDeepLink() }
        .onChange(of: intentRouter.pendingWatchLaterURL) { _, _ in importWatchLaterInbox() }
        .onChange(of: didOnboard) { _, value in
            #if os(iOS) && canImport(CarPlay)
            QuietFeedCarPlayServices.shared.onboarded = value
            #endif
            openRequestedPlatform()
        }
        .onChange(of: launcherSignature) { _, _ in publishLauncher() }
        .onChange(of: widgetLibrarySignature) { _, _ in publishLauncher() }
        .onChange(of: watchLaterItems.map(\.canonicalKey)) { _, keys in
            WatchLaterInbox.replaceSavedKeys(keys)
        }
        .onChange(of: widgetLibrarySignature) { _, _ in updateNativeIntegrations() }
        .onChange(of: launcherSignature) { _, _ in updateNativeIntegrations() }
        .onChange(of: spotlightEnabled) { _, _ in updateNativeIntegrations() }
        .onChange(of: indexPlaybackHistory) { _, _ in updateNativeIntegrations() }
        .onOpenURL { url in
            guard let route = LauncherSnapshot.deepLink(from: url) else { return }
            intentRouter.pendingDeepLink = route
            openRequestedDeepLink()
        }
        .alert("Search unavailable offline", isPresented: $offlineSearch) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Connect to search websites. Saved items and playback history are still searchable on Home.")
        }
        .alert("Focus session active", isPresented: $showFocusBlocked) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Platform opening is blocked inside QuietFeed until the focus session ends.")
        }
        .sheet(isPresented: $showSessionSwitcher) { ObsidianSessionSwitcher() }
        #if canImport(UIKit)
        .task {
            for await _ in NotificationCenter.default.notifications(named: .quietFeedQuickAction) {
                takeQuickAction()
            }
        }
        #endif
        .onChange(of: scenePhase) { _, phase in
            // Save this week's batched counts before the system may suspend the app.
            if phase != .active { insights.flush() }
            if phase == .background { appLock.lock() }
            if phase == .active {
                importWatchLaterInbox()
                takeWidgetRequest()
                takeQuickAction()
                Task { await appLock.promptIfNeeded() }
            }
        }
    }

    private func openRequestedDeepLink() {
        guard let route = intentRouter.pendingDeepLink, ruleStore.isLoaded, didOnboard else { return }
        switch route {
        case .platform(let id):
            intentRouter.pendingDeepLink = nil
            intentRouter.pendingPlatformID = id
            openRequestedPlatform()
        case .resumeMedia(let canonicalKey):
            let historyItem = playbackHistory.first(where: { $0.contentKey == canonicalKey })
            let savedItem = watchLaterItems.first(where: { $0.canonicalKey == canonicalKey })
            guard let platformID = historyItem?.platformID ?? savedItem?.platformID,
                  let platform = ruleStore.platform(id: platformID),
                  let url = historyItem?.url ?? savedItem?.url else {
                intentRouter.pendingDeepLink = nil
                return
            }
            guard !(focus.isActive && focus.blocksPlatforms) else {
                intentRouter.pendingDeepLink = nil
                showFocusBlocked = true
                return
            }
            intentRouter.pendingDeepLink = nil
            settings.first { $0.platformID == platform.id }?.lastOpenedAt = .now
            withAnimation(Motion.gentle) {
                session.open(platform, at: url, resumePosition: historyItem?.position,
                             resumeShouldPlay: historyItem?.wasPlaying ?? true)
            }
        case .platformSearch(let id, let query):
            guard !(focus.isActive && focus.blocksPlatforms) else {
                intentRouter.pendingDeepLink = nil
                showFocusBlocked = true
                return
            }
            guard connectivity.isOnline else {
                intentRouter.pendingDeepLink = nil
                offlineSearch = true
                return
            }
            guard !session.cleanupPlatformIDs.contains(id),
                  let platform = ruleStore.platform(id: id),
                  let url = PlatformSearchRoute.url(for: id, query: query) else {
                intentRouter.pendingDeepLink = nil
                return
            }
            intentRouter.pendingDeepLink = nil
            settings.first { $0.platformID == id }?.lastOpenedAt = .now
            withAnimation(Motion.gentle) { session.open(platform, at: url, isSearch: true) }
        case .filterPreset(let rawValue):
            intentRouter.pendingDeepLink = nil
            applyFilterPreset(rawValue)
        case .platformSessions:
            intentRouter.pendingDeepLink = nil
            showSessionSwitcher = true
        default:
            // Home, Settings, and their sheets consume these routes after MainTabs selects the tab.
            break
        }
    }

    private func takeQuickAction() {
        #if canImport(UIKit)
        guard let type = UserDefaults.standard.string(forKey: NativeIntegrationPreferences.pendingQuickAction) else { return }
        UserDefaults.standard.removeObject(forKey: NativeIntegrationPreferences.pendingQuickAction)
        if let route = QuietQuickActionManager.route(for: type) {
            intentRouter.pendingDeepLink = route
            openRequestedDeepLink()
        }
        #endif
    }

    private func updateNativeIntegrations() {
        let platformEntries = LauncherSnapshot.entries(settings: settings, platforms: ruleStore.platforms)
        #if canImport(UIKit)
        QuietQuickActionManager.update(platforms: platformEntries, hasResumableMedia: !playbackHistory.isEmpty)
        #endif
        #if canImport(CoreSpotlight)
        var records = platformEntries.map {
            SpotlightRecord(id: "platform:\($0.id)", domain: "quietfeed.platforms", title: $0.name,
                            subtitle: $0.isFavorite ? "Favorite platform" : "QuietFeed platform",
                            keywords: ["QuietFeed", $0.name], route: .platform($0.id))
        }
        records += watchLaterItems.prefix(200).map {
            SpotlightRecord(id: "media:\($0.canonicalKey)", domain: "quietfeed.library", title: $0.title,
                            subtitle: ruleStore.platform(id: $0.platformID)?.name,
                            keywords: ["Watch Later", $0.platformID], route: .resumeMedia($0.canonicalKey))
        }
        records += savedCollections.prefix(100).map {
            SpotlightRecord(id: "collection:\($0.id.uuidString)", domain: "quietfeed.collections", title: $0.name,
                            subtitle: "QuietFeed collection", keywords: ["Collection", "Saved Library"], route: .collection($0.id))
        }
        if indexPlaybackHistory {
            let savedKeys = Set(watchLaterItems.map(\.canonicalKey))
            records += playbackHistory.filter { !savedKeys.contains($0.contentKey) }.prefix(200).map {
                SpotlightRecord(id: "history:\($0.contentKey)", domain: "quietfeed.history", title: $0.title,
                                subtitle: ruleStore.platform(id: $0.platformID)?.name,
                                keywords: ["Playback History", $0.platformID], route: .resumeMedia($0.contentKey))
            }
        }
        records.append(SpotlightRecord(id: "settings:automation", domain: "quietfeed.settings",
                                       title: "Automation & Shortcuts", subtitle: "QuietFeed Settings",
                                       keywords: ["Siri", "Shortcuts", "Spotlight", "Action Button"], route: .automationSettings))
        Task { await QuietSpotlightIndexer.shared.update(records: records, enabled: spotlightEnabled) }
        #endif
    }

    private func applyFilterPreset(_ rawValue: String) {
        for setting in settings where setting.isEnabled {
            let toggles = ruleStore.toggles(for: setting.platformID)
            if rawValue == "disabled" {
                setting.ruleToggles = Dictionary(uniqueKeysWithValues: toggles.map { ($0.key, false) })
            } else if let preset = FilterPresetKind.allCases.first(where: {
                switch $0 {
                case .minimal: rawValue == FilterPresetIntentValue.minimal.rawValue
                case .balanced: rawValue == FilterPresetIntentValue.balanced.rawValue
                case .distractionFree: rawValue == FilterPresetIntentValue.distractionFree.rawValue
                }
            }) {
                setting.ruleToggles = FilterPresetLogic.values(for: preset, toggles: toggles)
            }
        }
        context.saveLoggingFailure()
    }


    /// Opens the platform an "Open Platform" shortcut asked for, once the app is past onboarding.
    private func openRequestedPlatform() {
        guard let id = intentRouter.pendingPlatformID, ruleStore.isLoaded, didOnboard else { return }
        intentRouter.pendingPlatformID = nil
        guard let platform = ruleStore.platform(id: id) else { return }
        // Widgets and links skip Home, so the Focus block is checked here as well.
        guard !(focus.isActive && focus.blocksPlatforms) else {
            showFocusBlocked = true
            return
        }
        settings.first { $0.platformID == id }?.lastOpenedAt = .now
        let setting = settings.first { $0.platformID == id }
        let destination = session.platform?.id == id ? nil : setting?.preferredStartURL(for: platform)
        withAnimation(Motion.gentle) { session.open(platform, at: destination) }
    }

    /// A widget icon tapped while QuietFeed wasn't running hands its platform over through the
    /// App Group (the widget's intent may run in the extension).
    private func takeWidgetRequest() {
        if let id = LauncherSnapshot.takePendingPlatformID() { intentRouter.pendingPlatformID = id }
        if let route = LauncherSnapshot.takePendingRoute() { intentRouter.pendingDeepLink = route }
    }

    /// Changes whenever anything the launcher widgets show changes.
    private var launcherSignature: [String] {
        settings.map {
            "\($0.platformID)|\($0.isEnabled)|\($0.isFavorite)|\($0.sortOrder)|\($0.lastOpenedAt?.timeIntervalSince1970 ?? 0)"
        }
    }

    private var widgetLibrarySignature: [String] {
        playbackHistory.map {
            "h|\($0.canonicalKey)|\($0.position)|\($0.totalDuration ?? -1)|\($0.updatedAt.timeIntervalSince1970)|\($0.title)"
        } + watchLaterItems.map {
            "s|\($0.canonicalKey)|\($0.isFavorite)|\($0.savedAt.timeIntervalSince1970)"
        } + savedCollections.map {
            "c|\($0.id)|\($0.name)|\($0.sortOrder)"
        } + collectionMemberships.map {
            "m|\($0.id)"
        }
    }

    private func publishLauncher() {
        LauncherSnapshot.publish(
            settings: settings, platforms: ruleStore.platforms, history: playbackHistory,
            saved: watchLaterItems, collections: savedCollections, memberships: collectionMemberships
        )
    }

    private func repairMediaKeys() {
        guard !ruleStore.platforms.isEmpty else { return }
        do {
            let saved = try context.fetch(FetchDescriptor<WatchLaterItem>())
            let rows = try context.fetch(FetchDescriptor<PlaybackHistoryItem>())
            let links = try context.fetch(FetchDescriptor<SavedCollectionMembership>())
            MediaIdentityRepair.apply(saved: saved, history: rows, memberships: links)
            if context.hasChanges { try context.save() }
        } catch {
            // Leave the original rows intact and retry on the next launch.
            context.rollback()
        }
    }

    private func importWatchLaterInbox() {
        guard ruleStore.isLoaded, !ruleStore.platforms.isEmpty else { return }
        if let direct = intentRouter.pendingWatchLaterURL,
           WatchLaterInbox.enqueue(direct) != .failed {
            intentRouter.pendingWatchLaterURL = nil
        }
        WatchLaterInbox.replaceSavedKeys(watchLaterItems.map(\.canonicalKey))
        var knownKeys = Set(watchLaterItems.map(\.canonicalKey))
        for entry in WatchLaterInbox.pending() {
            guard let url = entry.url,
                  let link = WatchLaterLinkValidator.validate(url, platforms: ruleStore.platforms),
                  let platform = ruleStore.platform(id: link.platformID) else {
                // Confirmed unsupported entries cannot succeed on retry with the same app rules.
                WatchLaterInbox.acknowledge(entry.id)
                continue
            }
            if knownKeys.contains(link.canonicalKey) {
                WatchLaterInbox.markSaved(link.canonicalKey)
                WatchLaterInbox.acknowledge(entry.id)
                continue
            }
            let title = SavedVideoTitle.pageTitle(entry.suggestedTitle, platformName: platform.name)
                ?? SavedVideoTitle.fallback(platformName: platform.name)
            context.insert(WatchLaterItem(canonicalKey: link.canonicalKey, platformID: link.platformID,
                                          url: link.url, title: title))
            do {
                try context.save()
                knownKeys.insert(link.canonicalKey)
                WatchLaterInbox.markSaved(link.canonicalKey)
                WatchLaterInbox.acknowledge(entry.id)
            } catch {
                // Roll back the failed model insertion but leave the inbox entry for next launch.
                context.rollback()
            }
        }
    }

    /// Makes sure every platform has a settings row, so screens never meet a missing one.
    private func seedSettings() {
        let existing = Set(settings.map(\.platformID))
        // On a set-up install, platforms added to the registry since (QF-STREAMING-EXPANSION-001) appear on
        // Home after the current ones; Edit Home can hide them. A first launch leaves the choice to onboarding.
        let isUpgrade = !existing.isEmpty
        var nextOrder = (settings.map(\.sortOrder).max() ?? -1) + 1
        for (index, platform) in ruleStore.platforms.enumerated() where !existing.contains(platform.id) {
            context.insert(PlatformSetting(platformID: platform.id, isEnabled: isUpgrade,
                                           sortOrder: isUpgrade ? nextOrder : index))
            nextOrder += 1
        }
    }
}

/// Covers everything while QuietFeed is locked. Audio and Picture in Picture keep playing.
private struct LockCover: View {
    @Environment(AppLock.self) private var appLock

    var body: some View {
        VStack(spacing: Space.s16) {
            Image(systemName: "lock.fill")
                .font(.largeTitle)
                .foregroundStyle(Neon.glow)
                .accessibilityHidden(true)
            Text("QuietFeed is locked")
                .font(TypeRole.title)
                .foregroundStyle(Theme.color.text)
                .accessibilityAddTraits(.isHeader)
            if appLock.isLocked {
                Button("Unlock") { Task { await appLock.unlock() } }
                    .buttonStyle(.app(.primary, .md))
                    .disabled(appLock.isAuthenticating)
                if appLock.lastError == .unavailable {
                    Text("Set a device passcode in Settings to unlock QuietFeed.")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .padding(Layout.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.color.bg.ignoresSafeArea())
        // Nothing behind the cover is reachable by touch or VoiceOver.
        .contentShape(Rectangle())
        .accessibilityAddTraits(.isModal)
    }
}

#if os(macOS)
private struct MacWindowControlBar: View {
    let onToggleFullScreen: () -> Void

    var body: some View {
        HStack(spacing: Space.s8) {
            windowButton("xmark", label: "Close window", tint: .red) {
                activeWindow?.performClose(nil)
            }
            windowButton("minus", label: "Minimize window", tint: .yellow) {
                activeWindow?.miniaturize(nil)
            }
            windowButton("arrow.up.left.and.arrow.down.right", label: "Enter or exit full screen", tint: .green) {
                onToggleFullScreen()
                activeWindow?.toggleFullScreen(nil)
            }
        }
        .frame(width: 52, height: 28, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var activeWindow: NSWindow? {
        NSApplication.shared.keyWindow ?? NSApplication.shared.mainWindow
    }

    private func windowButton(
        _ symbol: String,
        label: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 6, weight: .bold))
                .foregroundStyle(.black.opacity(0.72))
                .frame(width: 12, height: 12)
                .background(tint, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .frame(width: 12, height: 12)
        .accessibilityLabel(label)
    }
}
#endif

/// Six tabs, matching the Sapphire reference dock. A system `TabView` puts a sixth tab into UIKit's unstyled
/// "More" list on iPhone (QF-UI-025), so iOS hosts the pages itself under the custom floating dock.
/// Home links and deep links still open Library as a sheet over Home.
enum AppTab: Hashable, CaseIterable {
    case home, filters, blocking, stats, library, settings
}

struct MainTabs: View {
    @Environment(IntentRouter.self) private var intentRouter
    /// Set while a full-screen platform page covers the tabs. Each page and the floating bar are hidden directly.
    var isCovered = false
    @State private var selection: AppTab = .home
    /// Pages are built on first visit and then kept alive, like `TabView`, so scroll position and Home's
    /// presentation state survive tab switches.
    @State private var visited: Set<AppTab> = [.home]

    @ViewBuilder
    private func page(_ tab: AppTab) -> some View {
        switch tab {
        case .home: HomeScreen()
        case .filters: FiltersScreen()
        case .blocking: BlockingScreen()
        case .stats: StatsScreen()
        case .library: NavigationStack { SavedLibraryScreen().inactiveTabAccessibilityGate() }
        case .settings: SettingsScreen()
        }
    }

    #if os(iOS)
    private var pages: some View {
        ZStack {
            ForEach(AppTab.allCases, id: \.self) { tab in
                if visited.contains(tab) {
                    let active = selection == tab
                    page(tab)
                        .opacity(active ? 1 : 0)
                        .allowsHitTesting(active)
                        .accessibilityHidden(isCovered || !active)
                        .environment(\.isActiveAppTab, active && !isCovered)
                }
            }
        }
        .onChange(of: selection, initial: true) { _, tab in visited.insert(tab) }
    }
    #else
    private var pages: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "house.fill", value: .home) { page(.home) }
            Tab("Filters", systemImage: "slider.horizontal.3", value: .filters) { page(.filters) }
            Tab("Blocking", systemImage: "shield.lefthalf.filled", value: .blocking) { page(.blocking) }
            Tab("Stats", systemImage: "chart.bar.fill", value: .stats) { page(.stats) }
            Tab("Library", systemImage: "play.rectangle.on.rectangle.fill", value: .library) { page(.library) }
            Tab("Settings", systemImage: "gearshape.fill", value: .settings) { page(.settings) }
        }
    }
    #endif
    /// The floating bar is a bottom inset, so it would ride up on the keyboard and cover search results
    /// (seen on iPad in landscape). It steps aside while the software keyboard is shown.
    @State private var isKeyboardVisible = false
    /// The device's bottom safe area (home indicator). The bar sits down in it, just above the indicator,
    /// like the platform footer, instead of floating a full inset higher.
    @State private var bottomSafeArea: CGFloat = 0

    var body: some View {
        pages
        .tint(ObsidianGlass.cyan)
        #if os(iOS)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Not built at all under a full-screen platform page: hidden-but-present buttons stayed tappable
            // and reachable by VoiceOver over the provider's own bottom bar (seen in the simulator hierarchy).
            if !isKeyboardVisible && !isCovered {
                ObsidianFloatingTabBar(selection: $selection)
                    .frame(maxWidth: Layout.floatingTabBarMaxWidth)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, Space.s12)
                    .padding(.top, Space.s4)
                    // Down into the home-indicator area, keeping a small gap above the indicator.
                    .padding(.bottom, bottomSafeArea > 0 ? -max(0, bottomSafeArea - 14) : Space.s4)
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { bottomSafeArea = $0 }
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillShowNotification) {
                isKeyboardVisible = true
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillHideNotification) {
                isKeyboardVisible = false
            }
        }
        #endif
        .sensoryFeedback(.selection, trigger: selection)
        .environment(\.selectAppTab, SelectAppTabAction { selection = $0 })
        .onChange(of: intentRouter.pendingLauncherDestination) { _, destination in
            if destination != nil { selection = .home }
        }
        .onChange(of: intentRouter.pendingDeepLink) { _, route in
            guard let route else { return }
            switch route {
            case .widgetSettings, .automationSettings: selection = .settings
            case .statistics:
                selection = .stats
                intentRouter.pendingDeepLink = nil
            default: selection = .home
            }
        }
    }
}

#if os(iOS)
private struct ObsidianFloatingTabBar: View {
    @Binding var selection: AppTab
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Namespace private var selectedPill

    private var plain: Bool { reducedEffects || reduceTransparency || contrast == .increased }
    private var showsLabels: Bool { !dynamicTypeSize.isAccessibilitySize && verticalSizeClass != .compact }

    var body: some View {
        Group {
            if plain {
                controls
                    .background(ObsidianGlass.panel, in: Capsule())
                    .overlay {
                        Capsule().strokeBorder(ObsidianGlass.primaryText, lineWidth: 1)
                            .allowsHitTesting(false)
                    }
            } else {
                controls.sapphireDock(cornerRadius: showsLabels ? 32 : 27)
            }
        }
        .animation(reduceMotion || plain ? nil : .spring(response: 0.28, dampingFraction: 0.85), value: selection)
    }

    private var controls: some View {
        HStack(spacing: 1) {
            tab(.home, "Home", "house")
            tab(.filters, "Filters", "slider.horizontal.3")
            tab(.blocking, "Blocking", "checkmark.shield")
            tab(.stats, "Stats", "chart.bar")
            tab(.library, "Library", "play.rectangle.on.rectangle")
            tab(.settings, "Settings", "gearshape")
        }
        .buttonStyle(.plain)
        .padding(5)
    }

    private func tab(_ tab: AppTab, _ title: LocalizedStringKey, _ symbol: String) -> some View {
        let active = selection == tab
        return Button {
            selection = tab
        } label: {
            label(title, symbol, active: active)
        }
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func label(_ title: LocalizedStringKey, _ symbol: String, active: Bool) -> some View {
        VStack(spacing: 2) {
            Image(systemName: symbol)
                .symbolVariant(active ? .fill : .none)
                .font(.system(size: 19, weight: active ? .semibold : .regular))
                .accessibilityHidden(true)
            if showsLabels {
                Text(title)
                    .font(.caption2.weight(active ? .bold : .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .foregroundStyle(active ? ObsidianGlass.cyan : ObsidianGlass.primaryText)
        .frame(minWidth: Layout.minTap, maxWidth: .infinity, minHeight: showsLabels ? 54 : Layout.minTap)
        .background {
            if active {
                if plain {
                    Capsule().strokeBorder(ObsidianGlass.cyan, lineWidth: 2)
                } else {
                    Capsule()
                        .fill(LinearGradient(colors: [.white.opacity(0.88), ObsidianGlass.electricBlue.opacity(0.12),
                                                      .white.opacity(0.64)], startPoint: .top, endPoint: .bottom))
                        .overlay { Capsule().strokeBorder(SpatialCard.spectrum, lineWidth: 1) }
                        .shadow(color: ObsidianGlass.electricBlue.opacity(0.15), radius: 4, y: 2)
                        .matchedGeometryEffect(id: "selected", in: selectedPill)
                }
            }
        }
        .contentShape(Rectangle())
    }
}
#endif
