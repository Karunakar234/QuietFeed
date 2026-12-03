import SwiftData
import SwiftUI

/// S06: the launcher. A Liquid Glass card per platform that's switched on, calm picks that open
/// a real search, and the weekly insights card.
struct HomeScreen: View {
    @Environment(RuleStore.self) private var ruleStore
    @Environment(PlayerSession.self) private var session
    @Environment(WeeklyInsightsStore.self) private var insights
    @Environment(FocusSessionStore.self) private var focus
    @Environment(IntentRouter.self) private var intentRouter
    @Query(sort: \PlatformSetting.sortOrder) private var settings: [PlatformSetting]
    @Query private var accounts: [Account]
    @Query(sort: \WatchLaterItem.savedAt, order: .reverse) private var watchLaterItems: [WatchLaterItem]
    @Query(sort: \PlaybackHistoryItem.updatedAt, order: .reverse) private var playbackHistory: [PlaybackHistoryItem]
    @Query(sort: \SavedCollection.sortOrder) private var savedCollections: [SavedCollection]
    @Environment(\.modelContext) private var context
    @State private var search = ""
    @State private var isSearchPresented = false
    @FocusState private var isSearchFocused: Bool
    @State private var showFocusControls = false
    @State private var showSavedLibrary = false
    @State private var searchCollection: SavedCollection?
    @State private var showPlatforms = false
    @State private var showFavoritePicker = false
    @State private var showEditHome = false
    @State private var showBlockedMessage = false
    @State private var launcherDestination: LauncherDestination?
    @AppStorage("showFocusModeCard") private var showFocusModeCard = true
    @AppStorage("showHomeContinueWatching") private var showHomeContinueWatching = true
    @AppStorage("showHomeFavorites") private var showHomeFavorites = true
    @AppStorage("showHomeSavedLibrary") private var showHomeSavedLibrary = true
    @AppStorage("showHomeRecents") private var showHomeRecents = true
    @AppStorage("showHomeInsights") private var showHomeInsights = true
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AccessibilityFocusState private var accessibilityFocusedPlatformID: String?

    /// The platform most likely opened next, the last one opened (else the first card), loaded
    /// in the background while nothing is open so it opens without a loading screen.
    private var platformToPreload: Platform? {
        guard session.platform == nil else { return nil }
        return recents.first ?? enabled.first
    }

    /// Switched-on platforms, favourites first, otherwise in the person's chosen order.
    private var enabled: [Platform] {
        settings
            .filter(\.isEnabled)
            .sorted { ($0.isFavorite ? 0 : 1, $0.sortOrder) < ($1.isFavorite ? 0 : 1, $1.sortOrder) }
            .compactMap { ruleStore.platform(id: $0.platformID) }
    }

    /// Up to four switched-on platforms, most recently opened first.
    private var recents: [Platform] {
        settings
            .filter { $0.isEnabled && $0.lastOpenedAt != nil }
            .sorted { ($0.lastOpenedAt ?? .distantPast) > ($1.lastOpenedAt ?? .distantPast) }
            .prefix(4)
            .compactMap { ruleStore.platform(id: $0.platformID) }
    }

    private var favorites: [Platform] {
        settings
            .filter { $0.isEnabled && $0.isFavorite }
            .sorted { $0.sortOrder < $1.sortOrder }
            .compactMap { ruleStore.platform(id: $0.platformID) }
    }

    /// The platform that was still open when QuietFeed last quit or was stopped by the system.
    /// Offered, not reopened automatically, so a page that crashed the app can't do it again.
    private var platformToResume: Platform? {
        guard session.platform == nil, let id = session.recoveryPlatformID,
              enabled.contains(where: { $0.id == id }) else { return nil }
        return ruleStore.platform(id: id)
    }

    private func setting(for platform: Platform) -> PlatformSetting? {
        settings.first { $0.platformID == platform.id }
    }

    private var shownPlatforms: [Platform] {
        let routed: [Platform]
        switch launcherDestination {
        case .favorites:
            let favoriteIDs = Set(settings.filter { $0.isEnabled && $0.isFavorite }.map(\.platformID))
            routed = enabled.filter { favoriteIDs.contains($0.id) }
        case .recents:
            routed = recents
        case .all, nil:
            routed = enabled
        }
        guard !search.isEmpty else { return routed }
        return routed.filter { $0.name.localizedStandardContains(search) }
    }

