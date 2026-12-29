import SwiftData
import SwiftUI
import UniformTypeIdentifiers
import WebKit
import Charts

private struct LegacyBlockingScreen: View {
    @Environment(FocusSessionStore.self) private var focus
    @State private var notificationMessage: String?

    var body: some View {
        GlassScreen(
            title: "Blocking",
            subtitle: "Pause platform opening inside QuietFeed during a timed focus session.",
            symbol: "hand.raised.fill"
        ) {
            VStack(spacing: Space.s16) {
                FocusStatusCard()
                GlassSectionCard("Session controls", symbol: "timer") {
                    ToggleRow(
                        title: "Block QuietFeed platforms",
                        subtitle: "Stops platform cards from opening while a focus session is active.",
                        isOn: Binding(
                            get: { focus.blocksPlatforms },
                            set: { focus.blocksPlatforms = $0 }
                        )
                    )

                    HStack {
                        Button("15 min") { Task { await focus.start(minutes: 15) } }
                        Button("25 min") { Task { await focus.start(minutes: 25) } }
                        Button("50 min") { Task { await focus.start(minutes: 50) } }
                    }
                    .buttonStyle(.app(.secondary, .md))

                    if focus.isActive {
                        Button("Pause session", systemImage: "pause.fill") { focus.pause() }
                            .buttonStyle(.app(.secondary, .md))
                        Button("End focus session", role: .destructive) { focus.stop() }
                            .buttonStyle(.app(.danger, .md))
                    } else if focus.isPaused {
                        Button("Resume session", systemImage: "play.fill") {
                            Task { await focus.resume() }
                        }
                        .buttonStyle(.app(.primary, .md))
                        Button("End focus session", role: .destructive) { focus.stop() }
                            .buttonStyle(.app(.danger, .md))
                    }
                }

                GlassSectionCard("Notifications", symbol: "bell.fill") {
                    ToggleRow(
                        title: "Completion alert",
                        subtitle: "Ask iOS to notify you when a session finishes.",
                        isOn: Binding(
                            get: { focus.completionNotifications },
                            set: { enabled in
                                Task {
                                    let accepted = await focus.setNotificationsEnabled(enabled)
                                    if enabled && !accepted {
                                        notificationMessage = "Notifications are disabled in system settings."
                                    }
                                }
                            }
                        )
                    )
                    if let notificationMessage {
                        Text(notificationMessage)
                            .font(TypeRole.footnote)
                            .foregroundStyle(Theme.color.textMuted)
                    }
                }

                Text("This blocks only content opened inside QuietFeed. It does not block the providers' installed apps.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(Theme.color.textMuted)
            }
        }
    }
}

private struct LegacyStatsScreen: View {
    @Environment(WeeklyInsightsStore.self) private var insights
    @Environment(UsageStore.self) private var usage
    @Environment(RuleStore.self) private var ruleStore

    private var weekStart: Date {
        Calendar.current.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
    }

    private var csv: String {
        usage.exportCSV { ruleStore.platform(id: $0)?.name ?? $0 }
    }

    var body: some View {
        GlassScreen(
            title: "Stats",
            subtitle: "Activity measured while platforms are open inside QuietFeed.",
            symbol: "chart.bar.fill"
        ) {
            VStack(spacing: Space.s16) {
                GlassSectionCard("This week", symbol: "sparkles") {
                    Text(insights.totalHidden, format: .number)
                        .font(TypeRole.stat)
                        .foregroundStyle(Neon.glow)
                    Text(insights.totalHidden == 1 ? "item filtered" as LocalizedStringKey : "items filtered")
                        .font(TypeRole.body)
                        .foregroundStyle(Theme.color.textMuted)
                }

                GlassSectionCard("QuietFeed usage", symbol: "hourglass") {
                    let totalUsage = usage.duration(since: weekStart)
                    Text(Duration.seconds(totalUsage), format: .time(pattern: .hourMinute))
                        .font(TypeRole.stat)
                        .foregroundStyle(Neon.glow)
                    Text("time in opened platforms this week")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)

                    if totalUsage == 0 && usage.records.isEmpty {
                        Text("No platform usage recorded yet this week.")
                            .font(TypeRole.footnote)
                            .foregroundStyle(Theme.color.textMuted)
                            .padding(.top, Space.s4)
                    }

                    Chart {
                        ForEach(ruleStore.platforms) { platform in
                            let duration = usage.duration(platformID: platform.id, since: weekStart)
                            if duration > 0 {
                                BarMark(
                                    x: .value("Platform", platform.name),
                                    y: .value("Minutes", duration / 60)
                                )
                                .foregroundStyle(by: .value("Platform", platform.name))
                            }
                        }
                    }
                    .frame(minHeight: 180)
                    .chartYAxisLabel("Minutes")
                    .accessibilityLabel("Platform usage this week")

                    ForEach(ruleStore.platforms) { platform in
                        let duration = usage.duration(platformID: platform.id, since: weekStart)
                        if duration > 0 {
                            HStack {
                                Text(platform.name)
                                Spacer()
                                Text(Duration.seconds(duration), format: .time(pattern: .hourMinute))
                            }
                            .font(TypeRole.footnote)
                            .foregroundStyle(Theme.color.textMuted)
                        }
                    }
                }

                GlassSectionCard("Export", symbol: "square.and.arrow.up") {
                    ShareLink(item: csv, subject: Text("QuietFeed usage export")) {
                        Label("Export usage as CSV", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.app(.secondary, .md))
                }
            }
        }
        .task {
            insights.refresh()
        }
    }
}

private struct FocusStatusCard: View {
    @Environment(FocusSessionStore.self) private var focus

