import SwiftData
import SwiftUI
import WebKit
#if canImport(UIKit)
import UIKit
#endif

/// The compact in-app video surface, separate from native iOS Picture in Picture.
private enum MiniPlayer {
    /// A compact 16:9 card that shows the active video without webpage chrome.
    static let preferredWidth: CGFloat = 184
    static let margin: CGFloat = 12
    /// Keeps a top-corner card below QuietFeed's navigation title and search controls.
    static let topClearance: CGFloat = 110
    /// Keeps the bottom corners clear of the tab bar.
    static let tabBarClearance: CGFloat = 84
}

/// S07 and S08: a platform's own website with the switched-on filters applied.
/// S09: when the page is one reel a friend sent, the bar turns into "Back to chat".
/// The same view is the mini-player: shrinking only changes its frame, so the web view,
/// and whatever it's playing, carries on.
struct PlatformScreen: View {
    let platform: Platform
    /// A page to open instead of the platform's home, such as a recommended search.
    var startURL: URL? = nil
    var resumePosition: Double? = nil
    var resumeShouldPlay = false

    @Environment(RuleStore.self) private var ruleStore
    @Environment(PlayerSession.self) private var session
    @Environment(WeeklyInsightsStore.self) private var insights
    @Environment(UsageStore.self) private var usage
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(IntentRouter.self) private var intentRouter
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var settings: [PlatformSetting]
    @Query private var accounts: [Account]
    @Query private var watchLaterItems: [WatchLaterItem]
    @State private var model: WebModel?
    @State private var accountLabel: String?
    @State private var showQuickPost = false
    @State private var showAccounts = false
    @State private var miniCorner = MiniCorner()
    @State private var miniDrag: CGSize = .zero
    @State private var filtersPaused = false
    @State private var showDiagnostics = false
    @State private var showFilters = false
    @State private var showSessions = false
    @State private var showSearch = false
    @State private var showPlatformSwitcher = false
    @State private var miniControlsShown = false
    @State private var miniControlsHideTask: Task<Void, Never>?
    @State private var showNowPlaying = false
    @State private var saveFeedback: SaveFeedback?
    @State private var pictureInPictureExplanation: String?
    @State private var miniPlayerExplanation: String?
    @AccessibilityFocusState private var accessibilityFocus: BrowserAccessibilityFocus?

    private enum BrowserAccessibilityFocus: Hashable {
        case browserControls
        case miniPlayer
    }

    private struct SaveFeedback {
        let kind: BannerKind
        let text: String
        var canRetry = false
    }

    /// Which corner of the screen the mini-player rests in.
    private struct MiniCorner: Equatable {
        var isTop = false
        var isLeading = false
    }

    /// The platform switches enabled on the Filters screen.
    private var enabledKeys: Set<String> {
        Set(ruleStore.enabledRules(for: platform.id, toggles: toggles).map(\.key))
    }
    private var hidesHeader: Bool { enabledKeys.contains("hide_header") }
    private var hidesFooter: Bool { enabledKeys.contains("hide_footer") }

    /// Scrolling down with either switch on lets the page fill the screen edge to edge.
    /// The site's selected bar follows the scroll direction in FilterEngine.js.
    private var isBrowsingFullScreen: Bool {
        !session.isMinimized && (model?.isImmersive ?? false) && (hidesHeader || hidesFooter)
    }

    /// With its header hidden, a platform looks like its own app: the page runs edge to edge on
    /// black, and QuietFeed's Back and Close sit in the site's own top bar, where its logo was,
    /// instead of a strip of their own.
    private var usesSiteBarLayout: Bool { hidesHeader && SiteBarSlot.forPlatform(platform.id) != nil }

    /// True until the page has finished its first load (or after a reload starts).
    private var isPageLoading: Bool {
        guard let model else { return true }
        if case .loading = model.state { return true }
        return false
    }

    private var toggles: [String: Bool] {
        settings.first { $0.platformID == platform.id }?.ruleToggles ?? [:]
    }

