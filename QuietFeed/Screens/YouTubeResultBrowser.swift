import Foundation
import SwiftUI

struct YouTubeResult: Decodable, Identifiable {
    enum Kind: String, Decodable, CaseIterable {
        case video, live, short, playlist, channel
        var label: String { self == .short ? "Shorts" : rawValue.capitalized }
    }
    let kind: Kind
    let key: String
    let title: String
    let creator: String
    let seconds: Int?
    let days: Int?
    var id: String { kind.rawValue + ":" + key }

    @MainActor var url: URL? {
        switch kind {
        case .channel: return YouTubeCreator(path: key, name: title).url()
        case .playlist:
            guard key.wholeMatch(of: #/[a-zA-Z0-9_-]{2,128}/#) != nil else { return nil }
            return URL(string: "https://m.youtube.com/playlist?list=" + key)
        case .video, .live, .short:
            guard WebModel.QueueCard.validID(key) else { return nil }
            let path = kind == .short ? "shorts/" : "watch?v="
            return URL(string: "https://m.youtube.com/" + path + key)
        }
    }

    @MainActor var details: String {
        var fields = [kind.label, creator]
        if let seconds { fields.append(NowPlayingFormat.time(Double(seconds))) }
        if let days {
            fields.append(days == 0 ? "Under a day ago" : days == 1 ? "1 day ago" : "About \(days) days ago")
        }
        return fields.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

struct YouTubeResultFilters: Equatable {
    enum Length: String, CaseIterable {
        case any = "Any length", short = "Under 4 min", medium = "4–20 min", long = "Over 20 min"
    }
    enum Age: String, CaseIterable {
        case any = "Any time", day = "Past 24 hours", week = "Past week", month = "Past 30 days", year = "Past year"
        var limit: Int? {
            switch self {
            case .any: nil
            case .day: 1
            case .week: 7
            case .month: 30
            case .year: 365
            }
        }
    }
    var kind: YouTubeResult.Kind?
    var length = Length.any
    var age = Age.any
    var allowsTiming: Bool { kind == nil || kind == .video || kind == .short }

    func matches(_ row: YouTubeResult) -> Bool {
        if let kind, kind != row.kind { return false }
        guard allowsTiming else { return true }
        if let limit = age.limit {
            guard let days = row.days, (0..<limit).contains(days) else { return false }
        }
        guard length != .any else { return true }
        guard let seconds = row.seconds, seconds > 0 else { return false }
        switch length {
        case .any: return true
        case .short: return seconds < 240
        case .medium: return (240...1200).contains(seconds)
        case .long: return seconds > 1200
        }
    }
}

struct YouTubeResultBrowser: View {
    let model: WebModel
    let platform: Platform
    let owner: UUID
    let page: URL
    let includeShorts: Bool
    @Binding var queue: [WebModel.QueueCard]
    @Environment(\.dismiss) private var dismiss
    @Environment(PlayerSession.self) private var session
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(FocusSessionStore.self) private var focus
    @State private var filters = YouTubeResultFilters()
    @State private var refinement = ""
    @State private var rows: [YouTubeResult] = []
    @State private var request: UUID?
    @State private var notice: String?

    private var current: Bool {
        session.platform?.id == "youtube" && model.dataStoreID == owner && session.activeDataStoreID == owner &&
        !session.cleanupPlatformIDs.contains("youtube") && model.currentURL == page &&
        model.activeTab == nil && !session.isMinimized
    }

    var body: some View {
        let terms = refinement.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let matches = rows.filter { row in
            filters.matches(row) && terms.allSatisfy {
                row.title.localizedStandardContains($0) || row.creator.localizedStandardContains($0)
            }
        }
        NavigationStack {
            List {
                Section {
                    Picker("Type", selection: $filters.kind) {
                        Text("All types").tag(nil as YouTubeResult.Kind?)
                        ForEach(YouTubeResult.Kind.allCases.filter { includeShorts || $0 != .short }, id: \.self) {
                            Text($0.label).tag(Optional($0))
                        }
                    }
                    if filters.allowsTiming {
                        Picker("Duration", selection: $filters.length) {
                            ForEach(YouTubeResultFilters.Length.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        Picker("Upload date", selection: $filters.age) {
                            ForEach(YouTubeResultFilters.Age.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                    }
                    if filters != YouTubeResultFilters() || !terms.isEmpty {
                        Button("Reset filters") {
                            filters = YouTubeResultFilters()
                            refinement = ""
                        }
                    }
                } footer: {
                    Text("Filters use up to 100 loaded results. Dates are approximate. A duration or date filter skips results missing that detail.")
                }
                if let notice { Text(notice).foregroundStyle(.secondary) }
                if request != nil {
                    ProgressView("Reading results…")
                } else if rows.isEmpty {
                    Text("Wait for YouTube to load results, then refresh.")
                } else if matches.isEmpty {
                    Text("No matches in the loaded results. Reset filters or scroll farther on YouTube.")
                } else {
                    Section("\(matches.count) of \(rows.count) results") {
                        ForEach(matches) { row in resultRow(row) }
                    }
                }
            }
            .navigationTitle("Filter Results")
            .searchable(text: $refinement, prompt: "Find a title or creator here")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Refresh", systemImage: "arrow.clockwise") { request = UUID() }
                }
            }
        }
        .onChange(of: filters.kind) { _, _ in
            if !filters.allowsTiming { filters.length = .any; filters.age = .any }
        }
        .onChange(of: current) { _, valid in if !valid { dismiss() } }
        .onAppear { request = UUID() }
        .task(id: request) {
            guard let id = request, current else { return }
            let generation = session.playbackSnapshot.generation
            notice = nil
            let results = await model.youtubeSearchResults(page: page, includeShorts: includeShorts)
            guard !Task.isCancelled, request == id, current, session.playbackSnapshot.generation == generation else { return }
            rows = results
            request = nil
        }
        .task(id: request) {
            guard let id = request else { return }
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            guard request == id else { return }
            request = nil
            notice = "YouTube took too long to respond. Try refreshing."
        }
    }

    private func resultRow(_ row: YouTubeResult) -> some View {
        HStack {
            Button {
                guard current, let url = row.url else { return }
                guard connectivity.isOnline else { notice = "Connect to open a result."; return }
                guard !(focus.isActive && focus.blocksPlatforms) else { notice = "Focus Mode is blocking playback."; return }
                dismiss()
                model.open(url)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(row.title).font(.headline).lineLimit(3)
                    Text(row.details).font(.caption).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
            if row.kind == .video, let url = row.url,
               let link = WatchLaterLinkValidator.validate(url, platforms: [platform]), link.hasStableContentID {
                let added = queue.contains { $0.id == link.canonicalKey }
                Button {
                    guard current, !queue.contains(where: { $0.id == link.canonicalKey }) else { return }
                    queue.append(WebModel.QueueCard(id: link.canonicalKey, title: row.title, url: link.url,
                        channel: row.creator, duration: row.seconds.map { NowPlayingFormat.time(Double($0)) } ?? ""))
                } label: {
                    Image(systemName: added ? "checkmark.circle.fill" : "plus.circle").font(.title2)
                        .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                }
                .buttonStyle(.borderless)
                .disabled(added)
                .accessibilityLabel(added ? "\(row.title), queued" : "Add \(row.title) to Up Next")
            }
        }
    }
}
