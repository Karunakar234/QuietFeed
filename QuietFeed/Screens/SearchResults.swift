import ImageIO
import UIKit
import SwiftData
import SwiftUI

/// Local-only matching for Home. A query reaches a provider only after an explicit action.
enum LocalSearch {
    enum Scope: String, CaseIterable {
        case all = "All"
        case videos = "Videos"
        case music = "Music"
        case saved = "Saved"
        case history = "History"

        // Older records often lack type metadata. Use the service only for those records.
        @MainActor func includes(_ type: MediaType, platformID: String) -> Bool {
            switch self {
            case .videos:
                return type == .video || type == .liveStream ||
                    (type == .unknown && platformID != "youtube_music" && WebModel.videoPlatformIDs.contains(platformID))
            case .music:
                return type == .audio || (type == .unknown &&
                    ["youtube_music", "spotify", "amazon_music", "pandora"].contains(platformID))
            case .all, .saved, .history:
                return true
            }
        }
    }

    struct FilterMatch: Identifiable, Hashable {
        var id: String { "\(platformID).\(toggle.key)" }
        let platformID: String
        let platformName: String
        let toggle: RuleToggle
    }

    private static let platformAliases: [String: [String]] = [
        "youtube": ["yt"],
        "youtube_music": ["yt music", "ytmusic", "youtube music"],
        "amazon_prime": ["prime video", "amazon video", "prime"],
        "amazon_music": ["amazon music"],
        "hbo_max": ["hbo", "max", "hbomax"],
        "disney_plus": ["disney plus", "disney+"],
        "paramount_plus": ["paramount plus", "paramount+"],
        "apple_tv": ["apple tv", "apple tv+"],
        "x": ["twitter"],
        "etv_win": ["etvwin", "etv win"],
        "sun_nxt": ["sunnxt", "sun nxt"],
        "zee5": ["zee 5"]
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
        var namesByItem: [String: [String]] = [:]
        for membership in memberships {
            if let name = collectionNames[membership.collectionID] {
                namesByItem[membership.itemKey, default: []].append(name)
            }
        }
        return ranked(query, values: items) { item in
            let fields = [item.title, item.creatorName ?? "", platformNames[item.platformID] ?? ""]
            return fields + item.tags + (namesByItem[item.canonicalKey] ?? [])
        }
    }

    static func collections(matching query: String, in collections: [SavedCollection]) -> [SavedCollection] {
        ranked(query, values: collections) { [$0.name] }
    }

    static func playback(matching query: String, in items: [PlaybackHistoryItem], platforms: [Platform]) -> [PlaybackHistoryItem] {
        let names = Dictionary(uniqueKeysWithValues: platforms.map { ($0.id, $0.name) })
        // Keep the highest-ranked visible history entry for each content key.
        // The caller supplies account-filtered history; never fetch other accounts here.
        let matches = ranked(query, values: items) { [$0.title, $0.creatorName ?? "", names[$0.platformID] ?? ""] }
        var seen = Set<String>()
        return matches.filter { seen.insert($0.contentKey).inserted }
    }

    static func searchDestinations(for query: String, in enabled: [Platform], experimental: Bool = false) -> [Platform] {
        enabled.filter { PlatformSearchRoute.url(for: $0.id, query: query, includeCandidates: experimental) != nil }
    }

    struct YouTubeMatch: Identifiable {
        let id: String
        let title: String
        let creator: String?
        let url: URL
        let saved: Bool
        let resume: Double?
        let terms: [String]
    }

