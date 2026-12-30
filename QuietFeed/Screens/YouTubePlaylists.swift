import SwiftUI
import SwiftData

struct YouTubePlaylist: Codable, Identifiable {
    let id: UUID
    var name: String
    var items: [Item]

    struct Item: Codable, Identifiable {
        let id: String
        let title: String
        let channel: String
        let duration: String

        @MainActor init?(_ card: WebModel.QueueCard) {
            let raw = String(card.id.dropFirst("youtube:video:".count))
            guard card.id.hasPrefix("youtube:video:"), WebModel.QueueCard.validID(raw) else { return nil }
            id = raw
            title = String(card.title.prefix(180))
            channel = String(card.channel.prefix(80))
            duration = String(card.duration.prefix(12))
        }

        @MainActor var card: WebModel.QueueCard? {
            guard WebModel.QueueCard.validID(id), let url = URL(string: "https://m.youtube.com/watch?v=" + id) else { return nil }
            return WebModel.QueueCard(id: "youtube:video:" + id, title: title, url: url, channel: channel, duration: duration)
        }
    }

    @MainActor mutating func append(_ cards: [WebModel.QueueCard]) {
        var seen = Set(items.map { $0.id })
        for card in cards {
            if let item = Item(card), seen.insert(item.id).inserted { items.append(item) }
        }
    }
}

enum YouTubeRepeat: String, CaseIterable {
    case off = "Off", one = "One video", all = "All queued videos"

    @MainActor func next(in queue: [WebModel.QueueCard], current: WebModel.QueueCard) -> WebModel.QueueCard? {
        if self == .one { return current }
        if let next = queue.first(where: { $0.id != current.id }) { return next }
        return self == .all ? queue.first : nil
    }

    @MainActor func consuming(_ selected: WebModel.QueueCard, in queue: [WebModel.QueueCard],
                              completed: String? = nil) -> [WebModel.QueueCard] {
        var result = queue.filter { $0.id != selected.id }
        if let completed, let prior = result.first(where: { $0.id == completed }) {
            result.removeAll { $0.id == completed }
            if self == .all { result.append(prior) }
        }
        if self == .all { result.append(selected) }
        return result
    }
}

struct YouTubePlaylists: View {
    let owner: UUID
    let queue: [WebModel.QueueCard]
    let start: ([WebModel.QueueCard], Bool) -> Void
    @State private var repeatPlaylist = false
    @Environment(\.modelContext) private var context
    @Environment(PlayerSession.self) private var session
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(FocusSessionStore.self) private var focus
    @Query private var accounts: [Account]
    @State private var name = ""
    @State private var renaming: UUID?
    @State private var naming = false
    @State private var deleting: YouTubePlaylist?
    @State private var notice: String?
    @State private var pending: [WebModel.QueueCard] = []

    private var account: Account? {
        guard session.platform?.id == "youtube", session.activeDataStoreID == owner,
              !session.cleanupPlatformIDs.contains("youtube") else { return nil }
        return accounts.first { $0.id == owner && $0.platformID == "youtube" && $0.isActive }
    }

    private func change(_ edit: (inout [YouTubePlaylist]) -> Void) {
        guard let account else { return }
        let previous = account.youtubePlaylistsData
        do {
            var lists = try account.youtubePlaylists()
            notice = nil
            edit(&lists)
            if lists.isEmpty { account.youtubePlaylistsData = nil }
            else { account.youtubePlaylistsData = try JSONEncoder().encode(lists) }
            try context.save()
        } catch {
            account.youtubePlaylistsData = previous
            notice = "Couldn’t update playlists. Try again."
        }
    }

    private func saveName() {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean.count <= 60 else { return }
        change { lists in
            guard !lists.contains(where: { $0.id != renaming && $0.name.localizedCaseInsensitiveCompare(clean) == .orderedSame }) else {
                notice = "Choose a different playlist name."
                return
            }
            if let renaming {
                guard let index = lists.firstIndex(where: { $0.id == renaming }) else { return }
                lists[index].name = clean
            } else {
                var list = YouTubePlaylist(id: UUID(), name: clean, items: [])
                list.append(queue)
                guard !list.items.isEmpty else { notice = "Add a YouTube video to Up Next first."; return }
                lists.insert(list, at: 0)
            }
        }
    }

