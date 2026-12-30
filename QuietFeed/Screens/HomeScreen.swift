import SwiftData
import SwiftUI

/// S06: the launcher. A Liquid Glass card per platform that's switched on, calm picks that open
/// a real search, and the weekly insights card.
struct HomeScreen: View {
    @Environment(\.sapphireViewport) private var viewport
    /// Room kept below Home's last row while the mini-player floats above the dock (video window or music dock).
    static let miniPlayerClearance: CGFloat = 156

    @Environment(RuleStore.self) private var ruleStore
    @Environment(PlayerSession.self) private var session
    @Environment(WeeklyInsightsStore.self) private var insights
    @Environment(FocusSessionStore.self) private var focus
    @Environment(QuietModeStore.self) private var modes
    @Environment(IntentRouter.self) private var intentRouter
    @Query(sort: \PlatformSetting.sortOrder) private var settings: [PlatformSetting]
    @Query private var accounts: [Account]
    @Query(sort: \WatchLaterItem.savedAt, order: .reverse) private var watchLaterItems: [WatchLaterItem]
    @Query(sort: \PlaybackHistoryItem.updatedAt, order: .reverse) private var allHistory: [PlaybackHistoryItem]
    private var playbackHistory: [PlaybackHistoryItem] {
        PlaybackHistoryItem.visible(allHistory, accounts: accounts)
    }
    @Query(sort: \SavedCollection.sortOrder) private var savedCollections: [SavedCollection]
    @Environment(\.modelContext) private var context
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(ApprovedChannelsStore.self) private var approvedChannels
    @Query private var memberships: [SavedCollectionMembership]
    @State private var shelf: LibraryShelf?
    @State private var showOffline = false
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
    @AppStorage("showHomeResumeCard") private var showHomeResumeCard = true
    @AppStorage("showHomeRecommendations") private var showHomeRecommendations = true
    @AppStorage(HomeAppearance.heroKey) private var showHomeHero = true
    @AppStorage(HomeAppearance.statusKey) private var showHomeDashboard = true
    /// The All Platforms category capsule ("all" or a `PlatformCategory` raw value).
    @AppStorage("homePlatformCategory") private var platformCategory = "all"
    @State private var showProfile = false
    @State private var showNotifications = false
    @AppStorage(HomeAppearance.platformLayoutKey) private var platformLayout = HomeAppearance.PlatformLayout.grid.rawValue
    @State private var profileChoice: HomeProfileSheet.Destination?
    @Environment(\.selectAppTab) private var selectAppTab
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AccessibilityFocusState private var accessibilityFocusedPlatformID: String?

    /// The platform most likely opened next, the last one opened (else the first card), loaded
    /// in the background while nothing is open so it opens without a loading screen.
    private var platformToPreload: Platform? {
        guard session.platform == nil else { return nil }
        return recents.first ?? enabled.first
    }

    /// Switched-on platforms the current mode includes. Home shows only these.
    private var shownSettings: [PlatformSetting] {
        settings.filter { $0.isEnabled && !modes.blocks($0.platformID) }
    }

    /// Switched-on platforms, favourites first, otherwise in the person's chosen order.
    private var enabled: [Platform] {
        shownSettings
            .sorted { ($0.isFavorite ? 0 : 1, $0.sortOrder) < ($1.isFavorite ? 0 : 1, $1.sortOrder) }
            .compactMap { ruleStore.platform(id: $0.platformID) }
    }

    /// Up to four switched-on platforms, most recently opened first.
    private var recents: [Platform] {
        shownSettings
            .filter { $0.lastOpenedAt != nil }
            .sorted { ($0.lastOpenedAt ?? .distantPast) > ($1.lastOpenedAt ?? .distantPast) }
            .prefix(4)
            .compactMap { ruleStore.platform(id: $0.platformID) }
    }

    /// Switched-on favourites in the person's order, each platform once even if its setting was duplicated.
    private var favorites: [Platform] {
        var seen = Set<String>()
        return shownSettings
            .filter(\.isFavorite)
            .sorted { $0.sortOrder < $1.sortOrder }
            .filter { seen.insert($0.platformID).inserted }
            .compactMap { ruleStore.platform(id: $0.platformID) }
    }

    /// History entries worth resuming: started and not nearly finished.
    private var resumableHistory: [PlaybackHistoryItem] {
        var seen = Set<String>()
        var result: [PlaybackHistoryItem] = []
        for item in playbackHistory {
            guard channel.includes(item.platformID), item.position.isFinite, item.position > 0,
                  item.mediaType != .liveStream, item.url != nil,
                  (item.progress ?? 0) < 0.9,
                  seen.insert(item.contentKey).inserted else { continue }
            result.append(item)
            if result.count == 8 { break }
        }
        return result
    }

    private enum Channel: String, CaseIterable {
        case all = "For you", watch = "Watch", listen = "Listen", social = "Social"

        var icon: String {
            switch self {
            case .all: "sparkles"
            case .watch: "play.rectangle"
            case .listen: "headphones"
            case .social: "person.2"
            }
        }

        func includes(_ id: String) -> Bool {
            switch id {
            case "youtube_music", "spotify", "pandora", "amazon_music": self == .all || self == .listen
            case "facebook", "instagram", "reddit", "threads", "linkedin", "x", "tiktok": self == .all || self == .social
            default: self == .all || self == .watch
            }
        }
    }

    @State private var channel: Channel = .all
    @Namespace private var fixedSelection
    @Namespace private var scrollingSelection
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    private var channelApps: [Platform] {
        shownPlatforms.filter { channel.includes($0.id) }
    }

    private var channelHistory: [PlaybackHistoryItem] {
        let ids = Set(channelApps.map(\.id))
        return resumableHistory.filter { ids.contains($0.platformID) }
    }

    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @AppStorage(HomeAppearance.collapsedKey) private var highlightsCollapsed = false
    @AppStorage("homeHeroAutoRotate") private var rotateHighlights = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var highlightIndex = 0
    #if os(iOS)
    @State private var preview3D: SapphirePreview?
    #endif

