import SwiftData
import SwiftUI

/// Local-only matching for Home. A query reaches a provider only after an explicit action.
enum LocalSearch {
    struct FilterMatch: Identifiable, Hashable {
        var id: String { "\(platformID).\(toggle.key)" }
        let platformID: String
        let platformName: String
        let toggle: RuleToggle
    }

    private static let platformAliases: [String: [String]] = [
        "youtube": ["yt"],
        "youtube_music": ["yt music", "ytmusic", "youtube music"]
    ]

    static func platforms(matching query: String, in platforms: [Platform]) -> [Platform] {
        ranked(query, values: platforms) { platform in
            [platform.name] + platformAliases[platform.id, default: []]
        }
    }

    static func filters(matching query: String, platforms: [Platform], toggles: (String) -> [RuleToggle]) -> [FilterMatch] {
        ranked(query, values: platforms.flatMap { platform in
            toggles(platform.id).map {
                FilterMatch(platformID: platform.id, platformName: platform.name, toggle: $0)
            }
        }) { [$0.toggle.title, $0.toggle.detail ?? "", $0.platformName] }
    }

    static func tracks(matching query: String, in tracks: [OfflineTrack]) -> [OfflineTrack] {
        ranked(query, values: tracks) { [$0.title] }
    }

    static func savedVideos(matching query: String,
                            items: [WatchLaterItem],
                            platforms: [Platform],
                            collections: [SavedCollection],
                            memberships: [SavedCollectionMembership]) -> [WatchLaterItem] {
        let platformNames = Dictionary(uniqueKeysWithValues: platforms.map { ($0.id, $0.name) })
        let collectionNames = Dictionary(uniqueKeysWithValues: collections.map { ($0.id, $0.name) })
        return ranked(query, values: items) { item in
            [item.title, platformNames[item.platformID] ?? ""] + memberships.lazy
                .filter { $0.itemKey == item.canonicalKey }
                .compactMap { collectionNames[$0.collectionID] }
        }
    }

    static func collections(matching query: String, in collections: [SavedCollection]) -> [SavedCollection] {
        ranked(query, values: collections) { [$0.name] }
    }

    static func youtubeSearchURL(for query: String) -> URL? {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return nil }
        var components = URLComponents(string: "https://m.youtube.com/results")
        components?.queryItems = [URLQueryItem(name: "search_query", value: query)]
        return components?.url
    }

    private static func ranked<Value>(_ query: String, values: [Value], candidates: (Value) -> [String]) -> [Value] {
        let query = normalized(query)
        guard !query.isEmpty else { return [] }
        return values.enumerated().compactMap { offset, value -> (Value, Int, Int)? in
            let score = candidates(value).map { matchScore(query, in: $0) }.min() ?? .max
            return score == .max ? nil : (value, score, offset)
        }
        .sorted { $0.1 == $1.1 ? $0.2 < $1.2 : $0.1 < $1.1 }
        .map(\.0)
    }

    private static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    private static func matchScore(_ query: String, in candidate: String) -> Int {
        let candidate = normalized(candidate)
        if candidate == query { return 0 }
        if candidate.hasPrefix(query) { return 1 }
        if candidate.contains(query) { return 2 }
        return .max
    }
}

struct SearchResults: View {
    let search: String
    let openPlatform: (Platform) -> Void
    let openVideo: (Platform, URL) -> Void
    let openCollection: (SavedCollection) -> Void

    @Environment(RuleStore.self) private var ruleStore
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Query(sort: \PlatformSetting.sortOrder) private var settings: [PlatformSetting]
    @Query private var savedItems: [WatchLaterItem]
    @Query(sort: \SavedCollection.sortOrder) private var savedCollections: [SavedCollection]
    @Query private var savedMemberships: [SavedCollectionMembership]
    @State private var selectedFilter: LocalSearch.FilterMatch?
    @State private var showOffline = false

    private var enabledPlatforms: [Platform] {
        settings.filter(\.isEnabled).compactMap { ruleStore.platform(id: $0.platformID) }
    }

    private var platformMatches: [Platform] {
        Array(LocalSearch.platforms(matching: search, in: enabledPlatforms).prefix(8))
    }

    private var savedMatches: [WatchLaterItem] {
        Array(LocalSearch.savedVideos(matching: search, items: savedItems,
                                      platforms: ruleStore.platforms,
                                      collections: savedCollections,
                                      memberships: savedMemberships).prefix(8))
    }

    private var collectionMatches: [SavedCollection] {
        Array(LocalSearch.collections(matching: search, in: savedCollections).prefix(8))
    }

    private var filterMatches: [LocalSearch.FilterMatch] {
        Array(LocalSearch.filters(matching: search, platforms: enabledPlatforms,
                                  toggles: ruleStore.toggles(for:)).prefix(8))
    }