    var body: some View {
        GeometryReader { geo in
            let minimized = session.isMinimized
            let videoFullscreen = model?.isVideoFullscreen ?? false
            let miniSize = MiniPlayerLayout.size(
                preferredWidth: MiniPlayer.preferredWidth,
                availableWidth: geo.size.width - MiniPlayer.margin * 2
            )
            // Keep QuietFeed's native browser controls available during normal browsing.
            // Only true fullscreen video hides app chrome.
            let barHidden = !minimized && videoFullscreen
            VStack(spacing: 0) {
                if !minimized && !barHidden {
                    browserTopBar
                    .accessibilityFocused($accessibilityFocus, equals: .browserControls)
                    .gesture(swipeDownToMinimize)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                // With QuietFeed's header hidden, Back and Close sit centred in a slim strip of their
                // own above the page, so they never cover the site's controls. Sites get them inside
                // their own bar instead, and the strip only if that bar still can't be found once the
                // page has loaded; while it loads they float over the blank page, so nothing jumps.
                if barHidden && !videoFullscreen
                    && (!usesSiteBarLayout || (model?.siteNavAnchor == .missing && !isPageLoading)) {
                    FloatingControls(
                        platformName: platform.name,
                        showsBack: (model?.isSingleItem ?? false) || (model?.canGoBack ?? false),
                        backReturnsToChat: model?.isSingleItem ?? false,
                        // Always there, dimmed when unavailable, so it never disappears or
                        // slides in under a tap.
                        keepsBackSlot: true,
                        onBack: { model?.goBack() },
                        onClose: { close() }
                    )
                    .frame(maxWidth: .infinity)
                    .gesture(swipeDownToMinimize)
                }
                ZStack {
                    if let model {
                        WebViewContainer(model: model, colorScheme: colorScheme)
                            .accessibilityHidden(minimized)
                        if !minimized { overlay(for: model) }
                    } else {
                        ProgressView().accessibilityLabel("Loading")
                    }
                    if minimized { miniControls }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom) {
                    if showsPlatformNavigation && !minimized && !videoFullscreen {
                        VStack(spacing: 0) {
                            if platform.id == "youtube_music", let info = session.nowPlaying {
                                YouTubeMusicMiniPlayer(
                                    info: info,
                                    snapshot: session.playbackSnapshot,
                                    hasPrevious: hasPreviousTrack,
                                    onExpand: { showNowPlaying = true },
                                    onPrevious: { model?.previousTrack() },
                                    onTogglePlayback: { model?.togglePlayback() },
                                    onNext: { model?.nextTrack() }
                                )
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                            PlatformNavigationBar(items: platformNavigationItems)
                        }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                // Back and Close take the slot of the site's logo, which the page keeps free and
                // reports frame by frame, so they line up with the site's icons and slide away
                // with its bar rather than over the content.
                .overlay(alignment: .topLeading) {
                    if barHidden && !videoFullscreen && usesSiteBarLayout,
                       case .visible(let slot) = model?.siteNavAnchor {
                        FloatingControls(
                            platformName: platform.name,
                            showsBack: (model?.isSingleItem ?? false) || (model?.canGoBack ?? false),
                            backReturnsToChat: model?.isSingleItem ?? false,
                            keepsBackSlot: true,
                            onBack: { model?.goBack() },
                            onClose: { close() }
                        )
                        .frame(width: max(slot.width, SiteNavAnchor.slotWidth), height: slot.height, alignment: .leading)
                        // Some logos start at the screen edge (YouTube's); keep Back off it.
                        .offset(x: max(slot.minX, Space.s8), y: slot.minY)
                        .gesture(swipeDownToMinimize)
                    }
                }
                .overlay(alignment: .top) {
                    if barHidden && !videoFullscreen && usesSiteBarLayout && isPageLoading
                        && (model?.siteNavAnchor ?? .missing) == .missing {
                        FloatingControls(
                            platformName: platform.name,
                            showsBack: (model?.isSingleItem ?? false) || (model?.canGoBack ?? false),
                            backReturnsToChat: model?.isSingleItem ?? false,
                            keepsBackSlot: true,
                            onBack: { model?.goBack() },
                            onClose: { close() }
                        )
                        .gesture(swipeDownToMinimize)
                    }
                }
                .background(Theme.color.bg)
            }
            .frame(width: minimized ? miniSize.width : geo.size.width,
                   height: minimized ? miniSize.height : geo.size.height)
            .background(minimized ? Theme.color.bg : .clear)
            .clipShape(RoundedRectangle(cornerRadius: minimized ? Radius.md : 0, style: .continuous))
            .overlay {
                if minimized { glassEdge(cornerRadius: Radius.md) }
            }
            .shadow(color: minimized ? Shadow.pop.color : .clear, radius: Shadow.pop.radius, y: Shadow.pop.y)
            .position(minimized
                      ? miniCenter(in: geo.size, miniSize: miniSize, dragging: miniDrag)
                      : CGPoint(x: geo.size.width / 2, y: geo.size.height / 2))
            .gesture(miniDragGesture(in: geo.size, miniSize: miniSize), including: minimized ? .all : .none)
        }
        // Every provider uses the same edge-to-edge browser viewport at the bottom.
        // The native top bar still keeps content clear of the status area.
        .ignoresSafeArea(.container, edges: session.isMinimized ? [] : .bottom)
        // Full screen covers the tabs edge to edge; the mini-player leaves them visible and usable.
        .background {
            if session.isMinimized {
                EmptyView()
            } else if usesSiteBarLayout {
                Color.black.ignoresSafeArea()
            } else {
                ObsidianGlassBackground()
            }
        }
        .task {
            start()
            usage.begin(platformID: platform.id)
        }
        .onDisappear {
            usage.end()
            // A platform switch must not destroy the previous page. Park it in the central pool;
            // cleanup and the LRU policy still decide when its WebView is actually released.
            if let model, !session.isPreloaded(model) {
                switch model.state {
                case .offline, .error:
                    model.shutdown()
                default:
                    model.park()
                    session.preload(model)
                }
            }
        }
        .onChange(of: toggles) { _, new in
            guard !filtersPaused else { return }
            model?.updateRules(ruleStore.enabledRules(for: platform.id, toggles: new))
        }
        .onChange(of: connectivity.isOnline) { _, online in
            model?.connectivityChanged(isOnline: online)
        }
        .onChange(of: model?.isVideoFullscreen ?? false) { _, active in
            session.setVideoFullscreen(active)
        }
        .onChange(of: model?.isPictureInPictureActive ?? false) { _, active in
            session.setPictureInPicture(active)
        }
        .onChange(of: session.isMinimized) { _, minimized in
            // Reopening the active platform from Home expands through PlayerSession rather than
            // this view's tap handler. Always restore the page on every expansion path.
            if !minimized { model?.setMiniPlayerMode(false) }
        }
        .onChange(of: scenePhase) { previous, phase in
            #if DEBUG
            print("[QF-PIP] scene \(previous) -> \(phase)")
            #endif
            // Leaving goes active → inactive → background. Note what's playing while still
            // inactive (nothing is paused yet), then resume only that once in the background.
            if previous == .active && phase == .inactive {
                model?.applicationWillResignActive()
            } else if phase == .background {
                usage.end()
                model?.continuePlaybackInBackground()
            } else if phase == .active {
                usage.begin(platformID: platform.id)
                // Also covers a glance at Control Center (inactive and straight back), which
                // would otherwise leave the video floating over QuietFeed itself.
                #if os(iOS)
                model?.applicationBecameActive(
                    miniPlayerMode: session.webViewPresentation == .miniPlayer
                )
                #endif
            }
        }
        .background(PlatformSheetsPresenter(
            showQuickPost: $showQuickPost,
            showAccounts: $showAccounts,
            showDiagnostics: $showDiagnostics,
            showFilters: $showFilters,
            filtersPaused: filtersPaused,
            platform: platform,
            setting: settings.first { $0.platformID == platform.id },
            diagnosticsSummary: diagnosticsSummary,
            healthReport: healthReport,
            releaseAccountStore: releaseAccountStore,
            authStatus: model?.authStatus ?? .unknown,
            onSignIn: { session.open(platform, at: platform.baseUrl) },
            onOpenInSafari: openInSafari
        ))
        .sheet(isPresented: $showSessions) { ObsidianSessionSwitcher() }
        .sheet(isPresented: $showNowPlaying) {
            if let info = session.nowPlaying {
                YouTubeMusicNowPlayingSheet(
                    info: info,
                    snapshot: session.playbackSnapshot,
                    hasPrevious: hasPreviousTrack,
                    onPrevious: { model?.previousTrack() },
                    onTogglePlayback: { model?.togglePlayback() },
                    onNext: { model?.nextTrack() }
                )
            }
        }
        .sheet(isPresented: $showPlatformSwitcher) {
            PlatformSwitcherSheet(platforms: ruleStore.platforms, currentID: platform.id) { id in
                // Handed to RootView, which applies the Focus block and opens the platform.
                if id != platform.id { intentRouter.pendingPlatformID = id }
            }
        }
        .overlay(alignment: .bottom) {
            if !session.isMinimized, let saveFeedback {
                Banner(
                    kind: saveFeedback.kind,
                    text: saveFeedback.text,
                    actionTitle: saveFeedback.canRetry ? "Retry" : nil,
                    action: { saveCurrentPage() }
                )
                .padding(.bottom, Space.s8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .alert("Picture in Picture unavailable", isPresented: Binding(
            get: { pictureInPictureExplanation != nil },
            set: { if !$0 { pictureInPictureExplanation = nil } }
        )) {
            Button("OK", role: .cancel) { pictureInPictureExplanation = nil }
        } message: {
            Text(pictureInPictureExplanation ?? "This video cannot enter Picture in Picture.")
        }
        .alert("Mini-player unavailable", isPresented: Binding(
            get: { miniPlayerExplanation != nil },
            set: { if !$0 { miniPlayerExplanation = nil } }
        )) {
            Button("OK", role: .cancel) { miniPlayerExplanation = nil }
        } message: {
            Text(miniPlayerExplanation ?? "Start a video before minimizing this page.")
        }
    }

    /// Previous is shown only where the page defines a previous-track control.
    private var hasPreviousTrack: Bool {
        !(TrackButtons.forPlatform(platform.id)?.previous.isEmpty ?? true)
    }

    /// YouTube and YouTube Music get QuietFeed's own floating navigation, matching the references.
    private var showsPlatformNavigation: Bool {
        platform.id == "youtube" || platform.id == "youtube_music"
    }

    /// Destinations that stay reachable now that the site's own bottom bar is hidden (YouTube).
    /// Three contextual tabs, as in the reference. Browser Sessions stays in the page actions menu.
    /// Subscriptions and Explore open the provider's own pages in the current session.
    private var platformNavigationItems: [PlatformNavigationBar.Item] {
        let isMusic = platform.id == "youtube_music"
        let secondary = isMusic
            ? PlatformNavigationBar.Item(id: "explore", title: "Explore", symbol: "sparkles") {
                session.open(platform, at: URL(string: "https://music.youtube.com/explore"))
            }
            : PlatformNavigationBar.Item(id: "subscriptions", title: "Subscriptions", symbol: "play.square.stack") {
                session.open(platform, at: URL(string: "https://m.youtube.com/feed/subscriptions"))
            }
        return [
            PlatformNavigationBar.Item(id: "home", title: "Home", symbol: "house.fill", isActive: true) {
                model?.loadHome()
            },
            secondary,
            PlatformNavigationBar.Item(id: "library", title: "Library", symbol: "books.vertical") {
                // Leaving the platform first, so the app's Saved Library opens over the main tabs.
                close()
                intentRouter.pendingDeepLink = .library
            }
        ]
    }

    /// One compact platform toolbar. QuietFeed's own branding stays on Home, not inside a platform.
    private var browserTopBar: some View {
        VStack(spacing: 0) {
            platformWebTopBar
            if showSearch {
                PlatformSearchBar(platform: platform) { url in
                    session.open(platform, at: url)
                } onClose: {
                    withAnimation(Motion.gentle) { showSearch = false }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sensoryFeedback(.selection, trigger: showSearch)
    }

    private var platformWebTopBar: some View {
        WebTopBar(
            title: platform.name,
            platformID: platform.id,
            accountLabel: accountLabel,
            isCompact: model?.isImmersive ?? false,
            showsBack: (model?.isSingleItem ?? false) || (model?.canGoBack ?? false),
            showsForward: model?.canGoForward ?? false,
            backReturnsToChat: model?.isSingleItem ?? false,
            onClose: { close() },
            onPost: { showQuickPost = true },
            onMinimize: { minimize() },
            onPictureInPicture: pictureInPictureAction,
            onFilters: { showFilters = true },
            onSave: { saveCurrentPage() },
            onSessions: { showSessions = true },
            onDiagnostics: { showDiagnostics = true },
            onBack: { model?.goBack() },
            onForward: { model?.goForward() },
            onExpand: { model?.revealBrowserControls() },
            onAccount: { showAccounts = true },
            onReload: { model?.reload() },
            filtersPaused: filtersPaused,
            onToggleFilters: { toggleFilters() },
            onOpenInSafari: openInSafari,
            onSearch: PlatformSearchRoute.supports(platform.id) ? { withAnimation(Motion.gentle) { showSearch.toggle() } } : nil,
            authStatus: model?.authStatus ?? .unknown,
            onSignIn: { session.open(platform, at: platform.baseUrl) },
            onSwitchPlatform: { showPlatformSwitcher = true },
            onProviderSettings: platform.id == "youtube_music" ? { model?.clickProviderMenuItem(labelled: "Settings") } : nil,
            onLanguageRegion: platform.id == "youtube_music" ? { model?.openProviderSettingsRow(labelled: "Language & location") } : nil,
            currentURL: model?.currentURL
        )
    }

    private var pictureInPictureAction: (() -> Void)? {
        guard session.playbackCapabilities?.pictureInPicture.isAvailable == true else { return nil }
        return {
            model?.startPictureInPicture { succeeded in
                if !succeeded {
                    pictureInPictureExplanation = "Start an eligible YouTube video first. Picture in Picture also depends on the video, provider, and your iOS settings."
                }
            }
        }
    }

    /// Passive health from observations this screen's WebModel already holds; nil model means no page opened yet.
    private var healthReport: PlatformHealthReport {
        let switches = ruleStore.toggles(for: platform.id).count
        let snapshot = model?.diagnosticsSnapshot
        return PlatformHealthReport.make(
            capabilities: PlatformCapabilities(platform: platform, filterCount: switches).features,
            filterCount: switches,
            enabledFilterCount: Set(snapshot?.enabledFilterNames ?? []).count,
            isOnline: snapshot?.isOnline,
            entries: snapshot?.entries ?? [],
            previousLaunch: PlatformHealthLedger().previousLaunchEntries(for: platform.id)
        )
    }

    private var diagnosticsSummary: String {
        let snapshot = session.playbackSnapshot
        let coordinator = """
        Coordinator state: \(snapshot.phase.rawValue)
        Presentation: \(snapshot.presentation.rawValue)
        Platform: \(snapshot.platformID ?? "None")
        Active media sessions: \(snapshot.phase == .idle ? 0 : 1)
        Position: \(Int(snapshot.position.rounded(.down))) seconds
        Duration available: \(snapshot.duration != nil ? "Yes" : "No")
        Rejected stale/invalid events: \(session.playbackStateMachine.rejectedTransitionCount)
        """
        return coordinator + "\n\n" + (model?.playbackDiagnosticsSummary() ?? "No active WebKit diagnostics.")
    }

    private func saveCurrentPage() {
        Task { @MainActor in
            guard let metadata = await model?.currentSavedVideoMetadata(platforms: ruleStore.platforms) else {
                presentSaveFeedback(.init(kind: .warning, text: "This page isn’t a supported video link."))
                return
            }
            let (link, title) = metadata
            guard !watchLaterItems.contains(where: { $0.canonicalKey == link.canonicalKey }) else {
                presentSaveFeedback(.init(kind: .info, text: "Already in your Saved Library."))
                return
            }
            context.insert(WatchLaterItem(canonicalKey: link.canonicalKey, platformID: link.platformID,
                                          url: link.url, title: title))
            do {
                try context.save()
                presentSaveFeedback(.init(kind: .success, text: "Saved to QuietFeed."))
            } catch {
                context.rollback()
                presentSaveFeedback(.init(kind: .error, text: "Couldn’t save this video.", canRetry: true))
            }
        }
    }

    private func presentSaveFeedback(_ feedback: SaveFeedback) {
        saveFeedback = feedback
        guard !feedback.canRetry else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if saveFeedback?.text == feedback.text { saveFeedback = nil }
        }
    }

    private func releaseAccountStore(_ id: UUID) {
        guard model?.dataStoreID == id else { return }
        model?.shutdown()
        model = nil
        session.releaseActiveDataStore(id)
    }

    // MARK: - Mini-player

    private func minimize() {
        guard let model else { return }
        model.setMiniPlayerMode(true) { succeeded in
            if succeeded {
                updatePlayerPresentation { session.minimize(ifVideoEligible: true) }
                accessibilityFocus = .miniPlayer
            } else {
                miniPlayerExplanation = "Start an eligible video before minimizing. The current page has stayed open."
            }
        }
    }

    private func expand() {
        model?.setMiniPlayerMode(false)
        updatePlayerPresentation { session.expand() }
        accessibilityFocus = .browserControls
    }

    private func updatePlayerPresentation(_ update: () -> Void) {
        // Animating every intermediate size of a live WKWebView can invalidate WebKit's video
        // sample-buffer surface. Move the single authoritative player in one transaction; the
        // corner snap remains animated separately and Reduce Motion continues to be respected.
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, update)
    }
    private func close() {
        if let model {
            model.setMiniPlayerMode(false)
            // A working page is paused and kept, so opening this platform again is instant.
            // A page showing an error is released, so the next open starts afresh.
            switch model.state {
            case .offline, .error:
                model.shutdown()
            default:
                model.park()
                session.preload(model)
            }
        }
        session.setVideoFullscreen(false)
        updatePlayerPresentation { session.close() }
    }

    private func toggleFilters() {
        filtersPaused.toggle()
        let rules = filtersPaused ? [] : ruleStore.enabledRules(for: platform.id, toggles: toggles)
        model?.updateRules(rules)
        // Document-start scripts only change on the next navigation. Reloading preserves the
        // current URL and applies the temporary state without changing saved preferences.
        model?.reload()
    }

    private var openInSafari: (() -> Void)? {
        #if canImport(UIKit)
        return {
            guard let url = model?.webView.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") else { return }
            UIApplication.shared.open(url)
        }
        #else
        return nil
        #endif
    }

    /// Pulling the top bar down shrinks the page, the way a video app's player does.
    /// It's on the bar only, so it never competes with scrolling the page.
    private var swipeDownToMinimize: some Gesture {
        DragGesture(minimumDistance: 20).onEnded { value in
            if value.translation.height > 60 { minimize() }
        }
    }

    /// The minimized player is deliberately just the video. Tap restores it; VoiceOver exposes
    /// Expand and Close without placing controls or metadata over the picture.
    /// Tapping the video shows three temporary controls (play or pause, expand, close) for a few seconds.
    /// The picture itself carries no metadata. Expand stays on VoiceOver's Expand action as well.
    private var miniControls: some View {
        ZStack {
            Button(action: revealMiniControls) {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement()
            .accessibilityLabel("\(platform.name) video mini player")
            .accessibilityHint("Double-tap to show controls. Drag to reposition.")
            .accessibilityAction(named: "Expand") { expand() }
            .accessibilityAction(named: "Close") { close() }
            .accessibilityFocused($accessibilityFocus, equals: .miniPlayer)

            if miniControlsShown {
                miniControlBar
                    .transition(.opacity)
            }
        }
    }

    private var miniControlBar: some View {
        let isPlaying = session.playbackSnapshot.phase == .playing
        return HStack(spacing: Space.s4) {
            Button {
                model?.togglePlayback()
                revealMiniControls()
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: Layout.minTap, height: Layout.minTap)
            }
            .accessibilityLabel(isPlaying ? "Pause" : "Play")
            Button(action: expand) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .frame(width: Layout.minTap, height: Layout.minTap)
            }
            .accessibilityLabel("Expand video")
            Button(action: close) {
                Image(systemName: "xmark")
                    .frame(width: Layout.minTap, height: Layout.minTap)
            }
            .accessibilityLabel("Close video")
        }
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(ObsidianGlass.primaryText)
        .padding(.horizontal, Space.s4)
        .background(ObsidianGlass.glassSurface.opacity(0.92), in: Capsule())
        .overlay { Capsule().strokeBorder(ObsidianGlass.cyan.opacity(0.35), lineWidth: 0.8) }
        .buttonStyle(.plain)
    }

    /// Shows the temporary controls and hides them again after a few seconds without a tap.
    private func revealMiniControls() {
        miniControlsHideTask?.cancel()
        withAnimation(reduceMotion ? nil : Motion.gentle) { miniControlsShown = true }
        miniControlsHideTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : Motion.gentle) { miniControlsShown = false }
        }
    }

    /// The light rim Liquid Glass panels have, drawn around the page and the mini-player.
    private func glassEdge(cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .strokeBorder(
                LinearGradient(colors: [.white.opacity(0.35), .white.opacity(0.08), Neon.teal.opacity(0.25)],
                               startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: 1
            )
            .allowsHitTesting(false)
    }

    /// Where the mini-player's centre sits: its resting corner, moved by any drag in progress.
    private func miniCenter(
        in bounds: CGSize,
        miniSize: CGSize,
        corner: MiniCorner? = nil,
        dragging offset: CGSize = .zero
    ) -> CGPoint {
        let corner = corner ?? miniCorner
        let halfWidth = miniSize.width / 2
        let halfHeight = miniSize.height / 2
        let x = corner.isLeading ? MiniPlayer.margin + halfWidth : bounds.width - MiniPlayer.margin - halfWidth
        let y = corner.isTop ? MiniPlayer.margin + halfHeight : bounds.height - MiniPlayer.tabBarClearance - halfHeight
        return MiniPlayerLayout.clampedCenter(
            CGPoint(x: x + offset.width, y: y + offset.height),
            size: miniSize,
            in: CGRect(origin: .zero, size: bounds),
            insets: .init(
                top: MiniPlayer.topClearance,
                leading: MiniPlayer.margin,
                bottom: MiniPlayer.tabBarClearance,
                trailing: MiniPlayer.margin
            )
        )
    }

    /// Drag the mini-player anywhere; when let go it settles in the nearest corner.
    private func miniDragGesture(in bounds: CGSize, miniSize: CGSize) -> some Gesture {
        DragGesture()
            .onChanged { miniDrag = $0.translation }
            .onEnded { value in
                let horizontalVelocityProjection = abs(
                    value.predictedEndTranslation.width - value.translation.width
                )
                if abs(value.translation.width) > miniSize.width * 0.9,
                   horizontalVelocityProjection > miniSize.width * 0.75 {
                    miniDrag = .zero
                    close()
                    return
                }
                let landing = miniCenter(
                    in: bounds,
                    miniSize: miniSize,
                    dragging: value.predictedEndTranslation
                )
                let settle = {
                    miniCorner = MiniCorner(isTop: landing.y < bounds.height / 2,
                                            isLeading: landing.x < bounds.width / 2)
                    miniDrag = .zero
                }
                if reduceMotion {
                    settle()
                } else {
                    withAnimation(Motion.gentle, settle)
                }
            }
    }

    // MARK: - Page states

    @ViewBuilder
    private func overlay(for model: WebModel) -> some View {
        switch model.state {
        case .offline, .error:
            WebStateOverlay(
                state: model.state,
                platformID: platform.id,
                platformName: platform.name,
                retry: { model.reload() },
                openInSafari: openInSafari,
                copyDiagnostics: { showDiagnostics = true }
            )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.color.bg)
        case .playbackError:
            WebStateOverlay(
                state: model.state,
                platformID: platform.id,
                platformName: platform.name,
                retry: { model.reload() },
                openInSafari: openInSafari,
                copyDiagnostics: { showDiagnostics = true }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.color.bg)
        default:
            WebStateOverlay(
                state: model.state,
                platformID: platform.id,
                platformName: platform.name,
                retry: { model.reload() }
            )
                .allowsHitTesting(false)
        }
    }

    private func start() {
        guard model == nil else { return }
        let account = activeAccount()
        accountLabel = account.label
        let rules = ruleStore.enabledRules(for: platform.id, toggles: toggles)
        // The page loaded in the background, if it's this one, so there's nothing to wait for.
        if let ready = session.takePreloaded(platformID: platform.id, startURL: startURL, dataStoreID: account.id) {
            ready.updateRules(rules)
            model = ready
            configurePlaybackHistory(on: ready, accountID: account.id)
            session.registerActiveDataStore(account.id, platformID: platform.id)
            return
        }
        model = WebModel(
            platform: platform,
            dataStoreID: account.id,
            rules: rules,
            startURL: startURL,
            initialPlaybackPosition: resumePosition,
            initialPlaybackShouldPlay: resumeShouldPlay,
            insights: insights
        )
        session.recordWebViewCreation()
        configurePlaybackHistory(on: model, accountID: account.id)
        session.registerActiveDataStore(account.id, platformID: platform.id)
    }

    private func configurePlaybackHistory(on model: WebModel?, accountID: UUID) {
        let generation = session.playbackSnapshot.generation
        var persistencePolicy = PlaybackProgressPersistencePolicy()
        model?.setPlaybackStateHandler { phase, position, duration in
            session.receivePlaybackEvent(phase, generation: generation, position: position, duration: duration,
                                         error: phase == .failed ? "Provider playback failure" : nil)
        }
        if case .loaded = model?.state {
            session.receivePlaybackEvent(.ready, generation: generation, position: 0, duration: nil)
        }
        model?.setPlaybackProgressHandler { url, position, wasPlaying, metadata, album in
            // Ephemeral now-playing state for YouTube Music's mini player. Nothing here is persisted.
            if platform.id == "youtube_music", let metadata, let title = metadata.title {
                session.receiveNowPlaying(NowPlayingInfo(
                    platformID: platform.id, title: title, creator: metadata.creatorName,
                    thumbnailURL: metadata.thumbnailURL, duration: metadata.duration, album: album))
            }
            guard persistencePolicy.shouldPersist(position: position, force: !wasPlaying || metadata != nil) else { return }
            guard let link = WatchLaterLinkValidator.validate(url, platforms: ruleStore.platforms),
                  link.hasStableContentID else { return }
            let key = link.canonicalKey
            let descriptor = FetchDescriptor<PlaybackHistoryItem>(predicate: #Predicate { $0.canonicalKey == key })
            if let existing = try? context.fetch(descriptor).first {
                existing.update(url: link.url, position: position, wasPlaying: wasPlaying, accountID: accountID)
                if let metadata { existing.apply(metadata) }
            } else {
                let item = PlaybackHistoryItem(
                    canonicalKey: link.canonicalKey, platformID: link.platformID, url: link.url,
                    title: platform.name, position: position, wasPlaying: wasPlaying, accountID: accountID
                )
                if let metadata { item.apply(metadata) }
                context.insert(item)
            }
            try? context.save()
        }
    }

    /// The signed-in session for this platform; the first visit creates one.
    private func activeAccount() -> Account {
        if let existing = AccountSelection.ensureActiveAccount(for: platform.id, in: accounts) {
            try? context.save()
            return existing
        }
        let created = Account(platformID: platform.id, label: "Main")
        context.insert(created)
        // Persist the identifier immediately so WebKit reuses this account’s cookie store
        // after the app relaunches. Credentials remain managed by the website.
        try? context.save()
        return created
    }
}

/// Shared pieces of the YouTube Music mini player and Now Playing. Everything shown comes from the
/// page's media session through `NowPlayingInfo` and the existing playback snapshot.
enum NowPlayingFormat {
    static func time(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// Playing or buffering both show the pause control, since the page is still playing.
    static func isPlaying(_ snapshot: PlaybackSnapshot) -> Bool {
        snapshot.phase == .playing || snapshot.phase == .buffering
    }
}

private struct NowPlayingArtwork: View {
    let url: URL?
    let size: CGFloat
    var corner: CGFloat = 10

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                image.resizable().scaledToFill()
            } else {
                ObsidianGlass.panel
                    .overlay { Image(systemName: "music.note").foregroundStyle(ObsidianGlass.secondaryText) }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .accessibilityHidden(true)
    }
}

private struct NowPlayingTransportButton: View {
    let symbol: String
    let label: String
    var isProminent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: isProminent ? 22 : 17, weight: .semibold))
                .foregroundStyle(isProminent ? ObsidianGlass.cyan : ObsidianGlass.primaryText)
                .frame(width: 44, height: 44)
                .overlay {
                    if isProminent { Circle().strokeBorder(ObsidianGlass.cyan.opacity(0.7), lineWidth: 1.5) }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A thin cyan line with elapsed and total time. Shows only what the session knows: no bar without a
/// duration, and no total time without one either.
private struct NowPlayingProgress: View {
    let snapshot: PlaybackSnapshot

    var body: some View {
        VStack(spacing: 4) {
            if let progress = snapshot.progress {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(ObsidianGlass.hairline)
                        Capsule().fill(ObsidianGlass.cyan)
                            .frame(width: geo.size.width * min(1, max(0, progress)))
                    }
                }
                .frame(height: 3)
            }
            HStack {
                Text(NowPlayingFormat.time(snapshot.position))
                Spacer(minLength: 0)
                if let duration = snapshot.duration {
                    Text(NowPlayingFormat.time(duration))
                }
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(ObsidianGlass.secondaryText)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            snapshot.duration.map { "\(NowPlayingFormat.time(snapshot.position)) of \(NowPlayingFormat.time($0))" }
                ?? NowPlayingFormat.time(snapshot.position)
        )
    }
}

/// The YouTube Music mini player from the references: artwork, title, artist, transport controls, and
/// a cyan progress line. Tapping the track opens Now Playing.
private struct YouTubeMusicMiniPlayer: View {
    let info: NowPlayingInfo
    let snapshot: PlaybackSnapshot
    let hasPrevious: Bool
    let onExpand: () -> Void
    let onPrevious: () -> Void
    let onTogglePlayback: () -> Void
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: Space.s8) {
            HStack(spacing: Space.s8) {
                Button(action: onExpand) {
                    HStack(spacing: Space.s12) {
                        NowPlayingArtwork(url: info.thumbnailURL, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(info.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ObsidianGlass.primaryText)
                                .lineLimit(1)
                            if let creator = info.creator {
                                Text(creator)
                                    .font(.caption)
                                    .foregroundStyle(ObsidianGlass.secondaryText)
                                    .lineLimit(1)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens Now Playing")

                if hasPrevious {
                    NowPlayingTransportButton(symbol: "backward.end.fill", label: "Previous track", action: onPrevious)
                }
                NowPlayingTransportButton(
                    symbol: NowPlayingFormat.isPlaying(snapshot) ? "pause.fill" : "play.fill",
                    label: NowPlayingFormat.isPlaying(snapshot) ? "Pause" : "Play",
                    isProminent: true, action: onTogglePlayback)
                NowPlayingTransportButton(symbol: "forward.end.fill", label: "Next track", action: onNext)
            }
            NowPlayingProgress(snapshot: snapshot)
        }
        .padding(Space.s12)
        .background(ObsidianGlass.panel.opacity(0.9), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(ObsidianGlass.cyan.opacity(0.2), lineWidth: 0.8)
        }
        .padding(.horizontal, Space.s12)
        .padding(.bottom, Space.s4)
    }
}

/// Expanded Now Playing: large artwork, the track, progress, and the same controls as the mini player.
/// The background is the Obsidian panel with a cyan reflection, not colours taken from the artwork, so
/// it stays cheap to render.
private struct YouTubeMusicNowPlayingSheet: View {
    let info: NowPlayingInfo
    let snapshot: PlaybackSnapshot
    let hasPrevious: Bool
    let onPrevious: () -> Void
    let onTogglePlayback: () -> Void
    let onNext: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: Space.s20) {
                NowPlayingArtwork(url: info.thumbnailURL, size: 280, corner: 20)
                    .padding(.top, Space.s12)
                VStack(spacing: 4) {
                    Text(info.title)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(ObsidianGlass.primaryText)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                    if let creator = info.creator {
                        Text(creator)
                            .font(.subheadline)
                            .foregroundStyle(ObsidianGlass.secondaryText)
                            .lineLimit(1)
                    }
                    // Shown only when the media session gave an album; no empty line otherwise.
                    if let album = info.album {
                        Text(album)
                            .font(.footnote)
                            .foregroundStyle(ObsidianGlass.secondaryText)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, Space.s20)
                NowPlayingProgress(snapshot: snapshot)
                    .padding(.horizontal, Space.s24)
                HStack(spacing: Space.s24) {
                    if hasPrevious {
                        NowPlayingTransportButton(symbol: "backward.end.fill", label: "Previous track", action: onPrevious)
                    }
                    NowPlayingTransportButton(
                        symbol: NowPlayingFormat.isPlaying(snapshot) ? "pause.fill" : "play.fill",
                        label: NowPlayingFormat.isPlaying(snapshot) ? "Pause" : "Play",
                        isProminent: true, action: onTogglePlayback)
                    NowPlayingTransportButton(symbol: "forward.end.fill", label: "Next track", action: onNext)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            .background { ObsidianGlassBackground() }
            .navigationTitle("Now Playing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.large])
    }
}

/// Lists the registered platforms in their registry order. Choosing one hands it to `onSelect`.
struct PlatformSwitcherSheet: View {
    let platforms: [Platform]
    let currentID: String
    let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    /// "1 Platform" or "N Platforms"; kept here so the brand row and tests share one wording.
    static func countTitle(_ count: Int) -> String {
        count == 1 ? "1 Platform" : "\(count) Platforms"
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(platforms) { item in
                    Button {
                        onSelect(item.id)
                        dismiss()
                    } label: {
                        HStack(spacing: Space.s12) {
                            Circle()
                                .fill(PlatformAccentProvider.color(for: item.id))
                                .frame(width: 10, height: 10)
                                .accessibilityHidden(true)
                            Text(item.name)
                                .foregroundStyle(ObsidianGlass.primaryText)
                            Spacer(minLength: 0)
                            if item.id == currentID {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(ObsidianGlass.cyan)
                                    .accessibilityLabel("Current platform")
                            }
                        }
                        .frame(minHeight: Layout.minTap)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(ObsidianGlass.panel.opacity(0.82))
                }
            }
            .scrollContentBackground(.hidden)
            .background { ObsidianGlassBackground() }
            .navigationTitle(Self.countTitle(platforms.count))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(ObsidianGlass.panel)
    }
}

/// The floating platform navigation from the YouTube references: a glass capsule with a cyan active
/// state. Items are supplied by the platform screen, so the bar never decides destinations itself.
private struct PlatformNavigationBar: View {
    struct Item: Identifiable {
        let id: String
        let title: String
        let symbol: String
        var isActive = false
        let action: () -> Void
    }

    let items: [Item]
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(spacing: Space.s4) {
            ForEach(items) { item in
                Button(action: item.action) {
                    VStack(spacing: 3) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 20, weight: .semibold))
                        // Icon-only at accessibility sizes, as the tab bar does; the label stays for VoiceOver.
                        if !dynamicTypeSize.isAccessibilitySize {
                            Text(item.title)
                                .font(.caption2.weight(.medium))
                                .lineLimit(1)
                        }
                    }
                    .foregroundStyle(item.isActive ? ObsidianGlass.cyan : ObsidianGlass.primaryText)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(item.isActive ? .isSelected : [])
            }
        }
        .padding(6)
        .background(ObsidianGlass.panel.opacity(0.9), in: Capsule())
        .overlay { Capsule().strokeBorder(ObsidianGlass.cyan.opacity(0.22), lineWidth: 0.8) }
        .padding(.horizontal, Space.s12)
        .padding(.bottom, Space.s4)
    }
}

/// Platform search as a glass bar beneath the header: one field, this platform's recent searches, and
/// navigation through the existing `PlatformSearchRoute` in the current session. It opens only where a
/// route is verified, and it replaces the old sheet so the platform has one search surface.
private struct PlatformSearchBar: View {
    let platform: Platform
    let open: (URL) -> Void
    let onClose: () -> Void
    @State private var query = ""
    @State private var recent: [PlatformSearchHistoryEntry] = []
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            HStack(spacing: Space.s8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(ObsidianGlass.secondaryText)
                    .accessibilityHidden(true)
                TextField("Search \(platform.name)", text: $query)
                    .focused($focused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .foregroundStyle(ObsidianGlass.primaryText)
                    .onSubmit { run(query) }
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(ObsidianGlass.secondaryText)
                            .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
                Button("Cancel", action: onClose)
                    .font(.body.weight(.medium))
                    .foregroundStyle(ObsidianGlass.cyan)
                    .frame(minHeight: Layout.minTap)
            }
            .padding(.horizontal, Space.s16)
            .frame(minHeight: Layout.minTap)
            .background(ObsidianGlass.glassSurface, in: Capsule())
            .overlay { Capsule().strokeBorder(ObsidianGlass.cyan.opacity(0.4), lineWidth: 0.8) }

            // Recent searches show while the field is empty; typing replaces them.
            if query.isEmpty && !recent.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Recent searches")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ObsidianGlass.secondaryText)
                        .padding(.top, Space.s8)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(recent, id: \.searchedAt) { entry in
                        Button { run(entry.query) } label: {
                            HStack(spacing: Space.s12) {
                                Image(systemName: "clock")
                                    .foregroundStyle(ObsidianGlass.secondaryText)
                                    .accessibilityHidden(true)
                                Text(entry.query)
                                    .foregroundStyle(ObsidianGlass.primaryText)
                                Spacer(minLength: 0)
                            }
                            .frame(minHeight: Layout.minTap)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        PlatformSearchHistory().clear(platformIDs: [platform.id])
                        recent = []
                    } label: {
                        Text("Clear recent searches")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(ObsidianGlass.destructive)
                            .frame(minHeight: Layout.minTap)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, Space.s16)
                .background(ObsidianGlass.glassSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, Space.s8)
        .onAppear {
            recent = PlatformSearchHistory().entries(for: platform.id)
            focused = true
        }
    }

    /// Validation and encoding stay in `PlatformSearchRoute`; blank or unsupported input does nothing.
    private func run(_ text: String) {
        guard let url = PlatformSearchRoute.url(for: platform.id, query: text) else { return }
        PlatformSearchHistory().record(text, platformID: platform.id)
        open(url)
        onClose()
    }
}

private struct PlaybackDiagnosticsSheet: View {
    let summary: String
    let report: PlatformHealthReport
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        NavigationStack {
            List {
                Section("Health") {
                    ForEach(report.rows) { row in
                        LabeledContent(row.title) {
                            Text(row.value).multilineTextAlignment(.trailing)
                        }
                    }
                }
                Section("Privacy-safe summary") {
                    Text(summary).font(.footnote.monospaced()).textSelection(.enabled)
                }
                Section {
                    Button(copied ? "Copied" : "Copy playback diagnostics", systemImage: copied ? "checkmark" : "doc.on.doc") {
                        #if canImport(UIKit)
                        UIPasteboard.general.string = summary
                        #endif
                        copied = true
                    }
                    ShareLink(item: summary, subject: Text("QuietFeed playback diagnostics")) {
                        Label("Share playback diagnostics", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background { ObsidianGlassBackground() }
            .listRowBackground(ObsidianGlass.panel.opacity(0.82))
            .navigationTitle("Platform Health")
            // Inline title: the large title truncates at accessibility text sizes.
            .navigationBarTitleDisplayMode(.inline)
            .sensoryFeedback(.success, trigger: copied)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

private struct PlatformSheetsPresenter: View {
    @Binding var showQuickPost: Bool
    @Binding var showAccounts: Bool
    @Binding var showDiagnostics: Bool
    @Binding var showFilters: Bool
    let filtersPaused: Bool
    let platform: Platform
    let setting: PlatformSetting?
    let diagnosticsSummary: String
    let healthReport: PlatformHealthReport
    let releaseAccountStore: (UUID) -> Void
    let authStatus: ProviderAuthStatus
    let onSignIn: () -> Void
    let onOpenInSafari: (() -> Void)?

    var body: some View {
        Color.clear
            .allowsHitTesting(false)
            .sheet(isPresented: $showQuickPost) { QuickPostSheet(platformName: platform.name) }
            .sheet(isPresented: $showAccounts) {
                AccountsScreen(
                    platform: platform,
                    releaseAccountStore: releaseAccountStore,
                    authStatus: authStatus,
                    onSignIn: onSignIn,
                    onOpenInSafari: onOpenInSafari
                )
            }
            .sheet(isPresented: $showDiagnostics) {
                PlaybackDiagnosticsSheet(summary: diagnosticsSummary, report: healthReport)
            }
            .sheet(isPresented: $showFilters) {
                NavigationStack {
                    Form {
                        if filtersPaused {
                            Section {
                                Label("Filters are paused for this page", systemImage: "pause.circle.fill")
                                    .foregroundStyle(.orange)
                            } footer: {
                                Text("Your saved filter choices are unchanged and will return when filters resume.")
                            }
                        }
                        if let setting { FilterPlatformSection(setting: setting) }
                    }
                    .navigationTitle("\(platform.name) Filters")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showFilters = false }
                        }
                    }
                }
                .presentationDetents([.medium, .large])
            }
    }
}

/// The controls left when QuietFeed's browser header is hidden: Back, when the page has
/// somewhere to go back to, and Close, side by side. Most platforms get them centred in a slim
/// strip above the page; YouTube Music gets them in its own top bar, where the logo was.
/// Swiping down on them shrinks the page to the mini player.
private struct FloatingControls: View {
    let platformName: String
    let showsBack: Bool
    let backReturnsToChat: Bool
    /// Keeps Back in place, dimmed, when there's nowhere to go back to, so the pair always fits
    /// the fixed slot YouTube Music's bar keeps for it.
    var keepsBackSlot = false
    let onBack: () -> Void
    let onClose: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: Space.s4) {
            HStack(spacing: 0) {
                if showsBack || keepsBackSlot {
                    button("chevron.backward", label: backReturnsToChat ? "Back to chat" : "Back",
                           isEnabled: showsBack, action: onBack)
                        .transition(.opacity.combined(with: .scale(scale: 0.8)))
                }
                button("xmark", label: "Close \(platformName)", action: onClose)
            }
        }
        .padding(.vertical, Space.s4)
        .animation(Motion.gentle, value: showsBack)
        .transition(.opacity.combined(with: .scale(scale: 0.8)))
    }

    private func button(_ symbol: String, label: String, isEnabled: Bool = true,
                        action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(TypeRole.body.weight(.semibold))
                // Dim the glyph itself; opacity on the button doesn't reach inside the glass.
                .foregroundStyle(Theme.color.text.opacity(isEnabled ? 1 : 0.35))
                .frame(width: 36, height: 36)
                .glassEffect(.regular.interactive(), in: .circle)
                .frame(width: Layout.minTap, height: Layout.minTap)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .accessibilityLabel(label)
    }
}

/// S11 placeholder. Quick Post needs Screen Time blocking, which isn't built yet.
struct QuickPostSheet: View {
    let platformName: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: Space.s16) {
            EmptyState(symbol: "square.and.pencil", title: "Posting",
                       message: "The real \(platformName) app isn't blocked, so you can post there as usual. A 10-minute Quick Post arrives together with blocking.")
            Button("OK") { dismiss() }.buttonStyle(.app(.primary, .md))
        }
        .padding(Layout.screenPadding)
        .presentationDetents([.medium])
    }
}
