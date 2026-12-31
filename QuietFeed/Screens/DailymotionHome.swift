import SwiftData
import SwiftUI

// Native Dailymotion home (Phase 5). Lists come from `DailymotionCatalogClient`; opening a video loads its
// watch page in the existing Dailymotion web session, so playback, filters and history stay where they are.

/// One row on the Dailymotion home. Category IDs are Dailymotion's own public category IDs.
nonisolated struct DailymotionHomeSection: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let query: DailymotionQuery

    static let featured = Self(id: "featured", title: "Featured", query: .trending())
    /// Rows below the carousel. "Movies" is Dailymotion's `shortfilms` category.
    static let rows: [Self] = [
        Self(id: "news", title: "News", query: .category("news")),
        Self(id: "sport", title: "Sports", query: .category("sport")),
        Self(id: "music", title: "Music", query: .category("music")),
        Self(id: "fun", title: "Entertainment", query: .category("fun")),
        Self(id: "tech", title: "Technology", query: .category("tech")),
        Self(id: "shortfilms", title: "Movies", query: .category("shortfilms"))
    ]
    static let all = [featured] + rows
}

/// What one row currently shows. Loaded rows keep their items while the next page loads.
enum DailymotionRowState: Equatable {
    case loading
    case loaded(items: [DailymotionVideo], nextPage: Int?, loadingMore: Bool)
    case empty
    case failed(DailymotionCatalogError)

    var items: [DailymotionVideo] {
        if case .loaded(let items, _, _) = self { items } else { [] }
    }
}

/// Loads every home row concurrently and pages each row on demand. Stale responses are dropped by generation.
@Observable
final class DailymotionHomeFeed {
    private(set) var rows: [String: DailymotionRowState] = [:]
    private(set) var isPaused = false
    private let client: DailymotionCatalogClient
    private let filters: DailymotionFilters
    private let pageSize: Int
    private var generation = 0

    init(client: DailymotionCatalogClient, filters: DailymotionFilters = .current(), pageSize: Int = 12) {
        self.client = client
        self.filters = filters
        self.pageSize = pageSize
    }

    func state(_ section: DailymotionHomeSection) -> DailymotionRowState { rows[section.id] ?? .loading }

    /// Rows younger than this are kept when Discover is reopened. Dailymotion's API marks lists cacheable for 15 minutes.
    static let freshness: TimeInterval = 600
    /// When every row last finished loading; `nil` until a load completes without being cancelled.
    private(set) var loadedAt: Date?

    /// True when Discover should fetch on appear: never loaded, older than `freshness`, or a row is unfinished or failed.
    func needsReload(at now: Date) -> Bool {
        guard let loadedAt, now.timeIntervalSince(loadedAt) < Self.freshness else { return true }
        return DailymotionHomeSection.all.contains { section in
            switch state(section) {
            case .loading, .failed: true
            case .loaded, .empty: false
            }
        }
    }

    /// Reloads every row. Cancelling the calling task cancels every row request.
    func load(now: @escaping () -> Date = { .now }) async {
        generation += 1
        let current = generation
        loadedAt = nil
        for section in DailymotionHomeSection.all { rows[section.id] = .loading }
        await withTaskGroup(of: Void.self) { group in
            for section in DailymotionHomeSection.all {
                group.addTask { await self.loadFirstPage(section, generation: current) }
            }
        }
        guard current == generation else { return }
        isPaused = await client.isPaused()
        if !Task.isCancelled, current == generation { loadedAt = now() }
    }

    /// Fetches the next page of a row when its last card appears. Does nothing while a page is already loading.
    func loadMore(_ section: DailymotionHomeSection) async {
        guard case .loaded(let items, let next?, false) = rows[section.id] else { return }
        let current = generation
        rows[section.id] = .loaded(items: items, nextPage: next, loadingMore: true)
        do {
            let page = try await client.videos(section.query, page: next, limit: pageSize, filters: filters)
            guard current == generation, case .loaded(let shown, _, _) = rows[section.id] else { return }
            rows[section.id] = .loaded(items: page.appending(to: shown), nextPage: page.nextPage, loadingMore: false)
        } catch {
            // Keep what is shown; stop paging this row so a failing page is not requested in a loop.
            guard current == generation, case .loaded(let shown, _, _) = rows[section.id] else { return }
            rows[section.id] = .loaded(items: shown, nextPage: nil, loadingMore: false)
        }
    }