    @ViewBuilder private var sapphireHero: some View {
        let entries = showHomeContinueWatching ? channelHistory : []
        let shouldRotate = pendingResume == nil && rotateHighlights && !voiceOverEnabled && !reduceMotion && !highlightsCollapsed
            && scenePhase == .active && session.platform == nil && entries.count > 1
        if highlightsCollapsed {
            // The frame sits inside the label so the whole glass bar is tappable, not just its text.
            Button { highlightsCollapsed = false } label: {
                Label("Show highlights", systemImage: "chevron.down")
                    .frame(maxWidth: .infinity, minHeight: Layout.minTap)
                    .contentShape(Rectangle())
            }
            .obsidianGlassSurface()
        } else {
            heroContent(entries.indices.contains(highlightIndex) ? entries[highlightIndex] : entries.first)
                .onChange(of: channel) { _, _ in highlightIndex = 0; pendingResume = nil }
                .task(id: shouldRotate ? entries.map(\.contentKey) : []) {
                    guard shouldRotate else { return }
                    while !Task.isCancelled {
                        do { try await Task.sleep(for: .seconds(7)) } catch { return }
                        guard !Task.isCancelled else { return }
                        highlightIndex = (highlightIndex + 1) % entries.count
                    }
                }
        }
    }

    @State private var heroPulse = 0
    @State private var pendingResume: (key: String, seconds: Double)?

    private func selectedTime(_ item: PlaybackHistoryItem) -> Double? {
        guard pendingResume?.key == item.contentKey else { return nil }
        return pendingResume?.seconds
    }

    @AppStorage("sapphire.liveWhale") private var liveWhale = true
    private var cinematicWhale: some View {
        Image("SapphireHero").resizable().scaledToFit()
    }

    /// The live scene's platform rim in the hero frame, for the progress track. Nil for the still artwork
    /// (Reduce Visual Effects), whose platform sits elsewhere; the track then keeps its shallow curve.
    private var heroRim: [CGPoint]? {
        #if os(iOS)
        liveWhale && !reducedEffects ? SapphireRimProjection.frontArc(aspect: SapphireRimProjection.aspect) : nil
        #else
        nil
        #endif
    }