    /// Device-wide saved videos and the current account's playback history share one result per video.
    /// The input arrays are newest first. Never index URLs, identifiers or another account's metadata.
    static func youtubeVideos(matching query: String, saved: [WatchLaterItem], history: [PlaybackHistoryItem],
                              accountID: UUID, platform: Platform) -> [YouTubeMatch] {
        guard platform.id == "youtube" else { return [] }
        let videos = saved.filter { $0.platformID == platform.id && $0.availability != .removed && $0.availability != .unavailable }
        let savedByKey = Dictionary(videos.map { ($0.canonicalKey, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<String>()
        var results: [YouTubeMatch] = []
        func append(_ key: String, _ item: WatchLaterItem?, _ played: PlaybackHistoryItem?) {
            guard !seen.contains(key), let url = item?.url ?? played?.url,
                  let link = WatchLaterLinkValidator.validate(url, platforms: [platform]),
                  link.hasStableContentID, link.canonicalKey == key else { return }
            let title = item?.title ?? played?.title ?? ""
            let creator = item?.creatorName ?? played?.creatorName
            let terms = [title, creator ?? "", played?.title ?? "", played?.creatorName ?? ""] + (item?.tags ?? [])
            var resume: Double?
            if let played, played.position.isFinite, played.position > 0,
               played.mediaType != .liveStream, (played.progress ?? 0) < 0.9 {
                resume = played.position
            }
            seen.insert(key)
            results.append(YouTubeMatch(id: key, title: title, creator: creator, url: link.url,
                                        saved: item != nil, resume: resume, terms: terms))
        }
        for row in history where row.platformID == platform.id && row.accountID == accountID {
            guard row.canonicalKey == PlaybackHistoryItem.storageKey(content: row.contentKey, account: accountID) else { continue }
            append(row.contentKey, savedByKey[row.contentKey], row)
        }
        for item in videos { append(item.canonicalKey, item, nil) }
        if normalized(query).isEmpty {
            let unfinished = results.filter { $0.resume != nil }
            let savedOnly = results.filter { $0.saved && $0.resume == nil }
            return Array((unfinished + savedOnly).prefix(12))
        }
        return ranked(query, values: results) { $0.terms }
    }

    struct QueuePick: Identifiable {
        let video: WebModel.QueueCard
        let reason: String
        var id: String { video.id }
    }

    /// Rank only rendered page cards. Keep page order on ties and avoid suggesting a restart.
    @MainActor static func queuePicks(cards: [WebModel.QueueCard], queue: [WebModel.QueueCard],
                                      library: [YouTubeMatch], pinned: Set<String> = []) -> [QueuePick] {
        let ignored: Set<String> = ["the", "and", "for", "with", "from", "this", "that", "youtube",
                                    "video", "official", "full", "live", "music", "feat", "new"]
        func words(_ title: String) -> Set<String> {
            Set(normalized(title).split { !$0.isLetter && !$0.isNumber }.map(String.init)
                .filter { $0.count >= 3 && $0.contains(where: { $0.isLetter }) && !ignored.contains($0) })
        }
        let known = Set(queue.map { $0.id } + library.map { $0.id })
        let seeds = queue.prefix(12).map { (normalized($0.channel), words($0.title), "your queue") }
            + library.map { (normalized($0.creator ?? ""), words($0.title), $0.saved ? "Watch Later" : "Continue Watching") }
        var ranked: [(pick: QueuePick, score: Int)] = []
        for card in cards where !known.contains(card.id) {
            if let creator = card.creator, pinned.contains(creator.id) {
                ranked.append((QueuePick(video: card, reason: "Pinned channel"), 10))
                continue
            }
            let channel = normalized(card.channel)
            let terms = words(card.title)
            var best = 0
            var reason = ""
            for (creator, topics, source) in seeds {
                let same = !channel.isEmpty && channel == creator
                let overlap = terms.intersection(topics).count
                guard same || overlap >= 2 else { continue }
                let score = (same ? 5 : 0) + min(4, overlap)
                if score > best {
                    best = score
                    reason = same ? "Channel in " + source : "Similar title in " + source
                }
            }
            if best > 0 { ranked.append((QueuePick(video: card, reason: reason), best)) }
        }
        return ranked.sorted { $0.score > $1.score }.map { $0.pick }
    }

    private static func ranked<Value>(_ query: String, values: [Value], candidates: (Value) -> [String]) -> [Value] {
        let query = normalized(query)
        guard !query.isEmpty else { return [] }
        // Three stable buckets avoid sorting or allocating a score for every field.
        var exact: [Value] = [], prefix: [Value] = [], partial: [Value] = []
        let words = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        for value in values {
            var best = Int.max
            let fields = candidates(value).filter { !$0.isEmpty }
            for field in fields {
                best = min(best, matchScore(query, in: field))
                if best == 0 { break }
            }
            if best == Int.max && words.count > 1 {
                let normalizedFields = fields.map(normalized)
                if words.allSatisfy({ word in normalizedFields.contains(where: { $0.contains(word) }) }) {
                    best = 2
                }
            }
            switch best {
            case 0: exact.append(value)
            case 1: prefix.append(value)
            case 2: partial.append(value)
            default: break
            }
        }
        return exact + prefix + partial
    }

    private static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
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
    let history: [PlaybackHistoryItem]
    let resumeHistory: (PlaybackHistoryItem) -> Void
    let openPlatform: (Platform) -> Void
    let openSearch: (Platform, URL, String) -> Void
    let openVideo: (Platform, URL) -> Void
    let openCollection: (SavedCollection) -> Void

    @AppStorage(PlatformSearchRoute.experimentalKey) private var experimental = false
    @Environment(RuleStore.self) private var ruleStore
    @Environment(OfflineAudioLibrary.self) private var offlineAudio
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

    @AppStorage("searchRemoteArtworkEnabled") private var remoteArtworkEnabled = false
    @State private var scope = LocalSearch.Scope.all
    @State private var resultWidth: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var scopePicker: some View {
        Picker("Search in", selection: $scope) {
            ForEach(LocalSearch.Scope.allCases, id: \.self) { option in
                Text(LocalizedStringKey(option.rawValue)).tag(option)
            }
        }
    }


    var body: some View {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        let enabled = enabledPlatforms
        let all = scope == .all
        let destinations = all ? LocalSearch.searchDestinations(for: query, in: enabled, experimental: experimental) : []
        let platformMatches = all ? LocalSearch.platforms(matching: query, in: enabled) : []
        let filterMatches = all ? LocalSearch.filters(matching: query, platforms: enabled, toggles: ruleStore.toggles(for:)) : []
        let collectionMatches = all || scope == .saved ? LocalSearch.collections(matching: query, in: savedCollections) : []
        let mediaOnly = scope == .videos || scope == .music
        let savedMatches = scope == .history ? [] : LocalSearch.savedVideos(
            matching: query, items: mediaOnly ? savedItems.filter { scope.includes($0.mediaType, platformID: $0.platformID) } : savedItems,
            platforms: ruleStore.platforms, collections: savedCollections, memberships: savedMemberships)
        let played = scope == .saved ? [] : LocalSearch.playback(
            matching: query, in: mediaOnly ? history.filter { scope.includes($0.mediaType, platformID: $0.platformID) } : history,
            platforms: ruleStore.platforms)
        let tracks = all || scope == .music ? LocalSearch.tracks(matching: query, in: offlineAudio.tracks) : []
        let hasLocalResults = !tracks.isEmpty || !played.isEmpty || !platformMatches.isEmpty || !savedMatches.isEmpty
            || !collectionMatches.isEmpty || !filterMatches.isEmpty
        VStack(alignment: .leading, spacing: Space.s16) {
            if resultWidth >= 540 && !dynamicTypeSize.isAccessibilitySize {
                scopePicker.pickerStyle(.segmented).frame(minHeight: Layout.minTap)
            } else {
                scopePicker.pickerStyle(.menu).tint(Theme.color.accent).frame(minHeight: Layout.minTap)
            }
            if !savedMatches.isEmpty || !played.isEmpty {
                Toggle("Load online media artwork", isOn: $remoteArtworkEnabled)
                    .font(TypeRole.footnote)
            }
            if !platformMatches.isEmpty {
                PlatformSearchSection(platforms: platformMatches, open: openPlatform)
            }
            if !savedMatches.isEmpty {
                SavedVideoSearchSection(items: savedMatches, platforms: ruleStore.platforms, open: openSavedVideo)
            }
            if !tracks.isEmpty {
                OfflineTrackSearchSection(tracks: tracks)
            }
            if !played.isEmpty {
                SearchResultSection(title: "Playback History", symbol: "clock.arrow.circlepath") {
                    SearchRows(items: played) { item in
                        SearchResultButton(title: item.title,
                                           context: mediaSearchContext(platform: ruleStore.platform(id: item.platformID)?.name ?? item.platformID, creator: item.creatorName),
                                           symbol: "play.circle",
                                           progress: item.progress,
                                           remainingDuration: item.remainingDuration,
                                           artworkPlatformID: item.platformID,
                                           thumbnailURL: item.thumbnailURL) {
                            guard connectivity.isOnline else { showOffline = true; return }
                            resumeHistory(item)
                        }
                    }
                }
            }
            if !collectionMatches.isEmpty {
                CollectionSearchSection(collections: collectionMatches, memberships: savedMemberships, open: openCollection)
            }
            if !filterMatches.isEmpty {
                FilterSearchSection(matches: filterMatches, settings: settings) { selectedFilter = $0 }
            }
            if !destinations.isEmpty {
                SearchResultSection(title: "Search on a platform", symbol: "magnifyingglass") {
                    ForEach(destinations) { platform in
                        let verified = PlatformSearchRoute.supports(platform.id)
                        let label = verified ? platform.name : platform.name + " (experimental)"
                        Button {
                            guard connectivity.isOnline else { showOffline = true; return }
                            guard let url = PlatformSearchRoute.url(for: platform.id, query: query, includeCandidates: experimental) else { return }
                            openSearch(platform, url, query)
                        } label: {
                            HStack(spacing: Space.s12) {
                                PlatformBrandIcon(platformID: platform.id, size: 28)
                                    .accessibilityHidden(true)
                                Text(label).foregroundStyle(Theme.color.text)
                                Spacer(minLength: 0)
                                Image(systemName: "magnifyingglass").foregroundStyle(Theme.color.accent)
                            }
                            .frame(minHeight: Layout.minTap)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Search \(label) for \(query)")
                    }
                }
            }
            if !hasLocalResults && destinations.isEmpty {
                GlassEmptyState(
                    symbol: "magnifyingglass",
                    title: "No Local Results",
                    message: !all ? "Try another search or choose All." : query.count > 200
                        ? "Use 200 characters or fewer to search a platform."
                        : "Try another search."
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { resultWidth = $0 }
        .environment(\.searchExpansionKey, scope.rawValue + "|" + query)
        .onChange(of: remoteArtworkEnabled) { _, enabled in
            if !enabled { SearchThumbnail.clearCache() }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            SearchThumbnail.clearCache()
        }
        .sheet(item: $selectedFilter) { match in
            if let setting = settings.first(where: { $0.platformID == match.platformID }) {
                FilterSearchDetail(match: match, setting: setting)
            }
        }
        .alert("Connection Required", isPresented: $showOffline) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Saved titles and collections remain available offline. Connect to search a platform or start playback.")
        }
    }

    private func openSavedVideo(_ item: WatchLaterItem) {
        guard connectivity.isOnline else { showOffline = true; return }
        guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
        openVideo(platform, url)
    }
}

private extension EnvironmentValues {
    @Entry var searchExpansionKey: String = ""
}

/// Expand a single result group without rerunning the parent search.
private struct SearchRows<Item: Identifiable, Row: View>: View {
    let items: [Item]
    @ViewBuilder let row: (Item) -> Row
    @Environment(\.searchExpansionKey) private var query
    @State private var expanded = false

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(items.prefix(expanded ? items.count : 8)) { item in row(item) }
            if items.count > 8 {
                Button {
                    expanded.toggle()
                } label: {
                    Text(expanded ? "Show Less" : "View All (\(items.count))")
                        .frame(maxWidth: .infinity, minHeight: Layout.minTap)
                }
                .tint(Theme.color.accent)
            }
        }
        .onChange(of: query) { _, _ in expanded = false }
    }
}

private struct OfflineTrackSearchSection: View {
    let tracks: [OfflineTrack]
    @Environment(OfflineAudioLibrary.self) private var library

    var body: some View {
        SearchResultSection(title: "Offline Audio", symbol: "music.note") {
            SearchRows(items: tracks) { track in
                let playing = library.playingTrackID == track.id && library.isPlaying
                Button {
                    library.togglePlayback(of: track)
                } label: {
                    Label(track.title, systemImage: playing ? "pause.circle.fill" : "play.circle.fill")
                        .frame(maxWidth: .infinity, minHeight: Layout.minTap, alignment: .leading)
                }
                .accessibilityLabel("\(playing ? "Pause" : "Play") \(track.title)")
            }
            if let error = library.lastError { Text(error).foregroundStyle(Theme.color.danger) }
        }
    }
}

private struct PlatformSearchSection: View {
    let platforms: [Platform]
    let open: (Platform) -> Void
    var body: some View {
        SearchResultSection(title: "Platforms", symbol: "square.grid.2x2") {
            SearchRows(items: platforms) { platform in
                SearchResultButton(title: platform.name, context: "Open with current start preference", symbol: platform.symbol,
                                   artworkPlatformID: platform.id) {
                    open(platform)
                }
            }
        }
    }
}

private func mediaSearchContext(platform: String, creator: String?) -> String {
    guard let creator = creator?.trimmingCharacters(in: .whitespacesAndNewlines),
          !creator.isEmpty else { return platform }
    return platform + " · " + creator
}

private struct SavedVideoSearchSection: View {
    let items: [WatchLaterItem]
    let platforms: [Platform]
    let open: (WatchLaterItem) -> Void
    var body: some View {
        SearchResultSection(title: "Saved Media", symbol: "bookmark.fill") {
            SearchRows(items: items) { item in
                SearchResultButton(title: item.title,
                                   context: mediaSearchContext(platform: platforms.first(where: { $0.id == item.platformID })?.name ?? item.platformID, creator: item.creatorName),
                                   symbol: item.isFavorite ? "heart.fill" : "play.rectangle",
                                   artworkPlatformID: item.platformID,
                                           thumbnailURL: item.thumbnailURL) { open(item) }
            }
        }
    }
}

private struct CollectionSearchSection: View {
    let collections: [SavedCollection]
    let memberships: [SavedCollectionMembership]
    let open: (SavedCollection) -> Void
    var body: some View {
        let counts = memberships.reduce(into: [UUID: Int]()) { $0[$1.collectionID, default: 0] += 1 }
        SearchResultSection(title: "Collections", symbol: "rectangle.stack") {
            SearchRows(items: collections) { collection in
                let count = counts[collection.id, default: 0]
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
            SearchRows(items: matches) { match in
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
            Label { Text(title).foregroundStyle(ObsidianGlass.primaryText) } icon: {
                Image(systemName: symbol).foregroundStyle(ObsidianGlass.cyan)
            }
            .font(TypeRole.headline)
            .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) { content }
                .padding(.horizontal, Space.s12)
                .obsidianGlassSurface(cornerRadius: Radius.lg)
        }
    }
}

private struct SearchResultButton: View {
    let title: String
    let context: String
    let symbol: String
    var progress: Double? = nil
    var remainingDuration: TimeInterval? = nil
    var artworkPlatformID: String? = nil
    var thumbnailURL: URL? = nil
    @AppStorage("searchRemoteArtworkEnabled") private var remoteArtworkEnabled = false
    @Environment(ConnectivityMonitor.self) private var connectivity

    private var secureThumbnailURL: URL? {
        guard remoteArtworkEnabled, connectivity.isOnline,
              let url = thumbnailURL, url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(),
              let platformID = artworkPlatformID,
              url.user == nil, url.password == nil, url.port == nil else { return nil }
        // Unknown CDN hosts deliberately fall back to bundled brand artwork.
        let domains: [String: [String]] = [
            "youtube": ["ytimg.com"],
            "youtube_music": ["ytimg.com", "googleusercontent.com"],
            "spotify": ["scdn.co"],
            "netflix": ["nflximg.net", "nflximg.com"],
            "amazon_prime": ["media-amazon.com", "ssl-images-amazon.com"],
            "amazon_music": ["media-amazon.com", "ssl-images-amazon.com"],
            "disney_plus": ["disneyplus.com", "disney-plus.net"],
            "apple_tv": ["mzstatic.com"],
            "twitch": ["ttvnw.net", "jtvnw.net"],
            "dailymotion": ["dmcdn.net"],
            "reddit": ["redd.it", "redditmedia.com"],
            "x": ["twimg.com"],
            "facebook": ["fbcdn.net"],
            "instagram": ["cdninstagram.com"],
            "threads": ["cdninstagram.com"]
        ]
        guard domains[platformID, default: []].contains(where: {
            host == $0 || host.hasSuffix("." + $0)
        }) else { return nil }
        return url
    }
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s12) {
                if let artworkPlatformID {
                    ZStack(alignment: .bottomTrailing) {
                        if let url = secureThumbnailURL {
                            SearchThumbnail(url: url, platformID: artworkPlatformID)
                            .frame(width: 56, height: 40)
                            .crystalEdge(cornerRadius: 8)
                        } else {
                            PlatformBrandIcon(platformID: artworkPlatformID, size: 40)
                        }
                        if symbol == "heart.fill" {
                            Image(systemName: symbol)
                                .font(.caption2)
                                .foregroundStyle(Theme.color.accent)
                                .padding(3)
                                .background(Theme.color.surface, in: Circle())
                        }
                    }
                    .accessibilityHidden(true)
                } else {
                    Image(systemName: symbol)
                        .foregroundStyle(Theme.color.accent)
                        .frame(width: 24)
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(TypeRole.body.weight(.semibold)).foregroundStyle(Theme.color.text)
                    Text(context).font(TypeRole.footnote).foregroundStyle(Theme.color.textMuted)
                    if let remainingDuration, remainingDuration.isFinite,
                       remainingDuration > 0, let progress, progress > 0, progress < 1 {
                        let minutes = ceil(remainingDuration / 60)
                        Text("\(minutes.formatted(.number.precision(.fractionLength(0)))) min remaining")
                            .font(TypeRole.footnote)
                            .foregroundStyle(Theme.color.textMuted)
                    }
                    if let progress, progress.isFinite, progress > 0 {
                        ProgressView(value: min(1, progress))
                            .tint(Theme.color.accent)
                            .accessibilityLabel("Playback progress")
                            .accessibilityValue(Text(min(1, progress), format: .percent.precision(.fractionLength(0))))
                    }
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

#if os(iOS)
@preconcurrency import Speech
import UIKit
import Combine
import AVFAudio

/// The tap writes audio only to this recognition request, never to disk.
nonisolated private final class SpeechInput: @unchecked Sendable {
    let request = SFSpeechAudioBufferRecognitionRequest()
    nonisolated func append(_ buffer: AVAudioPCMBuffer) { request.append(buffer) }
}

@MainActor
private final class VoiceSearchSession: ObservableObject {
    @Published var listening = false
    @Published var requesting = false
    @Published var message: String?
    private var pending: Task<Void, Never>?
    private var timeout: Task<Void, Never>?
    private var generation = 0
    private var engine: AVAudioEngine?
    private var input: SpeechInput?
    private var recognizer: SFSpeechRecognizer?
    private var recognition: SFSpeechRecognitionTask?
    private var restoreAudio: (() -> Void)?

    func start(player: PlayerSession, library: OfflineAudioLibrary, write: @escaping @MainActor @Sendable (String) -> Void) {
        stop()
        let token = generation
        requesting = true
        // Weak throughout: the outer task must not keep the player or library alive for the restore closure.
        pending = Task { [weak self, weak player, weak library] in
            defer { if self?.generation == token { self?.requesting = false } }
            guard !Task.isCancelled else { return }
            guard let recognizer = SFSpeechRecognizer(locale: .current),
                  recognizer.supportsOnDeviceRecognition, recognizer.isAvailable else {
                self?.message = "On-device speech is unavailable for this language. Type your search instead."
                return
            }
            let permission = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { @Sendable status in continuation.resume(returning: status) }
            }
            guard !Task.isCancelled else { return }
            guard permission == .authorized, await AVAudioApplication.requestRecordPermission() else {
                self?.message = "Allow Speech Recognition and Microphone access in Settings to use voice search."
                return
            }
            guard let self, !Task.isCancelled, token == self.generation else { return }
            guard UIApplication.shared.applicationState == .active else {
                self.message = "Tap the microphone again when QuietFeed is active."
                return
            }
            do {
                let audio = AVAudioSession.sharedInstance()
                let category = audio.category, mode = audio.mode, options = audio.categoryOptions
                // Preserve Bluetooth stereo output while using the device microphone.
                var recordingOptions: AVAudioSession.CategoryOptions = [.allowBluetoothA2DP, .mixWithOthers]
                if audio.currentRoute.outputs.contains(where: { $0.portType == .builtInSpeaker }) {
                    recordingOptions.insert(.defaultToSpeaker)
                }
                try audio.setCategory(.playAndRecord, mode: .default, options: recordingOptions)
                self.restoreAudio = { [weak player, weak library] in
                    guard audio.category == .playAndRecord else { return }
                    // Deactivation interrupts an active mini-player. Restore its category in place.
                    let playing = player.map { NowPlayingFormat.isPlaying($0.playbackSnapshot) } ?? false
                    let keepActive = library?.isPlaying == true || playing
                    if !keepActive { try? audio.setActive(false, options: .notifyOthersOnDeactivation) }
                    try? audio.setCategory(category, mode: mode, options: options)
                }
                try audio.setActive(true)
                let engine = AVAudioEngine()
                let node = engine.inputNode
                let format = node.outputFormat(forBus: 0)
                guard format.sampleRate > 0, format.channelCount > 0 else {
                    self.stop()
                    self.message = "No microphone is available."
                    return
                }
                let input = SpeechInput()
                input.request.requiresOnDeviceRecognition = true
                input.request.shouldReportPartialResults = true
                self.recognizer = recognizer
                self.input = input
                // iOS 27's tap throws on failure (its error slot imports as `error: ()`); it lands in the catch below.
                try node.__installTap(onBus: 0, bufferSize: 1024, format: format, error: ()) { @Sendable buffer, _ in
                    input.append(buffer)
                }
                self.engine = engine
                self.recognition = recognizer.recognitionTask(with: input.request) { @Sendable [weak self] result, error in
                    let text = result?.bestTranscription.formattedString
                    let finished = result?.isFinal == true || error != nil
                    Task { @MainActor [weak self] in
                        guard let self, token == self.generation else { return }
                        if let text, !text.isEmpty { write(String(text.prefix(200))) }
                        if finished { self.stop() }
                    }
                }
                try engine.start()
                self.listening = true
                self.timeout = Task { [weak self] in
                    try? await Task.sleep(for: .seconds(15))
                    guard !Task.isCancelled else { return }
                    self?.stop()
                }
            } catch {
                self.stop()
                self.message = "Voice search could not start. Check your microphone or type instead."
            }
        }
    }

    func stop() {
        generation += 1
        pending?.cancel()
        pending = nil
        timeout?.cancel()
        timeout = nil
        engine?.stop()
        engine?.inputNode.removeTap(onBus: 0)
        engine = nil
        input?.request.endAudio()
        recognition?.cancel()
        recognition = nil
        recognizer = nil
        input = nil
        restoreAudio?()
        restoreAudio = nil
        listening = false
        requesting = false
    }
}

struct VoiceSearchButton: View {
    @Binding var query: String
    @StateObject private var voice = VoiceSearchSession()
    @Environment(\.scenePhase) private var phase
    @Environment(PlayerSession.self) private var player
    @Environment(OfflineAudioLibrary.self) private var offlineAudio

    var body: some View {
        Button {
            if voice.listening { voice.stop() }
            else {
                let target = $query
                voice.start(player: player, library: offlineAudio) { target.wrappedValue = $0 }
            }
        } label: {
            Image(systemName: voice.listening ? "stop.circle.fill" : "mic.fill")
                .foregroundStyle(voice.listening ? ObsidianGlass.destructive : ObsidianGlass.cyan)
                .frame(width: Layout.minTap, height: Layout.minTap)
        }
        .buttonStyle(.plain)
        .disabled(voice.requesting)
        .accessibilityLabel(voice.listening ? "Stop listening" : "Voice search")
        .accessibilityHint("Dictate a query on this device, then review it before searching.")
        .onDisappear { voice.stop() }
        .onChange(of: player.playbackSnapshot.generation) { _, _ in voice.stop() }
        .onChange(of: player.isMinimized) { _, _ in voice.stop() }
        .onChange(of: phase) { _, next in
            if next == .background || (next == .inactive && voice.listening) { voice.stop() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)) { event in
            guard voice.listening,
                  let raw = event.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
            voice.stop()
        }
        .onReceive(NotificationCenter.default.publisher(for: AVAudioSession.didBecomeInactiveNotification)) { _ in
            if voice.listening { voice.stop() }
        }
        .alert("Voice Search", isPresented: Binding(get: { voice.message != nil },
                                                   set: { if !$0 { voice.message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(voice.message ?? "") }
    }
}
#endif


// Search artwork uses an isolated, cookie-free session and never follows redirects.
private final class SearchArtworkRedirectGuard: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

@MainActor
struct SearchThumbnail: View {
    let url: URL
    let platformID: String
    /// Longest decoded edge in pixels. Large cards ask for more; the size is part of the cache key.
    var maxPixelSize = 192
    @State private var image: UIImage?

    /// The fragment never reaches the network; it keeps differently sized decodes apart in the cache.
    private var cacheKey: URL {
        maxPixelSize == 192 ? url : URL(string: url.absoluteString + "#qf-\(maxPixelSize)") ?? url
    }
    private static let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        // Sized for Dailymotion's rows of 480 px cards (about 0.5 MB each) as well as small search rows;
        // NSCache still evicts under memory pressure.
        cache.countLimit = 160
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()

    private static var cacheGeneration = UUID()
    private static var inFlight = Set<URL>()
    private static let maximumConcurrentDownloads = 4

    static func clearCache() {
        cacheGeneration = UUID()
        cache.removeAllObjects()
        inFlight.removeAll()
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                PlatformBrandIcon(platformID: platformID, size: 40)
            }
        }
        .task(id: cacheKey) {
            image = nil
            let generation = Self.cacheGeneration
            if let cached = Self.cache.object(forKey: cacheKey as NSURL) {
                image = cached
                return
            }
            // Wait for an existing owner instead of starting a duplicate request.
            while Self.inFlight.contains(cacheKey) || Self.inFlight.count >= Self.maximumConcurrentDownloads {
                do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
                guard !Task.isCancelled, generation == Self.cacheGeneration else { return }
                if let cached = Self.cache.object(forKey: cacheKey as NSURL) {
                    image = cached
                    return
                }
            }
            guard !Task.isCancelled, generation == Self.cacheGeneration else { return }
            Self.inFlight.insert(cacheKey)
            defer {
                if generation == Self.cacheGeneration { Self.inFlight.remove(cacheKey) }
            }
            let config = URLSessionConfiguration.ephemeral
            config.httpShouldSetCookies = false
            config.httpCookieStorage = nil
            config.urlCredentialStorage = nil
            config.urlCache = nil
            config.timeoutIntervalForRequest = 12
            let session = URLSession(configuration: config, delegate: SearchArtworkRedirectGuard(), delegateQueue: nil)
            defer { session.invalidateAndCancel() }
            do {
                let (bytes, response) = try await session.bytes(from: url)
                let limit = 2 * 1024 * 1024
                guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                      response.mimeType?.hasPrefix("image/") == true,
                      response.expectedContentLength <= Int64(limit) else { return }
                var data = Data()
                for try await byte in bytes {
                    try Task.checkCancellation()
                    guard data.count < limit else { return }
                    data.append(byte)
                }
                let imageData = data
                let maxPixel = maxPixelSize
                let decoding = Task.detached(priority: .utility) { () -> CGImage? in
                    guard !Task.isCancelled,
                          let source = CGImageSourceCreateWithData(imageData as CFData, nil) else { return nil }
                    return CGImageSourceCreateThumbnailAtIndex(source, 0, [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: maxPixel
                    ] as CFDictionary)
                }
                let thumbnail = await withTaskCancellationHandler {
                    await decoding.value
                } onCancel: {
                    decoding.cancel()
                }
                guard let thumbnail else { return }
                try Task.checkCancellation()
                guard generation == Self.cacheGeneration else { return }
                let decoded = UIImage(cgImage: thumbnail)
                Self.cache.setObject(decoded, forKey: cacheKey as NSURL, cost: thumbnail.bytesPerRow * thumbnail.height)
                image = decoded
            } catch {
                // Keep the local artwork on cancellation or network failure.
            }
        }
    }
}