    private func loadFirstPage(_ section: DailymotionHomeSection, generation current: Int) async {
        let result: DailymotionRowState
        do {
            let page = try await client.videos(section.query, page: 1, limit: pageSize, filters: filters)
            let unique = page.appending(to: [])
            result = unique.isEmpty ? .empty : .loaded(items: unique, nextPage: page.nextPage, loadingMore: false)
        } catch is CancellationError {
            return
        } catch let error as DailymotionCatalogError {
            result = .failed(error)
        } catch {
            result = .failed(.unreadableResponse)
        }
        guard current == generation else { return }
        rows[section.id] = result
    }
}

/// Native Dailymotion search (Phase 7). The view debounces typing with a cancellable task, so an outdated
/// request is cancelled before it can replace newer results; the generation check covers the rest.
@Observable
final class DailymotionSearchFeed {
    static let debounce: Duration = .milliseconds(350)
    /// The trimmed query the current `state` belongs to.
    private(set) var query = ""
    private(set) var sort: DailymotionQuery.Sort = .relevance
    /// `nil` until a valid query has been searched.
    private(set) var state: DailymotionRowState?
    private let client: DailymotionCatalogClient
    private let filters: DailymotionFilters
    private let pageSize: Int
    private var generation = 0

    init(client: DailymotionCatalogClient, filters: DailymotionFilters = .current(), pageSize: Int = 20) {
        self.client = client
        self.filters = filters
        self.pageSize = pageSize
    }

    /// Whether `text` would be sent at all; empty, overlong and link-like text is never searched or stored.
    static func isSearchable(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.contains("://") && DailymotionRequest.url(for: .search(trimmed)) != nil
    }

    func reset() {
        generation += 1
        query = ""
        state = nil
    }

    func search(_ text: String, sort: DailymotionQuery.Sort) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Self.isSearchable(trimmed) else { reset(); return }
        generation += 1
        let current = generation
        query = trimmed
        self.sort = sort
        state = .loading
        let result: DailymotionRowState
        do {
            let page = try await client.videos(.search(trimmed, sort: sort), page: 1, limit: pageSize, filters: filters)
            let unique = page.appending(to: [])
            result = unique.isEmpty ? .empty : .loaded(items: unique, nextPage: page.nextPage, loadingMore: false)
        } catch is CancellationError {
            return
        } catch let error as DailymotionCatalogError {
            result = .failed(error)
        } catch {
            result = .failed(.unreadableResponse)
        }
        guard current == generation, !Task.isCancelled else { return }
        state = result
    }

    func loadMore() async {
        guard case .loaded(let items, let next?, false) = state else { return }
        let current = generation
        state = .loaded(items: items, nextPage: next, loadingMore: true)
        do {
            let page = try await client.videos(.search(query, sort: sort), page: next, limit: pageSize, filters: filters)
            guard current == generation, case .loaded(let shown, _, _) = state else { return }
            state = .loaded(items: page.appending(to: shown), nextPage: page.nextPage, loadingMore: false)
        } catch {
            guard current == generation, case .loaded(let shown, _, _) = state else { return }
            state = .loaded(items: shown, nextPage: nil, loadingMore: false)
        }
    }
}

extension DailymotionCatalogError {
    /// Short, query-free text for a row or banner.
    var message: String {
        switch self {
        case .offline: "You're offline. Connect to load Dailymotion."
        case .rateLimited: "Dailymotion asked QuietFeed to slow down. Try again in a moment."
        case .temporarilyUnavailable: "Dailymotion isn't responding. QuietFeed will try again shortly."
        case .notFound, .invalidRequest: "This list isn't available."
        case .requiresSignIn: "This list needs a Dailymotion account."
        case .server, .unreadableResponse: "Dailymotion couldn't load this list."
        }
    }
}