    private var youtube: Platform? { enabledPlatforms.first { $0.id == "youtube" } }
    private var hasLocalResults: Bool {
        !platformMatches.isEmpty || !savedMatches.isEmpty || !collectionMatches.isEmpty || !filterMatches.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s16) {
            if !platformMatches.isEmpty {
                PlatformSearchSection(platforms: platformMatches, open: openPlatform)
            }
            if !savedMatches.isEmpty {
                SavedVideoSearchSection(items: savedMatches, platforms: ruleStore.platforms, open: openSavedVideo)
            }
            if !collectionMatches.isEmpty {
                CollectionSearchSection(collections: collectionMatches, memberships: savedMemberships, open: openCollection)
            }
            if !filterMatches.isEmpty {
                FilterSearchSection(matches: filterMatches, settings: settings) { selectedFilter = $0 }
            }
            if let youtube, let url = LocalSearch.youtubeSearchURL(for: search) {
                Button {
                    openVideo(youtube, url)
                } label: {
                    Label("Search YouTube for “\(search.trimmingCharacters(in: .whitespacesAndNewlines))”", systemImage: "magnifyingglass")
                        .frame(maxWidth: .infinity, minHeight: Layout.minTap, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.app(.secondary, .md))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Search YouTube for \(search.trimmingCharacters(in: .whitespacesAndNewlines))")
            }
            if !hasLocalResults {
                ContentUnavailableView(
                    "No Local Results",
                    systemImage: "magnifyingglass",
                    // Mention the YouTube action only when it is actually shown above.
                    description: youtube != nil && LocalSearch.youtubeSearchURL(for: search) != nil
                        ? Text("Try another search, or use the YouTube action above.")
                        : Text("Try another search.")
                )
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(item: $selectedFilter) { match in
            if let setting = settings.first(where: { $0.platformID == match.platformID }) {
                FilterSearchDetail(match: match, setting: setting)
            }
        }
        .alert("Connection Required", isPresented: $showOffline) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Saved titles and collections remain available offline. Connect to start playback.")
        }
    }

    private func openSavedVideo(_ item: WatchLaterItem) {
        guard connectivity.isOnline else { showOffline = true; return }
        guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
        openVideo(platform, url)
    }
}

private struct PlatformSearchSection: View {
    let platforms: [Platform]
    let open: (Platform) -> Void
    var body: some View {
        SearchResultSection(title: "Platforms", symbol: "square.grid.2x2") {
            ForEach(platforms) { platform in
                SearchResultButton(title: platform.name, context: "Open with current start preference", symbol: platform.symbol) {
                    open(platform)
                }
            }
        }
    }
}

private struct SavedVideoSearchSection: View {
    let items: [WatchLaterItem]
    let platforms: [Platform]
    let open: (WatchLaterItem) -> Void
    var body: some View {
        SearchResultSection(title: "Saved Videos", symbol: "bookmark.fill") {
            ForEach(items) { item in
                SearchResultButton(title: item.title,
                                   context: platforms.first(where: { $0.id == item.platformID })?.name ?? item.platformID,
                                   symbol: "play.rectangle") { open(item) }
            }
        }
    }
}

private struct CollectionSearchSection: View {
    let collections: [SavedCollection]
    let memberships: [SavedCollectionMembership]
    let open: (SavedCollection) -> Void
    var body: some View {
        SearchResultSection(title: "Collections", symbol: "rectangle.stack") {
            ForEach(collections) { collection in
                let count = memberships.count { $0.collectionID == collection.id }
                SearchResultButton(title: collection.name,
                                   context: "\(count) saved \(count == 1 ? "video" : "videos")",
                                   symbol: "rectangle.stack") { open(collection) }
            }
        }
    }
}

private struct FilterSearchSection: View {
    let matches: [LocalSearch.FilterMatch]
    let settings: [PlatformSetting]
    let open: (LocalSearch.FilterMatch) -> Void
    var body: some View {
        SearchResultSection(title: "Filters", symbol: "line.3.horizontal.decrease.circle") {
            ForEach(matches) { match in
                let isOn = settings.first(where: { $0.platformID == match.platformID })?.ruleToggles[match.toggle.key]
                    ?? match.toggle.defaultOn
                SearchResultButton(title: match.toggle.title,
                                   context: "\(match.platformName) · \(isOn ? "On" : "Off")",
                                   symbol: isOn ? "checkmark.circle.fill" : "circle") { open(match) }
                    .accessibilityValue(isOn ? "On" : "Off")
            }
        }
    }
}

private struct SearchResultSection<Content: View>: View {
    let title: LocalizedStringKey
    let symbol: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            Label(title, systemImage: symbol)
                .font(TypeRole.headline)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content }
                .padding(.horizontal, Space.s12)
                .background(Theme.color.surfaceRaised, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        }
    }
}

private struct SearchResultButton: View {
    let title: String
    let context: String
    let symbol: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s12) {
                Image(systemName: symbol)
                    .foregroundStyle(Theme.color.accent)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(TypeRole.body.weight(.semibold)).foregroundStyle(Theme.color.text)
                    Text(context).font(TypeRole.footnote).foregroundStyle(Theme.color.textMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.color.textMuted)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: Layout.minTap, alignment: .leading)
            .padding(.vertical, Space.s4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens this result")
    }
}

private struct FilterSearchDetail: View {
    let match: LocalSearch.FilterMatch
    let setting: PlatformSetting
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle(isOn: Binding(
                        get: { setting.ruleToggles[match.toggle.key] ?? match.toggle.defaultOn },
                        set: { setting.ruleToggles[match.toggle.key] = $0 }
                    )) {
                        VStack(alignment: .leading, spacing: Space.s4) {
                            Text(match.toggle.title)
                            Text(match.platformName).font(TypeRole.footnote).foregroundStyle(Theme.color.textMuted)
                        }
                    }
                } footer: {
                    if let detail = match.toggle.detail { Text(detail) }
                }
            }
            .navigationTitle("Filter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