    var body: some View {
        GlassSectionCard("Focus status", symbol: focus.isActive ? "leaf.fill" : "pause.circle") {
            if focus.isActive {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(Duration.seconds(focus.remaining(at: context.date)), format: .time(pattern: .minuteSecond))
                        .font(TypeRole.stat)
                        .foregroundStyle(Neon.glow)
                        .accessibilityLabel("Focus time remaining")
                        .accessibilityAddTraits(.updatesFrequently)
                }
                Text("Session continues correctly while the app is backgrounded because it uses its saved end time.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(Theme.color.textMuted)
            } else if focus.isPaused {
                Text(Duration.seconds(focus.remaining()), format: .time(pattern: .minuteSecond))
                    .font(TypeRole.stat)
                    .foregroundStyle(Neon.glow)
                Text("Session paused")
                    .font(TypeRole.footnote)
                    .foregroundStyle(Theme.color.textMuted)
            } else {
                Text("No focus session is active")
                    .font(TypeRole.headline)
                    .foregroundStyle(.primary)
            }
        }
    }
}

struct AccountsScreen: View {
    let platform: Platform
    var releaseAccountStore: (UUID) -> Void = { _ in }
    /// Observed provider sign-in state from the page check. Unknown unless the page reported it.
    var authStatus: ProviderAuthStatus = .unknown
    var onSignIn: (() -> Void)? = nil
    var onOpenInSafari: (() -> Void)? = nil

    @Query private var accounts: [Account]
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(PlayerSession.self) private var session
    @Environment(RuleStore.self) private var ruleStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var isSigningOut = false
    @State private var cleanupError: String?
    @State private var accountToSwitch: Account?
    @State private var accountToRemove: Account?
    @State private var accountToRetry: Account?
    @State private var accountToRename: Account?
    @State private var newAccountName = ""
    @State private var renamedAccountName = ""
    @State private var showAddAccount = false

    private var platformAccounts: [Account] {
        accounts.filter { $0.platformID == platform.id }.sorted { $0.createdAt < $1.createdAt }
    }