/// The native Dailymotion home sheet, shown over the Dailymotion web session.
struct DailymotionHomeScreen: View {
    let accountID: UUID?
    let onOpen: (URL) -> Void
    /// Owned by `PlatformScreen`, so loaded rows survive closing and reopening Discover.
    private let feed: DailymotionHomeFeed
    /// 0 is the first appearance, which loads only when `feed.needsReload`; any increase always reloads.
    @State private var reload = 0
    @State private var notice: String?
    @State private var search: DailymotionSearchFeed
    @State private var searchText = ""
    @State private var searchSort: DailymotionQuery.Sort = .relevance
    @State private var recents: [PlatformSearchHistoryEntry] = []
    @Environment(\.dismiss) private var dismiss
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(FocusSessionStore.self) private var focus
    @Query(filter: #Predicate<PlaybackHistoryItem> { $0.platformID == "dailymotion" },
           sort: \PlaybackHistoryItem.updatedAt, order: .reverse) private var history: [PlaybackHistoryItem]
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 220

    init(accountID: UUID?, feed: DailymotionHomeFeed, client: DailymotionCatalogClient, onOpen: @escaping (URL) -> Void) {
        self.accountID = accountID
        self.onOpen = onOpen
        self.feed = feed
        _search = State(initialValue: DailymotionSearchFeed(client: client))
    }

    private var searchHistory: PlatformSearchHistory { PlatformSearchHistory(accountID: accountID) }

    /// The person's own unfinished Dailymotion videos in this account, newest first.
    private var continueWatching: [PlaybackHistoryItem] {
        PlaybackHistoryItem.continueWatching(history.filter { $0.accountID == accountID }, platformIDs: ["dailymotion"])
    }

