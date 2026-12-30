import Combine
import SwiftData
import SwiftUI
#if os(iOS)
import AVKit
@preconcurrency import AVFoundation
import UniformTypeIdentifiers
#endif

struct SavedLibraryScreen: View {
    @Environment(RuleStore.self) private var ruleStore
    @Environment(PlayerSession.self) private var session
    @Environment(FocusSessionStore.self) private var focus
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(IntentRouter.self) private var intentRouter
    @Query(sort: \WatchLaterItem.savedAt, order: .reverse) private var savedItems: [WatchLaterItem]
    @Query(sort: \PlaybackHistoryItem.updatedAt, order: .reverse) private var allHistory: [PlaybackHistoryItem]
    private var history: [PlaybackHistoryItem] {
        PlaybackHistoryItem.visible(allHistory, accounts: accounts)
    }
    @Query(sort: \SavedCollection.sortOrder) private var collections: [SavedCollection]
    @Query private var memberships: [SavedCollectionMembership]
    @Query private var accounts: [Account]
    @Environment(OfflineAudioLibrary.self) private var offlineAudio
    @State private var searchText = ""
    @State private var showSearch = false
    @State private var showOffline = false
    #if os(iOS)
    @AppStorage("fullscreenHTMLGestures") private var htmlGestures = false
    @AppStorage("fullscreenHoldSpeed") private var holdSpeed = false
    @AppStorage("fullscreenSkipSeconds") private var skipSeconds = 10
    @State private var pickMovie = false
    @State private var movie: LibraryMovie?
    @State private var movieError: String?
    #endif
    @State private var showFocusBlocked = false
    /// Library is a dock tab and is also presented as a sheet from Home links and deep links; only the sheet offers Done.
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPresented) private var isPresented

    private var libraryItems: [UniversalLibraryItem] {
        UniversalLibraryLogic.merge(saved: savedItems, history: history)
    }

    var body: some View {
        let libraryItems = self.libraryItems
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Space.s20) {
                LibraryQuickAccessSection(
                    continueCount: LibraryShelf.resume.matches(libraryItems).count,
                    watchLaterCount: savedItems.count,
                    favoriteCount: UniversalLibraryLogic.items(libraryItems, in: .favorites).count,
                    historyCount: history.count
                )
                LibraryMusicSection(rows: MusicLibraryCounts.rows(
                    recentlyPlayed: MusicLibraryCounts.count(platformIDs: history.map(\.platformID), in: "youtube_music"),
                    watchLater: MusicLibraryCounts.count(platformIDs: savedItems.map(\.platformID), in: "youtube_music"),
                    imported: offlineAudio.tracks.count
                ))
                LibraryRecentlyAddedSection(items: Array(savedItems.prefix(8)), platforms: ruleStore.platforms) {
                    open(canonicalKey: $0)
                }
                LibraryCollectionsSection(collections: collections, memberships: memberships)
                LibrarySmartCollectionsSection(items: libraryItems)
                LibraryPlatformSection(items: libraryItems, platforms: ruleStore.platforms)
            }
            .padding(.horizontal, Space.s16)
            .padding(.bottom, 96)
            .frame(maxWidth: Layout.maxContentWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background { ObsidianGlassBackground() }
        .navigationTitle("Library")
        .toolbar {
            if isPresented {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button("Search Library", systemImage: "magnifyingglass") { showSearch = true }
                Menu("Library options", systemImage: "ellipsis.circle") {
                    #if os(iOS)
                    Menu("Fullscreen gestures", systemImage: "hand.tap") {
                        Toggle("Other compatible web players", isOn: $htmlGestures)
                        Toggle("Hold for 2×", isOn: $holdSpeed)
                        Picker("Extra double-tap seek", selection: $skipSeconds) {
                            Text("Off").tag(0)
                            ForEach([5, 10, 15, 30], id: \.self) { Text("\($0) seconds").tag($0) }
                        }
                    }
                    Button("Open Local Video", systemImage: "film") {
                        if focus.isActive && focus.blocksPlatforms { showFocusBlocked = true }
                        else if session.platform != nil || offlineAudio.isPlaying {
                            movieError = "Close the provider player and pause offline audio before opening a file."
                        } else { pickMovie = true }
                    }
                    #endif
                    NavigationLink("Manage Watch Later", destination: LegacySavedLibraryScreen())
                    ShareLink(item: libraryExportJSON, subject: Text("QuietFeed Library Export")) {
                        Label("Export Library JSON", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        #if os(iOS)
        .fileImporter(isPresented: $pickMovie, allowedContentTypes: [.movie]) { result in
            switch result {
            case .success(let url): movie = LibraryMovie(url: url)
            case .failure: movieError = "The selected movie could not be opened."
            }
        }
        .fullScreenCover(item: $movie) { selection in
            LibraryMovieScreen(url: selection.url)
        }
        .alert("Local video", isPresented: Binding(get: { movieError != nil },
                                                   set: { if !$0 { movieError = nil } })) {
            Button("OK") { movieError = nil }
        } message: { Text(movieError ?? "") }
        #endif
        .sheet(isPresented: $showSearch) {
            NavigationStack {
                LibrarySearchScreen(items: libraryItems, platforms: ruleStore.platforms,
                                    initialQuery: intentRouter.pendingLibrarySearchQuery ?? "", open: open)
            }
        }
        .onAppear {
            if intentRouter.pendingLibrarySearchQuery != nil { showSearch = true }
        }
        .onChange(of: showSearch) { _, isPresented in
            if !isPresented { intentRouter.pendingLibrarySearchQuery = nil }
        }
        .alert("Connection Required", isPresented: $showOffline) { Button("OK", role: .cancel) {} } message: {
            Text("Connect to the internet to start playback. Saved titles and collections remain available offline.")
        }
        .alert("Focus Session Active", isPresented: $showFocusBlocked) { Button("OK", role: .cancel) {} } message: {
            Text("Platform opening is blocked inside QuietFeed until the focus session ends.")
        }
    }

    private var libraryExportJSON: String {
        let archive = LibraryArchiveCodec.makeArchive(
            saved: savedItems,
            collections: collections,
            memberships: memberships,
            history: history
        )
        guard let data = try? LibraryArchiveCodec.encode(archive),
              let string = String(data: data, encoding: .utf8) else { return "{}" }
        return string
    }

    private func open(canonicalKey: String) {
        guard connectivity.isOnline else { showOffline = true; return }
        guard !(focus.isActive && focus.blocksPlatforms) else { showFocusBlocked = true; return }
        guard let item = libraryItems.first(where: { $0.canonicalKey == canonicalKey }),
              let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
        showSearch = false
        let current = history.first { $0.contentKey == item.id }
        guard current != nil || item.isSaved else { return }
        session.open(platform, at: url, resumePosition: (current?.progress ?? 0) >= 0.9 ? 0 : current?.position,
                     resumeShouldPlay: true)
    }
}

private struct LibraryQuickAccessSection: View {
    @Query private var accounts: [Account]
    let continueCount: Int
    let watchLaterCount: Int
    let favoriteCount: Int
    let historyCount: Int
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 250 : 180), spacing: Space.s8)]
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: Space.s8) {
            NavigationLink(destination: LibraryShelfScreen(scope: .resume)) {
                LibraryQuickCard(title: "Continue Watching", count: continueCount, symbol: "play.circle.fill")
            }.buttonStyle(.plain)
            NavigationLink(destination: LibraryShelfScreen(scope: .saved)) {
                LibraryQuickCard(title: "Watch Later", count: watchLaterCount, symbol: "bookmark.fill")
            }.buttonStyle(.plain)
            NavigationLink(destination: LibraryShelfScreen(scope: .smart(.favorites))) {
                LibraryQuickCard(title: "Favorites", count: favoriteCount, symbol: "heart.fill")
            }.buttonStyle(.plain)
            NavigationLink(destination: LibraryShelfScreen(scope: .smart(.recentlyPlayed))) {
                LibraryQuickCard(title: "History", count: historyCount, symbol: "clock.arrow.circlepath")
            }.buttonStyle(.plain)
            let owner = accounts.first { $0.platformID == "youtube" && $0.isActive }
            NavigationLink(destination: MyMomentsScreen()) {
                LibraryQuickCard(title: "My Moments", count: owner?.savedMoments.count ?? 0, symbol: "bookmark.square.fill")
            }.buttonStyle(.plain)
        }
    }
}