    private var accountRowLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s8))
            : AnyLayout(HStackLayout(spacing: Space.s8))
    }

    private var capabilities: PlatformCapabilities {
        PlatformCapabilities(platform: platform, filterCount: ruleStore.toggles(for: platform.id).count)
    }

    private func addAccount() {
        let label = newAccountName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty else { return }
        context.insert(Account(platformID: platform.id, label: label, isActive: false))
        do {
            try context.save()
            newAccountName = ""
        } catch {
            context.rollback()
            cleanupError = "QuietFeed could not save the new account. Please try again."
        }
    }

    private func renameAccount() {
        guard let account = accountToRename else { return }
        let label = renamedAccountName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !label.isEmpty else { return }
        account.label = label
        do {
            try context.save()
            accountToRename = nil
        } catch {
            context.rollback()
            cleanupError = "QuietFeed could not rename this account. Please try again."
        }
    }

    private func requestSwitch(to account: Account) {
        if session.platform?.id == platform.id {
            accountToSwitch = account
        } else {
            switchAccount(to: account)
        }
    }

    private func switchAccount(to account: Account) {
        AccountSelection.select(account, in: accounts)
        do {
            try context.save()
            accountToSwitch = nil
            session.accountDidChange(platformID: platform.id)
        } catch {
            context.rollback()
            cleanupError = "QuietFeed could not switch accounts. The current session was left unchanged."
        }
    }

    private func removeAccount(_ account: Account) async {
        guard !isSigningOut else { return }
        let removedID = account.id
        isSigningOut = true
        defer {
            isSigningOut = false
            session.endAccountCleanup(dataStoreID: removedID)
        }
        releaseAccountStore(removedID)
        session.beginAccountCleanup(platformID: platform.id, dataStoreID: removedID)
        try? await Task.sleep(for: .milliseconds(300))
        let failed = await WebsiteDataCleaner.remove(Set([removedID]))
        guard failed.isEmpty else {
            CleanupRetryLedger().add(failed)
            accountToRetry = account
            cleanupError = "This account’s website data is still in use. Close other QuietFeed windows, then choose Retry."
            return
        }

        let wasActive = account.isActive
        let replacement = platformAccounts.first(where: { $0.id != account.id })
        do {
            let rows = try context.fetch(FetchDescriptor<PlaybackHistoryItem>(
                predicate: #Predicate<PlaybackHistoryItem> { $0.accountID == removedID }
            ))
            for row in rows { context.delete(row) }
        } catch {
            accountToRetry = account
            cleanupError = "Unable to remove account history. Try again."
            return
        }
        context.delete(account)
        if wasActive, let replacement {
            AccountSelection.select(replacement, in: accounts)
        }
        do {
            try context.save()
            PlatformSearchHistory(accountID: removedID).clear(platformIDs: [platform.id])
            CleanupRetryLedger().resolve([removedID])
            accountToRemove = nil
            accountToRetry = nil
            if wasActive {
                if replacement == nil { session.close() }
                else { session.accountDidChange(platformID: platform.id) }
            }
        } catch {
            context.rollback()
            accountToRetry = account
            cleanupError = "The website session was removed, but QuietFeed could not save the account change. Please retry."
        }
    }

    var body: some View {
        GlassScreen(
            title: "Accounts",
            subtitle: "Manage the session QuietFeed uses for this platform.",
            symbol: "person.crop.circle"
        ) {
            if let active = AccountSelection.activeAccount(for: platform.id, in: platformAccounts) {
                GlassSectionCard("Active profile", symbol: "person.crop.circle") {
                    // The name is the QuietFeed label. The status is what the provider page showed.
                    HStack(spacing: Space.s12) {
                        Text(String(active.label.prefix(1)).uppercased())
                            .font(.title3.weight(.bold))
                            .frame(width: 52, height: 52)
                            .background(ObsidianGlass.elevatedSurface, in: Circle())
                            .overlay { Circle().strokeBorder(ObsidianGlass.cyan.opacity(0.4), lineWidth: 0.8) }
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(active.label).font(TypeRole.headline)
                            Text("QuietFeed account")
                                .font(TypeRole.footnote)
                                .foregroundStyle(Theme.color.textMuted)
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(PlatformAccountPanel.statusColor(authStatus))
                                    .frame(width: 8, height: 8)
                                    .accessibilityHidden(true)
                                Text(authStatus.headerLabel)
                                    .font(TypeRole.footnote.weight(.semibold))
                            }
                        }
                        Spacer(minLength: Space.s8)
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(ObsidianGlass.success)
                            .accessibilityLabel("Active profile")
                    }
                    .accessibilityElement(children: .combine)
                }
            }

            GlassSectionCard("Actions", symbol: "square.grid.2x2") {
                if AccountScreenRules.offersSignIn(authStatus), let onSignIn {
                    Button(authStatus == .signedOut ? "Sign In" : "Re-authenticate",
                           systemImage: "person.crop.circle.badge.checkmark") {
                        dismiss()
                        onSignIn()
                    }
                    .buttonStyle(.app(.secondary, .md))
                }
                if let onOpenInSafari {
                    Button("Open in Safari", systemImage: "safari") {
                        dismiss()
                        onOpenInSafari()
                    }
                    .buttonStyle(.app(.secondary, .md))
                }
                if let active = AccountSelection.activeAccount(for: platform.id, in: platformAccounts) {
                    // Removes only this account's local data. The provider account is not touched.
                    Button("Sign Out…", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                        accountToRemove = active
                    }
                    .buttonStyle(.app(.danger, .md))
                }
            }

            GlassSectionCard {
                Label(platform.name, systemImage: platform.symbol)
                    .font(TypeRole.headline)
                    .foregroundStyle(.primary)
                    .accessibilityAddTraits(.isHeader)

                ForEach(platformAccounts) { account in
                    accountRowLayout {
                        Label(account.label, systemImage: account.isActive ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(account.isActive ? Neon.glow : Theme.color.textMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !account.isActive {
                            Button("Switch") { requestSwitch(to: account) }
                                .buttonStyle(.bordered)
                        }
                        Menu {
                            Button("Rename", systemImage: "pencil") {
                                renamedAccountName = account.label
                                accountToRename = account
                            }
                            Button("Remove account", systemImage: "trash", role: .destructive) {
                                accountToRemove = account
                            }
                        } label: {
                            Label("Manage \(account.label)", systemImage: "ellipsis.circle")
                                .labelStyle(.iconOnly)
                                .frame(width: Layout.minTap, height: Layout.minTap)
                                .contentShape(Rectangle())
                        }
                    }
                    .padding(.vertical, Space.s4)
                    .accessibilityElement(children: .contain)
                }

                Divider()
                Button("Add account", systemImage: "person.badge.plus") {
                    newAccountName = ""
                    showAddAccount = true
                }
                Text("Each QuietFeed profile keeps its own cookies, searches and playback history. Saved titles and collections are shared. Sign in on the provider’s website after switching.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(Theme.color.textMuted)
            }

            GlassSectionCard("What works here", symbol: "checklist") {
                ForEach(capabilities.features) { feature in
                    HStack(alignment: .firstTextBaseline, spacing: Space.s8) {
                        Image(systemName: feature.availability.symbol)
                            .foregroundStyle(feature.availability == .unavailable ? Theme.color.textMuted : Neon.glow)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(feature.title)
                                .font(TypeRole.body)
                            if let note = feature.note {
                                Text(note)
                                    .font(TypeRole.footnote)
                                    .foregroundStyle(Theme.color.textMuted)
                            }
                        }
                        Spacer(minLength: Space.s8)
                        Text(feature.availability.label)
                            .font(TypeRole.footnote)
                            .foregroundStyle(Theme.color.textMuted)
                            .multilineTextAlignment(.trailing)
                    }
                    .padding(.vertical, Space.s4)
                    .accessibilityElement(children: .combine)
                }
            }

            Button("Done") {
                dismiss()
            }
            .buttonStyle(.app(.secondary, .md))
        }
        .disabled(isSigningOut)
        .alert(
            "Switch \(platform.name) accounts?",
            isPresented: Binding(get: { accountToSwitch != nil }, set: { if !$0 { accountToSwitch = nil } })
        ) {
            if let accountToSwitch {
                Button("Switch to \(accountToSwitch.label)") { switchAccount(to: accountToSwitch) }
            }
            Button("Cancel", role: .cancel) { accountToSwitch = nil }
        } message: {
            Text("Switching closes the current \(platform.name) page and stops playback. Your platform filter choices stay unchanged.")
        }
        // An alert, not a dialog: a dialog hid its Cancel when shown from this sheet.
        .alert(
            "Remove this account?",
            isPresented: Binding(get: { accountToRemove != nil }, set: { if !$0 { accountToRemove = nil } })
        ) {
            if let accountToRemove {
                Button("Remove \(accountToRemove.label)", role: .destructive) {
                    Task { await removeAccount(accountToRemove) }
                }
            }
            Button("Cancel", role: .cancel) { accountToRemove = nil }
        } message: {
            Text("This removes the account’s website data, recent searches and playback history from QuietFeed. Shared saves and other accounts stay intact.")
        }
        .alert("Add \(platform.name) account", isPresented: $showAddAccount) {
            TextField("Account name", text: $newAccountName)
            Button("Add") { addAccount() }.disabled(newAccountName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) { newAccountName = "" }
        } message: {
            Text("Use a name you recognize. You’ll enter credentials only on the provider’s website after switching.")
        }
        .alert("Rename account", isPresented: Binding(get: { accountToRename != nil }, set: { if !$0 { accountToRename = nil } })) {
            TextField("Account name", text: $renamedAccountName)
            Button("Save") { renameAccount() }.disabled(renamedAccountName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) { accountToRename = nil }
        }
        .alert("Sign-out incomplete", isPresented: Binding(
            get: { cleanupError != nil },
            set: { if !$0 { cleanupError = nil } }
        )) {
            if let accountToRetry {
                Button("Retry") { Task { await removeAccount(accountToRetry) } }
            }
            Button("OK", role: .cancel) { cleanupError = nil }
        } message: {
            Text(cleanupError ?? "Please try again.")
        }
    }
}