    var body: some View {
        NavigationStack {
            SearchAware(text: searchText) { homeContent } search: { searchContent }
            .background(ObsidianGlass.background.ignoresSafeArea())
            .navigationTitle("Dailymotion")
            .searchable(text: $searchText, prompt: "Search Dailymotion")
            .onSubmit(of: .search) { remember(searchText) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Website") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("Refresh", systemImage: "arrow.clockwise") {
                        if searchText.isEmpty { reload += 1 } else { Task { await search.search(searchText, sort: searchSort) } }
                    }
                    .disabled(!connectivity.isOnline)
                }
            }
        }
        .task(id: reload) {
            guard reload > 0 || feed.needsReload(at: .now) else { return }
            await feed.load()
        }
        .task(id: SearchKey(text: searchText, sort: searchSort, online: connectivity.isOnline)) {
            // Typing restarts this task, which cancels the previous wait or request.
            guard DailymotionSearchFeed.isSearchable(searchText) else { search.reset(); return }
            guard connectivity.isOnline else { return }
            do { try await Task.sleep(for: DailymotionSearchFeed.debounce) } catch { return }
            await search.search(searchText, sort: searchSort)
        }
        .onAppear { recents = searchHistory.entries(for: "dailymotion") }
        .onChange(of: connectivity.isOnline) { _, online in if online, searchText.isEmpty { reload += 1 } }
    }

    private struct SearchKey: Equatable { let text: String; let sort: DailymotionQuery.Sort; let online: Bool }

    private var homeContent: some View {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    if let banner { statusBanner(banner) }
                    if let notice { statusBanner(notice) }
                    featuredCarousel
                    if !continueWatching.isEmpty { continueRow }
                    ForEach(DailymotionHomeSection.rows) { section in videoRow(section) }
                    Text("Lists come from Dailymotion's public catalog. Videos open on Dailymotion's website inside QuietFeed.")
                        .font(.footnote)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                        .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .refreshable { await feed.load() }
    }

    // MARK: Search

    private var searchContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                if !connectivity.isOnline { statusBanner(DailymotionCatalogError.offline.message) }
                if let notice { statusBanner(notice) }
                if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    recentSearches
                } else {
                    Picker("Sort", selection: $searchSort) {
                        Text("Relevant").tag(DailymotionQuery.Sort.relevance)
                        Text("Newest").tag(DailymotionQuery.Sort.recent)
                        Text("Most viewed").tag(DailymotionQuery.Sort.visited)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    searchResults
                }
            }
            .padding(.vertical)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    @ViewBuilder private var searchResults: some View {
        if !DailymotionSearchFeed.isSearchable(searchText) {
            rowMessage("Enter up to \(DailymotionRequest.maxQueryLength) characters, without a link.")
        } else {
            switch search.state {
            case nil, .loading?:
                ForEach(0..<5, id: \.self) { _ in SearchResultRow(video: nil) }
                    .accessibilityHidden(true)
                ProgressView().accessibilityLabel("Searching Dailymotion").frame(maxWidth: .infinity)
            case .empty?:
                rowMessage("No Dailymotion videos match “\(search.query)”.")
            case .failed(let error)?:
                rowMessage(error.message)
            case .loaded(let items, _, let loadingMore)?:
                ForEach(items) { video in
                    Button { open(video.watchURL, remembering: search.query) } label: { SearchResultRow(video: video) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Self.label(for: video))
                        .onAppear { if video.id == items.last?.id { Task { await search.loadMore() } } }
                }
                if loadingMore { ProgressView().frame(maxWidth: .infinity) }
            }
        }
    }

    @ViewBuilder private var recentSearches: some View {
        if !searchHistory.enabled(for: "dailymotion") {
            rowMessage("Search history is off for Dailymotion in Settings.")
        } else if recents.isEmpty {
            rowMessage("Your recent Dailymotion searches appear here.")
        } else {
            HStack {
                sectionTitle("Recent Searches")
                Spacer()
                Button("Clear") {
                    searchHistory.clear(platformIDs: ["dailymotion"])
                    recents = []
                }
                .padding(.horizontal)
                .accessibilityLabel("Clear recent Dailymotion searches")
            }
            ForEach(recents, id: \.query) { entry in
                HStack {
                    Button {
                        searchText = entry.query
                        remember(entry.query)
                    } label: {
                        Label(entry.query, systemImage: "clock.arrow.circlepath")
                            .foregroundStyle(ObsidianGlass.primaryText)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button {
                        searchHistory.remove(entry, platformID: "dailymotion")
                        recents = searchHistory.entries(for: "dailymotion")
                    } label: {
                        Image(systemName: "xmark").frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Remove \(entry.query) from recent searches")
                }
                .padding(.horizontal)
            }
        }
    }

    /// Stores a query the person chose (submitted, or opened a result for). Typing alone is never stored.
    private func remember(_ query: String) {
        guard DailymotionSearchFeed.isSearchable(query) else { return }
        searchHistory.record(query, platformID: "dailymotion")
        recents = searchHistory.entries(for: "dailymotion")
    }

    private var banner: String? {
        if !connectivity.isOnline { return DailymotionCatalogError.offline.message }
        if feed.isPaused { return DailymotionCatalogError.temporarilyUnavailable(until: .now).message }
        return nil
    }

    private func statusBanner(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.circle")
            .font(.subheadline)
            .foregroundStyle(ObsidianGlass.primaryText)
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ObsidianGlass.highlight, in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal)
            .accessibilityElement(children: .combine)
    }

    // MARK: Featured

    private var featuredCarousel: some View {
        let state = feed.state(.featured)
        return VStack(alignment: .leading, spacing: 10) {
            sectionTitle(DailymotionHomeSection.featured.title)
            switch state {
            case .loading:
                FeaturedCard(video: nil).padding(.horizontal)
            case .failed(let error):
                rowMessage(error.message)
            case .empty:
                rowMessage("Nothing is trending right now.")
            case .loaded(let items, _, _):
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(items.prefix(8)) { video in
                            Button { open(video.watchURL) } label: { FeaturedCard(video: video) }
                                .buttonStyle(.plain)
                                .containerRelativeFrame(.horizontal) { width, _ in max(0, width - 32) }
                                .accessibilityLabel(Self.label(for: video))
                        }
                    }
                    .scrollTargetLayout()
                }
                .contentMargins(.horizontal, 16, for: .scrollContent)
                .scrollTargetBehavior(.viewAligned)
            }
        }
    }

    // MARK: Rows

    private var continueRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Continue Watching")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(continueWatching) { item in
                        Button { open(item.url) } label: {
                            VideoCard(title: item.title, detail: item.creatorName,
                                      thumbnail: DailymotionRequest.thumbnail(item.thumbnailURLString),
                                      progress: item.progress, width: cardWidth)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.title)
                        .accessibilityHint("Resumes on Dailymotion")
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private func videoRow(_ section: DailymotionHomeSection) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(section.title)
            switch feed.state(section) {
            case .loading:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(0..<3, id: \.self) { _ in VideoCard(title: nil, detail: nil, thumbnail: nil, width: cardWidth) }
                    }
                    .padding(.horizontal)
                }
                .disabled(true)
                .accessibilityLabel("Loading \(section.title)")
            case .failed(let error):
                rowMessage(error.message)
            case .empty:
                rowMessage("No videos in \(section.title) right now.")
            case .loaded(let items, _, let loadingMore):
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(items) { video in
                            Button { open(video.watchURL) } label: {
                                VideoCard(title: video.title, detail: Self.detail(for: video),
                                          thumbnail: video.thumbnailURL, isLive: video.isLive, width: cardWidth)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Self.label(for: video))
                            .onAppear {
                                if video.id == items.last?.id { Task { await feed.loadMore(section) } }
                            }
                        }
                        if loadingMore { ProgressView().frame(width: 60, height: cardWidth * 9 / 16) }
                    }
                    .padding(.horizontal)
                }
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.semibold))
            .foregroundStyle(ObsidianGlass.primaryText)
            .padding(.horizontal)
            .accessibilityAddTraits(.isHeader)
    }

    private func rowMessage(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(ObsidianGlass.secondaryText)
            .padding(.horizontal)
    }

    private func open(_ url: URL?, remembering query: String? = nil) {
        guard let url else { return }
        if let query { remember(query) }
        guard connectivity.isOnline else { notice = "Connect to open a video."; return }
        guard !(focus.isActive && focus.blocksPlatforms) else { notice = "Focus Mode is blocking playback."; return }
        dismiss()
        onOpen(url)
    }

    /// The website's own start page (or no page yet). Deep links and resumed videos never trigger the home.
    static func isStartPage(_ url: URL?) -> Bool {
        guard let url else { return false }
        guard let host = url.host?.lowercased(), host == "dailymotion.com" || host.hasSuffix(".dailymotion.com") else { return false }
        return url.path.isEmpty || url.path == "/"
    }

    static func detail(for video: DailymotionVideo) -> String {
        var parts: [String] = []
        if let owner = video.ownerName, !owner.isEmpty { parts.append(owner) }
        if video.isLive { parts.append("Live") }
        else if let duration = video.duration, duration > 0 { parts.append(formattedDuration(duration)) }
        return parts.joined(separator: " · ")
    }

    /// m:ss under an hour, h:mm:ss from an hour (films in Movies run past 100 minutes).
    static func formattedDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let hours = total / 3600, minutes = total % 3600 / 60, rest = total % 60
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }

    static func label(for video: DailymotionVideo) -> String {
        [video.title, detail(for: video)].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

/// A 16:9 media card with a title below. `nil` title draws a loading placeholder of the same size,
/// so rows do not shift when content arrives.
private struct VideoCard: View {
    let title: String?
    let detail: String?
    let thumbnail: URL?
    var progress: Double? = nil
    var isLive = false
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            DailymotionArtwork(url: thumbnail, maxPixelSize: 480)
                .frame(width: width, height: width * 9 / 16)
                .overlay(alignment: .topLeading) { if isLive { LiveBadge().padding(8) } }
                .overlay(alignment: .bottom) {
                    if let progress {
                        ProgressView(value: progress).tint(ObsidianGlass.cyan).padding(.horizontal, 8).padding(.bottom, 6)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
            Text(title ?? "Loading video title")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(ObsidianGlass.primaryText)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(detail ?? "Loading details")
                .font(.caption)
                .foregroundStyle(ObsidianGlass.secondaryText)
                .lineLimit(1)
        }
        .frame(width: width, alignment: .leading)
        .redacted(reason: title == nil ? .placeholder : [])
        .contentShape(Rectangle())
    }
}

/// The large carousel card: artwork with the title over a soft gradient.
private struct FeaturedCard: View {
    let video: DailymotionVideo?

    var body: some View {
        DailymotionArtwork(url: video?.thumbnailURL, maxPixelSize: 960)
            .aspectRatio(16 / 9, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 4) {
                    if video?.isLive == true { LiveBadge() }
                    Text(video?.title ?? "Loading featured video")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    if let video {
                        Text(DailymotionHomeScreen.detail(for: video)).font(.caption).foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom))
            }
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.4), lineWidth: 0.5))
            .shadow(color: ObsidianGlass.cyan.opacity(0.18), radius: 16, y: 8)
            .redacted(reason: video == nil ? .placeholder : [])
    }
}