private struct MyMomentsScreen: View {
    @Query private var accounts: [Account]
    @Environment(PlayerSession.self) private var session

    var body: some View {
        Group {
            if let owner = accounts.first(where: { $0.platformID == "youtube" && $0.isActive }),
               !session.cleanupPlatformIDs.contains("youtube") {
                MomentList(owner: owner).id(owner.id)
            } else {
                ContentUnavailableView("No YouTube account", systemImage: "bookmark",
                    description: Text("Open YouTube and save a time in Speed & Seek."))
            }
        }
        .navigationTitle("My Moments")
    }
}

private struct MomentList: View {
    let owner: Account
    @Environment(\.modelContext) private var context
    @Environment(RuleStore.self) private var rules
    @Environment(PlayerSession.self) private var session
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(FocusSessionStore.self) private var focus
    @AppStorage(PlatformSearchHistory.enabledKey) private var remember = true
    @AppStorage(PlatformSearchHistory.preferenceKey("youtube")) private var rememberYouTube = true
    @Query(filter: #Predicate<WatchLaterItem> { $0.platformID == "youtube" }) private var saved: [WatchLaterItem]
    @Query private var history: [PlaybackHistoryItem]
    @State private var query = ""
    @State private var editing: YouTubeMoment?
    @State private var draft = ""
    @State private var notice: String?

    init(owner: Account) {
        self.owner = owner
        let accountID: UUID? = owner.id
        _history = Query(filter: #Predicate<PlaybackHistoryItem> {
            $0.platformID == "youtube" && $0.accountID == accountID
        })
    }