struct SettingsScreen: View {
    @Environment(\.modelContext) private var context
    @Environment(RuleStore.self) private var ruleStore
    @Environment(PlayerSession.self) private var session
    @Environment(WeeklyInsightsStore.self) private var insights
    @Environment(UsageStore.self) private var usage
    @Environment(FocusSessionStore.self) private var focus
    @Environment(TimePromiseStore.self) private var timePromises
    @Environment(FeedEndSettings.self) private var feedEnd
    @Environment(QuietModeStore.self) private var modes
    @Environment(OfflineAudioLibrary.self) private var offlineAudio
    @Environment(AppLock.self) private var appLock
    @Environment(ApprovedChannelsStore.self) private var approvedChannels
    @Environment(IntentRouter.self) private var intentRouter
    @Query(sort: \PlatformSetting.sortOrder) private var settings: [PlatformSetting]
    @Query private var accounts: [Account]
    @Query private var watchLaterItems: [WatchLaterItem]
    @Query private var savedCollections: [SavedCollection]
    @Query private var savedMemberships: [SavedCollectionMembership]
    @Query private var playbackHistory: [PlaybackHistoryItem]
    @AppStorage("didOnboard") private var didOnboard = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @State private var isDeleting = false
    @State private var showFilters = false
    @State private var showOfflineAudio = false
    @State private var showPlatforms = false
    @State private var showData = false
    @AppStorage(PlaybackContinuity.resumeAfterInterruptionsKey) private var resumeAfterInterruptions = true
    @AppStorage(PlaybackContinuity.restoreMusicAfterProviderKey) private var restoreMusicAfterProvider = true
    @AppStorage(PlatformSearchHistory.enabledKey) private var rememberSearches = true
    @AppStorage(PlatformSearchRoute.experimentalKey) private var experimentalSearch = false
    @State private var confirmClearSearches = false
    @State private var showWidgetGuide = false
    @State private var showEditHome = false
    @State private var showAutomationCenter = false
    @State private var deletionMessage: String?
    @AppStorage("showHomeContinueWatching") private var showsContinueWatching = true
    @AppStorage("showHomeFavorites") private var showsFavorites = true
    @AppStorage("showHomeSavedLibrary") private var showsSavedLibrary = true
    @AppStorage("showHomeRecents") private var showsRecents = true
    @AppStorage("showHomeInsights") private var showsInsights = true
    @AppStorage("showFocusModeCard") private var showsFocusModeCard = true
    @AppStorage("showHomeResumeCard") private var showsResumeCard = true
    @AppStorage("showHomeRecommendations") private var showsRecommendations = true
    @AppStorage(HomeAppearance.heroKey) private var showsHero = true
    @AppStorage("homeHeroAutoRotate") private var heroAutoRotates = true
    @AppStorage(HomeAppearance.statusKey) private var showsDashboard = true
    @AppStorage(HomeAppearance.platformLayoutKey) private var platformLayout = HomeAppearance.PlatformLayout.grid.rawValue
    @AppStorage(HomeAppearance.glassIntensityKey) private var glassIntensity = HomeAppearance.GlassIntensity.moderate.rawValue
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @State private var confirmHomeReset = false

    /// Restores Home's section visibility, layout and appearance defaults. Leaves platforms, favourites,
    /// history and saved items untouched.
    private func resetHomeLayout() {
        showsContinueWatching = true
        showsFavorites = true
        showsSavedLibrary = true
        showsRecents = true
        showsInsights = true
        showsFocusModeCard = true
        showsResumeCard = true
        showsRecommendations = true
        showsHero = true
        heroAutoRotates = true
        showsDashboard = true
        platformLayout = HomeAppearance.PlatformLayout.grid.rawValue
        glassIntensity = HomeAppearance.GlassIntensity.moderate.rawValue
        reducedEffects = false
        UserDefaults.standard.removeObject(forKey: HomeAppearance.collapsedKey)
        UserDefaults.standard.removeObject(forKey: "homePlatformCategory")
    }