    /// Picks for platforms that are switched on, narrowed by the search text.
    private var shownPicks: [Recommendation] {
        let enabledIDs = Set(enabled.map(\.id))
        return Recommendation.all.filter { pick in
            guard enabledIDs.contains(pick.platformID) else { return false }
            guard !search.isEmpty else { return true }
            let platformName = ruleStore.platform(id: pick.platformID)?.name ?? ""
            return pick.title.localizedStandardContains(search) || platformName.localizedStandardContains(search)
        }
    }

    /// Three compact cards to a row on iPhone; larger text sizes get fewer, wider cards.
    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 150 : 100), spacing: Space.s12)]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.s24) {
                    if showFocusModeCard && focus.isEnabled {
                        FocusModeHero { showFocusControls = true }
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                    if search.isEmpty, let platform = platformToResume {
                        ResumeCard(
                            platform: platform,
                            resume: { open(platform) },
                            dismiss: { withAnimation(Motion.gentle) { session.discardRecovery() } }
                        )
                        .transition(.opacity)
                    }
                    if !search.isEmpty {
                        SearchResults(
                            search: search,
                            openPlatform: { open($0) },
                            openVideo: { open($0, at: $1) },
                            openCollection: {
                                searchCollection = $0
                                showSavedLibrary = true
                            }
                        )
                    } else if enabled.isEmpty {
                        emptyState
                    } else {
                        if launcherDestination == .favorites && shownPlatforms.isEmpty {
                            ContentUnavailableView(
                                "No Favorite Apps",
                                systemImage: "star",
                                description: Text("Star an app in All Apps to add it here.")
                            )
                            Button("Manage favorites") { launcherDestination = .all }
                                .buttonStyle(.app(.secondary, .md))
                        }
                        if showHomeFavorites { favoritesRow }
                        if showHomeContinueWatching { continueWatchingSection }
                        if showHomeRecents && !recents.isEmpty { recentRow }
                        if showHomeSavedLibrary && !watchLaterItems.isEmpty { watchLaterSection }
                        if showHomeSavedLibrary && !savedCollections.isEmpty {
                            SavedCollectionsHomeSection(collections: savedCollections) { collection in
                                searchCollection = collection
                                showSavedLibrary = true
                            }
                        }
                        if showHomeSavedLibrary { savedLibraryLink }
                        platformGrid
                        if !shownPicks.isEmpty { recommendations }
                        if showHomeInsights { InsightsCard() }
                    }
                }
                .padding(.horizontal, Layout.screenPadding)
                .padding(.bottom, Space.s24)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background {
                ObsidianGlassBackground()
                    .opacity(0.42)
                    .accessibilityHidden(true)
            }
            .navigationTitle("QuietFeed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    if isSearchPresented {
                        TextField("Search QuietFeed", text: $search)
                            .textFieldStyle(.roundedBorder)
                            .focused($isSearchFocused)
                            .frame(minWidth: 180, maxWidth: 280)
                            .submitLabel(.search)
                            .accessibilityLabel("Search QuietFeed")
                    } else {
                        Text("QuietFeed")
                            .font(TypeRole.headline)
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if isSearchPresented {
                        Button("Cancel") {
                            search = ""
                            isSearchFocused = false
                            isSearchPresented = false
                        }
                    } else {
                        Button {
                            isSearchPresented = true
                            isSearchFocused = true
                        } label: {
                            Image(systemName: "magnifyingglass")
                        }
                        .accessibilityLabel("Search QuietFeed")
                    }
                    Menu {
                        Button("Edit Home", systemImage: "slider.horizontal.3") {
                            showEditHome = true
                        }
                        Button("Saved Library", systemImage: "books.vertical") {
                            searchCollection = nil
                            showSavedLibrary = true
                        }
                    } label: {
                        Label("Home actions", systemImage: "ellipsis.circle")
                            .labelStyle(.iconOnly)
                    }
                }
            }
            .task(id: platformToPreload?.id) { await preload(platformToPreload) }
            .animation(Motion.gentle, value: showFocusModeCard)
            .onAppear { takeLauncherDestination() }
            .onChange(of: intentRouter.pendingLauncherDestination) { _, _ in takeLauncherDestination() }
            .onChange(of: session.focusReturnRequest) { _, _ in
                guard let platformID = session.focusReturnPlatformID,
                      shownPlatforms.contains(where: { $0.id == platformID }) else { return }
                accessibilityFocusedPlatformID = platformID
            }
        }
        .sheet(isPresented: $showFocusControls) {
            FocusQuickStartSheet()
        }
        .sheet(isPresented: $showSavedLibrary) {
            NavigationStack {
                if let searchCollection {
                    SavedCollectionScreen(collection: searchCollection)
                } else {
                    SavedLibraryScreen()
                }
            }
        }
        .sheet(isPresented: $showPlatforms) {
            PlatformsSettingsSheet(settings: settings)
        }
        .sheet(isPresented: $showFavoritePicker) {
            FavoritePickerSheet(settings: settings)
        }
        .sheet(isPresented: $showEditHome) {
            EditHomeScreen(
                settings: settings,
                platforms: ruleStore.platforms,
                showsContinueWatching: showHomeContinueWatching,
                showsFavorites: showHomeFavorites,
                showsSavedLibrary: showHomeSavedLibrary,
                showsRecents: showHomeRecents,
                showsInsights: showHomeInsights
            )
        }
        .alert("Focus session active", isPresented: $showBlockedMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Platform opening is blocked inside QuietFeed until the focus session ends.")
        }
    }

    // MARK: - Sections

    private var favoritesRow: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            Text("Favorites")
                .font(TypeRole.headline)
                .foregroundStyle(Theme.color.text)
                .accessibilityAddTraits(.isHeader)

            if favorites.isEmpty {
                CompactEmptyState(
                    symbol: "star",
                    title: "No favorites yet",
                    message: "Keep the platforms you open most within easy reach.",
                    actionTitle: "Add a favorite",
                    action: { showFavoritePicker = true }
                )
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: Space.s8) {
                        ForEach(favorites) { platform in
                            FavoritePlatformButton(
                                platform: platform,
                                open: { open(platform) },
                                moveEarlier: { moveFavorite(platform, by: -1) },
                                moveLater: { moveFavorite(platform, by: 1) },
                                remove: { setting(for: platform)?.isFavorite = false },
                                canMoveEarlier: favorites.first?.id != platform.id,
                                canMoveLater: favorites.last?.id != platform.id
                            )
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func moveFavorite(_ platform: Platform, by offset: Int) {
        guard let source = favorites.firstIndex(where: { $0.id == platform.id }) else { return }
        let destination = source + offset
        guard favorites.indices.contains(destination),
              let current = setting(for: platform),
              let other = setting(for: favorites[destination]) else { return }
        (current.sortOrder, other.sortOrder) = (other.sortOrder, current.sortOrder)
        try? context.save()
    }

    @ViewBuilder
    private var platformGrid: some View {
        if shownPlatforms.isEmpty {
            Text("No platforms match “\(search)”.")
                .font(TypeRole.body)
                .foregroundStyle(Theme.color.textMuted)
        } else {
            GlassEffectContainer(spacing: Space.s8) {
                LazyVGrid(columns: gridColumns, spacing: Space.s12) {
                    ForEach(shownPlatforms) { platform in
                        let setting = setting(for: platform)
                        ServiceCard(
                            platform: platform,
                            isFavorite: setting?.isFavorite ?? false,
                            action: { open(platform) },
                            toggleFavorite: {
                                withAnimation(Motion.gentle) { setting?.isFavorite.toggle() }
                            }
                        )
                        .accessibilityFocused($accessibilityFocusedPlatformID, equals: platform.id)
                    }
                }
            }
        }
    }

    private var recentRow: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            Label {
                Text("Jump back in")
            } icon: {
                Image(systemName: "clock.arrow.circlepath").foregroundStyle(Neon.glow)
            }
            .font(TypeRole.headline)
            .foregroundStyle(Theme.color.text)
            .accessibilityAddTraits(.isHeader)

            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: Space.s8) {
                    HStack(spacing: Space.s8) {
                        ForEach(recents) { platform in
                            RecentChip(platform: platform) { open(platform) }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    private var recommendations: some View {
        VStack(alignment: .leading, spacing: Space.s12) {
            Label {
                Text("Recommended for a quieter feed")
            } icon: {
                Image(systemName: "sparkles").foregroundStyle(Neon.glow)
            }
            .font(TypeRole.headline)
            .foregroundStyle(Theme.color.text)
            .accessibilityAddTraits(.isHeader)

            ScrollView(.horizontal) {
                GlassEffectContainer(spacing: Space.s8) {
                    HStack(spacing: Space.s12) {
                        ForEach(shownPicks) { pick in
                            if let platform = ruleStore.platform(id: pick.platformID) {
                                RecommendationCard(pick: pick, platformName: platform.name) {
                                    open(platform, at: pick.url(for: platform))
                                }
                            }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    private var watchLaterSection: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            Label("Watch Later", systemImage: "bookmark.fill")
                .font(TypeRole.headline)
                .foregroundStyle(Theme.color.text)
                .accessibilityAddTraits(.isHeader)
            ForEach(watchLaterItems) { item in
                let rowLayout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s8))
                    : AnyLayout(HStackLayout(spacing: Space.s8))
                rowLayout {
                    Button {
                        guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
                        open(platform, at: url)
                    } label: {
                        Label(item.title, systemImage: ruleStore.platform(id: item.platformID)?.symbol ?? "bookmark")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, minHeight: Layout.minTap, alignment: .leading)
                    Button("Remove", systemImage: "trash", role: .destructive) {
                        context.delete(item)
                        try? context.save()
                    }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(Space.s16)
        .background(ObsidianGlass.panel.opacity(0.42), in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(ObsidianGlass.hairline)
        }
    }

    private var continueWatchingSection: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            Label("Continue Watching", systemImage: "play.circle.fill")
                .font(TypeRole.headline)
                .accessibilityAddTraits(.isHeader)
            if playbackHistory.isEmpty {
                CompactEmptyState(
                    symbol: "play.circle",
                    title: "Nothing to resume",
                    message: "Videos you start in QuietFeed will appear here."
                )
            } else {
                ForEach(playbackHistory.prefix(3)) { item in
                    HStack(spacing: Space.s8) {
                        Button {
                            openHistory(item)
                        } label: {
                            VStack(alignment: .leading, spacing: Space.s4) {
                                Text(item.title)
                                    .font(TypeRole.headline)
                                    .lineLimit(2)
                                HStack(spacing: Space.s4) {
                                    Text(ruleStore.platform(id: item.platformID)?.name ?? item.platformID)
                                    Text("•")
                                    Text(item.updatedAt, style: .relative)
                                }
                                .font(TypeRole.footnote)
                                .foregroundStyle(ObsidianGlass.secondaryText)
                                Label(
                                    Duration.seconds(item.position).formatted(.time(pattern: .minuteSecond)),
                                    systemImage: item.wasPlaying ? "play.fill" : "pause.fill"
                                )
                                .font(TypeRole.caption)
                                .foregroundStyle(ObsidianGlass.cyan)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        Button("Remove from history", systemImage: "trash", role: .destructive) {
                            context.delete(item)
                            try? context.save()
                        }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                    }
                    .buttonStyle(.borderless)
                    .padding(Space.s12)
                    .background(ObsidianGlass.panel.opacity(0.52), in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                            .strokeBorder(ObsidianGlass.hairline)
                    }
                }
            }
        }
        .padding(Space.s16)
        .background(ObsidianGlass.panel.opacity(0.42), in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(ObsidianGlass.hairline)
        }
    }

    private func openHistory(_ item: PlaybackHistoryItem) {
        guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
        guard !(focus.isActive && focus.blocksPlatforms) else { showBlockedMessage = true; return }
        if let accountID = item.accountID,
           let account = accounts.first(where: { $0.id == accountID && $0.platformID == item.platformID }) {
            AccountSelection.select(account, in: accounts)
        }
        setting(for: platform)?.lastOpenedAt = .now
        session.open(platform, at: url, resumePosition: item.position, resumeShouldPlay: item.wasPlaying,
                     returnFocusToPlatformID: platform.id)
    }

    private var savedLibraryLink: some View {
        Button {
            searchCollection = nil
            showSavedLibrary = true
        } label: {
            let cardLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s8))
                : AnyLayout(HStackLayout(spacing: Space.s12))
            cardLayout {
                Image(systemName: "books.vertical.fill")
                    .foregroundStyle(Neon.glow)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Saved Library").font(TypeRole.headline)
                    Text(watchLaterItems.isEmpty
                         ? "No saved videos yet. Save one from the player menu."
                         : "Watch Later, Continue Watching, and your collections")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                }
                Spacer()
                HStack(spacing: Space.s8) {
                    Text("\(watchLaterItems.count) saved")
                        .foregroundStyle(Theme.color.textMuted)
                    Image(systemName: "chevron.forward")
                        .foregroundStyle(Theme.color.textMuted)
                        .accessibilityHidden(true)
                }
            }
            .padding(Space.s16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(Theme.color.surfaceRaised, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
    }

    private var emptyState: some View {
        VStack(spacing: Space.s16) {
            EmptyState(symbol: "square.grid.2x2", title: "Nothing here yet",
                       message: "Choose the platforms you want to open from QuietFeed.",
                       actionTitle: "Add platforms", action: { showPlatforms = true })
        }
        .padding(Space.s16)
        .background(ObsidianGlass.panel.opacity(0.42), in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(ObsidianGlass.hairline)
        }
    }

    /// Starts loading `platform`'s home in the background, in its signed-in account. Waits a
    /// moment first, so launch and closing a page stay smooth, and skips a first visit (no
    /// account yet; opening it creates one).
    private func preload(_ platform: Platform?) async {
        guard let platform, session.preloadedPlatformID != platform.id else { return }
        // Give launch and a just-closed player time to settle before asking WebKit for another
        // process. Reopening the parked platform remains instant through PlayerSession.
        try? await Task.sleep(for: .seconds(3))
        guard !Task.isCancelled, session.platform == nil,
              let account = accounts.first(where: { $0.platformID == platform.id && $0.isActive }) else { return }
        let toggles = setting(for: platform)?.ruleToggles ?? [:]
        let startURL = setting(for: platform)?.preferredStartURL(for: platform)
        session.preload(WebModel(
            platform: platform,
            dataStoreID: account.id,
            rules: ruleStore.enabledRules(for: platform.id, toggles: toggles),
            startURL: startURL,
            insights: insights
        ))
    }

    private func open(_ platform: Platform, at url: URL? = nil) {
        guard !(focus.isActive && focus.blocksPlatforms) else {
            showBlockedMessage = true
            return
        }
        setting(for: platform)?.lastOpenedAt = .now
        let destination = url ?? (session.platform?.id == platform.id
            ? nil
            : setting(for: platform)?.preferredStartURL(for: platform))
        withAnimation(Motion.gentle) {
            session.open(platform, at: destination, returnFocusToPlatformID: platform.id)
        }
    }

    private func takeLauncherDestination() {
        guard let destination = intentRouter.pendingLauncherDestination else { return }
        launcherDestination = destination
        intentRouter.pendingLauncherDestination = nil
    }
}

private struct FavoritePlatformButton: View {
    let platform: Platform
    let open: () -> Void
    let moveEarlier: () -> Void
    let moveLater: () -> Void
    let remove: () -> Void
    let canMoveEarlier: Bool
    let canMoveLater: Bool

    var body: some View {
        Button(action: open) {
            VStack(spacing: Space.s4) {
                Image(systemName: platform.symbol)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(PlatformArt.forPlatform(platform.id).iconColor)
                    .accessibilityHidden(true)
                Text(platform.name)
                    .font(TypeRole.footnote.weight(.semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
            }
            .frame(width: 82)
            .frame(minHeight: 68)
            .padding(.vertical, Space.s8)
            .background(ObsidianGlass.panel.opacity(0.58), in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(ObsidianGlass.hairline)
            }
            .contentShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: Radius.md))
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Move Earlier", systemImage: "arrow.left", action: moveEarlier)
                .disabled(!canMoveEarlier)
            Button("Move Later", systemImage: "arrow.right", action: moveLater)
                .disabled(!canMoveLater)
            Divider()
            Button("Remove from Favorites", systemImage: "star.slash", role: .destructive, action: remove)
        }
        .accessibilityLabel(platform.name)
        .accessibilityValue("Favorite")
        .accessibilityHint("Opens the platform. More actions are available.")
    }
}

private struct CompactEmptyState: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: () -> Void = {}

    var body: some View {
        HStack(alignment: .top, spacing: Space.s12) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Theme.color.accent)
                .frame(width: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.s4) {
                Text(title).font(TypeRole.body.weight(.semibold))
                Text(message)
                    .font(TypeRole.footnote)
                    .foregroundStyle(Theme.color.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                if let actionTitle {
                    Button(actionTitle, action: action)
                        .font(TypeRole.footnote.weight(.semibold))
                        .padding(.top, Space.s4)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(Space.s12)
        .background(Theme.color.surface, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
    }
}

private struct FavoritePickerSheet: View {
    let settings: [PlatformSetting]
    @Environment(RuleStore.self) private var ruleStore
    @Environment(\.dismiss) private var dismiss

    private var enabledSettings: [PlatformSetting] {
        settings.filter(\.isEnabled).sorted { $0.sortOrder < $1.sortOrder }
    }

    var body: some View {
        NavigationStack {
            List {
                if enabledSettings.isEmpty {
                    ContentUnavailableView(
                        "No Platforms Enabled",
                        systemImage: "square.grid.2x2",
                        description: Text("Add platforms first, then choose your favorites.")
                    )
                } else {
                    Section("Shown on Home") {
                        ForEach(enabledSettings) { setting in
                            if let platform = ruleStore.platform(id: setting.platformID) {
                                Toggle(isOn: Binding(
                                    get: { setting.isFavorite },
                                    set: { setting.isFavorite = $0 }
                                )) {
                                    Label(platform.name, systemImage: platform.symbol)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Favorites")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// "Pick up where you left off": shown after a relaunch when a platform was open at the time.
private struct ResumeCard: View {
    let platform: Platform
    let resume: () -> Void
    let dismiss: () -> Void

    var body: some View {
        GlassSectionCard("Pick up where you left off", symbol: "arrow.uturn.forward.circle") {
            Text("\(platform.name) was open when QuietFeed last closed.")
                .font(TypeRole.footnote)
                .foregroundStyle(Theme.color.textMuted)
            HStack(spacing: Space.s8) {
                Button("Resume \(platform.name)", action: resume)
                    .buttonStyle(.app(.primary, .md))
                Button("Not now", action: dismiss)
                    .buttonStyle(.app(.ghost, .md))
            }
        }
    }
}

private struct SavedCollectionsHomeSection: View {
    let collections: [SavedCollection]
    let open: (SavedCollection) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            Label("Collections", systemImage: "rectangle.stack.fill")
                .font(TypeRole.headline)
                .accessibilityAddTraits(.isHeader)

            ScrollView(.horizontal) {
                LazyHStack(spacing: Space.s8) {
                    ForEach(collections) { collection in
                        Button {
                            QuietHaptics.selection()
                            open(collection)
                        } label: {
                            Label(collection.name, systemImage: "folder.fill")
                                .font(TypeRole.footnote.weight(.semibold))
                                .padding(.horizontal, Space.s12)
                                .frame(minHeight: Layout.minTap)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .capsule)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct FocusQuickStartSheet: View {
    @Environment(FocusSessionStore.self) private var focus
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: Space.s20) {
                if focus.isActive {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(Duration.seconds(focus.remaining(at: context.date)), format: .time(pattern: .minuteSecond))
                            .font(TypeRole.stat)
                            .foregroundStyle(Neon.glow)
                            .accessibilityLabel("Focus time remaining")
                            .accessibilityAddTraits(.updatesFrequently)
                    }
                    Button("End session", role: .destructive) { focus.stop() }
                        .buttonStyle(.app(.danger, .md))
                } else {
                    Text("Start a focus session")
                        .font(TypeRole.title)
                    Button("25 minutes") {
                        Task {
                            await focus.start(minutes: 25)
                            dismiss()
                        }
                    }
                    .buttonStyle(.app(.primary, .lg))
                    Button("50 minutes") {
                        Task {
                            await focus.start(minutes: 50)
                            dismiss()
                        }
                    }
                    .buttonStyle(.app(.secondary, .md))
                }
            }
            .padding(Layout.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { ObsidianGlassBackground() }
            .navigationTitle("Focus Mode")
        }
        .presentationDetents([.medium])
    }
}