private struct LiveBadge: View {
    var body: some View {
        Text("LIVE")
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(.red, in: Capsule())
            .accessibilityLabel("Live")
    }
}

/// Dailymotion artwork through the shared cookie-free thumbnail cache, with a brand tile while it loads.
private struct DailymotionArtwork: View {
    let url: URL?
    let maxPixelSize: Int

    var body: some View {
        // The image fills the box from an overlay, so a portrait thumbnail never widens the card's layout,
        // and it takes no touches, so an overflowing image cannot capture a tap meant for a neighbour.
        LinearGradient(colors: [PlatformAccentProvider.color(for: "dailymotion").opacity(0.35), ObsidianGlass.highlight],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                if let url {
                    SearchThumbnail(url: url, platformID: "dailymotion", maxPixelSize: maxPixelSize)
                } else {
                    PlatformBrandIcon(platformID: "dailymotion", size: 36).opacity(0.6)
                }
            }
            .clipped()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Shows `search` while the search field is active or holds text, otherwise `home`. `isSearching` is only
/// readable below `.searchable`, hence this small wrapper.
private struct SearchAware<Home: View, Search: View>: View {
    let text: String
    @ViewBuilder let home: Home
    @ViewBuilder let search: Search
    @Environment(\.isSearching) private var isSearching

    var body: some View {
        if isSearching || !text.isEmpty { search } else { home }
    }
}

/// A search result: artwork on the leading side and text beside it. Stacks vertically at accessibility sizes.
private struct SearchResultRow: View {
    let video: DailymotionVideo?
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var artWidth: CGFloat = 140

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                                                  : AnyLayout(HStackLayout(alignment: .top, spacing: 12))
        layout {
            Color.clear
                .aspectRatio(16 / 9, contentMode: .fit)
                .frame(width: typeSize.isAccessibilitySize ? nil : artWidth)
                .frame(maxWidth: typeSize.isAccessibilitySize ? .infinity : nil)
                .overlay { DailymotionArtwork(url: video?.thumbnailURL, maxPixelSize: 320) }
                .overlay(alignment: .topLeading) { if video?.isLive == true { LiveBadge().padding(6) } }
                .clipShape(RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 4) {
                Text(video?.title ?? "Loading video title")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(ObsidianGlass.primaryText)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                Text(video.map(DailymotionHomeScreen.detail(for:)) ?? "Loading details")
                    .font(.caption)
                    .foregroundStyle(ObsidianGlass.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal)
        .contentShape(Rectangle())
        .redacted(reason: video == nil ? .placeholder : [])
    }
}