    var body: some View {
        NavigationStack {
            Form {
                ThemedSection("General") {
                    LabeledContent {
                        Text("Sapphire Glass")
                            .foregroundStyle(ObsidianGlass.secondaryText)
                    } label: {
                        Label("Theme", systemImage: "circle.hexagongrid.fill")
                            .foregroundStyle(ObsidianGlass.cyan)
                    }
                    Text("Pearl glass, sapphire controls and illustrated media cards. Touch and hold the Home profile button for notifications.")
                        .font(TypeRole.footnote)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                }

                ThemedSection("Appearance") {
                    Picker("Platform Layout", selection: $platformLayout) {
                        ForEach(HomeAppearance.PlatformLayout.allCases) { option in
                            Text(option.title).tag(option.rawValue)
                        }
                    }
                    Picker("Glass Intensity", selection: $glassIntensity) {
                        ForEach(HomeAppearance.GlassIntensity.allCases) { option in
                            Text(option.title).tag(option.rawValue)
                        }
                    }
                    .disabled(reducedEffects)
                    Toggle("Reduce Visual Effects", isOn: $reducedEffects)
                    Text("Reduce Visual Effects uses solid surfaces without glows. Reduce Transparency in iOS Settings does the same.")
                        .font(TypeRole.footnote)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                }

                ThemedSection("Platform Management") {
                    Button {
                        showFilters = true
                    } label: {
                        Label("Filters", systemImage: "line.3.horizontal.decrease.circle")
                    }

                    Button {
                        showPlatforms = true
                    } label: {
                        Label("Platforms", systemImage: "square.grid.2x2")
                    }

                    NavigationLink {
                        ApprovedChannelsScreen()
                    } label: {
                        Label("Approved Channels for YouTube", systemImage: "checkmark.shield")
                    }
                }

                ThemedSection("Home Screen") {
                    Toggle(
                        "Hide Sapphire Artwork",
                        isOn: Binding(get: { !showsHero }, set: { showsHero = !$0 })
                    )
                    if showsHero {
                        Toggle("Rotate Highlights Automatically", isOn: $heroAutoRotates)
                    }
                    Toggle(
                        "Hide Status Strip",
                        isOn: Binding(get: { !showsDashboard }, set: { showsDashboard = !$0 })
                    )
                    Toggle(
                        "Hide Continue Watching",
                        isOn: Binding(
                            get: { !showsContinueWatching },
                            set: { showsContinueWatching = !$0 }
                        )
                    )
                    Toggle(
                        "Hide Favorites",
                        isOn: Binding(get: { !showsFavorites }, set: { showsFavorites = !$0 })
                    )
                    Toggle(
                        "Hide Saved Library",
                        isOn: Binding(get: { !showsSavedLibrary }, set: { showsSavedLibrary = !$0 })
                    )
                    Toggle(
                        "Hide Recently Opened",
                        isOn: Binding(get: { !showsRecents }, set: { showsRecents = !$0 })
                    )
                    Toggle(
                        "Hide Usage Insights",
                        isOn: Binding(get: { !showsInsights }, set: { showsInsights = !$0 })
                    )
                    Toggle(
                        "Hide Focus Mode Card",
                        isOn: Binding(get: { !showsFocusModeCard }, set: { showsFocusModeCard = !$0 })
                    )
                    Toggle(
                        "Hide Pick Up Where You Left Off",
                        isOn: Binding(get: { !showsResumeCard }, set: { showsResumeCard = !$0 })
                    )
                    Toggle(
                        "Hide Recommended for a Quieter Feed",
                        isOn: Binding(get: { !showsRecommendations }, set: { showsRecommendations = !$0 })
                    )
                    Button {
                        showEditHome = true
                    } label: {
                        Label("Edit Home Layout", systemImage: "rectangle.3.group")
                    }
                    Button("Reset Home Layout", role: .destructive) { confirmHomeReset = true }
                        .confirmationDialog("Reset Home layout?", isPresented: $confirmHomeReset, titleVisibility: .visible) {
                            Button("Reset", role: .destructive, action: resetHomeLayout)
                        } message: {
                            Text("Shows every Home section again and restores the default layout and appearance. Favorites, platforms and saved items are kept.")
                        }
                    Text("Hide optional Home sections here, or open Edit Home to reorder favorites and platforms.")
                        .font(.footnote)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                }

                ThemedSection("Widgets") {
                    Button {
                        showWidgetGuide = true
                    } label: {
                        Label("Set Up QuietFeed Widgets", systemImage: "rectangle.stack.badge.plus")
                    }
                    Text("Add Favorites, Quick Apps, Library, or Focus to your Home Screen when you want faster access.")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }

                ThemedSection("Automation") {
                    Button {
                        showAutomationCenter = true
                    } label: {
                        Label("Automation & Shortcuts", systemImage: "wand.and.stars")
                    }
                    Text("Configure Siri, Shortcuts, Spotlight, Action Button, Back Tap, sharing, and privacy.")
                        .font(.footnote)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                }

                ThemedSection("Focus") {
                    NavigationLink {
                        QuietModesScreen()
                    } label: {
                        Label("Modes", systemImage: "circle.lefthalf.filled")
                    }
                    Toggle(
                        "Enable Focus Mode",
                        isOn: Binding(
                            get: { focus.isEnabled },
                            set: { focus.setEnabled($0) }
                        )
                    )
                    NavigationLink {
                        TimePromiseSettingsScreen()
                    } label: {
                        Label("Time Promise", systemImage: "hourglass")
                    }
                    NavigationLink {
                        FeedEndSettingsScreen()
                    } label: {
                        Label("A Feed That Ends", systemImage: "flag.checkered")
                    }
                }

                ThemedSection("Notifications") {
                    Toggle(
                        "Focus completion",
                        isOn: Binding(
                            get: { focus.completionNotifications },
                            set: { enabled in
                                Task { _ = await focus.setNotificationsEnabled(enabled) }
                            }
                        )
                    )
                }

                PlaybackSleepTimerSection()
                ThemedSection("Playback") {
                    Button {
                        showOfflineAudio = true
                    } label: {
                        Label("Offline Audio", systemImage: "arrow.down.circle")
                    }
                }

                ThemedSection(
                    "Playback Continuity",
                    footer: "After a call, Siri or another app’s audio, YouTube and YouTube Music continue from the same position when iOS allows it. Music paused for another provider resumes when you close it. Playback always pauses when headphones disconnect and never resumes on its own after you pause it."
                ) {
                    Toggle("Resume After Calls and Interruptions", isOn: $resumeAfterInterruptions)
                    Toggle("Resume Music After Closing Another Provider", isOn: $restoreMusicAfterProvider)
                }

                ThemedSection(
                    "Privacy",
                    footer: "Locks QuietFeed when it goes to the background and hides it in the app switcher. Audio keeps playing."
                ) {
                    Toggle(
                        "Require Face ID or Passcode",
                        isOn: Binding(
                            get: { appLock.isEnabled },
                            set: { enabled in Task { await appLock.setEnabled(enabled) } }
                        )
                    )
                    .disabled(appLock.isAuthenticating)
                    if appLock.lastError == .unavailable {
                        Text("Set a device passcode to use the lock.")
                            .font(.footnote)
                            .foregroundStyle(Theme.color.textMuted)
                    }
                }

                ThemedSection("Search") {
                    Toggle("Remember platform searches", isOn: $rememberSearches)
                    Text("Turn off to hide recent searches and stop saving new ones. Clear Search History below to erase previous searches. Website history is separate.")
                        .font(.footnote).foregroundStyle(Theme.color.textMuted)
                    NavigationLink("Search privacy by platform") {
                        List {
                            Section {
                                ForEach(BundledRuleProvider.loadNow().platforms.filter { PlatformSearchRoute.supports($0.id) }, id: \.id) { platform in
                                    SearchPrivacyRow(platform: platform)
                                }
                            } footer: {
                                Text("Each QuietFeed account has separate recents. Turning off a platform hides its searches and pauses saving across accounts. The main history switch overrides these preferences.")
                            }
                        }
                        .navigationTitle("Search privacy")
                    }
                    Toggle("Experimental platform search", isOn: $experimentalSearch)
                    Text("Adds 11 search destinations on Home. Some sites require sign-in or may ignore the query. QuietFeed never saves experimental searches.")
                        .font(.footnote).foregroundStyle(Theme.color.textMuted)
                }

                ThemedSection("Storage and Cache") {
                    Button {
                        showData = true
                    } label: {
                        Label("Manage Your Data", systemImage: "externaldrive")
                    }
                    Button(role: .destructive) {
                        confirmClearSearches = true
                    } label: {
                        Label("Clear Search History", systemImage: "magnifyingglass")
                    }
                    .confirmationDialog(
                        "Clear search history?",
                        isPresented: $confirmClearSearches,
                        titleVisibility: .visible
                    ) {
                        Button("Clear search history", role: .destructive) {
                            PlatformSearchHistory().clear(platformIDs: BundledRuleProvider.loadNow().platforms.map(\.id))
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("Removes the searches QuietFeed remembers for each platform. Nothing on the provider's website changes.")
                    }
                }

                ThemedSection("Browser") {
                    NavigationLink {
                        BrowserSessionSettingsScreen()
                    } label: {
                        Label("Sessions and Performance", systemImage: "rectangle.stack")
                    }
                    LabeledContent("Cached sessions", value: "\(session.sessionSummaries.count)")
                    Text("QuietFeed uses each provider's supported website and does not bypass authentication, advertising, or playback restrictions.")
                        .font(.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }

                ThemedSection("Accessibility") {
                    LabeledContent("Reduce Motion", value: reduceMotion ? "On" : "Off")
                    LabeledContent("Increase Contrast", value: colorSchemeContrast == .increased ? "On" : "Off")
                    Text("These settings follow your device's Accessibility preferences.")
                        .font(.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }

                ThemedSection("About") {
                    LabeledContent(
                        "Version",
                        value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
                    )
                    LabeledContent(
                        "Build",
                        value: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
                    )
                    Text("QuietFeed is independent and is not affiliated with the supported entertainment services.")
                        .font(.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }
            }
            .inactiveTabAccessibilityGate()
            .scrollContentBackground(.hidden)
            .contentMargins(.bottom, UnifiedFooterMetrics.scrollContentClearance, for: .scrollContent)
            .background { ObsidianGlassBackground() }
            .navigationTitle("Settings")
        }
        .sheet(isPresented: $showFilters) {
            FiltersSettingsSheet()
        }
        .sheet(isPresented: $showOfflineAudio) {
            OfflineAudioScreen()
        }
        .sheet(isPresented: $showPlatforms) {
            PlatformsSettingsSheet(settings: settings)
        }
        .sheet(isPresented: $showData) {
            DataSettingsSheet(
                deleteInsightsAction: { insights.reset() },
                deleteAction: { Task { await deleteEverything() } }
            )
        }
        .sheet(isPresented: $showWidgetGuide) {
            WidgetSetupGuide()
        }
        .sheet(isPresented: $showAutomationCenter) {
            NavigationStack { AutomationCenterScreen() }
        }
        .onChange(of: showWidgetGuide) { _, isPresented in
            if !isPresented {
                LauncherSnapshot.publish(
                    settings: settings, platforms: ruleStore.platforms, history: PlaybackHistoryItem.visible(playbackHistory, accounts: accounts),
                    saved: watchLaterItems, collections: savedCollections, memberships: savedMemberships
                )
            }
        }
        .onAppear { openIntegrationSettingsIfRequested() }
        .onChange(of: intentRouter.pendingDeepLink) { _, _ in openIntegrationSettingsIfRequested() }
        .sheet(isPresented: $showEditHome) {
            EditHomeScreen(
                settings: settings,
                platforms: ruleStore.platforms,
                showsContinueWatching: showsContinueWatching,
                showsFavorites: showsFavorites,
                showsSavedLibrary: showsSavedLibrary,
                showsRecents: showsRecents,
                showsInsights: showsInsights
            )
        }
        .alert("Data deletion incomplete", isPresented: Binding(
            get: { deletionMessage != nil },
            set: { if !$0 { deletionMessage = nil } }
        )) {
            Button("OK", role: .cancel) { deletionMessage = nil }
        } message: {
            Text(deletionMessage ?? "Please try again.")
        }
    }

    private func openIntegrationSettingsIfRequested() {
        switch intentRouter.pendingDeepLink {
        case .widgetSettings:
            intentRouter.pendingDeepLink = nil
            showWidgetGuide = true
        case .automationSettings:
            intentRouter.pendingDeepLink = nil
            showAutomationCenter = true
        default:
            break
        }
    }


    /// Puts QuietFeed back the way it was on first launch: signs out of every platform by deleting
    /// all website data, clears this week's insights, resets every platform and filter switch,
    /// and goes back to onboarding.
    private func deleteEverything() async {
        guard !isDeleting else { return }
        isDeleting = true
        defer { isDeleting = false }
        // Deleting everything also turns off Approved channels, so it can't be a way round it.
        guard await approvedChannels.confirmReset() else {
            deletionMessage = "Nothing was deleted. Approved Channels is on, so this device’s owner has to confirm first."
            return
        }

        // An open or mini-player page keeps its website data in use, and WebKit won't delete data
        // that's in use (the old version failed silently here), so close it first and give
        // WebKit a moment to release it.
        let platformIDs = Set(settings.map(\.platformID))
        session.beginCleanup(platformIDs: platformIDs)
        defer { session.endCleanup(platformIDs: platformIDs) }
        try? await Task.sleep(for: .milliseconds(300))

        // Every account's data store, including any left behind without an account record.
        var stores = Set(accounts.map(\.id))
        stores.formUnion(CleanupRetryLedger().pending)
        stores.formUnion(await WKWebsiteDataStore.allDataStoreIdentifiers)
        let failed = await WebsiteDataCleaner.remove(stores)
        CleanupRetryLedger().record(failed)
        guard failed.isEmpty else {
            deletionMessage = "Some website sessions could not be removed. QuietFeed saved them for retry; close other windows and choose Delete my data again."
            return
        }
        await WKWebsiteDataStore.default().removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)

        for account in accounts { context.delete(account) }
        for membership in savedMemberships { context.delete(membership) }
        for collection in savedCollections { context.delete(collection) }
        for item in watchLaterItems { context.delete(item) }
        for item in playbackHistory { context.delete(item) }
        for setting in settings {
            setting.isEnabled = false
            setting.ruleToggles = [:]
            setting.startPage = .home
        }
        do {
            try context.save()
        } catch {
            context.rollback()
            deletionMessage = "Website sessions were removed, but QuietFeed could not save the local reset. Please try again."
            return
        }
        PlatformSearchHistory().clear(platformIDs: settings.map(\.platformID))
        WatchLaterInbox.replaceSavedKeys([])
        for entry in WatchLaterInbox.pending() { WatchLaterInbox.acknowledge(entry.id) }
        insights.reset()
        usage.reset()
        timePromises.reset()
        focus.stop()
        feedEnd.reset()
        modes.reset()
        offlineAudio.reset()
        appLock.reset()
        approvedChannels.reset()
        didOnboard = false
    }
}

struct PlatformsSettingsSheet: View {
    let settings: [PlatformSetting]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        GlassScreen(
            title: "Platforms",
            subtitle: "Choose the apps shown on Home.",
            symbol: "square.grid.2x2.fill"
        ) {
            SettingsPlatformsCard(settings: settings)
                // In the toolbar so it's reachable without scrolling past every platform.
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

private struct WidgetSetupGuide: View {
    @Environment(\.dismiss) private var dismiss
    @State private var privacy: WidgetPrivacyPreferences

    init() {
        _privacy = State(initialValue: LauncherSnapshot.privacyPreferences())
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: Space.s12) {
                        Text("Widget Gallery")
                            .font(TypeRole.title)
                        ScrollView(.horizontal) {
                            HStack(spacing: Space.s12) {
                                WidgetStudioPreview(title: "Favorite Apps", symbol: "square.grid.2x2.fill", width: 132)
                                WidgetStudioPreview(title: "Continue Watching", symbol: "play.rectangle.fill", width: 242)
                                WidgetStudioPreview(title: "Extended Launcher", symbol: "rectangle.grid.2x2.fill", width: 176)
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                    .listRowBackground(Color.clear)
                }

                Section("Home Screen widgets") {
                    Label("Favorite Apps — small and medium", systemImage: "star.fill")
                    Label("Continue Watching — small and medium", systemImage: "play.circle.fill")
                    Label("Extended Launcher — large", systemImage: "rectangle.grid.2x2.fill")
                    Label("Saved Library — medium", systemImage: "books.vertical.fill")
                    Text("Touch and hold a widget, then choose Edit Widget to change ordering, shortcut count, labels, and visible sections.")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }

                Section("Lock Screen widgets") {
                    Label("Platform shortcut", systemImage: "lock.rectangle")
                    Text("Lock Screen shortcuts use generic platform identity by default and do not show playback titles or history.")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }

                Section("Widget Privacy") {
                    Toggle("Hide media titles", isOn: $privacy.hideMediaTitles)
                    Toggle("Hide thumbnails", isOn: $privacy.hideThumbnails)
                    Toggle("Hide playback history", isOn: $privacy.hidePlaybackHistory)
                    Toggle("Hide saved-item counts", isOn: $privacy.hideSavedItemCounts)
                    Toggle("Hide recently used platforms", isOn: $privacy.hideRecentlyUsed)
                    Text("Private browser sessions are never included. QuietFeed shares no cookies, passwords, account identifiers, or browsing pages with widgets.")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }

                Section("Add a widget") {
                    Label("Touch and hold an empty area on the Home Screen or Lock Screen.", systemImage: "hand.tap")
                    Label("Tap Edit, then Add Widget.", systemImage: "plus.app")
                    Label("Search for QuietFeed, choose a size, and tap Add Widget.", systemImage: "magnifyingglass")
                    Text("Apple requires widgets to be added through the system interface; QuietFeed cannot install them automatically.")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }

                Section("Troubleshooting") {
                    Label("Open QuietFeed after changing favorites or playback history to refresh the shared snapshot.", systemImage: "arrow.clockwise")
                    Label("If a shortcut was removed, edit the widget and choose another platform.", systemImage: "exclamationmark.triangle")
                }
            }
            .scrollContentBackground(.hidden)
            .background { ObsidianGlassBackground() }
            .navigationTitle("Widget Studio")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .onChange(of: privacy) { _, value in
            LauncherSnapshot.savePrivacyPreferences(value)
        }
        .presentationDetents([.medium, .large])
    }
}

private struct WidgetStudioPreview: View {
    let title: String
    let symbol: String
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            HStack(spacing: Space.s4) {
                Image(systemName: "play.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.black)
                    .frame(width: 22, height: 22)
                    .background(ObsidianGlass.cyan, in: RoundedRectangle(cornerRadius: 6))
                Text("QuietFeed").font(TypeRole.footnote.weight(.semibold))
            }
            Spacer(minLength: 0)
            Image(systemName: symbol)
                .font(.title2)
                .foregroundStyle(ObsidianGlass.cyan)
            Text(title)
                .font(TypeRole.footnote.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(ObsidianGlass.primaryText)
        .padding(Space.s12)
        .frame(width: width, height: 132)
        .obsidianGlassSurface(cornerRadius: 18, ambientColor: ObsidianGlass.cyan)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title) widget preview")
    }
}

private struct OfflineAudioScreen: View {
    @Environment(OfflineAudioLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var importsFile = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("QuietFeed imports audio files you choose. It cannot download protected music or video from streaming services.")
                }

                ThemedSection("Library") {
                    if library.tracks.isEmpty {
                        Text("No offline audio imported")
                            .foregroundStyle(Theme.color.textMuted)
                    }
                    ForEach(library.tracks) { track in
                        HStack {
                            let isCurrent = library.playingTrackID == track.id && library.isPlaying
                            Button {
                                library.togglePlayback(of: track)
                            } label: {
                                Label(
                                    track.title,
                                    systemImage: isCurrent ? "pause.circle.fill" : "play.circle.fill"
                                )
                            }
                            .accessibilityLabel("\(isCurrent ? "Pause" : "Play") \(track.title)")
                            Spacer()
                            Button("Delete", role: .destructive) { library.remove(track) }
                                .accessibilityLabel("Delete \(track.title)")
                        }
                    }
                }

                if let error = library.lastError {
                    Section { Text(error).foregroundStyle(Theme.color.danger) }
                }
            }
            .navigationTitle("Offline audio")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Import") { importsFile = true }
                }
            }
            .fileImporter(isPresented: $importsFile, allowedContentTypes: [.audio]) { result in
                if case .success(let url) = result {
                    library.importAudio(from: url)
                }
            }
        }
    }
}

