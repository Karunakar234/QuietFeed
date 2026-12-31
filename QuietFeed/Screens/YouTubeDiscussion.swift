import SwiftUI

struct YouTubeShareTarget {
    let videoID: String

    init?(_ page: URL?) {
        guard let page, page.scheme == "https", page.user == nil, page.password == nil,
              page.port == nil || page.port == 443, page.path == "/watch",
              ["youtube.com","www.youtube.com","m.youtube.com"].contains(page.host ?? ""),
              let items = URLComponents(url: page, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        let ids = items.filter { $0.name == "v" }
        guard ids.count == 1, let id = ids.first?.value, id.wholeMatch(of: #/[a-zA-Z0-9_-]{11}/#) != nil else { return nil }
        videoID = id
    }

    func url(at second: Int? = nil) -> URL? {
        var link = "https://www.youtube.com/watch?v=" + videoID
        if let second {
            guard (0...604800).contains(second) else { return nil }
            link += "&t=\(second)s"
        }
        return URL(string: link)
    }
}

struct YouTubeDiscussion: View {
    let model: WebModel
    let owner: UUID
    let page: URL
    let target: YouTubeShareTarget
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(PlayerSession.self) private var session
    @Environment(FocusSessionStore.self) private var focus
    @Environment(ConnectivityMonitor.self) private var connectivity
    @State private var commentsDisabled = false
    @State private var rows: [Comment] = []
    @State private var query = ""
    @State private var timedOnly = false
    @State private var notice: String?
    @State private var job: Action? = .read

    private enum Action: Equatable { case read, load, reveal, jump(Int) }
    private struct CommentAvailability: Decodable { let disabled: Bool }
    private struct Inspection: Decodable { let token: String }
    private struct Comment: Decodable {
        let author: String
        let path: String
        let text: String
        let times: [Int]
    }

    private var current: Bool {
        session.activeDataStoreID == owner && model.dataStoreID == owner && session.platform?.id == "youtube" &&
        !session.cleanupPlatformIDs.contains("youtube") && !session.isMinimized && model.activeTab == nil &&
        model.currentURL == page && !model.isVideoFullscreen && !model.isPictureInPictureActive
    }

    private var canInteract: Bool {
        current && phase == .active && connectivity.isOnline && !(focus.isActive && focus.blocksPlatforms)
    }

    var body: some View {
        let matches = rows.indices.filter { index in
            let row = rows[index]
            return (!timedOnly || !row.times.isEmpty) &&
                (query.isEmpty || row.author.localizedStandardContains(query) || row.text.localizedStandardContains(query))
        }
        NavigationStack {
            List {
                Section {
                    if !commentsDisabled && rows.isEmpty && (job == nil || job == .load) {
                        Button("Load comments", systemImage: "text.bubble") {
                            job = .load
                        }.disabled(!canInteract || job != nil)
                    }
                    Button("Show comments on YouTube", systemImage: "bubble.left.and.bubble.right") {
                        job = .reveal
                    }.disabled(commentsDisabled || !canInteract || job != nil)
                    if let url = target.url() {
                        ShareLink(item: url) { Label("Share video", systemImage: "square.and.arrow.up") }
                    }
                    Toggle("Only with timestamps", isOn: $timedOnly)
                } footer: {
                    Text("Search up to 50 loaded comments on this device. Use YouTube to like or reply.")
                }
                if commentsDisabled {
                    Text("Comments are unavailable on YouTube right now. Tap Refresh to check again.")
                        .foregroundStyle(.secondary)
                }
                if let notice { Text(notice).foregroundStyle(.secondary) }
                if job == .load { ProgressView("Loading comments…") }
                else if job != nil { ProgressView() }
                if !commentsDisabled && matches.isEmpty && job == nil && notice == nil {
                    Text(rows.isEmpty ? "Load comments to open the YouTube thread and search it here." : "No matching comments.")
                }
                ForEach(matches, id: \.self) { index in comment(rows[index]) }
            }
            .navigationTitle("Comments")
            // Pinned under the title: in landscape the floating field covered the loading and notice rows.
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "Find text or an author")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Refresh", systemImage: "arrow.clockwise") { job = .read }.disabled(job != nil)
                }
            }
        }
        .onChange(of: current) { _, valid in if !valid { dismiss() } }
        .task(id: job) { if let job { await perform(job) } }
        .task(id: job) {
            guard let action = job else { return }
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            guard !Task.isCancelled, job == action else { return }
            job = nil
            notice = "YouTube took too long to respond. Try refreshing."
        }
    }

    private func comment(_ row: Comment) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !row.author.isEmpty {
                if let url = YouTubeCreator(path: row.path, name: row.author).url() {
                    Button {
                        guard canInteract, job == nil else { return }
                        dismiss()
                        model.open(url)
                    } label: { Label(row.author, systemImage: "person.crop.circle") }
                        .buttonStyle(.borderless)
                        .accessibilityHint("Open this channel on YouTube")
                } else { Text(row.author).font(.headline) }
            }
            Text(verbatim: row.text).textSelection(.enabled)
            ForEach(row.times, id: \.self) { second in
                HStack {
                    Button {
                        job = .jump(second)
                    } label: { Label(NowPlayingFormat.time(Double(second)), systemImage: "play.circle") }
                        .buttonStyle(.borderless)
                        .disabled(!canInteract || job != nil)
                    Spacer()
                    if let url = target.url(at: second) {
                        ShareLink(item: url) {
                            Image(systemName: "square.and.arrow.up").frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Share video at " + NowPlayingFormat.time(Double(second)))
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func perform(_ action: Action) async {
        let generation = session.playbackSnapshot.generation
        func valid() -> Bool {
            !Task.isCancelled && current && job == action && session.playbackSnapshot.generation == generation
        }
        guard valid() else { return }
        notice = nil
        defer { if valid() { job = nil } }
        if case let .jump(second) = action {
            guard canInteract, let data = await model.playerAction(.inspect), data.utf8.count < 32768,
                  let inspection = try? JSONDecoder().decode(Inspection.self, from: Data(data.utf8)),
                  UUID(uuidString: inspection.token) != nil, valid(), canInteract else {
                if valid() { notice = "Close any YouTube pop-up and check that the video is ready." }
                return
            }
            let result = await model.playerAction(.seek, value: Double(second), token: inspection.token)
            guard valid() else { return }
            if result == "ok" { dismiss() }
            else { notice = "This time is outside the available video or the player changed." }
            return
        }
        guard action == .read || canInteract else { return }
        if action == .load || action == .reveal {
            // Open at most once. Retrying the tap can close a sheet still animating in.
            let opened = await model.youtubeDiscussion(page: page, reveal: true)
            guard valid(), canInteract else { return }
            guard opened == "ok" else {
                notice = "Couldn’t open comments. Close any YouTube pop-up or check whether comments are enabled."
                return
            }
            if action == .reveal { dismiss(); return }
        }
        var response = await model.youtubeDiscussion(page: page, reveal: false)
        guard valid() else { return }
        if action == .load {
            // The script returns JSON.stringify([]) while the thread is mounting.
            for delay in [200, 400, 800, 1200] {
                guard response == "[]" else { break }
                do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
                guard valid(), canInteract else { return }
                response = await model.youtubeDiscussion(page: page, reveal: false)
                guard valid(), canInteract else { return }
            }
            if response == "[]" {
                notice = "No comments loaded yet. Try Refresh or view the thread on YouTube."
                return
            }
        }
        if let response, response.utf8.count <= 128,
           let availability = try? JSONDecoder().decode(CommentAvailability.self, from: Data(response.utf8)),
           availability.disabled {
            rows = []
            commentsDisabled = true
            return
        }
        commentsDisabled = false
        if let response, response.utf8.count <= 400000,
                  let decoded = try? JSONDecoder().decode([Comment].self, from: Data(response.utf8)), decoded.count <= 50 {
            rows = decoded.filter { $0.times.count <= 8 && $0.times.allSatisfy { (0...604800).contains($0) } }
        } else {
            rows = []
            notice = "Couldn’t read comments on this page."
        }
    }
}