    private var titles: [String: String] {
        var result: [String: String] = [:]
        if remember && rememberYouTube {
            for row in history where row.accountID == owner.id &&
                row.canonicalKey == PlaybackHistoryItem.storageKey(content: row.contentKey, account: owner.id) {
                result[row.contentKey] = SavedVideoTitle.pageTitle(row.title, platformName: "YouTube")
            }
        }
        for item in saved { result[item.canonicalKey] = item.title }
        return result
    }

    var body: some View {
        let titles = self.titles
        let all = owner.savedMoments
        let matches = all.filter { $0.matches(query, displayTitle: $0.title ?? titles[$0.key] ?? "YouTube video") }
        List {
            if let notice { Text(notice).foregroundStyle(.secondary) }
            ForEach(matches) { mark in
                let title = mark.title ?? titles[mark.key] ?? "YouTube video"
                HStack {
                    Button { open(mark) } label: {
                        HStack(spacing: Space.s12) {
                            Text(NowPlayingFormat.time(Double(mark.second)))
                                .font(.headline.monospacedDigit()).foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(mark.label ?? title).font(.headline).lineLimit(2)
                                if mark.label != nil { Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
                            }
                            Spacer()
                        }.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Play YouTube from this time")
                    Menu {
                        Button("Edit label", systemImage: "pencil") {
                            draft = mark.label ?? ""
                            editing = mark
                        }
                        Button("Remove bookmark", systemImage: "trash", role: .destructive) {
                            change(mark, remove: true)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle").frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Options for \(mark.label ?? title) at \(NowPlayingFormat.time(Double(mark.second)))")
                }
            }
        }
        .overlay {
            if all.isEmpty {
                ContentUnavailableView("No saved moments", systemImage: "bookmark",
                    description: Text("In YouTube, open Speed & Seek and tap Save current time."))
            } else if matches.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .searchable(text: $query, prompt: "Title, label or time")
        .alert("Edit label", isPresented: Binding(get: { editing != nil },
               set: { if !$0 { editing = nil } }), presenting: editing) { mark in
            TextField("Label", text: $draft)
            Button("Save") { change(mark, remove: false) }
                .disabled(draft.count > 80)
            Button("Cancel", role: .cancel) {}
        } message: { _ in Text("Use up to 80 characters. Clear the label to show the video title.") }
    }

    private func current(_ mark: YouTubeMoment) -> Bool {
        owner.isActive && owner.platformID == "youtube" && !session.cleanupPlatformIDs.contains("youtube") &&
        owner.savedMoments.contains { $0.id == mark.id }
    }

    private func change(_ mark: YouTubeMoment, remove: Bool) {
        guard current(mark) else { return }
        let previous = owner.youtubeMomentsData
        do {
            if remove { try owner.setMoment(mark.second, for: mark.key, saved: false) }
            else { try owner.renameMoment(mark.id, label: draft) }
            try context.save()
            notice = nil
        } catch {
            owner.youtubeMomentsData = previous
            notice = "Couldn’t update this moment. Try again."
        }
    }

    private func open(_ mark: YouTubeMoment) {
        guard current(mark), let platform = rules.platform(id: "youtube"), let url = mark.url,
              let link = WatchLaterLinkValidator.validate(url, platforms: [platform]),
              link.hasStableContentID, link.canonicalKey == mark.key else {
            notice = "This moment is unavailable."
            return
        }
        guard connectivity.isOnline else { notice = "Connect to play this moment."; return }
        guard !(focus.isActive && focus.blocksPlatforms) else { notice = "Focus Mode is blocking playback."; return }
        notice = nil
        session.open(platform, at: url, resumePosition: Double(mark.second), resumeShouldPlay: true)
    }
}

private struct LibraryQuickCard: View {
    let title: LocalizedStringResource
    let count: Int
    let symbol: String

    var body: some View {
        HStack(spacing: Space.s8) {
            CrystalSymbol(symbol: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text("\(count) items").font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.s16)
        .obsidianGlassSurface(cornerRadius: Radius.md)
        .accessibilityElement(children: .combine)
    }
}

private struct LibraryRecentlyAddedSection: View {
    let items: [WatchLaterItem]
    let platforms: [Platform]
    let open: (String) -> Void

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: Space.s8) {
                LibrarySectionHeader(title: "Recently Added", symbol: "sparkles")
                ScrollView(.horizontal) {
                    LazyHStack(spacing: Space.s24) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                            ObsidianLibraryLandscapeCard(
                                title: item.title,
                                subtitle: platforms.first(where: { $0.id == item.platformID })?.name ?? item.platformID,
                                thumbnailURL: item.thumbnailURL,
                                platformID: item.platformID,
                                progress: item.progress,
                                action: { open(item.canonicalKey) }
                            )
                            .spatialCard(SpatialCardSide(index: index), tint: PlatformAccentProvider.color(for: item.platformID),
                                         cornerRadius: Radius.md)
                        }
                    }
                    // Room for the tilt, reflection and shadow inside the scroll bounds.
                    .padding(.vertical, Space.s16)
                    .padding(.horizontal, Space.s4)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
        }
    }
}

private struct LibraryCollectionsSection: View {
    let collections: [SavedCollection]
    let memberships: [SavedCollectionMembership]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    LibrarySectionHeader(title: "Collections and Playlists", symbol: "rectangle.stack.fill")
                    Spacer()
                    NavigationLink("Manage", destination: LegacySavedLibraryScreen()).font(.subheadline)
                }
                // Large text: Manage moves below instead of squeezing the title into hyphenation.
                VStack(alignment: .leading, spacing: Space.s4) {
                    LibrarySectionHeader(title: "Collections and Playlists", symbol: "rectangle.stack.fill")
                    NavigationLink("Manage", destination: LegacySavedLibraryScreen()).font(.subheadline)
                }
            }
            if collections.isEmpty {
                GlassEmptyState(symbol: "rectangle.stack.badge.plus", title: "No Collections", message: "Create a collection to organize saved media.")
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: Space.s8) {
                        ForEach(collections) { collection in
                            NavigationLink(destination: SavedCollectionScreen(collection: collection)) {
                                VStack(alignment: .leading, spacing: Space.s8) {
                                    Image(systemName: collection.symbolName)
                                        .font(.title2).foregroundStyle(Theme.color.accent)
                                    Text(collection.name).font(.headline).lineLimit(1)
                                    Text("\(memberships.count { $0.collectionID == collection.id }) items")
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                .frame(width: 148, alignment: .leading)
                                .padding(Space.s16)
                                .obsidianGlassSurface(cornerRadius: Radius.md)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
    }
}

private struct LibrarySmartCollectionsSection: View {
    let items: [UniversalLibraryItem]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// Icon column width; scales with text so titles stay aligned at accessibility sizes.
    @ScaledMetric(relativeTo: .subheadline) private var iconWidth: CGFloat = 28

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            LibrarySectionHeader(title: "Smart Collections", symbol: "wand.and.stars")
            // One column at accessibility sizes: two columns broke titles mid-word at AX3 (simulator pass).
            LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 300 : 145), spacing: Space.s8)],
                      spacing: Space.s8) {
                ForEach(SmartCollectionKind.allCases, id: \.rawValue) { kind in
                    let count = UniversalLibraryLogic.items(items, in: kind).count
                    NavigationLink(destination: LibraryShelfScreen(scope: .smart(kind))) {
                        HStack {
                            // Decorative: the title names the collection. Exposed, "Completed"'s checkmark symbol was
                            // reported with the Selected trait (QF-UI-027).
                            Image(systemName: kind.symbol).foregroundStyle(Theme.color.accent)
                                // A fixed, text-scaled column so titles line up whatever the symbol's width.
                                .frame(width: iconWidth)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading) {
                                Text(kind.title).font(.subheadline.weight(.semibold))
                                Text("^[\(count) item](inflect: true)").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(Space.s8)
                        .obsidianGlassSurface(cornerRadius: Radius.sm)
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}

/// Music counts from QuietFeed's stores. Hidden when every count is zero.
private struct LibraryMusicSection: View {
    let rows: [MusicLibraryCounts.Row]

    var body: some View {
        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: Space.s8) {
                LibrarySectionHeader(title: "Music", symbol: "music.note")
                ForEach(rows, id: \.title) { row in
                    HStack {
                        Image(systemName: row.symbol)
                            .foregroundStyle(Theme.color.accent)
                            .frame(width: 28)
                            .accessibilityHidden(true)
                        Text(row.title).font(.body.weight(.medium))
                        Spacer()
                        Text("\(row.count)").foregroundStyle(.secondary)
                    }
                    .padding(Space.s8)
                    .obsidianGlassSurface(cornerRadius: Radius.sm)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(row.title), \(row.count)")
                }
            }
        }
    }
}

private struct LibraryPlatformSection: View {
    let items: [UniversalLibraryItem]
    let platforms: [Platform]

    private var counts: [(Platform, Int)] {
        platforms.compactMap { platform in
            let count = items.count { $0.platformID == platform.id }
            return count > 0 ? (platform, count) : nil
        }
    }

    var body: some View {
        if !counts.isEmpty {
            VStack(alignment: .leading, spacing: Space.s8) {
                LibrarySectionHeader(title: "Browse by Platform", symbol: "square.grid.2x2.fill")
                ForEach(counts, id: \.0.id) { platform, count in
                    NavigationLink(destination: LibraryShelfScreen(scope: .platform(platform.id, platform.name))) {
                        HStack {
                            PlatformBrandIcon(platformID: platform.id, size: 28)
                            Text(platform.name).font(.body.weight(.medium))
                            Spacer()
                            Text("\(count)").foregroundStyle(.secondary)
                        }
                        .padding(Space.s8)
                        .obsidianGlassSurface(cornerRadius: Radius.sm)
                    }.buttonStyle(.plain)
                }
            }
        }
    }
}

private struct LibrarySectionHeader: View {
    let title: LocalizedStringResource
    let symbol: String

    var body: some View {
        Label { Text(title).font(.title3.weight(.semibold)) } icon: {
            Image(systemName: symbol).foregroundStyle(Theme.color.accent)
        }
    }
}

private struct ObsidianLibraryLandscapeCard: View {
    let title: String
    let subtitle: String
    let thumbnailURL: URL?
    let platformID: String
    let progress: Double?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                AsyncImage(url: thumbnailURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    ZStack {
                        Theme.color.surface
                        PlatformBrandIcon(platformID: platformID, size: 34)
                    }
                }
                .frame(width: 210, height: 118)
                .clipped()
                if let progress {
                    ProgressView(value: progress).tint(ObsidianGlass.cyan)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.subheadline.weight(.semibold)).lineLimit(2)
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                .padding(Space.s8)
            }
            .frame(width: 210, alignment: .leading)
            .obsidianGlassSurface(cornerRadius: Radius.md)
            .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct LibrarySearchScreen: View {
    let items: [UniversalLibraryItem]
    let platforms: [Platform]
    let open: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query: String

    init(items: [UniversalLibraryItem], platforms: [Platform], initialQuery: String = "",
         open: @escaping (String) -> Void) {
        self.items = items
        self.platforms = platforms
        self.open = open
        _query = State(initialValue: initialQuery)
    }

    private var matches: [UniversalLibraryItem] { UniversalLibraryLogic.search(items, query: query) }

    var body: some View {
        List(matches) { item in
            Button {
                dismiss()
                open(item.canonicalKey)
            } label: {
                HStack(spacing: Space.s8) {
                    PlatformBrandIcon(platformID: item.platformID, size: 28)
                    VStack(alignment: .leading) {
                        Text(item.title).font(.body.weight(.medium)).lineLimit(2)
                        Text(item.creatorName ?? platforms.first(where: { $0.id == item.platformID })?.name ?? item.platformID)
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(Space.s8)
                .obsidianGlassSurface(cornerRadius: Radius.md)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        .searchable(text: $query, prompt: "Titles, creators, platforms, or tags")
        .scrollContentBackground(.hidden)
        .background { ObsidianGlassBackground() }
        .navigationTitle("Search Library")
        .overlay {
            if matches.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
    }
}

private extension SmartCollectionKind {
    var title: LocalizedStringResource {
        switch self {
        case .recentlyAdded: "Recently Added"
        case .recentlyPlayed: "Recently Played"
        case .unfinished: "Unfinished"
        case .completed: "Completed"
        case .longMedia: "Long Media"
        case .shortMedia: "Short Media"
        case .music: "Music"
        case .playlists: "Playlist Links"
        case .favorites: "Favorites"
        }
    }

    var symbol: String {
        switch self {
        case .recentlyAdded: "sparkles"
        case .recentlyPlayed: "clock.fill"
        case .unfinished: "play.circle"
        case .completed: "checkmark.circle.fill"
        case .longMedia: "hourglass"
        case .shortMedia: "bolt.fill"
        case .music: "music.note"
        case .playlists: "music.note.list"
        case .favorites: "heart.fill"
        }
    }
}

enum LibraryShelf: Identifiable {
    case resume, saved, smart(SmartCollectionKind), platform(String, String)

    var id: String {
        switch self {
        case .resume: "resume"
        case .saved: "saved"
        case .smart(let kind): "smart-" + kind.rawValue
        case .platform(let id, _): "platform-" + id
        }
    }

    var title: Text {
        switch self {
        case .resume: Text("Continue Watching")
        case .saved: Text("Watch Later")
        case .smart(let kind): Text(kind.title)
        case .platform(_, let name): Text(name)
        }
    }

    func matches(_ items: [UniversalLibraryItem]) -> [UniversalLibraryItem] {
        let filtered: [UniversalLibraryItem]
        switch self {
        case .resume: filtered = items.filter { $0.position > 0 && !$0.isCompleted }
        case .saved: filtered = items.filter(\.isSaved)
        case .smart(let kind): filtered = UniversalLibraryLogic.items(items, in: kind)
        case .platform(let id, _): filtered = items.filter { $0.platformID == id }
        }
        return filtered.sorted {
            let left = $0.lastPlayed ?? $0.dateAdded ?? .distantPast
            let right = $1.lastPlayed ?? $1.dateAdded ?? .distantPast
            return left == right ? $0.id < $1.id : left > right
        }
    }
}

struct LibraryShelfScreen: View {
    let scope: LibraryShelf
    @Environment(RuleStore.self) private var rules
    @Environment(PlayerSession.self) private var session
    @Environment(FocusSessionStore.self) private var focus
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(\.modelContext) private var context
    @Query private var saved: [WatchLaterItem]
    @Query private var allHistory: [PlaybackHistoryItem]
    private var history: [PlaybackHistoryItem] {
        PlaybackHistoryItem.visible(allHistory, accounts: accounts)
    }
    @Query private var accounts: [Account]
    @Query(sort: \SavedCollection.sortOrder) private var collections: [SavedCollection]
    @Query private var memberships: [SavedCollectionMembership]
    @State private var query = ""
    @State private var issue: String?
    @State private var newPlaylistItem: UniversalLibraryItem?
    @State private var playlistName = ""

    var body: some View {
        let media = UniversalLibraryLogic.merge(saved: saved, history: history)
        let matches = UniversalLibraryLogic.search(scope.matches(media), query: query)
        List(matches) { item in
            HStack {
                Button { play(item) } label: {
                    VStack(alignment: .leading, spacing: Space.s8) {
                        Text(item.title).font(.headline).lineLimit(2)
                        Text(rules.platform(id: item.platformID)?.name ?? item.platformID)
                            .font(.caption).foregroundStyle(.secondary)
                        if let progress = item.progress { ProgressView(value: progress).tint(ObsidianGlass.cyan) }
                    }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }.buttonStyle(.plain)
                Button {
                    guard let record = saveIfNeeded(item) else { return }
                    record.isFavorite.toggle()
                    persist()
                } label: {
                    Image(systemName: item.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(ObsidianGlass.cyan)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(item.isFavorite ? "Remove from Favorites" : "Save to Favorites")
                Menu {
                    Button("New Playlist", systemImage: "music.note.list") {
                        playlistName = ""
                        newPlaylistItem = item
                    }
                    ForEach(collections) { collection in
                        let membership = memberships.first { $0.itemKey == item.id && $0.collectionID == collection.id }
                        Button {
                            if let membership {
                                context.delete(membership)
                            } else {
                                guard saveIfNeeded(item) != nil else { return }
                                context.insert(SavedCollectionMembership(collectionID: collection.id, itemKey: item.id))
                            }
                            persist()
                        } label: {
                            Label(collection.name, systemImage: membership == nil ? "plus" : "checkmark")
                        }
                    }
                } label: {
                    Image(systemName: "text.badge.plus").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Playlists and collections")
            }
            .padding(.vertical, Space.s4)
            .padding(.horizontal, Space.s12)
            .obsidianGlassSurface(cornerRadius: Radius.md)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
        .navigationTitle(scope.title)
        .searchable(text: $query, prompt: "Search titles, creators and tags")
        .scrollContentBackground(.hidden)
        .background { ObsidianGlassBackground() }
        .overlay {
            if matches.isEmpty {
                if query.isEmpty {
                    GlassEmptyState(symbol: "rectangle.stack", title: "No items yet", message: emptyMessage)
                        .padding(Space.s16)
                } else { ContentUnavailableView.search(text: query) }
            }
        }
        .alert("New Playlist", isPresented: Binding(get: { newPlaylistItem != nil },
             set: { if !$0 { newPlaylistItem = nil } }), presenting: newPlaylistItem) { item in
            TextField("Playlist name", text: $playlistName)
            Button("Create") {
                let name = playlistName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty, saveIfNeeded(item) != nil else { return }
                let playlist = SavedCollection(name: name, sortOrder: collections.count)
                playlist.symbolName = "music.note.list"
                context.insert(playlist)
                context.insert(SavedCollectionMembership(collectionID: playlist.id, itemKey: item.id))
                persist()
            }.disabled(playlistName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        } message: { _ in Text("This saves the title to Watch Later and creates a local collection.") }
        .alert("Library", isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(issue ?? "") }
    }

    /// Points somewhere other than the shelf being shown; Watch Later used to send people to Watch Later.
    private var emptyMessage: LocalizedStringKey {
        switch scope {
        case .saved: "Use Add to Watch Later on a title to save it here."
        case .resume: "Titles you start and don't finish appear here."
        default: "Open History or Watch Later to favorite titles and make playlists."
        }
    }

    private func play(_ item: UniversalLibraryItem) {
        guard connectivity.isOnline else { issue = "Connect to start playback."; return }
        guard !(focus.isActive && focus.blocksPlatforms) else { issue = "Focus is blocking playback."; return }
        guard let platform = rules.platform(id: item.platformID), let url = item.url,
              !session.cleanupPlatformIDs.contains(item.platformID) else { issue = "Title unavailable."; return }
        let current = history.first { $0.contentKey == item.id }
        guard current != nil || item.isSaved else { return }
        session.open(platform, at: url, resumePosition: (current?.progress ?? 0) >= 0.9 ? 0 : current?.position,
                     resumeShouldPlay: true)
    }

    private func saveIfNeeded(_ item: UniversalLibraryItem) -> WatchLaterItem? {
        if let existing = saved.first(where: { $0.canonicalKey == item.id }) { return existing }
        guard let url = item.url, let link = WatchLaterLinkValidator.validate(url, platforms: rules.platforms),
              link.platformID == item.platformID, link.canonicalKey == item.id else {
            issue = "This title does not have a reusable link."
            return nil
        }
        let record = WatchLaterItem(canonicalKey: item.id, platformID: item.platformID, url: link.url, title: item.title)
        record.thumbnailURLString = item.thumbnailURL?.absoluteString
        record.creatorName = item.creatorName
        record.mediaTypeRawValue = item.mediaType.rawValue
        record.totalDuration = item.duration
        context.insert(record)
        return record
    }

    private func persist() {
        do { try context.save() }
        catch { issue = "Changes could not be saved. Try again." }
    }
}

#if DEBUG
/// Preview-only sample titles so the Library's cards and shelves render; nothing here reaches the app's store.
@MainActor private func libraryPreviewContainer() -> ModelContainer {
    let container: ModelContainer
    do {
        container = try ModelContainer(
            for: PlatformSetting.self, Account.self, PlaybackHistoryItem.self, WatchLaterItem.self,
            SavedCollection.self, SavedCollectionMembership.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    } catch {
        fatalError("Preview store failed: \(error)")
    }
    for (index, platform) in [("youtube", "Preview sample one"), ("netflix", "Preview sample two"), ("spotify", "Preview sample three")].enumerated() {
        guard let url = URL(string: "https://example.com/preview/\(index)") else { continue }
        container.mainContext.insert(WatchLaterItem(canonicalKey: "preview-\(index)", platformID: platform.0, url: url, title: platform.1))
    }
    container.mainContext.insert(SavedCollection(name: "Preview collection", sortOrder: 0))
    return container
}

#Preview("Sapphire Library") {
    NavigationStack { SavedLibraryScreen() }
        .modelContainer(libraryPreviewContainer())
        .previewEnvironment()
}
#endif

#if os(iOS)
private struct LibraryMovie: Identifiable {
    let id = UUID()
    let url: URL
}

/// Only user-selected files reach this player. Never hand a page or provider stream to AVFoundation.
@MainActor
private final class LibraryMovieReader: ObservableObject {
    let player = AVPlayer()
    @Published var duration: Double = 0
    @Published var position: Double = 0
    @Published var preview: CGImage?
    @Published var failed = false
    @Published var forward = false
    @Published var backward = false
    private var scopedURL: URL?
    private var generator: AVAssetImageGenerator?
    private var observation: Any?
    private var status: NSKeyValueObservation?
    private var previewTask: Task<Void, Never>?
    private var target: Double?
    private var seekRevision = 0
    private var resume = false

    func open(_ url: URL) async {
        guard !Task.isCancelled else { return }
        guard url.isFileURL else { failed = true; return }
        if url.startAccessingSecurityScopedResource() { scopedURL = url }
        let asset = AVURLAsset(url: url)
        do {
            let playable = try await asset.load(.isPlayable)
            let protected = try await asset.load(.hasProtectedContent)
            let tracks = try await asset.loadTracks(withMediaType: .video)
            let length = try await asset.load(.duration)
            guard !Task.isCancelled else { return }
            guard playable, !protected, !tracks.isEmpty, length.seconds.isFinite,
                  length.seconds > 0 else { failed = true; return }
            let item = AVPlayerItem(asset: asset)
            let images = AVAssetImageGenerator(asset: asset)
            images.appliesPreferredTrackTransform = true
            images.maximumSize = CGSize(width: 360, height: 204)
            images.requestedTimeToleranceBefore = CMTime(seconds: 0.15, preferredTimescale: 600)
            images.requestedTimeToleranceAfter = images.requestedTimeToleranceBefore
            generator = images
            duration = length.seconds
            player.replaceCurrentItem(with: item)
            status = item.observe(\.status, options: [.initial, .new]) { [weak self] _, _ in
                Task { @MainActor [weak self] in
                    guard let self, let current = self.player.currentItem else { return }
                    self.failed = current.status == .failed
                    self.forward = current.canStepForward
                    self.backward = current.canStepBackward
                }
            }
            observation = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 5),
                                                         queue: .main) { [weak self] time in
                MainActor.assumeIsolated {
                    guard let self, self.target == nil, time.seconds.isFinite else { return }
                    self.position = max(0, min(self.duration, time.seconds))
                }
            }
            // The native play button starts playback explicitly, even after a slow file download.
        } catch {
            if !Task.isCancelled { failed = true }
        }
    }

    func scrub(_ seconds: Double) {
        guard let generator, duration > 0, seconds.isFinite else { return }
        if target == nil { resume = player.rate > 0 }
        seekRevision &+= 1
        player.pause()
        player.currentItem?.cancelPendingSeeks()
        let value = min(duration, max(0, seconds))
        target = value
        position = value
        previewTask?.cancel()
        generator.cancelAllCGImageGeneration()
        previewTask = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(65))
                let frame = try await generator.image(at: CMTime(seconds: value, preferredTimescale: 600))
                guard !Task.isCancelled, self?.target == value else { return }
                self?.preview = frame.image
            } catch {
                if !Task.isCancelled { self?.preview = nil }
            }
        }
    }

    func commit() {
        guard let target else { return }
        clearPreview()
        let revision = seekRevision
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600),
                    toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            Task { @MainActor [weak self] in
                guard let self, self.seekRevision == revision else { return }
                self.target = nil
                if finished && self.resume && target < self.duration { self.player.play() }
                self.resume = false
            }
        }
    }

    func step(_ direction: Int) {
        guard let item = player.currentItem, (direction == 1 ? item.canStepForward : item.canStepBackward) else { return }
        suspend()
        item.step(byCount: direction)
    }

    private func clearPreview() {
        previewTask?.cancel()
        previewTask = nil
        generator?.cancelAllCGImageGeneration()
        preview = nil
    }

    func suspend() {
        seekRevision &+= 1
        resume = false
        target = nil
        player.pause()
        player.currentItem?.cancelPendingSeeks()
        clearPreview()
    }

    func close() {
        suspend()
        if let observation { player.removeTimeObserver(observation) }
        observation = nil
        status = nil
        generator = nil
        player.replaceCurrentItem(with: nil)
        scopedURL?.stopAccessingSecurityScopedResource()
        scopedURL = nil
    }
}

private struct LibraryMovieScreen: View {
    let url: URL
    @StateObject private var reader = LibraryMovieReader()
    @Environment(PlayerSession.self) private var session
    @Environment(OfflineAudioLibrary.self) private var audio
    @Environment(FocusSessionStore.self) private var focus
    @Environment(AppLock.self) private var lock
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    @State private var inspecting = false
    @State private var editing = false

    private var blocked: Bool {
        session.platform != nil || audio.isPlaying || (focus.isActive && focus.blocksPlatforms) || lock.isLocked
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Close", systemImage: "xmark") { reader.suspend(); dismiss() }
                Spacer()
                Button(inspecting ? "Done" : "Inspect frames", systemImage: "film") {
                    if editing { reader.suspend(); editing = false }
                    inspecting.toggle()
                }.disabled(reader.duration == 0 || reader.failed)
            }
            .padding(.horizontal).frame(minHeight: 44)
            ZStack(alignment: .bottom) {
                if blocked || phase != .active {
                    Color.black
                } else if reader.failed {
                    ContentUnavailableView("Cannot play this video", systemImage: "film",
                        description: Text("Choose a compatible, unprotected movie in Files."))
                } else if reader.duration > 0 {
                    VideoPlayer(player: reader.player).allowsHitTesting(!editing)
                } else {
                    ProgressView("Opening movie").frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                if let image = reader.preview, editing {
                    Image(decorative: image, scale: 1)
                        .resizable().scaledToFit().frame(maxWidth: 180, maxHeight: 100)
                        .clipShape(RoundedRectangle(cornerRadius: 10)).padding(8)
                        .allowsHitTesting(false)
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
            if inspecting && reader.duration > 0 && !reader.failed {
                HStack {
                    if reader.backward { frameButton(-1) }
                    VStack(spacing: 0) {
                        Text(FullscreenInfo.clock(reader.position) + " / " + FullscreenInfo.clock(reader.duration))
                            .font(.caption.monospacedDigit())
                        Slider(value: Binding(get: { reader.position }, set: {
                            reader.scrub($0)
                            if !editing { reader.commit() }
                        }), in: 0...reader.duration, onEditingChanged: { active in
                            editing = active
                            if !active { reader.commit() }
                        })
                        .accessibilityLabel("Movie position")
                    }
                    if reader.forward { frameButton(1) }
                }.padding(.horizontal).padding(.vertical, 6).background(.ultraThinMaterial)
            }
        }
        .background(.black).preferredColorScheme(.dark).tint(.cyan)
        .interactiveDismissDisabled()
        .task { if !blocked { await reader.open(url) } }
        .onChange(of: blocked, initial: true) { _, value in
            if value { reader.suspend(); dismiss() }
        }
        .onChange(of: phase) { _, value in
            if value != .active { editing = false; reader.suspend() }
        }
        .onDisappear { reader.close() }
    }

    private func frameButton(_ direction: Int) -> some View {
        Button { reader.step(direction) } label: {
            Image(systemName: direction > 0 ? "forward.frame.fill" : "backward.frame.fill")
                .frame(width: 44, height: 44)
        }
        .disabled(editing)
        .accessibilityLabel(direction > 0 ? "Next frame" : "Previous frame")
    }
}
#endif