private struct FiltersSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        FiltersScreen()
            .overlay(alignment: .topTrailing) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: Layout.minTap, height: Layout.minTap)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .padding(Space.s16)
                .accessibilityLabel("Close Filters")
            }
    }
}

private struct SettingsPlatformsCard: View {
    let settings: [PlatformSetting]
    @Environment(RuleStore.self) private var ruleStore

    private var orderedSettings: [PlatformSetting] {
        settings.sorted { $0.sortOrder < $1.sortOrder }
    }

    /// One card per category, in the person's order within each (PlatformCategory).
    private var groups: [(category: PlatformCategory, items: [PlatformSetting])] {
        PlatformCategory.grouped(orderedSettings, platformID: \.platformID)
    }

    var body: some View {
        VStack(spacing: Space.s16) {
            ForEach(groups, id: \.category) { group in
                card(for: group.category, settings: group.items)
            }
        }
    }

    private func card(for category: PlatformCategory, settings group: [PlatformSetting]) -> some View {
        GlassSectionCard(LocalizedStringKey(category.title), symbol: category.symbol) {
            VStack(spacing: 0) {
                ForEach(group) { setting in
                    if let platform = ruleStore.platform(id: setting.platformID) {
                        HStack(spacing: Space.s12) {
                            PlatformBrandIcon(platformID: platform.id, size: 32)
                            VStack(alignment: .leading, spacing: Space.s4) {
                                Text(platform.name)
                                    .font(TypeRole.body)
                                    .foregroundStyle(Theme.color.text)
                                if let tagline = platform.tagline {
                                    Text(tagline)
                                        .font(TypeRole.footnote)
                                        .foregroundStyle(Theme.color.textMuted)
                                }
                            }
                            Spacer()
                            Menu {
                                Button("Move earlier", systemImage: "arrow.up") { move(setting, by: -1) }
                                    .disabled(isFirst(setting))
                                Button("Move later", systemImage: "arrow.down") { move(setting, by: 1) }
                                    .disabled(isLast(setting))
                            } label: {
                                Image(systemName: "arrow.up.arrow.down")
                                    .frame(width: Layout.minTap, height: Layout.minTap)
                            }
                            .accessibilityLabel("Reorder \(platform.name)")
                            Toggle("Show \(platform.name) on Home", isOn: Binding(
                                get: { setting.isEnabled },
                                set: { setting.isEnabled = $0 }
                            ))
                            .labelsHidden()
                            .tint(Theme.color.accent)
                        }
                        .frame(minHeight: Layout.minTap)
                        .padding(.vertical, Space.s8)

                        if platform.id == "youtube" {
                            Picker("Start on", selection: Binding(
                                get: { setting.startPage },
                                set: { setting.startPage = $0 }
                            )) {
                                ForEach(PlatformStartPage.allCases) { page in
                                    Text(page.title).tag(page)
                                }
                            }
                            .pickerStyle(.segmented)
                            .accessibilityLabel("YouTube start page")
                            .padding(.bottom, Space.s8)
                        }

                        if setting.id != group.last?.id {
                            Divider()
                                .foregroundStyle(Theme.color.border)
                        }
                    }
                }
            }
        }
    }