    private func featuredTitle(_ title: String, _ style: Font.TextStyle, lines: Int) -> some View {
        Text(verbatim: title)
            .font(.system(style, design: .default, weight: .black))
            .textCase(.uppercase).kerning(0.6)
            .lineLimit(lines)
            .minimumScaleFactor(lines > 1 ? 0.8 : 1)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    #if os(iOS)
    private var heroKind: SapphireHeroKind {
        switch channel {
        case .all: .whale
        case .watch: .cinema
        case .listen: .headphones
        case .social: .conversation
        }
    }
    #endif

    @ViewBuilder private func heroArtwork(_ item: PlaybackHistoryItem?) -> some View {
        #if os(iOS)
        if liveWhale {
            SapphireHeroScene(active: session.platform == nil && preview3D == nil, pulse: heroPulse,
                              kind: heroKind, thumbnail: channel == .watch ? item?.thumbnailURL : nil)
                .aspectRatio(SapphireRimProjection.aspect, contentMode: .fit)
                .clipped()
                .sensoryFeedback(.selection, trigger: channel)
        } else {
            SapphireStillHero(kind: heroKind)
                .aspectRatio(SapphireRimProjection.aspect, contentMode: .fit)
                .clipped()
        }
        #else
        cinematicWhale
        #endif
    }

    #if os(iOS)
    private func presentHeroPreview(_ item: PlaybackHistoryItem?) {
        preview3D = SapphirePreview(title: item?.title ?? "Sapphire", artwork: "SapphireHero",
                                    thumbnail: item?.thumbnailURL, whale: channel == .all,
                                    headphones: channel == .listen, heroKind: heroKind)
    }
    #endif

    @ViewBuilder private func highlightOptions(_ item: PlaybackHistoryItem?) -> some View {
        if let item, selectedTime(item) != nil {
            Button("Reset resume position", systemImage: "arrow.counterclockwise") {
                pendingResume = nil
            }
        }
        #if os(iOS)
        Button("3D Preview", systemImage: "cube.transparent") {
            presentHeroPreview(item)
        }
        Toggle("Live 3D scenes", isOn: $liveWhale)
        #endif
        Button("Collapse highlights", systemImage: "chevron.up") { highlightsCollapsed = true }
    }

    private func launchHighlight(_ item: PlaybackHistoryItem?) {
        heroPulse += 1
        if let item {
            openHistory(item, start: selectedTime(item))
            pendingResume = nil
        }
        else if let first = channelApps.first { open(first) }
        else { showPlatforms = true }
    }

    private func heroLaunchIcon(resuming: Bool) -> some View {
        Image(systemName: resuming ? "play.fill" : "arrow.up.right")
            .font(.system(size: 23, weight: .bold)).foregroundStyle(.white)
            .frame(width: 48, height: 48)
            .background(LinearGradient(colors: [Color(red: 0.01, green: 0.42, blue: 1), Color(red: 0.02, green: 0.14, blue: 0.81)], startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
            .background(.thinMaterial, in: Circle().inset(by: -5))
            .overlay { Circle().inset(by: -5).stroke(AngularGradient(colors: [.white, .cyan, .white, .pink.opacity(0.55), .white], center: .center), lineWidth: 1.5) }
            .overlay { Circle().strokeBorder(.white, lineWidth: 2) }
            .shadow(color: ObsidianGlass.restrainedShadow, radius: 6)
    }

    private func heroContent(_ item: PlaybackHistoryItem?) -> some View {
        let arrangement = viewport.tablet
            ? AnyLayout(ZStackLayout(alignment: .trailing))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
        return arrangement {
            heroArtwork(item)
                .frame(width: viewport.mode == .stacked ? nil : viewport.heroWidth)
                .mask {
                    LinearGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .white, location: 0.065),
                        .init(color: .white, location: 0.92),
                        .init(color: .clear, location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                }
                .accessibilityHidden(true)
                .overlay(alignment: .bottom) {
                    if let item, let progress = item.progress, progress.isFinite {
                        Group {
                            if let total = item.totalDuration, total.isFinite, total > 1,
                               item.position >= 0, item.position <= total {
                                SapphireScrubber(value: (selectedTime(item) ?? item.position) / total,
                                                 rim: heroRim) { fraction in
                                    pendingResume = (item.contentKey, min(total - 0.5, fraction * total))
                                }
                            } else {
                                SapphireOrbit(progress: progress, rim: heroRim)
                                    .frame(maxHeight: heroRim == nil ? 44 : .infinity)
                            }
                        }
                        .padding(.leading, heroRim == nil ? 58 : 0).padding(.trailing, heroRim == nil ? 104 : 0)
                        .padding(.bottom, heroRim != nil ? 0 : (liveWhale ? 9 : 15))
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    Group {
                        if item == nil {
                            Menu {
                                highlightOptions(nil)
                            } label: {
                                heroLaunchIcon(resuming: false)
                            } primaryAction: {
                                launchHighlight(nil)
                            }
                            .menuIndicator(.hidden)
                            .accessibilityHint("Touch and hold for highlight options")
                        } else {
                            Button { launchHighlight(item) } label: { heroLaunchIcon(resuming: true) }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(item.map { "Resume " + $0.title } ?? ("Open " + (channelApps.first?.name ?? "app settings"))))
                    .padding(.trailing, 24).padding(.bottom, 7)
                }
                .padding(.horizontal, viewport.mode == .stacked ? -homePadding : 0)
                .padding(.top, isSearchPresented || viewport.mode != .stacked ? 0 : -14)
                .frame(maxWidth: .infinity, alignment: viewport.tablet ? .trailing : .center)
            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    // Featured title in the reference's heavy uppercase display style. Long titles did not fit
                    // one line even at the old 0.55 scale ("A SHORT VIDEO TO CONT…", simulator), so the size
                    // steps down and the last resort wraps to two lines.
                    let title = item?.title ?? String(localized: "Sapphire")
                    ViewThatFits(in: .horizontal) {
                        featuredTitle(title, item == nil ? .title : .largeTitle, lines: 1)
                        if item != nil { featuredTitle(title, .title, lines: 1) }
                        featuredTitle(title, .title2, lines: 1)
                        featuredTitle(title, .title2, lines: 2)
                    }
                    if item == nil {
                        Text(channelApps.first.map { "Open " + $0.name } ?? "Manage platforms")
                            .font(.subheadline).foregroundStyle(ObsidianGlass.secondaryText)
                    }
                    if let item {
                        // "Provider • 2:11 left", the reference's metadata line, from real history only.
                        HStack(spacing: 5) {
                            Text(ruleStore.platform(id: item.platformID)?.name ?? item.platformID)
                            if let start = selectedTime(item) {
                                Text(verbatim: "•").accessibilityHidden(true)
                                Text("Start at \(Duration.seconds(start).formatted(.time(pattern: .minuteSecond)))")
                            } else if let seconds = item.remainingDuration, seconds.isFinite, seconds > 0 {
                                Text(verbatim: "•").accessibilityHidden(true)
                                Text("\(Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))) left")
                            }
                        }
                        .font(.footnote)
                        .lineLimit(1)
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                Spacer(minLength: item == nil ? 60 : 2)
                if let item {
                    let saved = watchLaterItems.contains { $0.canonicalKey == item.contentKey }
                    Button {
                        if saved { shelf = .saved } else { addToWatchlist(item) }
                    } label: {
                        Image(systemName: saved ? "bookmark.fill" : "bookmark")
                            .font(.system(size: 16, weight: .medium))
                            .frame(width: 30, height: 30)
                            .obsidianGlassSurface(cornerRadius: 10)
                            .frame(width: Layout.minTap, height: Layout.minTap)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(saved ? "Open Watch Later" : "Add to Watch Later")
                }
                if item != nil {
                    Menu {
                        highlightOptions(item)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 19))
                            .frame(width: Layout.minTap, height: Layout.minTap)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Highlight options")
                }
            }
            .foregroundStyle(ObsidianGlass.primaryText)
            .padding(.leading, viewport.tablet ? 24 : 7)
            .padding(.top, viewport.tablet ? 0 : (item == nil && viewport.mode == .stacked ? -24 : -10))
            .padding(.trailing, viewport.tablet ? viewport.heroWidth : 0)
            .padding(.bottom, viewport.phoneWide ? 8 : 0)
        }
        .background {
            if viewport.mode != .stacked {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(LinearGradient(colors: [ObsidianGlass.panel.opacity(0.85),
                        ObsidianGlass.cyan.opacity(0.09), ObsidianGlass.purple.opacity(0.12)],
                        startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay { RoundedRectangle(cornerRadius: 30).strokeBorder(ObsidianGlass.hairline) }
            }
        }
        #if os(iOS)
        .overlay(alignment: .topLeading) {
            Button {
                presentHeroPreview(item)
            } label: {
                Label("3D Preview", systemImage: "cube.transparent.fill")
                    .font(.caption.bold())
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .obsidianGlassSurface(cornerRadius: 18)
                    .frame(minHeight: Layout.minTap)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.leading, viewport.tablet ? 20 : 4)
            .padding(.top, viewport.tablet ? 12 : 0)
        }
        #endif
    }

    private var channelPicker: some View {
        ViewThatFits(in: .horizontal) {
            channelButtons(in: fixedSelection)
            ScrollView(.horizontal) {
                channelButtons(in: scrollingSelection)
            }
            .scrollIndicators(.hidden)
        }
        .padding(4)
        .obsidianGlassSurface(cornerRadius: 26)
        .overlay { Capsule().strokeBorder(.white.opacity(0.72), lineWidth: 1).allowsHitTesting(false) }
        .contentShape(Rectangle())
        .padding(.bottom, 6)
    }

    private var simpleChannels: Bool {
        reducedEffects || reduceTransparency || contrast == .increased
    }

    private func channelButtons(in channelSelection: Namespace.ID) -> some View {
        HStack(spacing: 1) {
            ForEach(Channel.allCases, id: \.self) { entry in
                let selected = entry == channel
                Button {
                    channel = entry
                    showAllApps = false
                    launcherDestination = nil
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: entry.icon).accessibilityHidden(true)
                        Text(LocalizedStringKey(entry.rawValue))
                    }
                    .font(.caption.weight(.semibold))
                    .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 7)
                    .frame(maxWidth: .infinity, minHeight: Layout.minTap)
                    .foregroundStyle(selected ? Color.white : ObsidianGlass.primaryText)
                    .background {
                        if selected {
                            if simpleChannels {
                                Capsule().fill(ObsidianGlass.cyan)
                            } else {
                                Capsule()
                                    .fill(LinearGradient(colors: [Color(red: 0.02, green: 0.42, blue: 1),
                                                                Color(red: 0.02, green: 0.18, blue: 0.83),
                                                                Color(red: 0, green: 0.35, blue: 0.98)],
                                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .overlay {
                                        Capsule().strokeBorder(SpatialCard.spectrum, lineWidth: 1.2)
                                        Capsule().inset(by: 2).strokeBorder(
                                            LinearGradient(colors: [.white.opacity(0.65), .clear, .cyan.opacity(0.5)],
                                                           startPoint: .top, endPoint: .bottom), lineWidth: 1)
                                    }
                                    .shadow(color: .blue.opacity(0.26), radius: 4, y: 2)
                                    .matchedGeometryEffect(id: "channel", in: channelSelection)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .animation(reduceMotion || simpleChannels ? nil : .spring(response: 0.3, dampingFraction: 0.86),
                   value: channel)
    }

    private var statusStrip: some View {
        HStack(spacing: 6) {
            Button { selectAppTab(.filters) } label: {
                Label(protectionSummary.state == .active ? "Protected" : protectionSummary.title, systemImage: protectionSummary.symbol)
            }
            .accessibilityLabel(Text(protectionSummary.accessibilityDetail))
            Spacer(minLength: 0)
            Button { selectAppTab(.stats) } label: {
                Label(String(insights.totalHidden), systemImage: "chart.bar.fill")
            }
            .accessibilityLabel("\(insights.totalHidden) feed items hidden in the last seven days")
            Spacer(minLength: 0)
            Button { showFocusControls = true } label: {
                HStack(spacing: 4) {
                    Label("Focus", systemImage: "moon.fill")
                    Image(systemName: focus.isActive ? "checkmark.circle.fill" : "chevron.right")
                }
            }
            .accessibilityValue(focus.isActive ? Text("On") : Text("Off"))
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(SapphireStatusButton())
        .padding(.horizontal, 12)
        .obsidianGlassSurface(cornerRadius: 24)
    }

    private var quickApps: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("My apps").font(.title3.weight(.heavy)).foregroundStyle(ObsidianGlass.primaryText)
                QuietModeMenu()
                Spacer()
                Button {
                    channel = .all
                    platformCategory = "all"
                    launcherDestination = .all
                    showAllApps.toggle()
                } label: {
                    // 44 pt hit area inside the label; a frame outside the button didn't enlarge it.
                    Text(showAllApps ? "Close" : "All apps ↗")
                        .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                        .contentShape(Rectangle())
                }.font(.subheadline.bold())
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            if channelApps.isEmpty {
                Button("Manage platforms") { showPlatforms = true }
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 8) {
                        ForEach(channelApps, id: \.id) { app in
                            Button { open(app) } label: {
                                PlatformBrandIcon(platformID: app.id, size: viewport.tablet ? 44 : 32)
                                    .frame(maxWidth: .infinity, minHeight: 52)
                                    .crystalTile(tint: PlatformAccentProvider.color(for: app.id))
                            }
                            .containerRelativeFrame(.horizontal) { width, _ in
                                max(44, (width - 8 * (viewport.appCount - 1)) / viewport.appCount)
                            }
                            .buttonStyle(CrystalPressStyle()).accessibilityLabel(Text(app.name))
                            .contextMenu {
                                #if os(iOS)
                                if SapphireExhibit(app.id) != nil || Channel.listen.includes(app.id) || app.id == "youtube" {
                                    Button("3D Preview", systemImage: "cube.transparent") {
                                        preview3D = SapphirePreview(title: app.name, artwork: "SapphireHero",
                                            whale: app.id == "youtube", headphones: Channel.listen.includes(app.id),
                                            exhibit: SapphireExhibit(app.id))
                                    }
                                }
                                #endif
                                Button("Manage favorites", systemImage: "star", action: { showFavoritePicker = true })
                                Button("Edit Home", systemImage: "slider.horizontal.3", action: { showEditHome = true })
                            }
                            .accessibilityFocused($accessibilityFocusedPlatformID, equals: showAllApps ? "shortcut." + app.id : app.id)
                        }
                    }
                    // Room for the tiles' thickness and ground reflection.
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                .id(channel)
            }
        }
    }

    @State private var showAllApps = false

    private var layout: HomeAppearance.PlatformLayout {
        HomeAppearance.PlatformLayout(rawValue: platformLayout) ?? .grid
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

    /// Categories holding at least one switched-on platform, in `PlatformCategory` order.
    private var availableCategories: [PlatformCategory] {
        let present = Set(enabled.map { PlatformCategory.of($0.id) })
        return PlatformCategory.allCases.filter(present.contains)
    }

    /// The grid's platforms under the selected capsule. A stale selection (its last platform switched off)
    /// shows everything rather than an empty grid.
    private var gridPlatforms: [Platform] {
        guard search.isEmpty, let category = PlatformCategory(rawValue: platformCategory),
              availableCategories.contains(category) else { return shownPlatforms }
        return shownPlatforms.filter { PlatformCategory.of($0.id) == category }
    }

    /// Real filter protection for the dashboard: each switched-on platform's filter switches.
    private var protectionSummary: HomeProtectionSummary {
        HomeProtectionSummary.current(settings, rules: ruleStore)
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

    /// Detailed View: two cards to a row on iPhone; larger text sizes get fewer, wider cards.
    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 180 : 150), spacing: Space.s8)]
    }

    /// Compact grid: four app icons across a standard iPhone, more on wider windows, fewer at large text.
    private var appColumns: [GridItem] {
        [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 120 : 74), spacing: Space.s8, alignment: .top)]
    }

    /// Home's horizontal margin.
    private let homePadding: CGFloat = 16

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ObsidianHomeHeader(
                        modes: viewport.mode != .stacked && !enabled.isEmpty && search.isEmpty ? AnyView(channelPicker) : nil,
                        isSearching: isSearchPresented,
                        search: $search,
                        searchFocused: $isSearchFocused,
                        toggleSearch: {
                            withAnimation(Motion.gentle) {
                                isSearchPresented.toggle()
                                isSearchFocused = isSearchPresented
                                if !isSearchPresented { search = "" }
                            }
                        },
                        openNotifications: { showNotifications = true },
                        openProfile: { showProfile = true }
                    )
                    if search.isEmpty && !enabled.isEmpty {
                        let split = viewport.phoneWide && showHomeHero && !highlightsCollapsed && !showAllApps
                        let arrangement = split
                            ? AnyLayout(HStackLayout(alignment: .top, spacing: 20))
                            : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                        arrangement {
                            if showHomeHero { sapphireHero.frame(maxWidth: .infinity) }
                            VStack(alignment: .leading, spacing: 8) {
                                if viewport.mode == .stacked { channelPicker }
                                quickApps
                                if showAllApps {
                                    if showHomeFavorites { favoritesRow }
                                    allPlatformsSection
                                } else if showHomeContinueWatching && !channelHistory.isEmpty {
                                    continueWatchingSection
                                } else if !channelApps.isEmpty {
                                    discoveryShelf
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        if viewport.mode == .tablet && showHomeRecents && showHomeContinueWatching && !showAllApps {
                            recentlyPlayed
                        }
                        if showHomeDashboard && viewport.mode != .sidebar {
                            if dynamicTypeSize >= .xxLarge {
                                QuickStatusDashboard(
                                    protection: protectionSummary,
                                    savedCount: watchLaterItems.count,
                                    hiddenThisWeek: insights.totalHidden,
                                    openProtection: { selectAppTab(.filters) },
                                    openFocus: { showFocusControls = true },
                                    openSaved: { shelf = .saved },
                                    openStats: { selectAppTab(.stats) }
                                )
                            } else {
                                statusStrip
                            }
                        }
                    }
                    if showFocusModeCard && focus.isEnabled {
                        FocusModeHero { showFocusControls = true }
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    }
                    if showHomeResumeCard, search.isEmpty, let platform = platformToResume {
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
                            history: playbackHistory,
                            resumeHistory: { openHistory($0) },
                            openPlatform: { open($0) },
                            openSearch: { open($0, at: $1, searchQuery: $2) },
                            openVideo: { open($0, at: $1) },
                            openCollection: {
                                searchCollection = $0
                                showSavedLibrary = true
                            }
                        )
                    } else if enabled.isEmpty, let mode = modes.active, settings.contains(where: \.isEnabled) {
                        ContentUnavailableView {
                            Label("No apps in \(mode.name)", systemImage: mode.symbol)
                        } description: {
                            Text("None of your apps belong to this mode.")
                        } actions: {
                            QuietModeMenu()
                        }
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
                        if showHomeSavedLibrary && !watchLaterItems.isEmpty { watchLaterSection }
                        if showAllApps && showHomeSavedLibrary { savedLibraryLink }
                        if showHomeSavedLibrary && !savedCollections.isEmpty {
                            SavedCollectionsHomeSection(collections: savedCollections) { collection in
                                searchCollection = collection
                                showSavedLibrary = true
                            }
                        }
                        if showAllApps && showHomeRecents && !recents.isEmpty { recentRow }
                        if showHomeRecommendations && !shownPicks.isEmpty { recommendations }
                        if showHomeInsights { InsightsCard() }
                    }
                }
                .padding(.horizontal, homePadding)
                .frame(maxWidth: viewport.mode == .stacked ? 720 : .infinity)
                .frame(maxWidth: .infinity)
            }
            .inactiveTabAccessibilityGate()
            // The floating dock overlays the tab's page (UIKit hosts it outside this page's safe area), so the
            // scroll content reserves its height, plus the mini-player's when one is showing, so the last row can
            // scroll fully above both.
            .contentMargins(.bottom, UnifiedFooterMetrics.scrollContentClearance + (session.isMinimized ? HomeScreen.miniPlayerClearance : 0),
                            for: .scrollContent)
            .contentMargins(.top, 0, for: .scrollContent)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .background {
                ObsidianGlassBackground()
                    .accessibilityHidden(true)
            }
            // A backdrop under the status bar so cards scroll beneath it instead of under the clock.
            .safeAreaInset(edge: .top, spacing: 0) {
                Color.clear
                    .frame(height: 0)
                    .background {
                        ObsidianGlass.background.opacity(0.94).ignoresSafeArea(edges: .top)
                    }
                    .overlay(alignment: .top) {
                        LinearGradient(colors: [ObsidianGlass.background.opacity(0.94), .clear],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: 14)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .toolbar(.hidden, for: .navigationBar)
            .task(id: platformToPreload?.id) { await preload(platformToPreload) }
            .animation(Motion.gentle, value: showFocusModeCard)
            .onAppear { takeLauncherDestination() }
            .onChange(of: intentRouter.pendingLauncherDestination) { _, _ in takeLauncherDestination() }
            .onAppear { takeDeepLinkDestination() }
            .onChange(of: intentRouter.pendingDeepLink) { _, _ in takeDeepLinkDestination() }
            .onChange(of: session.focusReturnRequest) { _, _ in
                guard let platformID = session.focusReturnPlatformID,
                      shownPlatforms.contains(where: { $0.id == platformID }) else { return }
                accessibilityFocusedPlatformID = platformID
            }
        }
        #if os(iOS)
        .sheet(item: $preview3D) { preview in
            SapphirePreviewSheet(preview: preview)
        }
        .onChange(of: accounts.map(\.id)) { _, _ in
            pendingResume = nil
            preview3D = nil
        }
        .onChange(of: channelHistory.map(\.contentKey)) { _, _ in
            pendingResume = nil
            if preview3D?.thumbnail != nil { preview3D = nil }
        }
        #endif
        .sheet(isPresented: $showFocusControls) {
            FocusQuickStartSheet()
        }
        .onChange(of: session.playbackSnapshot.generation) { _, _ in
            if session.platform != nil {
                shelf = nil
                showSavedLibrary = false
            }
        }
        .sheet(item: $shelf) { selected in
            NavigationStack {
                LibraryShelfScreen(scope: selected)
                    .toolbar {
                        // The sheet's own way out; the shelf is also pushed inside Library, which has Back.
                        ToolbarItem(placement: .topBarLeading) { Button("Done") { shelf = nil } }
                    }
            }
        }
        .alert("Connect to the internet to continue", isPresented: $showOffline) {
            Button("OK", role: .cancel) {}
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
        .sheet(isPresented: $showNotifications) {
            HomeNotificationsSheet(entries: HomeNotificationsSheet.entries(for: enabled)) { entry in
                open(entry.platform, at: entry.url)
            }
        }
        .sheet(isPresented: $showProfile, onDismiss: {
            guard let choice = profileChoice else { return }
            profileChoice = nil
            switch choice {
            case .editHome: showEditHome = true
            case .library:
                searchCollection = nil
                showSavedLibrary = true
            case .tab(let tab): selectAppTab(tab)
            }
        }) {
            HomeProfileSheet(choice: $profileChoice)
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
            ObsidianSectionHeader(title: "Favorites", symbol: "star.fill", actionTitle: "Edit") {
                showFavoritePicker = true
            }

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
                    HStack(spacing: 10) {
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
                            // Drag a favourite onto another to place it there.
                            .draggable(platform.id)
                            .dropDestination(for: String.self) { ids, _ in
                                guard let moving = ids.first, moving != platform.id else { return false }
                                withAnimation(Motion.gentle) { reorderFavorite(moving, before: platform.id) }
                                return true
                            }
                        }
                        Button { showFavoritePicker = true } label: {
                            VStack(spacing: Space.s4) {
                                Image(systemName: "plus")
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(ObsidianGlass.cyan)
                                Text("Add")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(ObsidianGlass.secondaryText)
                            }
                            .frame(width: 72, height: dynamicTypeSize.isAccessibilitySize ? 120 : (dynamicTypeSize >= .xxLarge ? 100 : 85))
                            .obsidianGlassSurface(cornerRadius: 18, ambientColor: ObsidianGlass.cyan)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Add or manage favorites")
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
        }
    }

    /// Moves a favourite to another's place. Only favourites' existing sort positions are reshuffled, so the
    /// order of every other platform stays as it was.
    private func reorderFavorite(_ movingID: String, before targetID: String) {
        let ids = favorites.map(\.id)
        let reordered = HomeFavoriteOrder.reordered(ids, moving: movingID, to: targetID)
        guard reordered != ids else { return }
        let slots = ids.compactMap { id in settings.first { $0.platformID == id }?.sortOrder }.sorted()
        guard slots.count == reordered.count else { return }
        for (id, slot) in zip(reordered, slots) {
            settings.first { $0.platformID == id }?.sortOrder = slot
        }
        context.saveLoggingFailure()
    }

    private var platformLayoutMenu: some View {
        Menu {
            Picker("Layout", selection: $platformLayout) {
                ForEach(HomeAppearance.PlatformLayout.allCases) { option in
                    Label(option.title, systemImage: option.symbol).tag(option.rawValue)
                }
            }
        } label: {
            Image(systemName: layout.symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ObsidianGlass.secondaryText)
                .frame(width: Layout.minTap, height: Layout.minTap)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Platform layout")
        .accessibilityValue(Text(layout.title))
    }

    private var allPlatformsSection: some View {
        VStack(alignment: .leading, spacing: Space.s12) {
            // At accessibility sizes the title keeps the full width and its actions move to a row below.
            if dynamicTypeSize.isAccessibilitySize {
                ObsidianSectionHeader(title: "All Platforms", symbol: "square.grid.2x2.fill")
                HStack(spacing: Space.s4) {
                    Button("Manage") { showPlatforms = true }
                        .font(.subheadline)
                        .foregroundStyle(ObsidianGlass.cyan)
                    Spacer(minLength: 0)
                    platformLayoutMenu
                }
            } else {
                HStack(spacing: Space.s4) {
                    ObsidianSectionHeader(title: "All Platforms", symbol: "square.grid.2x2.fill", actionTitle: "Manage") {
                        showPlatforms = true
                    }
                    platformLayoutMenu
                }
            }
            if search.isEmpty && availableCategories.count > 1 {
                PlatformCategorySelector(categories: availableCategories, selection: $platformCategory)
            }
            platformGrid
        }
    }

    private func moveFavorite(_ platform: Platform, by offset: Int) {
        guard let source = favorites.firstIndex(where: { $0.id == platform.id }) else { return }
        let destination = source + offset
        guard favorites.indices.contains(destination),
              let current = setting(for: platform),
              let other = setting(for: favorites[destination]) else { return }
        (current.sortOrder, other.sortOrder) = (other.sortOrder, current.sortOrder)
        context.saveLoggingFailure()
    }

    @ViewBuilder
    private var platformGrid: some View {
        if shownPlatforms.isEmpty {
            Text("No platforms match “\(search)”.")
                .font(TypeRole.body)
                .foregroundStyle(Theme.color.textMuted)
        } else {
            // Grouped by category; within each group the person's own order still applies.
            VStack(alignment: .leading, spacing: Space.s16) {
                ForEach(PlatformCategory.grouped(gridPlatforms, platformID: \.id), id: \.category) { group in
                    VStack(alignment: .leading, spacing: Space.s8) {
                        Label {
                            Text(group.category.title).foregroundStyle(ObsidianGlass.secondaryText)
                        } icon: {
                            Image(systemName: group.category.symbol).foregroundStyle(ObsidianGlass.cyan)
                        }
                        .font(TypeRole.footnote.weight(.semibold))
                        .accessibilityAddTraits(.isHeader)
                        switch layout {
                        case .grid:
                            LazyVGrid(columns: appColumns, spacing: Space.s16) {
                                ForEach(group.items) { platform in
                                    let setting = setting(for: platform)
                                    PlatformAppTile(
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
                        case .detailed:
                            LazyVGrid(columns: gridColumns, spacing: Space.s12) {
                                ForEach(group.items) { platform in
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
                    // Each category is one Sapphire glass group.
                    .padding(Space.s12)
                    .obsidianGlassSurface(cornerRadius: Radius.lg)
                }
            }
        }
    }

    private var recentTracks: [PlaybackHistoryItem] {
        let ids = Set(channelApps.map(\.id))
        var seen = Set<String>()
        var tracks: [PlaybackHistoryItem] = []
        for item in playbackHistory {
            guard ids.contains(item.platformID), Channel.listen.includes(item.platformID),
                  item.position.isFinite, item.position >= 0, item.url != nil,
                  seen.insert(item.contentKey).inserted else { continue }
            tracks.append(item)
            if tracks.count == 4 { break }
        }
        return tracks
    }

    @ViewBuilder private var recentlyPlayed: some View {
        let tracks = recentTracks
        if !tracks.isEmpty {
            ObsidianSectionHeader(title: "Recently played", symbol: "headphones", actionTitle: "See All") {
                shelf = .smart(.recentlyPlayed)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                ForEach(tracks) { item in
                    Button { openHistory(item) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Color.clear.aspectRatio(1.6, contentMode: .fit)
                                .overlay {
                                    AsyncImage(url: item.thumbnailURL) { image in
                                        image.resizable().scaledToFill()
                                    } placeholder: {
                                        PlatformBrandIcon(platformID: item.platformID, size: 44)
                                    }
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            Text(verbatim: item.title).font(.subheadline.bold()).lineLimit(1)
                        }
                        .padding(8).obsidianGlassSurface(cornerRadius: 20)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var recentRow: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            Label {
                Text("Recently Used")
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
                            RecentChip(platform: platform, isSelected: recents.first?.id == platform.id) { open(platform) }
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
            ObsidianSectionHeader(title: "Watch Later", symbol: "bookmark", actionTitle: "See All") {
                shelf = .saved
            }
            ScrollView(.horizontal) {
                LazyHStack(spacing: Space.s8) {
                    ForEach(watchLaterItems.prefix(8)) { item in
                        let history = playbackHistory.first { $0.contentKey == item.canonicalKey }
                        ObsidianWatchLaterCard(
                            title: item.title,
                            platformName: ruleStore.platform(id: item.platformID)?.name ?? item.platformID,
                            platformID: item.platformID,
                            platformSymbol: ruleStore.platform(id: item.platformID)?.symbol ?? "play.rectangle.fill",
                            thumbnailURL: history?.thumbnailURL,
                            duration: history?.totalDuration,
                            open: {
                                guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
                                open(platform, at: url)
                            },
                            remove: {
                                for membership in memberships where membership.itemKey == item.canonicalKey {
                                    context.delete(membership)
                                }
                                context.delete(item)
                                context.saveLoggingFailure()
                            }
                        )
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    /// Without history use real provider shortcuts, with no invented playback position.
    private var discoveryShelf: some View {
        let cards = Array(channelApps.prefix(viewport.cardCount))
        return VStack(alignment: .leading, spacing: 8) {
            Text("Explore").font(.title3.bold()).foregroundStyle(ObsidianGlass.primaryText)
            // The tilt projects past each card's frame, so keep the cards inside the screen margins
            // and apart; a single card stays one column wide instead of overflowing the screen.
            HStack(spacing: 26) {
                ForEach(cards, id: \.id) { app in
                    let first = app.id == cards.first?.id
                    let side: SpatialCardSide = first ? .leading : .trailing
                    Button { open(app) } label: {
                        Color.clear
                            .aspectRatio(1.55, contentMode: .fit)
                            .overlay {
                                Image(first ? "SapphireRail" : "SapphireOrbitArt")
                                    .resizable().scaledToFill()
                            }
                            .overlay {
                                LinearGradient(colors: [.clear, .black.opacity(0.68)], startPoint: .center, endPoint: .bottom)
                            }
                            .overlay(alignment: .topLeading) {
                                PlatformBrandIcon(platformID: app.id, size: 24).padding(9)
                            }
                            .overlay(alignment: .bottomLeading) {
                                Text(app.name).font(.headline.bold()).foregroundStyle(.white)
                                    .lineLimit(2).minimumScaleFactor(0.8).padding(10)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(.white.opacity(0.88), lineWidth: 1.5)
                            }
                            .shadow(color: ObsidianGlass.restrainedShadow, radius: 5, y: 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("Open " + app.name))
                    #if os(iOS)
                    .overlay(alignment: .topTrailing) {
                        SapphirePreviewButton(preview: SapphirePreview(title: app.name,
                            artwork: first ? "SapphireRail" : "SapphireOrbitArt",
                            whale: app.id == "youtube", headphones: Channel.listen.includes(app.id),
                            exhibit: SapphireExhibit(app.id)), selection: $preview3D)
                            .padding(.trailing, 4)
                    }
                    #endif
                    .spatialCard(side,
                                 tint: PlatformAccentProvider.color(for: app.id))
                }
                ForEach(cards.count..<viewport.cardCount, id: \.self) { _ in
                    Color.clear.aspectRatio(1.55, contentMode: .fit).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 10)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// Real playback history only; the section is left out until something has been started.
    @ViewBuilder
    private var continueWatchingSection: some View {
        let resumable = channelHistory
        if !resumable.isEmpty {
            VStack(alignment: .leading, spacing: Space.s8) {
                ObsidianSectionHeader(title: "Continue", symbol: "play.circle.fill", actionTitle: "See All") {
                    shelf = .resume
                }
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 24) {
                        ForEach(Array(resumable.enumerated()), id: \.element.id) { index, item in
                            let isSaved = watchLaterItems.contains { $0.canonicalKey == item.contentKey }
                            ObsidianContinueWatchingCard(
                                title: item.title,
                                creator: item.creatorName,
                                platformName: ruleStore.platform(id: item.platformID)?.name ?? item.platformID,
                                platformID: item.platformID,
                                platformSymbol: ruleStore.platform(id: item.platformID)?.symbol ?? "play.rectangle.fill",
                                thumbnailURL: item.thumbnailURL,
                                progress: item.progress,
                                remainingDuration: item.remainingDuration,
                                resume: { openHistory(item) },
                                restart: {
                                    guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
                                    open(platform, at: url)
                                },
                                remove: {
                                    context.delete(item)
                                    context.saveLoggingFailure()
                                },
                                addToWatchlist: isSaved ? nil : { addToWatchlist(item) },
                                fallbackImage: item.contentKey == resumable.first?.contentKey ? "SapphireRail" : "SapphireOrbitArt"
                            )
                            #if os(iOS)
                            .overlay(alignment: .topLeading) {
                                SapphirePreviewButton(preview: SapphirePreview(title: item.title,
                                    artwork: item.contentKey == resumable.first?.contentKey ? "SapphireRail" : "SapphireOrbitArt",
                                    thumbnail: item.thumbnailURL, headphones: Channel.listen.includes(item.platformID),
                                    exhibit: SapphireExhibit(item.platformID)), selection: $preview3D)
                                    .padding(.leading, 4)
                            }
                            #endif
                            .spatialCard(SpatialCardSide(index: index), tint: PlatformAccentProvider.color(for: item.platformID))
                            .dynamicTypeSize(...DynamicTypeSize.xLarge)
                            .containerRelativeFrame(.horizontal, count: viewport.cardCount, span: 1, spacing: 24)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
        }
    }

    /// Saves a history entry to Watch Later through the same link validation the player uses.
    private func addToWatchlist(_ item: PlaybackHistoryItem) {
        guard let url = item.url,
              let link = WatchLaterLinkValidator.validate(url, platforms: ruleStore.platforms),
              !watchLaterItems.contains(where: { $0.canonicalKey == link.canonicalKey }) else { return }
        let record = WatchLaterItem(canonicalKey: link.canonicalKey, platformID: link.platformID, url: link.url, title: item.title)
        record.thumbnailURLString = item.thumbnailURL?.absoluteString
        record.creatorName = item.creatorName
        record.totalDuration = item.totalDuration
        context.insert(record)
        context.saveLoggingFailure()
    }

    private func openHistory(_ item: PlaybackHistoryItem, start: Double? = nil) {
        guard connectivity.isOnline else { showOffline = true; return }
        guard let platform = ruleStore.platform(id: item.platformID), let url = item.url else { return }
        guard !(focus.isActive && focus.blocksPlatforms) else { showBlockedMessage = true; return }
        isSearchFocused = false
        guard !PlaybackHistoryItem.visible([item], accounts: accounts).isEmpty else { return }
        guard item.position.isFinite, item.position >= 0 else { return }
        setting(for: platform)?.lastOpenedAt = .now
        session.open(platform, at: url, resumePosition: start ?? item.position, resumeShouldPlay: start != nil || item.wasPlaying,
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
                        .font(.caption2)
                        .foregroundStyle(Theme.color.textMuted)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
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
            .padding(.horizontal, Space.s12)
            .padding(.vertical, Space.s8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: 60)
        .obsidianGlassSurface(cornerRadius: Radius.lg, ambientColor: ObsidianGlass.cyan)
    }

    private var emptyState: some View {
        VStack(spacing: Space.s16) {
            EmptyState(symbol: "square.grid.2x2", title: "Nothing here yet",
                       message: "Choose the platforms you want to open from QuietFeed.",
                       actionTitle: "Add platforms", action: { showPlatforms = true })
        }
        .padding(Space.s16)
        .background(ObsidianGlass.panel.opacity(1), in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(ObsidianGlass.hairline)
        }
    }

    /// Starts loading `platform`'s home in the background, in its signed-in account. Waits a
    /// moment first, so launch and closing a page stay smooth, and skips a first visit (no
    /// account yet; opening it creates one).
    private func preload(_ platform: Platform?) async {
        let preferences = BrowserSessionPreferences()
        guard preferences.allowsPrewarming,
              !ProcessInfo.processInfo.isLowPowerModeEnabled,
              let platform,
              session.preloadedPlatformID != platform.id else { return }
        // Give launch and a just-closed player time to settle before asking WebKit for another
        // process. Reopening the parked platform remains instant through PlayerSession.
        try? await Task.sleep(for: .seconds(3))
        guard !Task.isCancelled, session.platform == nil,
              let account = accounts.first(where: { $0.platformID == platform.id && $0.isActive }) else { return }
        let toggles = setting(for: platform)?.ruleToggles ?? [:]
        let startURL = setting(for: platform)?.preferredStartURL(for: platform)
        let model = WebModel(
            platform: platform,
            dataStoreID: account.id,
            rules: ruleStore.enabledRules(for: platform.id, toggles: toggles),
            startURL: startURL,
            insights: insights,
            approvedChannels: approvedChannels
        )
        session.recordWebViewCreation()
        session.preload(model)
    }

    private func open(_ platform: Platform, at url: URL? = nil, searchQuery: String? = nil) {
        guard !(focus.isActive && focus.blocksPlatforms) else {
            showBlockedMessage = true
            return
        }
        guard searchQuery == nil || connectivity.isOnline else { showOffline = true; return }
        // The search keyboard must not carry over onto the provider page, where it shrinks the web view.
        isSearchFocused = false
        setting(for: platform)?.lastOpenedAt = .now
        let destination = url ?? (session.platform?.id == platform.id
            ? nil
            : setting(for: platform)?.preferredStartURL(for: platform))
        withAnimation(Motion.gentle) {
            session.open(platform, at: destination, returnFocusToPlatformID: platform.id, isSearch: searchQuery != nil)
        }
    }

    private func takeLauncherDestination() {
        guard let destination = intentRouter.pendingLauncherDestination else { return }
        channel = .all
        showAllApps = true
        launcherDestination = destination
        intentRouter.pendingLauncherDestination = nil
    }

    private func takeDeepLinkDestination() {
        guard let route = intentRouter.pendingDeepLink else { return }
        channel = .all
        switch route {
        case .home:
            showAllApps = false
            launcherDestination = nil
        case .watchLater: shelf = .saved
        case .continueWatching: shelf = .resume
        case .history: shelf = .smart(.recentlyPlayed)
        case .library, .librarySearch:
            searchCollection = nil
            showSavedLibrary = true
        case .collection(let id):
            guard let collection = savedCollections.first(where: { $0.id == id }) else {
                intentRouter.pendingDeepLink = nil
                return
            }
            searchCollection = collection
            showSavedLibrary = true
        case .favorites:
            showAllApps = true
            launcherDestination = .favorites
        case .recents:
            showAllApps = true
            launcherDestination = .recents
        case .allPlatforms:
            showAllApps = true
            launcherDestination = .all
        case .platform, .resumeMedia, .widgetSettings, .automationSettings, .statistics,
             .platformSessions, .platformSearch, .filterPreset:
            return
        }
        intentRouter.pendingDeepLink = nil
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
            FavoriteBrandCard(platform: platform)
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Side by side normally; stacked at accessibility sizes so each button gets the full width.
    private var buttonLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Space.s8))
            : AnyLayout(HStackLayout(spacing: Space.s8))
    }

    var body: some View {
        GlassSectionCard("Pick up where you left off", symbol: "arrow.uturn.forward.circle") {
            Text("\(platform.name) was open when QuietFeed last closed.")
                .font(TypeRole.footnote)
                .foregroundStyle(Theme.color.textMuted)
            buttonLayout {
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
    @AppStorage("homePinnedCollection") private var pinnedID = ""

    private var ordered: [SavedCollection] {
        guard let pinned = collections.first(where: { $0.id.uuidString == pinnedID }) else { return collections }
        return [pinned] + collections.filter { $0.id != pinned.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            Label("Collections", systemImage: "rectangle.stack.fill")
                .font(TypeRole.headline)
                .accessibilityAddTraits(.isHeader)

            ScrollView(.horizontal) {
                LazyHStack(spacing: Space.s8) {
                    ForEach(ordered) { collection in
                        Button {
                            QuietHaptics.selection()
                            open(collection)
                        } label: {
                            Label(collection.name, systemImage: pinnedID == collection.id.uuidString ? "pin.fill" : collection.symbolName)
                                .font(TypeRole.footnote.weight(.semibold))
                                .padding(.horizontal, Space.s12)
                                .frame(minHeight: Layout.minTap)
                        }
                        .buttonStyle(.plain)
                        .glassEffect(.regular.interactive(), in: .capsule)
                        .contextMenu {
                            if pinnedID == collection.id.uuidString {
                                Button("Unpin", systemImage: "pin.slash") { pinnedID = "" }
                            } else {
                                Button("Pin First on Home", systemImage: "pin") { pinnedID = collection.id.uuidString }
                            }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}

struct FocusQuickStartSheet: View {
    @Environment(FocusSessionStore.self) private var focus
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: Space.s20) {
                // The same shield hero as Blocking, driven by the real session state.
                SapphireShieldHero(progress: focus.isActive ? 1 : (focus.isEnabled ? 0.35 : 0), active: focus.isActive)
                if focus.isActive {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(Duration.seconds(focus.remaining(at: context.date)), format: .time(pattern: .minuteSecond))
                            .font(TypeRole.stat)
                            .foregroundStyle(ObsidianGlass.cyan)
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
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }
}

#Preview("Home: platforms by category") { HomeScreen().previewEnvironment(enabledCount: 40) }


private struct SapphireStatusButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(ObsidianGlass.primaryText)
            .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

extension HomeProtectionSummary {
    @MainActor static func current(_ settings: [PlatformSetting], rules ruleStore: RuleStore) -> Self {
        HomeProtectionSummary(settings.filter(\.isEnabled).map { setting in
            let toggles = ruleStore.toggles(for: setting.platformID)
            return .init(on: toggles.count { setting.ruleToggles[$0.key] ?? $0.defaultOn }, total: toggles.count)
        })
    }
}
