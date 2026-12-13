import SwiftData
import SwiftUI

struct LegacySavedLibraryScreen: View {
    private enum LibrarySort: String, CaseIterable, Identifiable {
        case recent = "Recently Saved"
        case title = "Title"
        var id: Self { self }
    }

    @Environment(\.modelContext) private var context
    @Environment(RuleStore.self) private var ruleStore
    @Environment(PlayerSession.self) private var session
    @Environment(FocusSessionStore.self) private var focus
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Query(sort: \WatchLaterItem.savedAt, order: .reverse) private var items: [WatchLaterItem]
    @Query(sort: \SavedCollection.sortOrder) private var collections: [SavedCollection]
    @Query private var memberships: [SavedCollectionMembership]
    @Query(sort: \PlaybackHistoryItem.updatedAt, order: .reverse) private var playbackHistory: [PlaybackHistoryItem]
    @Query private var accounts: [Account]
    @State private var selectedPlatformID = "all"
    @AppStorage("savedLibrarySort") private var sortValue = LibrarySort.recent.rawValue
    @State private var newCollectionName = ""
    @State private var showNewCollection = false
    @State private var showOfflineMessage = false
    @State private var showFocusMessage = false
    @State private var collectionToDelete: SavedCollection?
    @State private var removedItem: SavedItemRemovalSnapshot?
    @State private var failedRemoval: WatchLaterItem?
    @State private var showSaveHelp = false
    @State private var itemToRename: WatchLaterItem?
    @State private var renamedItemTitle = ""
    @State private var searchText = ""

    private var sort: LibrarySort {
        get { LibrarySort(rawValue: sortValue) ?? .recent }
        nonmutating set { sortValue = newValue.rawValue }
    }

    private var displayedItems: [WatchLaterItem] {
        let platformFiltered = selectedPlatformID == "all" ? items : items.filter { $0.platformID == selectedPlatformID }
        let filtered = searchText.isEmpty ? platformFiltered : platformFiltered.filter { item in
            item.title.localizedStandardContains(searchText)
                || (ruleStore.platform(id: item.platformID)?.name ?? item.platformID).localizedStandardContains(searchText)
                || collections.contains { collection in
                    collection.name.localizedStandardContains(searchText)
                        && SavedLibraryLogic.contains(itemKey: item.canonicalKey, in: collection.id, memberships: memberships)
                }
        }
        switch sort {
        case .recent: return filtered.sorted { $0.savedAt > $1.savedAt }
        case .title: return filtered.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        }
    }

    private var platformIDs: [String] {
        Array(Set(items.map(\.platformID))).sorted {
            (ruleStore.platform(id: $0)?.name ?? $0) < (ruleStore.platform(id: $1)?.name ?? $1)
        }
    }