    /// Reordering stays inside the platform's category, so every move is visible.
    private func sameCategory(as setting: PlatformSetting) -> [PlatformSetting] {
        let category = PlatformCategory.of(setting.platformID)
        return orderedSettings.filter { PlatformCategory.of($0.platformID) == category }
    }
    private func isFirst(_ setting: PlatformSetting) -> Bool { sameCategory(as: setting).first?.id == setting.id }
    private func isLast(_ setting: PlatformSetting) -> Bool { sameCategory(as: setting).last?.id == setting.id }

    private func move(_ setting: PlatformSetting, by offset: Int) {
        let ordered = sameCategory(as: setting)
        guard let source = ordered.firstIndex(where: { $0.id == setting.id }) else { return }
        let destination = source + offset
        guard ordered.indices.contains(destination) else { return }
        let other = ordered[destination]
        (setting.sortOrder, other.sortOrder) = (other.sortOrder, setting.sortOrder)
    }
}

private struct DataSettingsSheet: View {
    let deleteInsightsAction: () -> Void
    let deleteAction: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var confirmDeleteInsights = false
    @State private var confirmDelete = false

    var body: some View {
        GlassScreen(
            title: "Your data",
            subtitle: "Review and manage data stored by QuietFeed on this device.",
            symbol: "externaldrive.fill"
        ) {
            SettingsDataActionsCard(
                deleteInsightsAction: { confirmDeleteInsights = true },
                deleteAction: { confirmDelete = true }
            )

            Button("Done") { dismiss() }
                .buttonStyle(.app(.primary, .md))
        }
        // Alerts always show Cancel; a confirmation dialog hid it in this screen (same as the account sheets).
        .alert("Delete weekly insight data?", isPresented: $confirmDeleteInsights) {
            Button("Delete weekly insight data", role: .destructive, action: deleteInsightsAction)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will reset your count of filtered items for this week back to zero.")
        }
        // Alerts always show Cancel; a confirmation dialog hid it in this screen (same as the account sheets).
        .alert("Delete everything QuietFeed has stored on this device?", isPresented: $confirmDelete) {
            Button("Delete my data", role: .destructive, action: deleteAction)
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This signs you out of platforms in QuietFeed and resets app data. Your accounts with those services are not deleted.")
        }
    }
}