    private func play(_ cards: [WebModel.QueueCard]) {
        guard account != nil, !cards.isEmpty else { return }
        guard connectivity.isOnline else { notice = "Connect to play a playlist."; return }
        guard !(focus.isActive && focus.blocksPlatforms) else { notice = "Focus Mode is blocking playback."; return }
        start(cards, repeatPlaylist)
    }

    private func prepare(_ list: YouTubePlaylist, shuffle: Bool) {
        var cards = list.items.compactMap { $0.card }
        guard !cards.isEmpty else { notice = "This playlist has no playable videos."; return }
        if shuffle { cards.shuffle() }
        if queue.isEmpty { play(cards) } else { pending = cards }
    }

    var body: some View {
        List {
            Section {
                Button("Save queue as playlist", systemImage: "plus") {
                    name = ""
                    renaming = nil
                    naming = true
                }.disabled(queue.isEmpty)
                Toggle("Repeat playlist", isOn: $repeatPlaylist)
            } footer: {
                Text("Saved on this device for this account. Play and Shuffle start autoplay with a five-second countdown. Keep the watch page open. YouTube may start its own next video first.")
            }
            if let notice { Text(notice).foregroundStyle(.secondary) }
            if let account, let lists = try? account.youtubePlaylists() {
                if lists.isEmpty { Text("Add videos to Up Next, then save your queue here.") }
                ForEach(lists) { list in
                    Section {
                        HStack {
                            Button("Play", systemImage: "play.fill") { prepare(list, shuffle: false) }
                                .disabled(list.items.isEmpty)
                            Spacer()
                            Button("Shuffle", systemImage: "shuffle") { prepare(list, shuffle: true) }
                                .disabled(list.items.count < 2)
                            Spacer()
                            Menu {
                                Button("Add queued videos", systemImage: "text.badge.plus") {
                                    change { lists in
                                        guard let index = lists.firstIndex(where: { $0.id == list.id }) else { return }
                                        lists[index].append(queue)
                                    }
                                }.disabled(queue.isEmpty)
                                Button("Rename", systemImage: "pencil") {
                                    renaming = list.id
                                    name = list.name
                                    naming = true
                                }
                                Button("Delete playlist", systemImage: "trash", role: .destructive) { deleting = list }
                            } label: {
                                Image(systemName: "ellipsis.circle").frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                            }.accessibilityLabel("Options for " + list.name)
                        }.buttonStyle(.borderless)
                        ForEach(list.items) { item in
                            VStack(alignment: .leading) {
                                Text(item.title).lineLimit(2)
                                if !item.channel.isEmpty { Text(item.channel).font(.caption).foregroundStyle(.secondary) }
                            }
                        }
                        .onDelete { offsets in
                            change { lists in
                                guard let i = lists.firstIndex(where: { $0.id == list.id }),
                                      lists[i].items.map({ $0.id }) == list.items.map({ $0.id }) else { return }
                                lists[i].items.remove(atOffsets: offsets)
                            }
                        }
                        .onMove { offsets, destination in
                            change { lists in
                                guard let i = lists.firstIndex(where: { $0.id == list.id }),
                                      lists[i].items.map({ $0.id }) == list.items.map({ $0.id }) else { return }
                                lists[i].items.move(fromOffsets: offsets, toOffset: destination)
                            }
                        }
                    } header: { Text("\(list.name) · \(list.items.count)") }
                }
            } else { Text("Playlists are unavailable for this account.") }
        }
        .navigationTitle("My Playlists")
        #if os(iOS)
        .toolbar { ToolbarItem(placement: .primaryAction) { EditButton() } }
        #endif
        .alert("Playlist name", isPresented: $naming) {
            TextField("Name", text: $name)
            Button("Save") { saveName() }.disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || name.count > 60)
            Button("Cancel", role: .cancel) {}
        }
        .alert("Delete playlist?", isPresented: Binding(get: { deleting != nil },
               set: { if !$0 { deleting = nil } }), presenting: deleting) { list in
            Button("Delete", role: .destructive) { change { lists in lists.removeAll { $0.id == list.id } } }
            Button("Cancel", role: .cancel) {}
        } message: { list in Text("Remove “\(list.name)” from this account?") }
        .alert("Replace Up Next?", isPresented: Binding(get: { !pending.isEmpty },
               set: { if !$0 { pending = [] } }), presenting: pending) { cards in
            Button("Replace and play") { play(cards) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in Text("This replaces the current queue and starts autoplay.") }
    }
}