    var body: some View {
        List {
            if !playbackHistory.isEmpty {
                Section("Continue Watching") {
                    ForEach(playbackHistory) { item in
                        HStack {
                            Button {
                                openHistory(item)
                            } label: {
                                VStack(alignment: .leading) {
                                    Text(item.title)
                                    Text(Duration.seconds(item.position).formatted(.time(pattern: .minuteSecond)))
                                        .font(.footnote).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Button("Remove from history", systemImage: "trash", role: .destructive) {
                                context.delete(item)
                                try? context.save()
                            }
                            .labelStyle(.iconOnly)
                            .frame(width: 44, height: 44)
                        }
                    }
                }
            }

            Section("Collections") {
                if collections.isEmpty {
                    ContentUnavailableView("No Collections", systemImage: "rectangle.stack.badge.plus",
                                           description: Text("Create a collection, then add any saved video to it."))
                } else {
                    ForEach(collections) { collection in
                        HStack {
                            NavigationLink {
                                SavedCollectionScreen(collection: collection)
                            } label: {
                                Label {
                                    Text(collection.name)
                                } icon: {
                                    Image(systemName: "rectangle.stack")
                                }
                                .badge(memberships.count { $0.collectionID == collection.id })
                            }
                            Menu {
                                Button("Delete Collection", systemImage: "trash", role: .destructive) {
                                    collectionToDelete = collection
                                }
                            } label: {
                                Label("Collection actions", systemImage: "ellipsis.circle")
                                    .labelStyle(.iconOnly)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                        }
                        .swipeActions {
                            Button("Delete", role: .destructive) { collectionToDelete = collection }
                        }
                        .accessibilityAction(named: "Delete Collection") { collectionToDelete = collection }
                    }
                    .onMove(perform: moveCollections)
                }
                Button("New Collection", systemImage: "plus") { showNewCollection = true }
            }

            Section {
                Picker("Platform", selection: $selectedPlatformID) {
                    Text("All Platforms").tag("all")
                    ForEach(platformIDs, id: \.self) { id in
                        Text(ruleStore.platform(id: id)?.name ?? id).tag(id)
                    }
                }
                Picker("Sort", selection: Binding(get: { sort }, set: { sort = $0 })) {
                    ForEach(LibrarySort.allCases) { option in Text(option.rawValue).tag(option) }
                }
            } header: {
                Text("Library View")
            }

            Section("Watch Later") {
                if displayedItems.isEmpty {
                    ContentUnavailableView {
                        Label("No Saved Videos", systemImage: "bookmark")
                    } description: {
                        Text("Save a supported video from the player menu. Its title and collections stay available offline.")
                    } actions: {
                        Button("How to Save a Video") { showSaveHelp = true }
                    }
                } else {
                    ForEach(displayedItems) { item in
                        SavedVideoRow(
                            item: item,
                            platformName: ruleStore.platform(id: item.platformID)?.name ?? item.platformID,
                            platformSymbol: ruleStore.platform(id: item.platformID)?.symbol ?? "bookmark",
                            collections: collections,
                            memberships: memberships,
                            open: { open(item) },
                            toggleCollection: { toggle(item, in: $0) },
                            rename: {
                                renamedItemTitle = item.title
                                itemToRename = item
                            },
                            remove: { remove(item) }
                        )
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background { ObsidianGlassBackground() }
        .listRowBackground(ObsidianGlass.panel.opacity(0.82))
        .navigationTitle("Saved Library")
        .searchable(text: $searchText, prompt: "Titles, platforms, and collections")
        .toolbar { ToolbarItem(placement: .topBarTrailing) { EditButton() } }
        .safeAreaInset(edge: .bottom) {
            if removedItem != nil {
                Banner(kind: .success, text: "Removed from Saved Library", actionTitle: "Undo", action: undoRemoval)
            } else if let failedRemoval {
                Banner(kind: .error, text: "Couldn’t remove this video", actionTitle: "Retry") {
                    remove(failedRemoval)
                }
            }
        }
        .alert("New Collection", isPresented: $showNewCollection) {
            TextField("Collection name", text: $newCollectionName)
            Button("Create") { createCollection() }
                .disabled(newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) { newCollectionName = "" }
        }
        .alert("Connection Required", isPresented: $showOfflineMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Your saved titles and collections are available offline. Connect to the internet to start playback.")
        }
        .alert("Focus session active", isPresented: $showFocusMessage) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Platform opening is blocked inside QuietFeed until the focus session ends.")
        }
        .alert("Save a Video", isPresented: $showSaveHelp) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Open a supported video, choose Page Actions, then choose Save to QuietFeed.")
        }
        .alert("Rename Saved Video", isPresented: Binding(
            get: { itemToRename != nil },
            set: { if !$0 { itemToRename = nil } }
        )) {
            TextField("Video title", text: $renamedItemTitle)
            Button("Save") { renameSelectedItem() }
                .disabled(renamedItemTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) { itemToRename = nil }
        } message: {
            Text("This title is stored only in QuietFeed.")
        }
        .confirmationDialog(
            "Delete collection?",
            isPresented: Binding(get: { collectionToDelete != nil },
                                 set: { if !$0 { collectionToDelete = nil } }),
            titleVisibility: .visible
        ) {
            if let collectionToDelete {
                Button("Delete \(collectionToDelete.name)", role: .destructive) {
                    deleteCollection(collectionToDelete)
                }
            }
            Button("Cancel", role: .cancel) { collectionToDelete = nil }
        } message: {
            Text("The collection is deleted, but its videos stay in your Saved Library and in any other collections.")
        }
    }

    private func createCollection() {
        let name = newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        context.insert(SavedCollection(name: name, sortOrder: (collections.map(\.sortOrder).max() ?? -1) + 1))
        try? context.save()
        newCollectionName = ""
    }

    private func renameSelectedItem() {
        guard let itemToRename else { return }
        itemToRename.rename(to: renamedItemTitle)
        do {
            try context.save()
            self.itemToRename = nil
        } catch {
            context.rollback()
        }
    }

    private func moveCollections(from source: IndexSet, to destination: Int) {
        var ordered = collections
        ordered.move(fromOffsets: source, toOffset: destination)
        for (index, collection) in ordered.enumerated() { collection.sortOrder = index }
        try? context.save()
    }

    private func deleteCollection(_ collection: SavedCollection) {
        for membership in SavedLibraryLogic.membershipsToDelete(withCollectionID: collection.id, memberships: memberships) {
            context.delete(membership)
        }
        context.delete(collection)
        try? context.save()
        collectionToDelete = nil
    }

    private func toggle(_ item: WatchLaterItem, in collection: SavedCollection) {
        if let existing = memberships.first(where: { $0.collectionID == collection.id && $0.itemKey == item.canonicalKey }) {
            context.delete(existing)
        } else {
            context.insert(SavedCollectionMembership(collectionID: collection.id, itemKey: item.canonicalKey))
        }
        try? context.save()
    }

    private func remove(_ item: WatchLaterItem) {
        guard let snapshot = SavedItemRemovalSnapshot(item: item, memberships: memberships) else { return }
        let relatedMemberships = SavedLibraryLogic.membershipsToDelete(
            withItemKey: item.canonicalKey,
            memberships: memberships
        )
        for membership in relatedMemberships {
            context.delete(membership)
        }
        context.delete(item)
        do {
            try context.save()
            removedItem = snapshot
            failedRemoval = nil
        } catch {
            context.rollback()
            failedRemoval = item
        }
    }

    private func undoRemoval() {
        guard let removedItem else { return }
        context.insert(removedItem.restoredItem())
        for membership in removedItem.restoredMemberships() { context.insert(membership) }
        do {
            try context.save()
            self.removedItem = nil
        } catch {
            context.rollback()
        }
    }

    private func open(_ item: WatchLaterItem) {
        guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
        open(platform: platform, url: url)
    }

    private func open(platform: Platform, url: URL?) {
        guard connectivity.isOnline else { showOfflineMessage = true; return }
        guard !(focus.isActive && focus.blocksPlatforms) else { showFocusMessage = true; return }
        session.open(platform, at: url)
    }

    private func openHistory(_ item: PlaybackHistoryItem) {
        guard connectivity.isOnline else { showOfflineMessage = true; return }
        guard !(focus.isActive && focus.blocksPlatforms) else { showFocusMessage = true; return }
        guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
        if let accountID = item.accountID,
           let account = accounts.first(where: { $0.id == accountID && $0.platformID == item.platformID }) {
            AccountSelection.select(account, in: accounts)
        }
        session.open(platform, at: url, resumePosition: item.position, resumeShouldPlay: item.wasPlaying)
    }
}

private struct SavedVideoRow: View {
    let item: WatchLaterItem
    let platformName: String
    let platformSymbol: String
    let collections: [SavedCollection]
    let memberships: [SavedCollectionMembership]
    let open: () -> Void
    let toggleCollection: (SavedCollection) -> Void
    let rename: () -> Void
    let remove: () -> Void
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var thumbnailURL: URL? {
        guard item.platformID == "youtube",
              let videoID = item.canonicalKey.split(separator: ":").last,
              !videoID.isEmpty else { return nil }
        return URL(string: "https://i.ytimg.com/vi/\(videoID)/mqdefault.jpg")
    }

    var body: some View {
        let rowLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        rowLayout {
            Group {
                if let thumbnailURL {
                    AsyncImage(url: thumbnailURL) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        platformPlaceholder
                    }
                } else {
                    platformPlaceholder
                }
            }
            .frame(width: dynamicTypeSize.isAccessibilitySize ? 120 : 72,
                   height: dynamicTypeSize.isAccessibilitySize ? 68 : 42)
            .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
            .accessibilityHidden(true)

            Button(action: open) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(TypeRole.body.weight(.medium))
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    Text(platformName).font(.footnote).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            Menu {
                if !collections.isEmpty {
                    Section("Collections") {
                        ForEach(collections) { collection in
                            let included = SavedLibraryLogic.contains(itemKey: item.canonicalKey,
                                                                      in: collection.id,
                                                                      memberships: memberships)
                            Button {
                                toggleCollection(collection)
                            } label: {
                                Label(collection.name, systemImage: included ? "checkmark.circle.fill" : "circle")
                            }
                        }
                    }
                }
                Button("Rename", systemImage: "pencil", action: rename)
                Button("Remove from Library", systemImage: "trash", role: .destructive, action: remove)
            } label: {
                Label("Video actions", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
        }
        .contextMenu {
            collectionActions
            Button("Rename", systemImage: "pencil", action: rename)
            Button("Remove from Library", systemImage: "trash", role: .destructive, action: remove)
        }
        .accessibilityAction(named: "Rename") { rename() }
        .accessibilityAction(named: "Remove from Library") { remove() }
    }

    private var platformPlaceholder: some View {
        ZStack {
            Theme.color.surface
            Image(systemName: platformSymbol)
                .foregroundStyle(Theme.color.accent)
        }
    }

    @ViewBuilder
    private var collectionActions: some View {
        if !collections.isEmpty {
            Section("Collections") {
                ForEach(collections) { collection in
                    let included = SavedLibraryLogic.contains(itemKey: item.canonicalKey,
                                                               in: collection.id,
                                                               memberships: memberships)
                    Button {
                        toggleCollection(collection)
                    } label: {
                        Label(collection.name, systemImage: included ? "checkmark.circle.fill" : "circle")
                    }
                }
            }
        }
    }
}

struct SavedCollectionScreen: View {
    let collection: SavedCollection
    @Environment(\.modelContext) private var context
    @Environment(RuleStore.self) private var ruleStore
    @Environment(PlayerSession.self) private var session
    @Environment(FocusSessionStore.self) private var focus
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Query private var accounts: [Account]
    @Query private var history: [PlaybackHistoryItem]
    @AppStorage("homePinnedCollection") private var pinnedID = ""
    @State private var oldestFirst = false
    @Query private var items: [WatchLaterItem]
    @Query private var memberships: [SavedCollectionMembership]
    @State private var renamedValue = ""
    @State private var showRename = false
    @State private var showOffline = false
    @State private var showFocusBlocked = false

    private var collectionItems: [WatchLaterItem] {
        let keys = Set(memberships.filter { $0.collectionID == collection.id }.map(\.itemKey))
        return items.filter { keys.contains($0.canonicalKey) }.sorted { oldestFirst ? $0.savedAt < $1.savedAt : $0.savedAt > $1.savedAt }
    }

    var body: some View {
        let collectionItems = self.collectionItems
        List {
            if collectionItems.isEmpty {
                ContentUnavailableView("Empty Collection", systemImage: "rectangle.stack",
                                       description: Text("Add saved videos from the Saved Library."))
            } else {
                ForEach(collectionItems) { item in
                    Button {
                        guard connectivity.isOnline else { showOffline = true; return }
                        guard !(focus.isActive && focus.blocksPlatforms) else { showFocusBlocked = true; return }
                        guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
                        let latest = history.first { $0.canonicalKey == item.canonicalKey }
                        if let id = latest?.accountID,
                           let account = accounts.first(where: { $0.id == id && $0.platformID == item.platformID }) {
                            AccountSelection.select(account, in: accounts)
                        }
                        let progress = latest?.progress ?? item.progress ?? 0
                        let position = latest?.position ?? item.playbackPosition
                        session.open(platform, at: url, resumePosition: progress >= 0.9 ? 0 : position, resumeShouldPlay: true)
                    } label: {
                        Label(item.title, systemImage: ruleStore.platform(id: item.platformID)?.symbol ?? "bookmark")
                    }
                    .swipeActions {
                        Button("Remove", role: .destructive) { removeMembership(for: item) }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background { ObsidianGlassBackground() }
        .navigationTitle(collection.name)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu("Collection Options", systemImage: "ellipsis.circle") {
                    Picker("Order", selection: $oldestFirst) {
                        Text("Newest saved first").tag(false)
                        Text("Oldest saved first").tag(true)
                    }
                    if pinnedID == collection.id.uuidString {
                        Button("Unpin from Home", systemImage: "pin.slash") { pinnedID = "" }
                    } else {
                        Button("Pin First on Home", systemImage: "pin") { pinnedID = collection.id.uuidString }
                    }
                }
                Button("Rename", systemImage: "pencil") {
                    renamedValue = collection.name
                    showRename = true
                }
            }
        }
        .alert("Rename Collection", isPresented: $showRename) {
            TextField("Collection name", text: $renamedValue)
            Button("Save") {
                let name = renamedValue.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { collection.name = name; try? context.save() }
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Connection Required", isPresented: $showOffline) { Button("OK", role: .cancel) {} } message: {
            Text("Connect to the internet to start playback.")
        }
        .alert("Focus session active", isPresented: $showFocusBlocked) { Button("OK", role: .cancel) {} } message: {
            Text("Platform opening is blocked inside QuietFeed until the focus session ends.")
        }
    }

    private func removeMembership(for item: WatchLaterItem) {
        if let membership = memberships.first(where: { $0.collectionID == collection.id && $0.itemKey == item.canonicalKey }) {
            context.delete(membership)
            try? context.save()
        }
    }
}