private struct SettingsDataActionsCard: View {
    let deleteInsightsAction: () -> Void
    let deleteAction: () -> Void

    var body: some View {
        GlassSectionCard("Data controls", symbol: "externaldrive.fill") {
            VStack(alignment: .leading, spacing: Space.s12) {
                Text("Resets the count of items filtered this week back to zero.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(Theme.color.textMuted)

                Button("Delete weekly insight data", role: .destructive, action: deleteInsightsAction)
                    .buttonStyle(.app(.secondary, .md))

                Divider()
                    .foregroundStyle(Theme.color.border)
                    .padding(.vertical, Space.s4)

                Text("Signs you out of every platform in QuietFeed, clears your weekly insights and resets every switch, as on first launch. Your accounts on those platforms themselves aren't touched.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(Theme.color.textMuted)

                Button("Delete my data", role: .destructive, action: deleteAction)
                    .buttonStyle(.app(.danger, .md))
            }
        }
    }
}

#Preview("Stats") { StatsScreen().previewEnvironment() }
#Preview("Blocking") { BlockingScreen().previewEnvironment() }
#Preview("Settings") { SettingsScreen().previewEnvironment() }
#Preview("Accounts") {
    AccountsScreen(platform: PreviewSupport.rules.platforms[0]).previewEnvironment()
}

private struct SearchPrivacyRow: View {
    let platform: Platform
    @AppStorage private var enabled: Bool
    init(platform: Platform) {
        self.platform = platform
        _enabled = AppStorage(wrappedValue: true, PlatformSearchHistory.preferenceKey(platform.id))
    }
    var body: some View {
        Toggle(platform.name, isOn: $enabled)
    }
}
