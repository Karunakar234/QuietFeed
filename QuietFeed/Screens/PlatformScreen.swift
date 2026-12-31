import SwiftData
import SwiftUI
import WebKit
#if os(iOS)
import MediaPlayer
#endif
#if os(iOS) && canImport(AVKit)
import AVKit
#endif
#if canImport(UIKit)
import UIKit
#endif

/// S07 and S08: a platform's own website with the switched-on filters applied.
/// S09: when the page is one reel a friend sent, the bar turns into "Back to chat".
/// The same view is the mini-player: shrinking only changes its frame, so the web view,
/// and whatever it's playing, carries on.
struct PlatformScreen: View {
    @Environment(\.sapphireViewport) private var viewport
    @Environment(\.layoutDirection) private var direction
    let platform: Platform
    /// A page to open instead of the platform's home, such as a recommended search.
    var startURL: URL? = nil
    var resumePosition: Double? = nil
    var resumeShouldPlay = false

    @Environment(RuleStore.self) private var ruleStore
    @Environment(PlayerSession.self) private var session
    @Environment(FocusSessionStore.self) private var focus
    @Environment(WeeklyInsightsStore.self) private var insights
    @Environment(UsageStore.self) private var usage
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(IntentRouter.self) private var intentRouter
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    /// Switch Control users step through controls slowly, so temporary controls stay up for them too (QF-UI-020).
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControlEnabled
    @Query private var settings: [PlatformSetting]
    @Query private var accounts: [Account]
    @Query private var watchLaterItems: [WatchLaterItem]
    @State private var model: WebModel?
    @State private var accountLabel: String?
    @State private var showQuickPost = false
    @State private var showAccounts = false
    #if os(iOS)
    /// Shape-aware full screen, rotation and full screen gestures for iPhone YouTube (QF-PLAYER-001).
    @State private var fullscreenPlayer = FullscreenPlayerCoordinator()

    private func fullscreenDestinations(for owner: WebModel) -> [FullscreenDestination] {
        let generation = session.playbackSnapshot.generation
        let page = owner.currentURL
        func item(_ name: String, _ symbol: String, _ action: @escaping @MainActor () -> Void) -> FullscreenDestination {
            FullscreenDestination(id: name, symbol: symbol) { [weak owner] in
                guard let owner, model === owner, owner.currentURL == page, !owner.isVideoFullscreen,
                      !owner.isPictureInPictureActive, owner.activeTab == nil, scenePhase == .active,
                      session.playbackSnapshot.generation == generation, !session.isMinimized else { return }
                action()
            }
        }
        var destinations = [item("Mini Player", "rectangle.inset.filled", minimize)]
        if let pip = pictureInPictureAction {
            destinations.append(item("Picture in Picture", "pip.enter", pip))
        }
        #if canImport(AVKit)
        if canOfferAirPlay { destinations.append(item("AirPlay", "airplay.video", chooseAirPlay)) }
        #endif
        if PlatformTabs.isYouTubeWatchPage(platformID: platform.id, url: page) {
            destinations.append(item("Chapters and bookmarks", "bookmark") { showWatchControls = true })
            destinations.append(item("Up Next and sleep timer", "list.bullet") { showQueue = true })
        }
        return destinations
    }
    #endif
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var miniCorner = MiniCorner()
    /// The edge-to-edge Back/Close pill's corner, remembered per platform (QF-SOCIAL-005).
    @State private var edgeCorner = EdgeControlsPlacement.Corner()
    @State private var edgeDrag: CGSize = .zero
    /// While the software keyboard is up (a comment composer, search), a bottom pill would sit over the
    /// composer, so it shows in the top corner on the same side; the chosen corner is kept.
    @State private var isKeyboardVisible = false
    private var shownEdgeCorner: EdgeControlsPlacement.Corner {
        if isKeyboardVisible {
            return EdgeControlsPlacement.Corner(isTop: true, isLeading: edgeCorner.isLeading)
        }
        // Facebook's logo and primary actions occupy both top corners. Keep QuietFeed's recovery
        // controls above the bottom navigation instead of obscuring the provider header.
        if platform.id == "facebook" {
            return EdgeControlsPlacement.Corner(isTop: false, isLeading: edgeCorner.isLeading)
        }
        return edgeCorner
    }
    @State private var miniDrag: CGSize = .zero
    @State private var filtersPaused = false
    @State private var showDiagnostics = false
    /// Facebook: the footer's Menu sheet, the Messenger handoff choice, and the pinned tabs (QuietFeed's own setting).
    @State private var showFacebookMore = false
    @State private var showMessengerChoice = false
    /// The visible reel's position while QuietFeed's glass playback controls are on screen.
    @State private var reelSnapshot: FacebookReels.Snapshot?
    /// Facebook renders its pages light unless the person turns on its own Dark mode; QuietFeed explains once.
    @AppStorage("facebookDarkModeTipDismissed") private var facebookDarkTipDismissed = false
    @AppStorage(PlatformTabs.facebookFooterDefaultsKey) private var facebookFooterStored = ""
    @Environment(\.openURL) private var openURL
    @State private var showFilters = false
    @State private var showSessions = false
    @State private var showSearch = false
    @State private var showDailymotionHome = false
    /// The native Dailymotion home opens by itself once per screen, only at the website's start page.
    @State private var dailymotionHomeOffered = false
    /// Kept across Discover presentations so reopening shows the loaded rows; public catalog, no account data.
    @State private var dailymotionFeed: DailymotionHomeFeed?
    @State private var shortcutRequest = UUID()
    @State private var pageShortcuts: [WebModel.SiteShortcut] = []
    @State private var showShortcuts = false
    @State private var showPlatformSwitcher = false
    @State private var miniControlsShown = false
    private struct MiniCommand {
        let id = UUID()
        let key: PlayerMonitorKey
        let skipSeconds: Int
    }
    @State private var miniCommand: MiniCommand?
    @State private var miniSeekUnavailable = false
    @State private var miniControlsHideTask: Task<Void, Never>?
    @State private var saveFeedback: SaveFeedback?
    @State private var pictureInPictureExplanation: String?
    @AppStorage("searchRemoteArtworkEnabled") private var queueArtworkEnabled = false
    @State private var queueCards: [WebModel.QueueCard] = []
    @State private var queueRequest: UUID?
    @State private var showSpeed = false
    @State private var showWatchControls = false
    @State private var showResultFilters = false
    @State private var showDiscussion = false
    @State private var showCreators = false
    @State private var showQueue = false
    #if os(iOS) && canImport(AVKit)
    @State private var airPlayRequest: AirPlayRequest?
    private struct AirPlayRequest: Identifiable {
        let id = UUID()
        let generation: Int
        let url: URL
    }

    private var canOfferAirPlay: Bool {
        guard model?.canOfferAirPlayVideo == true else { return false }
        let phase = session.playbackSnapshot.phase
        return phase == .playing || phase == .paused || phase == .buffering
    }

    private func chooseAirPlay() {
        guard canOfferAirPlay, let url = model?.currentURL else { return }
        airPlayRequest = AirPlayRequest(generation: session.playbackSnapshot.generation, url: url)
    }
    #endif
    @State private var queueHint: String?
    @State private var videoQueue: [WebModel.QueueCard] = []
    @State private var personalizedQueue = false
    @State private var autoAdvanceQueue = false
    @State private var queueRepeat = YouTubeRepeat.off
    @State private var pendingNext: QueueAdvance?
    @State private var queueSeconds = 5

    private struct QueueAdvance {
        let token: String
        let owner: ObjectIdentifier
        let generation: Int
        let page: URL
        let next: WebModel.QueueCard
        let current: WebModel.QueueCard
        let mode: YouTubeRepeat
        let fullscreen: Bool
    }
    @State private var playerNotice: String?
    @State private var dockState: WebModel.MusicState?
    private enum DockSkipPhase { case ready, sending, refreshing }
    @State private var dockSkipPhase = DockSkipPhase.ready
    private struct DockSkipRequest: Equatable {
        let id = UUID()
        let owner: ObjectIdentifier
        let generation: Int
    }
    @State private var pendingSkip: DockSkipRequest?
    @State private var dockRefreshRevision = 0
    private struct DockRefreshKey: Equatable {
        let phase: ScenePhase
        let revision: Int
    }
    @State private var miniPlayerExplanation: String?
    @State private var showLoginMethods = false
    @AccessibilityFocusState private var videoMiniFocused: Bool
    @State private var closeFocusRequest = 0

    private struct SaveFeedback {
        let kind: BannerKind
        let text: String
        var canRetry = false
    }

    /// Which corner of the screen the mini-player rests in.
    private struct MiniCorner: Equatable {
        var isTop = false
        var isLeading = false

        init(isTop: Bool = false, isLeading: Bool = false) {
            self.isTop = isTop
            self.isLeading = isLeading
        }

        init(rawValue: String?) {
            self.init(
                isTop: rawValue?.hasPrefix("top") == true,
                isLeading: rawValue?.hasSuffix("leading") == true
            )
        }

        var rawValue: String {
            "\(isTop ? "top" : "bottom")-\(isLeading ? "leading" : "trailing")"
        }

        var next: MiniCorner {
            switch (isTop, isLeading) {
            case (true, true): return MiniCorner(isTop: true, isLeading: false)
            case (true, false): return MiniCorner(isTop: false, isLeading: false)
            case (false, false): return MiniCorner(isTop: false, isLeading: true)
            case (false, true): return MiniCorner(isTop: true, isLeading: true)
            }
        }

        var accessibilityLabel: String {
            "\(isTop ? "Top" : "Bottom") \(isLeading ? "leading" : "trailing")"
        }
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
    /// black, and QuietFeed's Close sits in the site's own top bar, where its logo was,
    /// instead of a strip of their own.
    private var usesSiteBarLayout: Bool { hidesHeader && SiteBarSlot.forPlatform(platform.id) != nil }

    /// Social providers that offer the immersive layout (QF-SOCIAL-004): no capsule, the page starts right under
    /// the status bar on black, and a small movable Close floats over it. Since QF-SOCIAL-010 the shared
    /// capsule is the default for every provider; immersive is a per-provider choice from page actions, and
    /// Hide header keeps its original meaning (the site's own top bar follows scrolling).
    static let edgeToEdgePlatformIDs: Set<String> = ["instagram", "facebook", "x", "reddit", "threads", "tiktok", "linkedin"]
    static func immersiveDefaultsKey(_ platformID: String) -> String { "immersiveLayout.\(platformID)" }
    private static func miniCornerDefaultsKey(_ platformID: String) -> String {
        "miniPlayerCorner.\(platformID)"
    }
    /// Immersive only where the provider offers it and the person chose it; otherwise the capsule.
    static func usesImmersiveLayout(platformID: String, prefersImmersive: Bool) -> Bool {
        prefersImmersive && edgeToEdgePlatformIDs.contains(platformID)
    }
    /// Facebook and Instagram open like their native apps on first use: provider header, feed, then navigation.
    /// A stored choice still wins, so Show Header and Immersive Layout remain reversible.
    static func immersivePreference(platformID: String, storedValue: Bool?) -> Bool {
        storedValue ?? ["facebook", "instagram"].contains(platformID)
    }
    @State private var prefersImmersive = false
    /// Instagram's Reels tab was tapped while the Hide Reels filter is on.
    @State private var showReelsHidden = false
    /// Facebook's app-style layout: its own one-line header, capsule footer.
    private var isFacebookAppStyle: Bool { platform.id == "facebook" && isEdgeToEdge }
    /// Instagram keeps the unified replacement header while its live footer follows scrolling.
    private var isInstagramAppStyle: Bool { platform.id == "instagram" && isEdgeToEdge }
    private var usesProviderAppStyle: Bool { isFacebookAppStyle || isInstagramAppStyle }
    /// Every app's page fills the entire screen and its header and footer float over it (QF-SOCIAL-033).
    /// Only the opt-in immersive layout of other providers keeps its own floating Close instead.
    private var usesFloatingChrome: Bool { !isEdgeToEdge || usesProviderAppStyle }
    @State private var webFrame: CGRect = .zero
    @State private var statusBarHeight: CGFloat = 0
    /// The home-indicator area. The page runs under it, but the floating footer stops just above the
    /// indicator, at the same 14 pt from the screen edge as Home's tab bar.
    @State private var homeIndicatorHeight: CGFloat = 0
    private var footerSafeAreaBottom: CGFloat {
        #if canImport(UIKit)
        max(homeIndicatorHeight, model?.webView.window?.safeAreaInsets.bottom ?? 0)
        #else
        homeIndicatorHeight
        #endif
    }
    private var floatingFooterBottomInset: CGFloat {
        // Every app's footer sits where the Home dock does: 14 pt above the screen's bottom edge, just
        // above the home indicator (Space.s4 on devices without one). See `RootView`'s tab bar inset.
        UnifiedFooterMetrics.bottomDistance(safeAreaBottom: footerSafeAreaBottom)
    }
    /// YouTube and YouTube Music reserve footer space outside the web view.
    private var usesClassicYouTubeChrome: Bool { PlatformTabs.usesClassicYouTubeChrome(platform.id) }
    /// Keeps the floating header clear of the clock; the window's inset covers the case where the
    /// measured safe area reads zero because the screen extends under the status bar.
    private var floatingHeaderTopInset: CGFloat {
        #if canImport(UIKit)
        ProviderChromeLayout.headerTopInset(measuredSafeAreaTop: statusBarHeight,
                                            windowSafeAreaTop: model?.webView.window?.safeAreaInsets.top)
        #else
        ProviderChromeLayout.headerTopInset(measuredSafeAreaTop: statusBarHeight, windowSafeAreaTop: nil)
        #endif
    }
    /// Inline video changes the page layout and footer, never the shared header.
    private var isVideoPage: Bool {
        usesFloatingChrome && (
            PlatformTabs.holdsVideoStill(platformID: platform.id, url: model?.currentURL)
                || PlatformTabs.hasActiveVideo(platformID: platform.id, snapshot: session.playbackSnapshot)
        )
    }
    /// Reels keep a stable viewport below the pinned header as playback controls appear.
    private var isFacebookReels: Bool {
        isFacebookAppStyle && isVideoPage && FacebookReels.isReelPage(model?.currentURL)
    }
    /// Shown briefly after Facebook confirms a double-tap Like (never for an unconfirmed press).
    @State private var reelLikeBurst = false
    @State private var reelLikeBurstHide: Task<Void, Never>?
    private func showReelLikeBurst() {
        reelLikeBurstHide?.cancel()
        withAnimation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.6)) { reelLikeBurst = true }
        AccessibilityNotification.Announcement("Liked").post()
        reelLikeBurstHide = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(800))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : Motion.gentle) { reelLikeBurst = false }
        }
    }
    private var streamingProvider: Bool {
        PlatformPlaybackCapabilities.streamingVideoIDs.contains(platform.id)
    }
    /// Only the fixed toolbar reserves space. Suggestions overlay the page without resizing video.
    @State private var toolbarHeight: CGFloat = ProviderChromeLayout.standardToolbarHeight + ProviderChromeLayout.toolbarTopPadding
    private var pinnedHeaderHeight: CGFloat {
        usesFloatingChrome
            ? ProviderChromeLayout.pinnedHeight(topInset: floatingHeaderTopInset, measuredToolbarHeight: toolbarHeight)
            : 0
    }

    static func suggestionHeight(available: CGFloat, header: CGFloat) -> CGFloat {
        // Search field, its outer padding and the gap above the suggestions.
        let remaining = available - header - Layout.minTap - 2 * Space.s8 - Space.s8
        return min(300, max(0, remaining))
    }
    /// On Reels a tap shows QuietFeed's playback controls (play/pause indicator, ±10 s, position, mute) for a
    /// few seconds; never the header or tabs. With VoiceOver they stay, so they remain reachable.
    @State private var reelControlsShown = false
    @State private var reelControlsHide: Task<Void, Never>?
    /// The live page decides whether a tab tap returns to a section or scrolls its root.
    /// Messages first explains the Messenger app handoff.
    private func openFacebookDestination(_ id: String) {
        if id == "messages" {
            showMessengerChoice = true
            return
        }
        guard let model else { return }
        Task { @MainActor in
            guard self.model === model, !session.isMinimized else { return }
            let notice = await model.facebookAction(id, animated: !reduceMotion)
            guard self.model === model, !session.isMinimized, let notice else { return }
            playerNotice = notice
        }
    }
    private func openFacebookGroupsFilter(_ id: String) {
        guard let model else { return }
        Task { @MainActor in
            guard self.model === model, !session.isMinimized else { return }
            let notice = await model.facebookGroupsFilter(id, animated: !reduceMotion)
            guard self.model === model, !session.isMinimized, let notice else { return }
            playerNotice = notice
        }
    }
    private func toggleReelControls() {
        reelControlsHide?.cancel()
        if reelControlsShown { reelControlsShown = false } else { showReelControls() }
    }
    /// In-window fullscreen's rotate button appears on a tap, with the provider's own controls, and
    /// hides after a short pause. With VoiceOver or Switch Control it stays, so it remains reachable.
    @State private var rotateButtonShown = false
    @State private var rotateButtonHide: Task<Void, Never>?
    private func showRotateButton() {
        rotateButtonHide?.cancel()
        rotateButtonShown = true
        rotateButtonHide = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : Motion.gentle) { rotateButtonShown = false }
        }
    }
    /// The rotate button follows the provider's controls as the page reports them; without a report,
    /// a tap shows it briefly. Assistive technologies keep it on screen.
    private func showsRotateButton(_ model: WebModel) -> Bool {
        guard WebModel.keepsVideoFullscreenInWindow(platformID: platform.id) else { return false }
        if voiceOverEnabled || switchControlEnabled { return true }
        return model.videoFullscreenControls ?? rotateButtonShown
    }
    /// Shows the temporary controls and hides them again after a short pause in use.
    private func showReelControls() {
        reelControlsHide?.cancel()
        reelControlsShown = true
        reelControlsHide = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            reelControlsShown = false
        }
    }
    /// Facebook's Groups filter chips beneath the same integrated header every provider uses.
    @ViewBuilder private func facebookHeaderStack(availableHeight: CGFloat) -> some View {
        let facebookActive = model?.facebookActiveDestinationID
        VStack(spacing: Space.s8) {
            browserTopBar(availableHeight: availableHeight)
            // Groups: the reference design's Feed, Your groups and Discover chips, each a real
            // Facebook view pressed through Facebook's own control when the page shows one.
            if let filters = PlatformTabs.facebookGroupsFilters(for: facebookActive) {
                GlassSegmentedControl(
                    segments: filters.map { GlassSegmentedControl.Segment(id: $0.id, title: $0.title) },
                    selection: PlatformTabs.facebookGroupsFilterID(for: model?.currentURL),
                    onSelect: { openFacebookGroupsFilter($0) }
                )
                .frame(maxWidth: 520)
                .padding(.horizontal, Space.s12)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
    /// The draggable floating Close control for edge-to-edge sites (kept out of `body` so it type-checks quickly).
    private var edgeControls: some View {
        GeometryReader { area in
            let rtl = direction == .rightToLeft
            let rest = EdgeControlsPlacement.center(shownEdgeCorner, in: area.size, rightToLeft: rtl)
            FloatingControls(
                platformName: platform.name,
                accent: PlatformAccentProvider.color(for: platform.id),
                onClose: { close() },
                closeFocusRequest: closeFocusRequest,
                onMove: { moveEdgeControls(to: edgeCorner.next) },
                accessibilityValue: "Position: \(edgeCorner.accessibilityLabel)",
                closeMenu: AnyView(edgePageActions)
            )
            .position(x: rest.x + edgeDrag.width, y: rest.y + edgeDrag.height)
            // Drag to any corner; a tap still reaches Close.
            .highPriorityGesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { edgeDrag = $0.translation }
                    .onEnded { value in
                        let landing = CGPoint(x: rest.x + value.predictedEndTranslation.width,
                                              y: rest.y + value.predictedEndTranslation.height)
                        moveEdgeControls(to: EdgeControlsPlacement.nearest(
                            to: landing, in: area.size, rightToLeft: direction == .rightToLeft
                        ))
                    }
            )
        }
    }
    /// Scrolling can hide the footer while the header remains pinned.
    private var footerHidden: Bool {
        usesFloatingChrome && !session.isMinimized && model?.isVideoFullscreen != true && !isVideoPage && !voiceOverEnabled && !showSearch
            && (model?.isImmersive ?? false) && (model?.isScrollActive ?? false)
    }
    @State private var overlayFooterTop: CGFloat?
    @State private var youtubeBarHeight: CGFloat = 0
    /// The page area covered by the floating header and footer, applied as scroll insets.
    private var overlayInsets: EdgeInsets {
        // Video pages sit below the header instead (see the web view's top padding), so no insets.
        guard usesFloatingChrome, !isVideoPage, webFrame.height > 0 else { return EdgeInsets() }
        let top = pinnedHeaderHeight
        // A small gap so the last item clears the floating capsule.
        let bottom: CGFloat = usesClassicYouTubeChrome ? 0 : (overlayFooterTop.map { webFrame.maxY - $0 + Space.s4 } ?? 0)
        return EdgeInsets(top: max(0, top), leading: 0, bottom: max(0, bottom), trailing: 0)
    }
    /// Keep the top obstruction while the footer scrolls away. Facebook and Instagram
    /// retain both insets to avoid triggering a provider layout change during scrolling.
    private var appliedOverlayInsets: EdgeInsets {
        if session.isMinimized || model?.isVideoFullscreen == true { return EdgeInsets() }
        guard footerHidden, !usesProviderAppStyle, webFrame.height > 0 else { return overlayInsets }
        return EdgeInsets(top: overlayInsets.top, leading: 0, bottom: 0, trailing: 0)
    }

    private func applyOverlayInsets() {
        let insets = appliedOverlayInsets
        model?.setOverlayInsets(top: insets.top, bottom: insets.bottom, chromeHidden: footerHidden && !usesProviderAppStyle)
    }
    private var isEdgeToEdge: Bool { Self.usesImmersiveLayout(platformID: platform.id, prefersImmersive: prefersImmersive) }
    /// DEBUG only: shows candidate footer tabs (`-QFCandidateFooters`) so routes can be checked signed in.
    private static var showsCandidateFooters: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-QFCandidateFooters")
        #else
        false
        #endif
    }

    private func setImmersive(_ on: Bool) {
        withAnimation(reduceMotion ? nil : Motion.gentle) { prefersImmersive = on }
        UserDefaults.standard.set(on, forKey: Self.immersiveDefaultsKey(platform.id))
    }

    /// Whether an explicit link may open inside this account's parked page instead of a fresh WebView
    /// (QF-SOCIAL-008). Social providers only; history resumes (a playback position) keep their own page.
    static func reusesParkedPageForLink(platformID: String, hasResumePosition: Bool) -> Bool {
        edgeToEdgePlatformIDs.contains(platformID) && !hasResumePosition
    }

    /// Which of the shared capsule's parts this platform shows (QF-UNIFIED-HEADER-010).
    private var headerStyle: PlatformHeaderStyle { PlatformHeaderStyle.forPlatform(platform.id) }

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
        // Split into pieces so the compiler can type-check the long modifier chain.
        withYouTubeTools(withLifecycle(playerSurface).overlay { queueCountdown })
            .confirmationDialog("Playback Speed", isPresented: $showSpeed, titleVisibility: .visible) {
                ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0], id: \.self) { speed in
                    Button(String(format: "%g×", speed)) { playerCommand(.speed, speed) }
                }
            }
            .confirmationDialog("Page Shortcuts", isPresented: $showShortcuts, titleVisibility: .visible) {
                ForEach(pageShortcuts, id: \.rawValue) { item in
                    Button(item.rawValue) { siteAction(item) }
                }
            }
            .alert("Page Controls", isPresented: Binding(
                get: { playerNotice != nil }, set: { if !$0 { playerNotice = nil } }
            )) { Button("OK", role: .cancel) {} } message: { Text(playerNotice ?? "") }
            .sheet(isPresented: $showSessions) { ObsidianSessionSwitcher() }
            .sheet(isPresented: $showFacebookMore) {
                FacebookMoreSheet(
                    activeID: PlatformTabs.facebookFooterSelection(for: model?.facebookActiveDestinationID),
                    badges: model?.facebookBadges ?? [:],
                    storedTabs: $facebookFooterStored,
                    onOpen: { openFacebookDestination($0) }
                )
            }
            // Facebook's mobile website can hand Messages to the Messenger app. Say so, and let the person choose;
            // QuietFeed never reads, simulates or sends conversations.
            .alert("Messages Open in Messenger", isPresented: $showMessengerChoice) {
                if let messenger = URL(string: "https://www.messenger.com/") {
                    Button("Open Messenger") { openURL(messenger) }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Facebook's mobile website doesn't show conversations; it sends them to the Messenger app. QuietFeed never reads or sends messages.")
            }
            .alert("Reels are hidden", isPresented: $showReelsHidden) {
                Button("Open Filters") { showFilters = true }
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your Hide Reels filter is on. Turn it off in Filters to watch Reels here.")
            }
            .sheet(isPresented: $showLoginMethods) {
                LoginMethodSheet(platform: platform) { method in signIn(using: method) }
            }
            // Extra tabs (pop-ups, sign-in, Open in New Tab) cover the page; the page keeps running under them.
            #if os(iOS)
            .fullScreenCover(isPresented: tabsPresented) {
                if let model { BrowserTabsScreen(model: model, platform: platform) }
            }
            #else
            .sheet(isPresented: tabsPresented) {
                if let model { BrowserTabsScreen(model: model, platform: platform) }
            }
            #endif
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

    /// The page itself, which shrinks into the mini-player without being rebuilt.
    private var playerSurface: some View {
        GeometryReader { geo in
            let minimized = session.isMinimized
            let videoFullscreen = model?.isVideoFullscreen ?? false
            // YouTube's watch page in landscape: no footer, and the page narrows so its 16:9 player fits
            // below the header (it ran under the footer, out of reach). Full screen and the mini-player are unchanged.
            let landscapeWatch = usesFloatingChrome && !minimized && !videoFullscreen && geo.size.width > geo.size.height
                && PlatformTabs.isYouTubeWatchPage(platformID: platform.id, url: model?.currentURL)
            let watchWidth: CGFloat = landscapeWatch
                ? PlatformTabs.youTubeLandscapeWatchWidth(available: geo.size, headerHeight: pinnedHeaderHeight,
                                                         url: model?.currentURL)
                : .infinity
            let watchSide: CGFloat = landscapeWatch ? (geo.size.width - watchWidth) / 2 : 0
            let watchBack = landscapeWatch && (model?.canGoBack ?? false)
            // Each landscape playlist page (and each rotation into landscape) collapses YouTube's panel once.
            let playlistPanelKey: URL? = landscapeWatch && PlatformTabs.isYouTubePlaylist(url: model?.currentURL)
                ? model?.currentURL : nil
            // The skinned YouTube page's colour, so the free sides beside the narrowed page match it.
            let surfaceColor: Color = isEdgeToEdge && !minimized ? .black
                : landscapeWatch ? ObsidianGlass.background : Theme.color.bg
            // The measured UnifiedFooter already includes its bottom placement padding.
            let reserveTabs = usesClassicYouTubeChrome && usesFloatingChrome && !minimized && !videoFullscreen
                && !isVideoPage && !landscapeWatch && !isKeyboardVisible && !platformTabs.isEmpty && !footerHidden
            let reelControlsVisible = isFacebookReels && (reelControlsShown || voiceOverEnabled || switchControlEnabled)
                && !minimized && !videoFullscreen && scenePhase == .active
            let docked = minimized && musicProvider
            let footerShowsLabels = UnifiedFooterMetrics.showsLabels(
                dynamicTypeIsAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
                compactHeight: verticalSizeClass == .compact
            )
            let window = MiniPlayerLayout.Window(
                bounds: geo.size,
                keyboard: isKeyboardVisible,
                largeText: dynamicTypeSize.isAccessibilitySize,
                footerShowsLabels: footerShowsLabels,
                safeAreaBottom: footerSafeAreaBottom,
                viewport: viewport, rightToLeft: direction == .rightToLeft
            )
            let miniSize = window.video
            // Keep QuietFeed's native browser controls available during normal browsing.
            // Only true fullscreen video hides app chrome.
            let barHidden = !minimized && videoFullscreen
            VStack(spacing: 0) {
                // With QuietFeed's header hidden, Close sits centred in a slim strip of their
                // own above the page, so they never cover the site's controls. Sites get them inside
                // their own bar instead, and the strip only if that bar still can't be found once the
                // page has loaded; while it loads they float over the blank page, so nothing jumps.
                if barHidden && !videoFullscreen
                    && (!usesSiteBarLayout || (model?.siteNavAnchor == .missing && !isPageLoading)) {
                    FloatingControls(
                        platformName: platform.name,
                        accent: PlatformAccentProvider.color(for: platform.id),
                        onClose: { close() }
                    )
                    .frame(maxWidth: .infinity)
                    .gesture(swipeDownToMinimize)
                }
                ZStack {
                    if let model {
                        WebViewContainer(
                            model: model,
                            colorScheme: colorScheme,
                            holdsVideoStill: PlatformTabs.holdsVideoStill(platformID: platform.id, url: model.currentURL),
                            locksSideways: PlatformTabs.locksSidewaysPanning(platformID: platform.id, url: model.currentURL),
                            freezesPage: videoFullscreen && !minimized,
                            isInteractive: !docked
                        )
                            .frame(width: docked ? geo.size.width : nil, height: docked ? geo.size.height : nil)
                            .allowsHitTesting(!docked)
                            .accessibilityHidden(minimized)
                            // Inline video reserves the measured header once, outside the web view.
                            .padding(.top, !videoFullscreen && isVideoPage && !minimized ? pinnedHeaderHeight : 0)
                            // Reels run to the screen's bottom edge. TikTok's feed ends above the home indicator,
                            // since its own tab bar would otherwise run off the screen.
                            .padding(.bottom, !videoFullscreen && isVideoPage && !minimized && platform.id == "tiktok" ? homeIndicatorHeight : 0)
                            .ignoresSafeArea(.container, edges: usesFloatingChrome && !minimized ? .top : [])
                            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { webFrame = $0 }
                            .padding(.bottom, reserveTabs ? youtubeBarHeight : 0)
                            .frame(maxWidth: watchWidth)
                            .task(id: playlistPanelKey) {
                                if playlistPanelKey != nil { await model.collapseYouTubePlaylistPanel() }
                            }
                            .animation(reduceMotion || videoFullscreen ? nil : Motion.gentle, value: reserveTabs)
                        if !minimized && !videoFullscreen { overlay(for: model) }
                        // The footer was the watch page's way back; without it, Back sits in the free side area
                        // below the header, clear of the Dynamic Island (which is vertically centred).
                        if watchBack {
                            LandscapeWatchBackButton(sideWidth: watchSide, top: pinnedHeaderHeight + Space.s8) {
                                model.goBack()
                            }
                        }
                        #if os(iOS)
                        // QuietFeed's header and ••• panel button follow the provider's controls. In-window
                        // fullscreen has no AVKit orientation control, so Rotate lives in the ••• panel.
                        if videoFullscreen && !minimized && (showsRotateButton(model) || fullscreenPlayer.toolsVisible) && !fullscreenPlayer.isScreenLocked
                            && fullscreenPlayer.engine.capabilities.contains(.rotation) {
                            let shareTarget = YouTubeShareTarget(model.currentURL)
                            FullscreenInfoOverlay(coordinator: fullscreenPlayer,
                                                  isLandscape: geo.size.width > geo.size.height,
                                                  destinations: fullscreenDestinations(for: model),
                                                  queueAutoplay: $autoAdvanceQueue,
                                                  offersAirPlay: canOfferAirPlay,
                                                  // The discussion panel reads the inline watch page.
                                                  onComments: shareTarget == nil ? nil : {
                                                      let page = model.currentURL
                                                      fullscreenPlayer.leaveFullscreen { model in
                                                          if model.currentURL == page { showDiscussion = true }
                                                      }
                                                  },
                                                  shareURL: shareTarget?.url())
                                .transition(.opacity)
                        }
                        if videoFullscreen && !minimized && fullscreenPlayer.isScreenLocked {
                            FullscreenLockOverlay(coordinator: fullscreenPlayer)
                        }
                        #endif
                    } else {
                        ProgressView().accessibilityLabel("Loading")
                    }
                    if minimized && !docked {
                        miniControls(size: miniSize).task(id: miniVideoKey) { await monitorMiniVideo() }
                            .task(id: miniCommand?.id) { await checkMiniTransport() }
                            .task(id: miniCommand?.id) { await expireMiniCommand() }
                            .onChange(of: miniVideoKey) { _, key in
                                miniCommand = nil
                                miniSeekUnavailable = false
                                miniControlsHideTask?.cancel()
                                if key != nil && miniControlsShown { revealMiniControls() }
                            }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                // QuietFeed's floating navigation replaces the provider's own bottom bar (hidden by the
                // skin), so there is one bar. The provider's mini player sits directly above it.
                .safeAreaInset(edge: .bottom) {
                    if platform.id == "amazon_prime", !minimized, !videoFullscreen,
                       let model, model.state == .buffering || model.primePlaybackStalled {
                        HStack(spacing: 12) {
                            Text(model.primePlaybackStalled ? "Playback stuck" : "Playback waiting")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Reload page") { model.reload() }
                                .accessibilityHint("Reloads Prime Video. You may need to start playback again.")
                            if let openInSafari {
                                Button("Safari", action: openInSafari)
                                    .accessibilityLabel("Open in Safari")
                            }
                        }
                        .font(.footnote)
                        .padding(12)
                        .background(Theme.color.bg)
                    }
                }
                // Keep dark status icons readable over dark provider artwork.
                .overlay(alignment: .top) {
                    if ProviderChromeLayout.showsStatusBarScrim(
                        chromeVisible: usesFloatingChrome && !minimized && !videoFullscreen,
                        integrated: headerStyle.treatment == .integrated, searching: showSearch,
                        pageTopIsLight: model?.pageTopIsLight ?? false) {
                        LinearGradient(colors: [.white.opacity(0.86), .clear], startPoint: .top, endPoint: .bottom)
                            .frame(height: floatingHeaderTopInset)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    }
                }
                // Every app: header and footer float over the full-screen page.
                .overlay(alignment: .top) {
                    if usesFloatingChrome && !minimized && !videoFullscreen {
                        Group {
                            if isFacebookAppStyle {
                                facebookHeaderStack(availableHeight: geo.size.height)
                            } else {
                                browserTopBar(availableHeight: geo.size.height)
                            }
                        }
                        .padding(.top, floatingHeaderTopInset)
                        .background(alignment: .top) {
                            if let backdrop = ProviderChromeLayout.headerBackdrop(
                                integrated: headerStyle.treatment == .integrated, searching: showSearch) {
                                // The single owner of the paint from the screen's top edge to the header's
                                // bottom (status bar included): the page starts below the header, so without
                                // it the web view's black under-page colour showed there (YouTube, YouTube
                                // Music, HBO Max; simulator). The fade covers exactly the measured status bar
                                // plus toolbar; an open search panel or Facebook's filters sit on the plain base.
                                ZStack(alignment: .top) {
                                    ObsidianGlass.background.ignoresSafeArea(edges: .top)
                                    if backdrop == .integratedFade {
                                        IntegratedHeaderBackdrop(accent: PlatformAccentProvider.color(for: platform.id))
                                            .frame(height: pinnedHeaderHeight)
                                    }
                                }
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                            }
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .gesture(swipeDownToMinimize, including: showSearch ? .subviews : .all)
                    }
                }
                .overlay(alignment: .bottom) {
                    if usesFloatingChrome && !minimized && !videoFullscreen {
                        VStack(alignment: .leading, spacing: Space.s8) {
                            // Hidden while typing so it does not cover a comment composer.
                            // No tab bar over any video page, Facebook Reels included; Back is the way out.
                            if !platformTabs.isEmpty && !isKeyboardVisible && !isVideoPage && !landscapeWatch {
                                UnifiedFooter(items: platformTabs)
                                    .unifiedFooterPlacement(safeAreaBottom: footerSafeAreaBottom)
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: {
                                        if !footerHidden { overlayFooterTop = $0 }
                                    }
                                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                                        if usesClassicYouTubeChrome { youtubeBarHeight = height }
                                    }
                                    .onDisappear { overlayFooterTop = nil }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background {
                            if isFacebookAppStyle && !isFacebookReels && !isKeyboardVisible && !platformTabs.isEmpty {
                                LinearGradient(colors: [Color.clear, .white.opacity(0.68), ObsidianGlass.background],
                                               startPoint: .top, endPoint: .bottom)
                                    .allowsHitTesting(false)
                            }
                        }
                        .offset(y: footerHidden ? 160 : 0)
                        .opacity(footerHidden ? 0 : 1)
                        .allowsHitTesting(!footerHidden)
                        .accessibilityHidden(footerHidden)
                        .animation(reduceMotion ? nil : Motion.gentle, value: footerHidden)
                    }
                }
                // Facebook Reels: a reel that stalls, fails or loses the network says so, with Retry where it helps.
                .overlay(alignment: .bottom) {
                    if isFacebookReels && !minimized && !videoFullscreen,
                       let status = model?.facebookReels, status.needsAttention {
                        FacebookReelNotice(state: status.state, onRetry: { model?.retryFacebookReel() })
                            .padding(.bottom, floatingFooterBottomInset + Space.s12)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                // Reels: temporary glass controls (−10 s, play/pause, +10 s, position, mute) after a tap.
                .overlay {
                    if reelControlsVisible {
                        FacebookReelControls(
                            snapshot: reelSnapshot,
                            onToggle: { model?.facebookReelCommand("toggle"); showReelControls() },
                            onSkip: { model?.facebookReelCommand("skip", value: $0); showReelControls() },
                            onSeek: { model?.facebookReelCommand("seekTo", value: $0); showReelControls() },
                            onMute: { model?.facebookReelCommand("mute"); showReelControls() },
                            onScrubbing: { showReelControls() }
                        )
                        .padding(.top, floatingHeaderTopInset + 64)
                        .padding(.bottom, floatingFooterBottomInset + 40)
                        .transition(.opacity)
                    }
                }
                .task(id: reelControlsVisible) {
                    guard reelControlsVisible else { reelSnapshot = nil; return }
                    while !Task.isCancelled {
                        let snapshot = await model?.facebookReelSnapshot()
                        guard !Task.isCancelled else { return }
                        if snapshot != reelSnapshot { reelSnapshot = snapshot }
                        try? await Task.sleep(for: .milliseconds(500))
                    }
                }
                // Facebook draws its pages light unless its own Dark mode is on; say where to change it, once.
                .overlay(alignment: .bottom) {
                    if isFacebookAppStyle && !isFacebookReels && !facebookDarkTipDismissed && !minimized && !videoFullscreen
                        && !(model?.pageTopIsLight ?? false) && model?.facebookActiveDestinationID == "home" {
                        FacebookDarkModeTip(
                            onShow: {
                                facebookDarkTipDismissed = true
                                openFacebookDestination("menu")
                            },
                            onDismiss: { withAnimation(Motion.gentle) { facebookDarkTipDismissed = true } }
                        )
                        .padding(.bottom, floatingFooterBottomInset + 80)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .overlay {
                    if isFacebookReels && reelLikeBurst {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 96))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.4), radius: 8)
                            .scaleEffect(reduceMotion ? 1 : 1.05)
                            .transition(reduceMotion ? .opacity : .scale(scale: 0.4).combined(with: .opacity))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .onChange(of: model?.facebookReelsLikes ?? 0) { _, _ in if isFacebookReels { showReelLikeBurst() } }
                .onChange(of: model?.facebookReelsTaps ?? 0) { _, _ in if isFacebookReels { toggleReelControls() } }
                .onChange(of: model?.videoFullscreenTaps ?? 0) { _, _ in
                    // Only the fallback; once the page reports its controls, the button follows those.
                    guard model?.videoFullscreenControls == nil else { return }
                    withAnimation(reduceMotion ? nil : Motion.gentle) { showRotateButton() }
                }
                .onChange(of: model?.isVideoFullscreen ?? false) { _, active in
                    // Entering shows it with the provider's controls; leaving clears it.
                    if active { showRotateButton() } else { rotateButtonHide?.cancel(); rotateButtonShown = false }
                }
                .onChange(of: isFacebookReels, initial: true) { _, _ in
                    // Entering or leaving Reels starts clean: only the video; the bars return on leaving.
                    reelControlsHide?.cancel()
                    reelControlsShown = false
                }
                // Close takes the slot of the site's logo, which the page keeps free and
                // reports frame by frame, so they line up with the site's icons and slide away
                // with its bar rather than over the content.
                .overlay(alignment: .topLeading) {
                    if barHidden && !videoFullscreen && usesSiteBarLayout,
                       case .visible(let slot) = model?.siteNavAnchor {
                        FloatingControls(
                            platformName: platform.name,
                            accent: PlatformAccentProvider.color(for: platform.id),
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
                            accent: PlatformAccentProvider.color(for: platform.id),
                            onClose: { close() }
                        )
                        .gesture(swipeDownToMinimize)
                    }
                }
                .overlay {
                    // Facebook's and Instagram's header capsules carry Close, so they get no floating pair.
                    if isEdgeToEdge && !minimized && !videoFullscreen && !usesProviderAppStyle {
                        edgeControls
                    }
                }
                .background(surfaceColor)
            }
            .frame(width: docked ? window.dock.width : (minimized ? miniSize.width : geo.size.width),
                   height: docked ? window.dock.height : (minimized ? miniSize.height : geo.size.height))
            .overlay {
                if docked, let dockState {
                    let request = scenePhase == .active ? pendingSkip : nil
                    MusicDock(state: dockState, platformID: platform.id, window: window, expand: expand, close: close, command: playerCommand)
                        .task(id: request) {
                            if let request { await recoverStalledSkip(request) }
                        }
                        .task(id: DockRefreshKey(phase: scenePhase, revision: dockRefreshRevision)) {
                            await refreshDock()
                        }
                }
            }
            .background(minimized ? Theme.color.bg : .clear)
            .clipShape(RoundedRectangle(cornerRadius: minimized ? Radius.md : 0, style: .continuous))
            .overlay {
                if minimized && usesClassicYouTubeChrome {
                    RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 1).allowsHitTesting(false)
                } else if minimized { glassEdge(cornerRadius: Radius.md) }
            }
            .shadow(color: minimized ? Shadow.pop.color : .clear, radius: Shadow.pop.radius, y: Shadow.pop.y)
            // Hide the clipped provider page while keeping the recovery controls interactive.
            .opacity(docked && dockState == nil ? 0 : 1)
            .overlay {
                if docked && dockState == nil {
                    restoringMusicControls(width: window.dock.width)
                        .task(id: restoreKey) { await adoptRestoredMusicDock() }
                        .task(id: restoreKey) { await expireMusicRestore() }
                }
            }
            .position(docked
                      ? window.dockCenter
                      : minimized
                      ? miniCenter(in: geo.size, window: window, dragging: miniDrag)
                      : CGPoint(x: geo.size.width / 2, y: geo.size.height / 2))
            .gesture(miniDragGesture(in: geo.size, window: window), including: minimized && !videoFullscreen && !docked ? .all : .subviews)
        }
        // Every provider uses the same edge-to-edge browser viewport at the bottom.
        // The native top bar still keeps content clear of the status area. Facebook's app-style layout
        // also reaches the top edge (the page runs under the status bar; its floating header stays
        // inside the safe area), otherwise the screen frame clips the page below the status bar.
        // In landscape the page also uses the full width; the centred header and footer stay clear of the sides.
        .ignoresSafeArea(.container, edges: model?.isVideoFullscreen == true ? .all : (session.isMinimized ? [] : (usesFloatingChrome ? .all : [.bottom, .horizontal])))
        #if os(iOS)
        // In-window fullscreen puts the provider's seek bar near the bottom edge; a drag there
        // reaches the page first, and the home gesture needs a second swipe.
        .defersSystemGestures(on: model?.isVideoFullscreen == true && !session.isMinimized
                              && WebModel.keepsVideoFullscreenInWindow(platformID: platform.id) ? .bottom : [])
        #endif
        // The status bar height, read by a view that keeps the safe area: Facebook's floating header sits
        // below the clock even though the page runs under it.
        .background {
            Color.clear
                .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.top } action: { statusBarHeight = $0 }
                .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { homeIndicatorHeight = $0 }
        }
        // Full screen covers the tabs edge to edge; the mini-player leaves them visible and usable.
        .background {
            if session.isMinimized {
                EmptyView()
            } else if model?.isVideoFullscreen == true || usesSiteBarLayout || isEdgeToEdge {
                Color.black.ignoresSafeArea()
            } else {
                ObsidianGlassBackground()
            }
        }
    }

    /// Loading, parking, and the playback and connectivity events the page reacts to.
    /// Queue, result-browser, creator, AirPlay and watch-control presentation, split from `body`
    /// so the compiler can type-check the long modifier chain. Modifier order is unchanged.
    private func withYouTubeTools(_ content: some View) -> some View {
        content
            .onChange(of: allowsQueuePresentation) { _, allowed in
                if !allowed { model?.cancelQueueFullscreen() }
            }
            .task(id: model?.queuedFullscreenPage) {
                guard let model, let page = model.queuedFullscreenPage else { return }
                guard allowsQueuePresentation else { model.cancelQueueFullscreen(); return }
                await model.restoreQueueFullscreen(page)
            }
            .onChange(of: model?.queueCompletion) { _, token in
                pendingNext = nil
                guard let token, let model, let page = model.currentURL,
                      let link = WatchLaterLinkValidator.validate(page, platforms: [platform]),
                      link.hasStableContentID else { return }
                let current = WebModel.QueueCard(id: link.canonicalKey,
                    title: SavedVideoTitle.pageTitle(model.webView?.title, platformName: "YouTube") ?? "Current video",
                    url: link.url)
                guard let next = queueRepeat.next(in: videoQueue, current: current) else { return }
                let request = QueueAdvance(token: token, owner: ObjectIdentifier(model),
                    generation: session.playbackSnapshot.generation, page: page, next: next,
                    current: current, mode: queueRepeat, fullscreen: model.isVideoFullscreen)
                guard canShowNext(request) else { return }
                queueSeconds = 5
                pendingNext = request
            }
            .onChange(of: pendingNext.map { canShowNext($0) } ?? false) { _, valid in
                if !valid { pendingNext = nil }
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
                healthModel: model,
                recoveryHint: PlatformHealthReport.recoveryHint(online: connectivity.isOnline,
                    entries: model?.diagnosticsSnapshot.entries ?? []),
                releaseAccountStore: releaseAccountStore,
                authStatus: model?.authStatus ?? .unknown,
                onSignIn: { showLoginMethods = true },
                onOpenInSafari: openInSafari
            ))
            .sheet(isPresented: $showResultFilters) {
                if let model, let owner = model.dataStoreID, let page = model.youtubeResultsPage {
                    YouTubeResultBrowser(model: model, platform: platform, owner: owner, page: page,
                                         includeShorts: filtersPaused || toggles["hide_shorts"] == false,
                                         queue: $videoQueue)
                        .id(owner)
                }
            }
            .onChange(of: model?.currentURL) { _, _ in showResultFilters = false }
            .sheet(isPresented: $showDiscussion) {
                if let model, let owner = model.dataStoreID, let page = model.currentURL,
                   let target = YouTubeShareTarget(page) {
                    YouTubeDiscussion(model: model, owner: owner, page: page, target: target).id(owner)
                }
            }
            .onChange(of: model?.currentURL) { _, _ in showDiscussion = false }
            .sheet(isPresented: $showCreators) {
                if let model, let owner = model.dataStoreID {
                    YouTubeCreatorsPanel(model: model, owner: owner).id(owner)
                }
            }
            .sheet(isPresented: $showDailymotionHome) {
                if let model, let dailymotionFeed {
                    DailymotionHomeScreen(accountID: model.dataStoreID, feed: dailymotionFeed, client: .shared) { url in
                        guard self.model === model else { return }
                        model.open(url)
                    }
                    .id(model.dataStoreID)
                }
            }
            .onChange(of: model?.currentURL, initial: true) { _, url in
                guard platform.id == "dailymotion", !dailymotionHomeOffered, model != nil, !session.isMinimized,
                      DailymotionHomeScreen.isStartPage(url) else { return }
                dailymotionHomeOffered = true
                presentDailymotionHome()
            }
            .sheet(isPresented: $showQueue, onDismiss: {
                queueRequest = nil
                queueCards = []
                queueHint = nil
            }) { queuePanel }
            #if os(iOS) && canImport(AVKit)
            .sheet(item: $airPlayRequest) { request in
                NavigationStack {
                    VStack(spacing: Space.s16) {
                        if canOfferAirPlay, session.playbackSnapshot.generation == request.generation,
                           model?.currentURL == request.url {
                            QuietFeedVideoRoutePicker()
                                .frame(width: 64, height: 64)
                            Text("Choose an AirPlay display")
                                .font(.headline)
                            Text("Video requires a compatible receiver and provider permission. In a car, select a display only when safe to do so.")
                                .font(.footnote)
                                .foregroundStyle(Theme.color.textMuted)
                                .multilineTextAlignment(.center)
                        } else {
                            Text("Playback changed. Reopen AirPlay from the current video.")
                                .font(.footnote)
                        }
                    }
                    .padding(Space.s24)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background { ObsidianGlassBackground() }
                    .navigationTitle("AirPlay")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { airPlayRequest = nil }
                    } }
                }
            }
            .onChange(of: model?.currentURL) { _, _ in airPlayRequest = nil }
            .onChange(of: session.playbackSnapshot.generation) { _, _ in airPlayRequest = nil }
            #endif
            .sheet(isPresented: $showWatchControls) {
                if let model {
                    YouTubeWatchControls(model: model)
                        .presentationDetents([.medium, .large])
                }
            }
            .onChange(of: model?.currentURL) { _, _ in showWatchControls = false }
            .onChange(of: session.playbackSnapshot.generation) { _, _ in showWatchControls = false }
    }

    private func withLifecycle(_ content: some View) -> some View {
        content
        #if os(iOS)
        .modifier(FullscreenPlayerEvents(
            coordinator: fullscreenPlayer,
            model: model,
            isActive: scenePhase == .active,
            isMinimized: session.isMinimized,
            isWatchPage: PlatformTabs.isYouTubeWatchPage(platformID: platform.id, url: model?.currentURL)
        ))
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillShowNotification) {
                isKeyboardVisible = true
            }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: UIResponder.keyboardWillHideNotification) {
                isKeyboardVisible = false
            }
        }
        #endif
        .task {
            let immersiveKey = Self.immersiveDefaultsKey(platform.id)
            prefersImmersive = Self.immersivePreference(
                platformID: platform.id,
                storedValue: UserDefaults.standard.object(forKey: immersiveKey) as? Bool
            )
            edgeCorner = EdgeControlsPlacement.Corner(
                rawValue: UserDefaults.standard.string(forKey: EdgeControlsPlacement.defaultsKey(platform.id)))
            miniCorner = MiniCorner(
                rawValue: UserDefaults.standard.string(forKey: Self.miniCornerDefaultsKey(platform.id)))
            start()
            // A page kept from earlier still has the mode it loaded with; apply the current one now.
            model?.configurePrimeSkipOnly()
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
                    model.park(preserveMusicIntent: session.shouldPreserveMusicIntent(model))
                    session.preload(model)
                }
            }
        }
        .onChange(of: toggles) { _, new in
            guard !filtersPaused else { return }
            model?.updateRules(ruleStore.enabledRules(for: platform.id, toggles: new))
        }
        .onChange(of: miniCorner) { _, corner in
            UserDefaults.standard.set(corner.rawValue, forKey: Self.miniCornerDefaultsKey(platform.id))
        }
        // Facebook's own top bar is hidden only while QuietFeed's Facebook header replaces it.
        .onChange(of: isEdgeToEdge, initial: true) { _, edgeToEdge in
            model?.setFacebookHeaderReplaced(edgeToEdge)
        }
        .onChange(of: model.map { ObjectIdentifier($0) }, initial: true) { _, _ in
            model?.connectivityChanged(isOnline: connectivity.isOnline)
            videoQueue = []
            personalizedQueue = false
            showWatchControls = false
            showCreators = false
            showDiscussion = false
            showResultFilters = false
            autoAdvanceQueue = false
            queueRepeat = .off
            pendingNext = nil
            queueCards = []
            showQueue = false
            model?.setFacebookHeaderReplaced(isEdgeToEdge)
            applyOverlayInsets()
        }
        .onChange(of: appliedOverlayInsets) { applyOverlayInsets() }
        .onChange(of: footerHidden) { if !usesProviderAppStyle { applyOverlayInsets() } }
        .onChange(of: connectivity.isOnline) { _, online in
            model?.connectivityChanged(isOnline: online)
        }
        .onChange(of: model?.isVideoFullscreen ?? false, initial: true) { _, active in
            session.setVideoFullscreen(active)
            if active {
                showSearch = false
                if session.isMinimized { expand() }
            }
            applyOverlayInsets()
            if isFacebookAppStyle {
                if active {
                    reelControlsHide?.cancel()
                    reelControlsShown = false
                } else if !session.isMinimized {
                    // Restore the pinned header when leaving system fullscreen.
                    model?.revealBrowserControls()
                    applyOverlayInsets()
                }
            }
            #if os(iOS)
            if WebModel.keepsVideoFullscreenInWindow(platformID: platform.id) {
                fullscreenPlayer.pageFullscreenChanged(active)
            }
            #endif
            if platform.id == "youtube" && !active {
                showSearch = false
                model?.revealBrowserControls()
                applyOverlayInsets()
            }
        }
        .onChange(of: model?.isPictureInPictureActive ?? false) { _, active in
            session.setPictureInPicture(active)
        }
        .onChange(of: session.isMinimized) { _, minimized in
            // Reopening the active platform from Home expands through PlayerSession rather than
            // this view's tap handler. Always restore the page on every expansion path.
            if !minimized {
                miniCommand = nil
                miniControlsHideTask?.cancel()
                miniControlsShown = false
                miniSeekUnavailable = false
                dockState = nil
                dockSkipPhase = .ready
                dockRefreshRevision &+= 1
                pendingSkip = nil
                if !musicProvider { model?.setMiniPlayerMode(false) }
                // The expanded view is mounted now, including when Home reopened the provider.
                if session.platform?.id == platform.id, scenePhase == .active,
                   model?.isVideoFullscreen != true, !showSearch {
                    closeFocusRequest &+= 1
                }
            }
        }
        .onChange(of: scenePhase) { previous, phase in
            #if DEBUG
            print("[QF-PIP] scene \(previous) -> \(phase)")
            #endif
            // Leaving goes active → inactive → background. Note what's playing while still
            // inactive (nothing is paused yet), then resume only that once in the background.
            if previous == .active && phase == .inactive {
                model?.applicationWillResignActive()
                startPictureInPictureOnLeaving()
            } else if phase == .background {
                usage.end()
                model?.continuePlaybackInBackground()
            } else if phase == .active {
                usage.begin(platformID: platform.id)
                // Also covers a glance at Control Center (inactive and straight back), which
                // would otherwise leave the video floating over QuietFeed itself.
                #if os(iOS)
                model?.applicationBecameActive(
                    miniPlayerMode: !musicProvider && session.webViewPresentation == .miniPlayer
                )
                #endif
            }
        }
    }

    /// The provider destinations in QuietFeed's bottom navigation: verified tabs, plus candidates in DEBUG with
    /// `-QFCandidateFooters` (QF-SOCIAL-010).
    private var platformTabs: [UnifiedFooterItem] {
        if isInstagramAppStyle {
            // Instagram's app tab bar. Tabs press Instagram's own links (Hide Explore sends Search to Instagram's
            // search page). Reels is always offered; while Hide Reels is on it explains the filter instead of
            // opening. Profile appears once the page's link is found, with the profile picture when available.
            let found = model?.instagramNavigationIDs ?? []
            let reelsBlocked = enabledKeys.contains("hide_reels")
            let active = (model?.instagramOnProfile ?? false)
                ? "profile" : PlatformTabs.activeInstagramDestinationID(for: model?.currentURL)
            return PlatformTabs.instagramDestinations.compactMap { destination in
                if destination.paths.isEmpty && !found.contains(destination.id) { return nil }
                return UnifiedFooterItem(id: destination.id, title: destination.title, symbol: destination.symbol,
                                                  isActive: destination.id == active,
                                                  imageURL: destination.id == "profile" ? model?.instagramAvatarURL : nil) {
                    if destination.id == "reels" && reelsBlocked {
                        showReelsHidden = true
                    } else {
                        model?.pressInstagramDestination(destination.id)
                    }
                }
            }
        }
        if platform.id == "facebook" {
            // The person's pinned tabs, then More. Tabs press Facebook's own link when the
            // page has one, otherwise open their route in place. Badges are Facebook's own unread counts.
            let active = PlatformTabs.facebookFooterSelection(for: model?.facebookActiveDestinationID)
            let pinned = PlatformTabs.facebookFooterIDs(stored: facebookFooterStored)
            let badges = model?.facebookBadges ?? [:]
            var items: [UnifiedFooterItem] = pinned.compactMap { id in
                guard let destination = PlatformTabs.facebookDestinations.first(where: { $0.id == id }) else { return nil }
                return UnifiedFooterItem(
                    id: destination.id,
                    title: destination.footerTitle,
                    symbol: destination.symbol,
                    isActive: destination.id == active,
                    imageURL: destination.id == "profile" ? model?.facebookAvatarURL : nil,
                    badge: badges[destination.id]
                ) {
                    openFacebookDestination(destination.id)
                }
            }
            // The header's bell always shows Notifications, so More never counts it a second time.
            let menuBadge = badges.filter { !pinned.contains($0.key) && $0.key != "notifications" }.values.reduce(0, +)
            items.append(UnifiedFooterItem(
                id: "menu", title: "More", symbol: "line.3.horizontal",
                // Like iOS's More tab: selected on any recognized page that has no tab of its own.
                isActive: active.map { !pinned.contains($0) } ?? false,
                badge: menuBadge > 0 ? menuBadge : nil
            ) {
                showFacebookMore = true
            })
            return items
        }
        let candidates = Self.showsCandidateFooters
        let providerTabs = PlatformTabs.tabs(for: platform.id, includeCandidates: candidates)
        if providerTabs.isEmpty {
            // No verified provider tabs: QuietFeed's own actions, so every app has the Home-style footer.
            let onStart = PlatformTabs.isStartPage(model?.currentURL, base: platform.baseUrl)
            return PlatformTabs.FooterAction.allCases.map { action in
                let isActive = switch action {
                case .home: onStart && !showSearch
                case .search: showSearch
                case .save, .filters: false
                }
                return UnifiedFooterItem(id: action.id, title: action.title, symbol: action.symbol,
                                                  isActive: isActive) {
                    switch action {
                    case .home:
                        withAnimation(Motion.gentle) { showSearch = false }
                        model?.loadHome()
                    case .search: withAnimation(Motion.gentle) { showSearch.toggle() }
                    case .save: saveCurrentPage()
                    case .filters: showFilters = true
                    }
                }
            }
        }
        let active = PlatformTabs.activeTabID(for: platform.id, url: model?.currentURL, includeCandidates: candidates)
        let inPlace = PlatformTabs.navigatesInPlace(platform.id)
        return providerTabs.map { tab in
            UnifiedFooterItem(id: tab.id, title: tab.title, symbol: tab.symbol, isActive: tab.id == active) {
                if inPlace {
                    // Same page, account and Back history: Back from a tab returns where the person was.
                    model?.open(tab.url)
                } else if tab.id == "home" {
                    model?.loadHome()
                } else {
                    session.open(platform, at: tab.url)
                }
            }
        }
    }

    private func presentDailymotionHome() {
        if dailymotionFeed == nil { dailymotionFeed = DailymotionHomeFeed(client: .shared) }
        showDailymotionHome = true
    }

    /// One compact platform toolbar. QuietFeed's own branding stays on Home, not inside a platform.
    private func browserTopBar(availableHeight: CGFloat) -> some View {
        let remaining = Self.suggestionHeight(available: availableHeight, header: pinnedHeaderHeight)
        return VStack(spacing: 0) {
            platformWebTopBar
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { toolbarHeight = $0 }
            if showSearch {
                PlatformSearchBar(platform: platform, accountID: model?.dataStoreID,
                                  panelHeight: remaining,
                                  filterResults: model?.youtubeResultsPage == nil ? nil : {
                                      showSearch = false
                                      showResultFilters = true
                                  },
                                  cancelWebsite: { model?.cancelWebsiteSearch() },
                                  liveSuggestions: { text in
                    guard let model, !session.cleanupPlatformIDs.contains(platform.id) else { return .unavailable }
                    return await model.providerSuggestions(for: text)
                }, cancelSuggestions: { model?.cancelProviderSuggestions(restorePage: $0) }, websiteSearch: { text in
                    guard let model, !session.cleanupPlatformIDs.contains(platform.id) else { return false }
                    return await model.openWebsiteSearch(text)
                }) { url, text in
                    guard !session.cleanupPlatformIDs.contains(platform.id) else { return }
                    if let model, session.platform?.id == platform.id {
                        // Keep the authenticated WebView and its Back history for in-platform search.
                        model.open(url)
                        model.trackSearchLaunch(url)
                    } else {
                        session.open(platform, at: url, isSearch: true)
                    }
                } onClose: {
                    withAnimation(Motion.gentle) { showSearch = false }
                }
                .id(model?.dataStoreID)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .sensoryFeedback(.selection, trigger: showSearch)
    }

    /// The shared floating capsule, configured per platform. YouTube and YouTube Music show only their
    /// symbol, Search, and Close (plus YouTube Music's own profile control); the provider's hidden top-bar
    /// menus are offered in page actions, and the account panel opens from there (QF-UNIFIED-HEADER-010).
    private var platformWebTopBar: some View {
        let style = headerStyle
        return WebTopBar(
            title: platform.name,
            platformID: platform.id,
            accountLabel: accountLabel,
            // Keep the full toolbar available throughout scrolling and inline playback.
            isCompact: usesFloatingChrome ? false : (model?.isImmersive ?? false),
            showsTitle: !style.logoOnly,
            showsAccountAvatar: style.showsLocalAvatar,
            hasProviderSignInRoute: ProviderSignInRoute.url(for: platform.id) != nil,
            showsForward: model?.canGoForward ?? false,
            onClose: { close() },
            closeFocusRequest: closeFocusRequest,
            onPost: { showQuickPost = true },
            onMinimize: { minimize() },
            onPictureInPicture: pictureInPictureAction,
            onFilters: { showFilters = true },
            onSave: { saveCurrentPage() },
            onSessions: { showSessions = true },
            onDiagnostics: { showDiagnostics = true },
            onForward: { model?.goForward() },
            onExpand: { model?.revealBrowserControls() },
            onAccount: { showAccounts = true },
            onReload: { model?.reload() },
            filtersPaused: filtersPaused,
            onToggleFilters: { toggleFilters() },
            onOpenInSafari: openInSafari,
            onSearch: { withAnimation(Motion.gentle) { showSearch.toggle() } },
            authStatus: model?.authStatus ?? .unknown,
            onSignIn: { showLoginMethods = true },
            onSwitchPlatform: { showPlatformSwitcher = true },
            onProviderSettings: platform.id == "youtube_music" ? { model?.clickProviderMenuItem(labelled: "Settings") } : nil,
            onLanguageRegion: platform.id == "youtube_music" ? { model?.openProviderSettingsRow(labelled: "Language & location") } : nil,
            currentURL: model?.currentURL,
            showsInlineSearch: style.showsSearch,
            onProviderProfile: style.showsProviderProfile ? { model?.pressProviderHeaderControl(.profile) } : nil,
            // Instagram: only the controls its page actually has (the account chevron needs several accounts);
            // Create and Activity are assumed while the page loads so the shared header doesn't jump.
            providerHeaderButtons: facebookHeaderButtons + style.inlineControls.filter { control in
                guard platform.id == "instagram" else { return true }
                return (model?.instagramHeaderIDs ?? ["create", "activity"]).contains(control.rawValue)
            }.map { control in
                let item = control.menuItem(platformName: platform.name)
                return ProviderHeaderButton(id: control, label: item.title, symbol: item.symbol) {
                    model?.pressProviderHeaderControl(control)
                }
            },
            showsWordmark: style.logoOnly && style.showsWordmark,
            integrated: style.treatment == .integrated,
            providerMenuEntries: style.providerMenus.map { control in
                let item = control.menuItem(platformName: platform.name)
                return OverflowEntry(id: "provider-\(control.rawValue)", title: item.title, subtitle: item.subtitle,
                                     symbol: item.symbol) { model?.pressProviderHeaderControl(control) }
            } + playerEntries + tabEntries
        )
    }

    private var facebookHeaderButtons: [ProviderHeaderButton] {
        guard platform.id == "facebook" else { return [] }
        let badge = model?.facebookBadges["notifications"] ?? 0
        var buttons = [
            ProviderHeaderButton(id: .create, label: "Create post", symbol: "plus") {
                openFacebookDestination("compose")
            },
            ProviderHeaderButton(id: .activity, label: "Facebook notifications", symbol: "bell",
                                 badge: PlatformTabs.facebookBadgeText(badge)) {
                openFacebookDestination("notifications")
            },
            ProviderHeaderButton(id: .profile, label: "Your Facebook profile", symbol: "person.crop.circle",
                                 avatar: model?.facebookAvatarURL) {
                openFacebookDestination("profile")
            }
        ]
        if model?.facebookComposer?.hasPhotos == true {
            buttons.append(ProviderHeaderButton(id: .moreMenu, label: "Add photos", symbol: "photo.on.rectangle") {
                openFacebookDestination("photo")
            })
        }
        return buttons
    }

    /// Long-press on the floating Close in edge-to-edge layout: the available page actions.
    @ViewBuilder private var edgePageActions: some View {
        // Facebook's Close lives in its shared header, so there are no floating controls to move.
        if platform.id != "facebook" {
            Button("Move Controls to Next Corner", systemImage: "arrow.up.and.down.and.arrow.left.and.right") {
                moveEdgeControls(to: edgeCorner.next)
            }
        }
        Button("Search", systemImage: "magnifyingglass") {
            setImmersive(false)
            showSearch = true
        }
        Button("Page Shortcuts", systemImage: "list.bullet.rectangle") { siteAction() }
        Button("Platform Health", systemImage: "waveform.path.ecg") { showDiagnostics = true }
        Button("Show Header", systemImage: "rectangle.topthird.inset.filled") { setImmersive(false) }
        if model?.authStatus != .signedIn {
            Button("Sign In", systemImage: "person.crop.circle.badge.plus") { showLoginMethods = true }
        }
        Button("Refresh Page", systemImage: "arrow.clockwise") { model?.reload() }
        if let url = model?.currentURL {
            ShareLink(item: url) { Label("Share Page", systemImage: "square.and.arrow.up") }
        }
        Button("Save", systemImage: "bookmark") { saveCurrentPage() }
        Button("Filters", systemImage: "line.3.horizontal.decrease.circle") { showFilters = true }
        Button("Switch Platform", systemImage: "square.grid.2x2") { showPlatformSwitcher = true }
        Button("Switch Account", systemImage: "person.crop.circle") { showAccounts = true }
        Button("Shrink to Mini Player", systemImage: "pip.enter") { minimize() }
        if let pictureInPictureAction {
            Button("Picture in Picture", systemImage: "pip", action: pictureInPictureAction)
        }
        #if os(iOS) && canImport(AVKit)
        if canOfferAirPlay {
            Button("AirPlay", systemImage: "airplay.video", action: chooseAirPlay)
        }
        #endif
        if let openInSafari {
            Button("Open in Safari", systemImage: "safari", action: openInSafari)
        }
    }

    private func moveEdgeControls(to corner: EdgeControlsPlacement.Corner) {
        let settle = { edgeCorner = corner; edgeDrag = .zero }
        if reduceMotion { settle() } else { withAnimation(Motion.gentle, settle) }
        UserDefaults.standard.set(corner.rawValue, forKey: EdgeControlsPlacement.defaultsKey(platform.id))
    }

    /// Leaving QuietFeed while a video plays moves it into Picture in Picture, as the YouTube app does. It must start
    /// while the app is still inactive: iOS refuses once it is in the background. Only a playing, visible video on a
    /// provider that allows Picture in Picture qualifies (the page check does nothing otherwise); music apps keep
    /// their background audio instead. Returning to QuietFeed puts the video back in the page.
    private func startPictureInPictureOnLeaving() {
        #if os(iOS)
        guard !musicProvider,
              session.playbackCapabilities?.pictureInPicture.isAvailable == true,
              let model, !model.isPictureInPictureActive else { return }
        model.startPictureInPicture { _ in }
        #endif
    }

    private var pictureInPictureAction: (() -> Void)? {
        #if os(macOS)
        return nil
        #else
        guard session.playbackCapabilities?.pictureInPicture.isAvailable == true,
              model?.isPictureInPictureActive != true else { return nil }
        return {
            guard let requestedModel = model else { return }
            let generation = session.playbackSnapshot.generation
            requestedModel.startPictureInPicture { [weak requestedModel] succeeded in
                guard let requestedModel, model === requestedModel,
                      session.playbackSnapshot.generation == generation else { return }
                if !succeeded {
                    pictureInPictureExplanation = platform.id == "youtube_music"
                        ? "Open a music video and switch to Video mode. Picture in Picture needs a visible, playing video and provider support."
                        : "Play an eligible video first. Picture in Picture also depends on the video, provider, and your iOS settings."
                }
            }
        }
        #endif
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
        Provider: \(platform.name)
        Connection: \(connectivity.isOnline ? "Online" : "Offline")
        Search route: \(PlatformSearchRoute.supports(platform.id) ? "Standard" : "No standard route")
        Website search: \(model?.searchOutcome ?? "Unavailable")
        Coordinator state: \(snapshot.phase.rawValue)
        Presentation: \(snapshot.presentation.rawValue)
        Platform: \(snapshot.platformID ?? "None")
        Active media sessions: \(snapshot.phase == .idle ? 0 : 1)
        Position available: \(snapshot.position.isFinite && snapshot.position > 0 ? "Yes" : "No")
        Duration available: \(snapshot.duration != nil ? "Yes" : "No")
        Rejected stale/invalid events: \(session.playbackStateMachine.rejectedTransitionCount)
        """
        return coordinator + "\n\n" + (model?.playbackDiagnosticsSummary() ?? "No active WebKit diagnostics.")
    }

    private func saveCurrentPage() {
        Task { @MainActor in
            guard let sourceModel = model, let sourceAccountID = sourceModel.dataStoreID else { return }
            let metadata = await sourceModel.currentSavedVideoMetadata(platforms: ruleStore.platforms)
            guard !Task.isCancelled, model === sourceModel,
                  session.platform?.id == platform.id,
                  session.activeDataStoreID == sourceAccountID,
                  sourceModel.dataStoreID == sourceAccountID else { return }
            guard let metadata else {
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
        pendingSkip = nil
        dockSkipPhase = .ready
        dockRefreshRevision &+= 1
        dockState = nil
        model?.shutdown()
        model = nil
        session.releaseActiveDataStore(id)
    }

    private var musicProvider: Bool { PlatformPlaybackCapabilities.musicDockIDs.contains(platform.id) }

    private func siteAction(_ selection: WebModel.SiteShortcut? = nil) {
        guard let model else { return }
        if selection == nil { shortcutRequest = UUID() }
        let request = shortcutRequest
        let generation = session.playbackSnapshot.generation
        let social = Self.edgeToEdgePlatformIDs.contains(platform.id)
        Task { @MainActor in
            guard shortcutRequest == request, self.model === model,
                  session.playbackSnapshot.generation == generation, !session.isMinimized else { return }
            let items = await model.siteShortcuts(social: social, request: request, selecting: selection)
            guard shortcutRequest == request, self.model === model,
                  session.playbackSnapshot.generation == generation, !session.isMinimized else { return }
            if items.isEmpty {
                playerNotice = selection == nil
                    ? "No supported shortcuts are visible here. Try the website’s navigation or open a title."
                    : "The page changed. Open Page Shortcuts again."
            } else if selection == nil {
                pageShortcuts = items
                showShortcuts = true
            }
        }
    }

    private var playerEntries: [OverflowEntry] {
        var entries: [OverflowEntry] = []
        #if os(iOS) && canImport(AVKit)
        if canOfferAirPlay {
            entries.append(OverflowEntry(id: "airplay-video", title: "AirPlay",
                subtitle: "Choose a compatible display", symbol: "airplay.video") { chooseAirPlay() })
        }
        #endif
        if Self.edgeToEdgePlatformIDs.contains(platform.id) || streamingProvider {
            entries.append(OverflowEntry(id: "page-shortcuts", title: "Page Shortcuts",
                                         subtitle: "Find controls on this page", symbol: "list.bullet.rectangle") {
                siteAction()
            })
        }
        if platform.id == "dailymotion" {
            entries.append(OverflowEntry(id: "dailymotion-home", title: "Discover",
                subtitle: "Trending and categories", symbol: "sparkles.tv") { presentDailymotionHome() })
        }
        if platform.id == "youtube" {
            if model?.youtubeResultsPage != nil {
                entries.append(OverflowEntry(id: "filter-results", title: "Filter Results",
                    subtitle: "Type, duration and upload date", symbol: "line.3.horizontal.decrease.circle") {
                    showResultFilters = true
                })
            }
            let watch = PlatformTabs.isYouTubeWatchPage(platformID: platform.id, url: model?.currentURL)
            entries.append(OverflowEntry(id: "speed", title: watch ? "Speed & Seek" : "Playback Speed",
                                         subtitle: watch ? "Chapters and bookmarks" : nil, symbol: "speedometer") {
                if watch { showWatchControls = true } else { showSpeed = true }
            })
            if watch, YouTubeShareTarget(model?.currentURL) != nil {
                entries.append(OverflowEntry(id: "comments", title: "Comments", subtitle: "Find and share timestamps",
                                             symbol: "bubble.left.and.bubble.right") { showDiscussion = true })
            }
            entries.append(OverflowEntry(id: "creators", title: "Creators", subtitle: "Pinned channels and subscriptions",
                                         symbol: "person.2") { showCreators = true })
            entries.append(OverflowEntry(id: "up-next", title: "Up Next", subtitle: videoQueue.isEmpty ? "Add videos from this page" : "\(videoQueue.count) queued",
                                         symbol: "text.badge.plus") { showQueue = true })
        }
        if (musicProvider && platform.id != "pandora") || platform.id == "youtube" {
            entries.append(OverflowEntry(id: "provider-queue", title: "Open Website Queue", symbol: "list.bullet") {
                playerCommand(.queue)
            })
        }
        if platform.id == "youtube_music" {
            entries.append(OverflowEntry(id: "lyrics", title: "Lyrics", symbol: "quote.bubble") { playerCommand(.lyrics) })
        }
        if platform.id == "pandora" {
            entries.append(OverflowEntry(id: "collection", title: "My Collection", symbol: "books.vertical") { playerCommand(.library) })
            entries.append(OverflowEntry(id: "stations", title: "Stations", symbol: "radio") { playerCommand(.stations) })
        }
        if platform.id == "spotify" || platform.id == "amazon_music" {
            entries.append(OverflowEntry(id: "library", title: "Your Library", symbol: "books.vertical") { playerCommand(.library) })
            entries.append(OverflowEntry(id: "playlists", title: "Playlists", symbol: "music.note.list") { playerCommand(.playlists) })
        }
        return entries
    }

    private func playerCommand(_ action: WebModel.PlayerAction, _ value: Double = 0, _ token: String = "") {
        guard let model else { return }
        let generation = session.playbackSnapshot.generation
        let revision = dockRefreshRevision
        let fromDock = !token.isEmpty
        let skipsTrack = fromDock && (action == .previous || action == .next)
        Task { @MainActor in
            guard session.playbackSnapshot.generation == generation, self.model === model else { return }
            if fromDock {
                guard session.isMinimized, dockState?.token == token,
                      revision == dockRefreshRevision, dockSkipPhase == .ready else { return }
                if skipsTrack {
                    dockSkipPhase = .sending
                    pendingSkip = DockSkipRequest(owner: ObjectIdentifier(model), generation: generation)
                }
            }
            let result = await model.playerAction(action, value: value, token: token)
            guard session.playbackSnapshot.generation == generation, self.model === model else { return }
            if fromDock {
                guard session.isMinimized, revision == dockRefreshRevision else { return }
                if skipsTrack {
                    // Restart the existing poll immediately. Never replay an old tap on the new track.
                    dockSkipPhase = result == "ok" ? .refreshing : .ready
                    dockRefreshRevision &+= 1
                    if result != "ok" { pendingSkip = nil }
                }
                guard dockState?.token == token else { return }
            }
            if result != "ok" {
                playerNotice = "This control is unavailable on the current page. Open the provider’s player or library and try again."
            }
        }
    }

    // One foreground deadline covers both the provider click and the first fresh inspection.
    // Neither WebKit call is guaranteed to return, so the poll's miss count alone is insufficient.
    private func recoverStalledSkip(_ request: DockSkipRequest) async {
        do { try await Task.sleep(for: .seconds(4)) } catch { return }
        guard !Task.isCancelled, pendingSkip == request, dockSkipPhase != .ready,
              scenePhase == .active, session.isMinimized,
              let model, ObjectIdentifier(model) == request.owner,
              session.platform?.id == platform.id,
              session.playbackSnapshot.generation == request.generation else { return }
        // Invalidate both outstanding callbacks before changing presentation.
        dockRefreshRevision &+= 1
        pendingSkip = nil
        dockSkipPhase = .ready
        expand()
    }

    private func refreshDock() async {
        guard let model, scenePhase == .active else { return }
        let generation = session.playbackSnapshot.generation
        let revision = dockRefreshRevision
        var misses = 0
        while !Task.isCancelled && session.isMinimized && scenePhase == .active {
            let state = await model.musicState()
            guard !Task.isCancelled, self.model === model, session.isMinimized,
                  revision == dockRefreshRevision, dockSkipPhase != .sending, scenePhase == .active,
                  session.playbackSnapshot.generation == generation else { return }
            if let state {
                dockState = state
                dockSkipPhase = .ready
                pendingSkip = nil
                misses = 0
            } else {
                misses += 1
                if misses >= 3 { expand(); return }
            }
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
        }
    }

    private func readQueueCards() async {
        guard let model, showQueue else { return }
        let generation = session.playbackSnapshot.generation
        let request = UUID()
        queueRequest = request
        defer { if queueRequest == request { queueRequest = nil } }
        queueCards = []
        let cards = await model.youtubeQueueCards()
        guard !Task.isCancelled, queueRequest == request, showQueue, self.model === model,
              session.playbackSnapshot.generation == generation else { return }
        queueCards = cards
    }

    private func queueLabel(_ video: WebModel.QueueCard) -> some View {
        HStack(spacing: 12) {
            if queueArtworkEnabled, connectivity.isOnline, let rawID = video.id.split(separator: ":").last,
               WebModel.QueueCard.validID(String(rawID)),
               let url = URL(string: "https://i.ytimg.com/vi/\(rawID)/mqdefault.jpg") {
                SearchThumbnail(url: url, platformID: "youtube")
                    .id(url)
                    .frame(width: 88, height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: 9))
                    .accessibilityHidden(true)
            } else {
                Image(systemName: "play.rectangle.fill").foregroundStyle(.red).font(.title2)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(video.title).font(.subheadline.weight(.semibold)).lineLimit(3)
                let details = [video.channel, video.duration].filter { !$0.isEmpty }.joined(separator: " · ")
                if !details.isEmpty { Text(details).font(.caption).foregroundStyle(.secondary).lineLimit(2) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var allowsQueuePresentation: Bool {
        guard autoAdvanceQueue, platform.id == "youtube", scenePhase == .active, connectivity.isOnline,
              !showSearch, !showQueue, !showResultFilters, !showDiscussion, !showCreators, !showWatchControls,
              !showAccounts, !session.isMinimized, !(focus.isActive && focus.blocksPlatforms),
              !session.cleanupPlatformIDs.contains(platform.id), session.platform?.id == platform.id,
              model?.isPictureInPictureActive == false, session.sleepDeadline.map({ $0 > Date.now }) ?? true
        else { return false }
        #if os(iOS)
        if fullscreenPlayer.isScreenLocked || fullscreenPlayer.toolsVisible { return false }
        #endif
        return true
    }

    private func canShowNext(_ request: QueueAdvance) -> Bool {
        guard allowsQueuePresentation, session.playbackSnapshot.generation == request.generation,
              session.isVideoFullscreen == request.fullscreen,
              !request.fullscreen || WebModel.keepsVideoFullscreenInWindow(platformID: platform.id),
              let model, ObjectIdentifier(model) == request.owner, model.currentURL == request.page,
              model.queueCompletion == request.token, model.activeTab == nil,
              model.isVideoFullscreen == request.fullscreen,
              request.mode == queueRepeat,
              queueRepeat.next(in: videoQueue, current: request.current)?.id == request.next.id else { return false }
        return true
    }

    @ViewBuilder private var queueCountdown: some View {
        if let request = pendingNext, canShowNext(request) {
            let seconds = queueSeconds
            VStack(alignment: .leading, spacing: Space.s12) {
                Text(seconds == 0 ? "Checking playback…" : seconds == 1 ? "Up next in 1 second" : "Up next in \(seconds) seconds")
                    .font(.caption.weight(.semibold)).monospacedDigit()
                if request.current.id == request.next.id {
                    Label("Repeat video", systemImage: "repeat.1").font(.caption)
                }
                queueLabel(request.next)
                HStack {
                    Button("Cancel") { pendingNext = nil }
                        .frame(minHeight: Layout.minTap)
                    Spacer()
                    Button("Play now") { queueSeconds = 0 }
                        .buttonStyle(.borderedProminent)
                        .disabled(queueSeconds == 0)
                }
            }
            .padding(Space.s16)
            .frame(maxWidth: 380)
            .background(ObsidianGlass.background, in: RoundedRectangle(cornerRadius: 20))
            .shadow(radius: 12)
            .padding(Space.s16)
            .id(request.token)
            .task(id: seconds == 0) {
                guard seconds == 0 else { return }
                do { try await Task.sleep(for: .seconds(4)) } catch { return }
                guard !Task.isCancelled, pendingNext?.token == request.token else { return }
                pendingNext = nil
            }
            .task(id: seconds) {
                if seconds > 0 {
                    do { try await Task.sleep(for: .seconds(1)) } catch { return }
                    guard !Task.isCancelled, pendingNext?.token == request.token,
                          canShowNext(request), queueSeconds == seconds else { return }
                    queueSeconds -= 1
                    return
                }
                guard let model, pendingNext?.token == request.token, canShowNext(request) else { return }
                let ready = await model.canAdvanceYouTubeQueue(request.token, page: request.page)
                guard !Task.isCancelled, pendingNext?.token == request.token else { return }
                guard ready, canShowNext(request) else { pendingNext = nil; return }
                if request.next.id == request.current.id {
                    let replayed = await model.replayEndedYouTubeVideo(request.token, page: request.page)
                    guard !Task.isCancelled, pendingNext?.token == request.token else { return }
                    pendingNext = nil
                    if !replayed && canShowNext(request) { playerNotice = "Tap Play on YouTube to replay this video." }
                    return
                }
                pendingNext = nil
                videoQueue = queueRepeat.consuming(request.next, in: videoQueue, completed: request.current.id)
                model.openQueuedVideo(request.next.url, restoreFullscreen: request.fullscreen)
            }
        }
    }

    private func queueSuggestion(_ video: WebModel.QueueCard, reason: String? = nil) -> some View {
        let added = videoQueue.contains { $0.id == video.id }
        return HStack {
            Button {
                guard !videoQueue.contains(where: { $0.id == video.id }) else { return }
                videoQueue.append(video)
                queueHint = nil
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        if let reason { Text(reason).font(.caption).foregroundStyle(.secondary) }
                        queueLabel(video)
                    }
                    Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
                        .font(.title2).foregroundStyle(added ? Color.green : Color.accentColor)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(added ? "\(video.title), queued" : "Add \(video.title) to Up Next")
            .accessibilityHint(reason ?? "")
            .disabled(added)
            if !added {
                Menu {
                    Button("Play next", systemImage: "text.insert") {
                        guard !videoQueue.contains(where: { $0.id == video.id }) else { return }
                        videoQueue.insert(video, at: 0)
                        queueHint = nil
                    }
                } label: {
                    Image(systemName: "ellipsis.circle").frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Queue options for \(video.title)")
            }
        }
    }

    private var queuePanel: some View {
        NavigationStack {
            List {
                Section {
                    if let owner = model?.dataStoreID {
                        NavigationLink {
                            YouTubePlaylists(owner: owner, queue: videoQueue) { cards, repeatPlaylist in
                                guard let model, model.dataStoreID == owner, session.activeDataStoreID == owner,
                                      showQueue, model.activeTab == nil, let first = cards.first else { return }
                                autoAdvanceQueue = true
                                queueRepeat = repeatPlaylist ? .all : .off
                                videoQueue = queueRepeat.consuming(first, in: cards)
                                showQueue = false
                                model.open(first.url)
                            }.id(owner)
                        } label: { Label("My Playlists", systemImage: "music.note.list") }
                    }
                    Toggle("Autoplay queued videos", isOn: $autoAdvanceQueue)
                    if autoAdvanceQueue {
                        Picker("Repeat", selection: $queueRepeat) {
                            ForEach(YouTubeRepeat.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                    }
                    Button("Shuffle queue", systemImage: "shuffle") { videoQueue.shuffle() }
                        .disabled(videoQueue.count < 2)
                } footer: {
                    Text("When a video ends on the open watch page, you have five seconds to cancel. YouTube’s own autoplay may start first.")
                }
                PlaybackSleepTimerSection()
                Button("Add current video", systemImage: "plus.circle") {
                    guard let model else { return }
                    Task { @MainActor in
                        let metadata = await model.currentSavedVideoMetadata(platforms: [platform])
                        guard self.model === model, showQueue else { return }
                        guard let (link, title) = metadata, link.hasStableContentID else {
                            queueHint = "Open a YouTube video to add it."
                            return
                        }
                        guard !videoQueue.contains(where: { $0.id == link.canonicalKey }) else {
                            queueHint = "This video is already queued."
                            return
                        }
                        videoQueue.append(WebModel.QueueCard(id: link.canonicalKey, title: title, url: link.url))
                        queueHint = nil
                    }
                }
                if let queueHint { Text(queueHint).foregroundStyle(.secondary) }
                Section {
                    ForEach(videoQueue) { video in
                        Button {
                            guard connectivity.isOnline, let model, model.activeTab == nil else {
                                queueHint = "Connect and return to YouTube to play this video."
                                return
                            }
                            guard !(focus.isActive && focus.blocksPlatforms) else {
                                queueHint = "Focus Mode is blocking playback."
                                return
                            }
                            videoQueue = (autoAdvanceQueue ? queueRepeat : .off).consuming(video, in: videoQueue)
                            showQueue = false
                            model.open(video.url)
                        } label: {
                            queueLabel(video)
                        }
                        .foregroundStyle(.primary)
                        .accessibilityHint("Opens this video on YouTube")
                        .swipeActions(edge: .leading) {
                            Button("Move to top", systemImage: "arrow.up.to.line") {
                                videoQueue.removeAll { $0.id == video.id }
                                videoQueue.insert(video, at: 0)
                            }
                        }
                    }
                    .onDelete { videoQueue.remove(atOffsets: $0) }
                    .onMove { videoQueue.move(fromOffsets: $0, toOffset: $1) }
                } header: {
                    Text("Queue (\(videoQueue.count))")
                } footer: {
                    Text("Tap a queued video to open it. Your queue clears when you close or switch sessions.")
                }
                Section("From this page") {
                    if queueRequest != nil {
                        ProgressView("Finding videos")
                    } else if queueCards.isEmpty {
                        Text("Browse Home, search results or a video page, then pull to refresh.")
                            .foregroundStyle(.secondary)
                    }
                    if !queueCards.isEmpty {
                        Picker("Video suggestions", selection: $personalizedQueue) {
                            Text("Page order").tag(false)
                            Text("For You").tag(true)
                        }
                        .pickerStyle(.segmented)
                        if personalizedQueue, let owner = model?.dataStoreID {
                            YouTubeQueuePicks(platform: platform, owner: owner, cards: queueCards,
                                             queue: videoQueue) { pick in
                                queueSuggestion(pick.video, reason: pick.reason)
                            }
                            .id(owner)
                        } else {
                            ForEach(queueCards) { video in queueSuggestion(video) }
                        }
                    }
                }
            }
            .task(id: model?.currentURL) { await readQueueCards() }
            .refreshable { await readQueueCards() }
            .navigationTitle("Up Next")
            .toolbar {
                #if os(iOS)
                ToolbarItem(placement: .automatic) { EditButton() }
                #endif
                ToolbarItem(placement: .confirmationAction) { Button("Done") { showQueue = false } }
            }
        }
    }

    // MARK: - Mini-player

    private func minimize() {
        guard let model else { return }
        let generation = session.playbackSnapshot.generation
        guard !model.isVideoFullscreen, !model.isPictureInPictureActive, model.activeTab == nil else {
            miniPlayerExplanation = "Return to the main player first."
            return
        }
        if musicProvider {
            Task { @MainActor in
                let state = await model.musicState()
                guard self.model === model, session.playbackSnapshot.generation == generation,
                      !session.isMinimized, !model.isVideoFullscreen, model.activeTab == nil else { return }
                guard let state else {
                    miniPlayerExplanation = "Start a track in \(platform.name) and make sure its player is visible."
                    return
                }
                showSearch = false
                dockState = state
                updatePlayerPresentation { _ = session.minimize() }
            }
            return
        }
        model.setMiniPlayerMode(true) { [weak model] succeeded in
            guard let model, self.model === model, session.platform?.id == platform.id,
                  session.playbackSnapshot.generation == generation, !model.isVideoFullscreen,
                  !model.isPictureInPictureActive else {
                if succeeded, !session.isMinimized { model?.setMiniPlayerMode(false) }
                return
            }
            if succeeded {
                showSearch = false
                miniControlsShown = false
                updatePlayerPresentation { session.minimize(ifVideoEligible: true) }
                if platform.id == "youtube" { revealMiniControls() }
                videoMiniFocused = true
            } else {
                miniPlayerExplanation = "Start an eligible video before minimizing. The current page has stayed open."
            }
        }
    }

    private struct PlayerMonitorKey: Equatable {
        let owner: ObjectIdentifier?
        let generation: Int
    }

    private var restoreKey: PlayerMonitorKey? {
        guard scenePhase == .active, session.isMinimized, dockState == nil,
              session.platform?.id == platform.id else { return nil }
        return PlayerMonitorKey(owner: model.map { ObjectIdentifier($0) },
                                generation: session.playbackSnapshot.generation)
    }

    private func restoringMusicControls(width: CGFloat) -> some View {
        HStack(spacing: 0) {
            Button(action: expand) {
                HStack {
                    Image(systemName: "arrow.up.left.and.arrow.down.right").accessibilityHidden(true)
                    if width >= 260 {
                        Text("Opening music controls").font(.subheadline).lineLimit(2)
                        ProgressView().accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: Layout.minTap)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Expand \(platform.name)")
            .accessibilityValue("Opening music controls")
            .accessibilityAction(named: "Close music player") { close() }
            if width >= 2 * Layout.minTap {
                Button(action: close) {
                    Image(systemName: "xmark").frame(width: Layout.minTap, height: Layout.minTap)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Close music player")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(ObsidianGlass.primaryText)
        .modifier(MusicDockSurface(accent: PlatformAccentProvider.color(for: platform.id)))
    }

    // A separate task can still expand the page if WebKit never returns from musicState().
    private func expireMusicRestore() async {
        guard let key = restoreKey else { return }
        do { try await Task.sleep(for: RestoredMusicDockPolicy.foregroundTimeout) } catch { return }
        guard !Task.isCancelled, restoreKey == key else { return }
        expand()
    }

    /// Fills in the dock for music that `PlayerSession` restored straight into the mini-player.
    /// Bounded: if the player never reports a track, open the page instead of leaving a dock
    /// with no controls, matching "Shrink to Mini Player", which also requires a track.
    private func adoptRestoredMusicDock() async {
        guard musicProvider, let key = restoreKey else { return }
        func stillRestoring() -> Bool {
            !Task.isCancelled && restoreKey == key
        }
        for attempt in 0..<RestoredMusicDockPolicy.maxAttempts {
            if attempt > 0 {
                do {
                    try await Task.sleep(for: .milliseconds(RestoredMusicDockPolicy.retryDelayMilliseconds))
                } catch { return }
            }
            guard stillRestoring(), RestoredMusicDockPolicy.shouldPoll(
                attempt: attempt, minimized: session.isMinimized, hasState: dockState != nil
            ) else { return }
            guard let owner = model else { continue }
            let state = await owner.musicState()
            guard stillRestoring(), model === owner else { return }
            if let state {
                dockState = state
                return
            }
        }
        if stillRestoring(), RestoredMusicDockPolicy.shouldExpand(
            minimized: session.isMinimized, hasState: dockState != nil, taskCancelled: Task.isCancelled
        ) {
            expand()
        }
    }

    private func expand() {
        if !musicProvider { model?.setMiniPlayerMode(false) }
        updatePlayerPresentation { session.expand() }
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
            if musicProvider && session.isMinimized { model.pauseForListeningBreak() }
            if !musicProvider { model.setMiniPlayerMode(false) }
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
        updatePlayerPresentation { session.close(restorePreviousMusic: true) }
    }

    private func toggleFilters() {
        filtersPaused.toggle()
        let rules = filtersPaused ? [] : ruleStore.enabledRules(for: platform.id, toggles: toggles)
        model?.updateRules(rules)
        // Document-start scripts only change on the next navigation. Reloading preserves the
        // current URL and applies the temporary state without changing saved preferences.
        model?.reload()
    }

    /// Open in New Tab, and the open tabs when there are any (QF-AUTH-BROWSER-001).
    private var tabEntries: [OverflowEntry] {
        guard let model else { return [] }
        var entries: [OverflowEntry] = []
        if Self.edgeToEdgePlatformIDs.contains(platform.id) {
            entries.append(OverflowEntry(id: "layout-immersive", title: "Immersive Layout",
                                         subtitle: "Full screen with a movable Close button", symbol: "rectangle.expand.vertical") {
                setImmersive(true)
            })
        }
        if let url = model.currentURL {
            entries.append(OverflowEntry(id: "tab-new", title: "Open in New Tab", subtitle: "Keeps this page as it is",
                                         symbol: "plus.square.on.square") { model.openTab(url, kind: .page) })
        }
        if let last = model.tabs.last {
            entries.append(OverflowEntry(id: "tab-list", title: "Show Tabs (\(model.tabs.count))",
                                         subtitle: "Pop-ups, sign-in, and other tabs of this page",
                                         symbol: "square.on.square") { model.selectTab(last.id) })
        }
        return entries
    }

    private var tabsPresented: Binding<Bool> {
        Binding(get: { !session.isMinimized && model?.activeTab != nil },
                set: { if !$0 { model?.selectTab(nil) } })
    }

    /// Starts sign-in the way the person chose (QF-AUTH-BROWSER-001). The provider's own page always
    /// handles the credentials; QuietFeed only decides where that page opens.
    private func signIn(using method: LoginMethod) {
        let url = AuthenticationRoutes.signInURL(for: platform.id, fallback: platform.baseUrl)
        switch method {
        case .currentTab:
            AuthLog.auth(platform.id, method: method.rawValue, url: url)
            session.open(platform, at: url)
        case .newTab:
            if model?.openTab(url, kind: .authentication) != true { session.open(platform, at: url) }
        case .externalBrowser:
            AuthLog.auth(platform.id, method: method.rawValue, url: url)
            #if canImport(UIKit)
            UIApplication.shared.open(url)
            #endif
        }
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
            guard !showSearch, model?.isVideoFullscreen != true else { return }
            if value.translation.height > 60 && value.translation.height > abs(value.translation.width) { minimize() }
        }
    }

    private var miniVideoKey: PlayerMonitorKey? {
        guard scenePhase == .active, session.isMinimized, session.platform?.id == platform.id,
              let model, !model.isPictureInPictureActive, !model.isVideoFullscreen,
              model.activeTab == nil else { return nil }
        return PlayerMonitorKey(owner: ObjectIdentifier(model), generation: session.playbackSnapshot.generation)
    }

    /// Give WebKit time to move the video back inline after unlocking or leaving PiP.
    private func monitorMiniVideo() async {
        guard let key = miniVideoKey, let model else { return }
        var misses = 0
        while !Task.isCancelled {
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
            guard !Task.isCancelled, miniVideoKey == key else { return }
            let valid = await model.checkMiniVideo()
            guard !Task.isCancelled, miniVideoKey == key else { return }
            misses = valid ? 0 : misses + 1
            if misses >= 2 { expand(); return }
        }
    }

    private func checkMiniTransport() async {
        guard let command = miniCommand, let model, command.key == miniVideoKey else { return }
        let handled = await model.checkMiniVideo(toggle: command.skipSeconds == 0, skipSeconds: command.skipSeconds)
        guard !Task.isCancelled, miniCommand?.id == command.id, command.key == miniVideoKey else { return }
        miniCommand = nil
        if !handled && command.skipSeconds == 0 { expand(); return }
        miniSeekUnavailable = !handled
        revealMiniControls()
    }

    private func expireMiniCommand() async {
        guard let command = miniCommand else { return }
        do { try await Task.sleep(for: .seconds(4)) } catch { return }
        guard !Task.isCancelled, miniCommand?.id == command.id, command.key == miniVideoKey else { return }
        miniCommand = nil
        expand()
    }

    private func sendMiniCommand(_ seconds: Int = 0) {
        guard miniCommand == nil, let key = miniVideoKey else { return }
        miniControlsHideTask?.cancel()
        miniSeekUnavailable = false
        miniCommand = MiniCommand(key: key, skipSeconds: seconds)
    }

    private func miniControls(size: CGSize) -> some View {
        ZStack {
            Button(action: revealMiniControls) {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement()
            .accessibilityLabel("\(platform.name) video mini player")
            .accessibilityValue("Position: \(miniCorner.accessibilityLabel)")
            .accessibilityHint("Double-tap to show controls. Use Move to next corner to reposition.")
            .accessibilityAction(named: "Expand") { expand() }
            .accessibilityAction(named: "Close") { close() }
            .accessibilityAction(named: "Move to next corner") {
                let update = { miniCorner = miniCorner.next }
                if reduceMotion {
                    update()
                } else {
                    withAnimation(Motion.gentle, update)
                }
            }
            .accessibilityFocused($videoMiniFocused)

            if platform.id == "youtube", let progress = session.playbackSnapshot.progress {
                ProgressView(value: progress)
                    .progressViewStyle(.linear)
                    .tint(ObsidianGlass.cyan)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .allowsHitTesting(false)
                    .accessibilityLabel("Video progress")
            }

            if miniControlsShown {
                if platform.id == "youtube" && size.width >= 148 && size.height >= 2 * Layout.minTap + 8 {
                    youtubeMiniControls.transition(.opacity)
                } else if platform.id != "youtube" && size.width >= 148 {
                    miniControlBar.transition(.opacity)
                } else {
                    Menu {
                        Button("Play or pause") { sendMiniCommand() }
                            .disabled(miniCommand != nil)
                        if platform.id == "youtube" {
                            Button("Rewind 10 seconds") { sendMiniCommand(-10) }.disabled(miniCommand != nil)
                            Button("Forward 10 seconds") { sendMiniCommand(10) }.disabled(miniCommand != nil)
                            if miniSeekUnavailable { Text("Seek unavailable") }
                        }
                        Button("Expand video", action: expand)
                        Button("Close video", action: close)
                    } label: {
                        Image(systemName: "ellipsis.circle.fill")
                            .frame(width: Layout.minTap, height: Layout.minTap)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .accessibilityLabel("Video controls")
                }
            }
        }
    }

    private var miniControlBar: some View {
        let isPlaying = session.playbackSnapshot.phase == .playing
        return HStack(spacing: Space.s4) {
            Button {
                sendMiniCommand()
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: Layout.minTap, height: Layout.minTap)
                    // The whole 44 pt square is tappable, not just the glyph; a near miss otherwise
                    // falls through to the reveal-controls layer underneath.
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(isPlaying ? "Pause" : "Play")
            .disabled(miniCommand != nil)
            Button(action: expand) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .frame(width: Layout.minTap, height: Layout.minTap)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Expand video")
            Button(action: close) {
                Image(systemName: "xmark")
                    .frame(width: Layout.minTap, height: Layout.minTap)
                    .contentShape(Rectangle())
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

    private var youtubeMiniControls: some View {
        let playing = session.playbackSnapshot.phase == .playing
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                miniButton("arrow.up.left.and.arrow.down.right", "Expand video", action: expand)
                Spacer(minLength: 0)
                if miniSeekUnavailable {
                    Text("Seek unavailable").font(.caption2).multilineTextAlignment(.center)
                        .lineLimit(2).minimumScaleFactor(0.8)
                } else if miniCommand != nil {
                    ProgressView().tint(.white).accessibilityLabel("Updating playback")
                }
                Spacer(minLength: 0)
                miniButton("xmark", "Close video", action: close)
            }
            HStack(spacing: Space.s4) {
                miniButton("gobackward.10", "Rewind 10 seconds") { sendMiniCommand(-10) }
                miniButton(playing ? "pause.fill" : "play.fill", playing ? "Pause" : "Play") { sendMiniCommand() }
                miniButton("goforward.10", "Forward 10 seconds") { sendMiniCommand(10) }
            }
            .disabled(miniCommand != nil)
        }
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.48).allowsHitTesting(false))
        .buttonStyle(.plain)
    }

    private func miniButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .shadow(radius: 2)
                .frame(width: Layout.minTap, height: Layout.minTap)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    /// Shows the temporary controls and hides them again after a few seconds without a tap.
    private func revealMiniControls() {
        miniControlsHideTask?.cancel()
        withAnimation(reduceMotion ? nil : Motion.gentle) { miniControlsShown = true }
        guard !voiceOverEnabled, !switchControlEnabled else { return }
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
        window: MiniPlayerLayout.Window,
        dragging offset: CGSize = .zero
    ) -> CGPoint {
        let insets = window.insets
        let halfWidth = window.video.width / 2
        let halfHeight = window.video.height / 2
        let leadingIsLeft = direction == .leftToRight
        let x = miniCorner.isLeading == leadingIsLeft
            ? insets.leading + halfWidth
            : bounds.width - insets.trailing - halfWidth
        let y = miniCorner.isTop ? insets.top + halfHeight : bounds.height - insets.bottom - halfHeight
        return MiniPlayerLayout.clampedCenter(
            CGPoint(x: x + offset.width, y: y + offset.height),
            size: window.video, in: CGRect(origin: .zero, size: bounds), insets: insets
        )
    }

    /// Drag the mini-player anywhere; when let go it settles in the nearest corner.
    private func miniDragGesture(in bounds: CGSize, window: MiniPlayerLayout.Window) -> some Gesture {
        DragGesture()
            .onChanged { miniDrag = $0.translation }
            .onEnded { value in
                let horizontalVelocityProjection = abs(
                    value.predictedEndTranslation.width - value.translation.width
                )
                if abs(value.translation.width) > window.video.width * 0.9,
                   horizontalVelocityProjection > window.video.width * 0.75 {
                    miniDrag = .zero
                    close()
                    return
                }
                let landing = miniCenter(
                    in: bounds,
                    window: window,
                    dragging: value.predictedEndTranslation
                )
                let settle = {
                    let midX = (window.insets.leading + bounds.width - window.insets.trailing) / 2
                    let midY = (window.insets.top + bounds.height - window.insets.bottom) / 2
                    miniCorner = MiniCorner(isTop: landing.y < midY,
                                            isLeading: direction == .leftToRight
                                                ? landing.x < midX
                                                : landing.x > midX)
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
                retry: { model.retryPage() },
                openInSafari: openInSafari,
                copyDiagnostics: { showDiagnostics = true }
            )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.color.bg)
        case .playbackError:
            // A failed media element does not mean the document failed. Leave the page interactive.
            HStack(spacing: Space.s8) {
                Menu {
                    Button("Reload page", systemImage: "arrow.clockwise") { model.retryPage() }
                    if let openInSafari { Button("Open in Safari", systemImage: "safari", action: openInSafari) }
                    Button("Platform Health", systemImage: "waveform.path.ecg") { showDiagnostics = true }
                } label: {
                    Label("Playback stopped", systemImage: "play.slash")
                        .frame(minHeight: Layout.minTap)
                }
                Button {
                    model.dismissPlaybackError()
                } label: {
                    Image(systemName: "xmark")
                        .frame(width: Layout.minTap, height: Layout.minTap)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Dismiss playback error")
            }
            .padding(.leading, Space.s12)
            .background(Theme.color.bg, in: Capsule())
            .padding(.top, max(floatingHeaderTopInset, pinnedHeaderHeight) + Space.s8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        default:
            WebStateOverlay(
                state: model.state,
                platformID: platform.id,
                platformName: platform.name,
                retry: { model.retryPage() }
            )
                .allowsHitTesting(false)
        }
    }

    private func start() {
        guard model == nil else { return }
        #if DEBUG && os(iOS)
        if platform.id == FullscreenFixture.platform.id {
            model = WebModel(platform: platform, dataStoreID: UUID(), rules: [], insights: insights)
            return
        }
        #endif
        let account = activeAccount()
        accountLabel = account.label
        let rules = ruleStore.enabledRules(for: platform.id, toggles: toggles)
        // A shared link on a social provider opens inside the parked page for this account, so the feed stays
        // in its back history (Back returns to it) and the signed-in session is reused. The link still goes
        // through the page's navigation policy, exactly as a fresh page would load it.
        if let startURL, Self.reusesParkedPageForLink(platformID: platform.id, hasResumePosition: resumePosition != nil),
           let ready = session.takePreloaded(platformID: platform.id, startURL: nil, dataStoreID: account.id) {
            ready.updateRules(rules)
            ready.open(startURL)
            model = ready
            configurePlaybackHistory(on: ready, accountID: account.id)
            session.registerActiveDataStore(account.id, platformID: platform.id)
            return
        }
        // Cached pages keep their own playhead. An explicit resume (including zero) must
        // receive the requested position through the fresh model's restoration path.
        if resumePosition == nil,
           let ready = session.takePreloaded(platformID: platform.id, startURL: startURL, dataStoreID: account.id) {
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
        session.bindPlaybackOwner(model)
        if session.isSearchLaunch, let startURL { model?.trackSearchLaunch(startURL) }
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
            guard session.playbackSnapshot.generation == generation,
                  session.activeDataStoreID == accountID,
                  session.platform?.id == platform.id,
                  !session.cleanupPlatformIDs.contains(platform.id) else { return }
            // Ephemeral now-playing state for the music bar. Nothing here is persisted.
            if musicProvider, let metadata, let title = metadata.title {
                session.receiveNowPlaying(NowPlayingInfo(
                    platformID: platform.id, title: title, creator: metadata.creatorName,
                    thumbnailURL: metadata.thumbnailURL, duration: metadata.duration, album: album))
            }
            guard persistencePolicy.shouldPersist(position: position, force: !wasPlaying || metadata != nil) else { return }
            guard let link = WatchLaterLinkValidator.validate(url, platforms: ruleStore.platforms),
                  link.platformID == platform.id, link.hasStableContentID else { return }
            let key = PlaybackHistoryItem.storageKey(content: link.canonicalKey, account: accountID)
            let descriptor = FetchDescriptor<PlaybackHistoryItem>(predicate: #Predicate { $0.canonicalKey == key })
            guard let matches = try? context.fetch(descriptor) else { return }
            if let existing = matches.first {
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
            context.saveLoggingFailure()
        }
    }

    /// The signed-in session for this platform; the first visit creates one.
    private func activeAccount() -> Account {
        if let existing = AccountSelection.ensureActiveAccount(for: platform.id, in: accounts) {
            context.saveLoggingFailure()
            return existing
        }
        let created = Account(platformID: platform.id, label: "Main")
        context.insert(created)
        // Persist the identifier immediately so WebKit reuses this account’s cookie store
        // after the app relaunches. Credentials remain managed by the website.
        context.saveLoggingFailure()
        return created
    }
}

private struct YouTubeWatchControls: View {
    let model: WebModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(PlayerSession.self) private var session
    @Environment(\.modelContext) private var context
    @Environment(RuleStore.self) private var rules
    @Query private var accounts: [Account]
    @State private var info: Snapshot?
    @State private var target = 0.0
    @State private var request = Request()
    @State private var finished: UUID?
    @State private var message: String?

    private struct Chapter: Decodable, Identifiable {
        let second: Int
        let title: String
        var id: Int { second }
    }

    private var owner: Account? {
        guard let id = model.dataStoreID, session.activeDataStoreID == id,
              session.platform?.id == "youtube", !session.cleanupPlatformIDs.contains("youtube") else { return nil }
        return accounts.first { $0.platformID == "youtube" && $0.isActive && $0.id == id }
    }

    private var videoKey: String? {
        guard let page = model.currentURL, model.webView?.url == page,
              PlatformTabs.isYouTubeWatchPage(platformID: "youtube", url: page),
              let link = WatchLaterLinkValidator.validate(page, platforms: rules.platforms),
              link.platformID == "youtube", link.hasStableContentID else { return nil }
        return link.canonicalKey
    }

    private func updateMoment(_ second: Int, key: String, saved: Bool) {
        guard let owner, videoKey == key, phase == .active, model.activeTab == nil else { return }
        let previous = owner.youtubeMomentsData
        do {
            let title = SavedVideoTitle.pageTitle(model.webView?.title, platformName: "YouTube")
            try owner.setMoment(second, for: key, saved: saved, title: title)
            try context.save()
            message = saved ? "Saved at " + NowPlayingFormat.time(Double(second)) + "." : "Bookmark removed."
        } catch {
            owner.youtubeMomentsData = previous
            message = "Couldn’t update bookmarks. Try again."
        }
    }

    private func jumpRow(_ second: Int, title: String, info: Snapshot) -> some View {
        let time = Double(second)
        let available = time >= info.lower && time <= info.upper
        return Button {
            request = Request(action: .seek, value: time, token: info.token)
        } label: {
            HStack {
                Text(NowPlayingFormat.time(time)).monospacedDigit()
                Text(title).lineLimit(2).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "play.circle").accessibilityHidden(true)
            }
        }
        .disabled(!available)
        .accessibilityHint(available ? "Jump to this time" : "Outside the current seekable range")
    }

    @ViewBuilder private func moments(_ info: Snapshot) -> some View {
        if let key = videoKey, let owner {
            Section("Bookmarks") {
                Button("Save current time", systemImage: "bookmark") {
                    request = Request(token: info.token, bookmarkKey: key)
                }
                let marks = owner.savedMoments.filter { $0.key == key }.sorted { $0.second < $1.second }
                ForEach(marks) { mark in
                    let second = mark.second
                    jumpRow(second, title: mark.label ?? "Saved moment", info: info)
                        .swipeActions {
                            Button("Remove", role: .destructive) {
                                updateMoment(second, key: key, saved: false)
                            }
                        }
                        .accessibilityAction(named: "Remove bookmark") {
                            updateMoment(second, key: key, saved: false)
                        }
                }
            }
        }
        if let chapters = info.chapters, !chapters.isEmpty {
            Section("Chapters") {
                ForEach(chapters) { chapter in
                    jumpRow(chapter.second, title: chapter.title, info: info)
                }
            }
        }
    }

    private struct Snapshot: Decodable {
        let token: String
        let position, rate, start, end: Double
        let chapters: [Chapter]?
        var lower: Double { start.rounded(.up) }
        var upper: Double { end.rounded(.up) - 1 }
    }

    private struct Request {
        let id = UUID()
        var action: WebModel.PlayerAction = .inspect
        var value = 0.0
        var token = ""
        var bookmarkKey: String? = nil
    }

    var body: some View {
        let job = request
        NavigationStack {
            Form {
                if let message { Text(message).foregroundStyle(.secondary) }
                if finished != job.id {
                    ProgressView("Checking player…")
                } else if let info {
                    Section("Playback speed") {
                        Menu {
                            ForEach([0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0], id: \.self) { rate in
                                Button(String(format: "%g×", rate)) {
                                    request = Request(action: .speed, value: rate, token: info.token)
                                }
                            }
                        } label: {
                            HStack {
                                Label(String(format: "%g×", info.rate), systemImage: "speedometer")
                                Spacer()
                                Image(systemName: "chevron.up.chevron.down")
                            }
                        }
                    }
                    Section("Jump to time") {
                        if info.upper > info.lower {
                            Stepper(value: $target, in: info.lower...info.upper, step: 1) {
                                Text(NowPlayingFormat.time(target)).font(.title2.monospacedDigit())
                            }
                            .accessibilityLabel("Adjust by one second")
                            .accessibilityValue(NowPlayingFormat.time(target))
                            Slider(value: $target, in: info.lower...info.upper, step: 1)
                                .accessibilityLabel("Target time")
                                .accessibilityValue(NowPlayingFormat.time(target))
                            if let url = YouTubeShareTarget(model.currentURL)?.url(at: Int(target)) {
                                ShareLink(item: url) {
                                    Label("Share at \(NowPlayingFormat.time(target))", systemImage: "square.and.arrow.up")
                                }
                            }
                            Button("Jump to \(NowPlayingFormat.time(target))") {
                                request = Request(action: .seek, value: target, token: info.token)
                            }
                        } else {
                            Text("Seeking is unavailable for this video.")
                        }
                    }
                    moments(info)
                }
                if finished == job.id {
                    Button("Refresh player") { request = Request() }
                }
            }
            .navigationTitle("Speed & Seek")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .onChange(of: phase) { _, newPhase in if newPhase != .active { dismiss() } }
        .task(id: job.id) {
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            guard request.id == job.id, finished != job.id else { return }
            info = nil
            message = "The player took too long to respond."
            finished = job.id
        }
        .task(id: job.id) { await run(job) }
    }

    private func run(_ job: Request) async {
        let accountID = model.dataStoreID
        let page = model.currentURL
        let generation = session.playbackSnapshot.generation
        func current() -> Bool {
            !Task.isCancelled && request.id == job.id && finished != job.id && phase == .active &&
            session.playbackSnapshot.generation == generation && session.platform?.id == "youtube" &&
            model.dataStoreID == accountID && !session.isMinimized && model.currentURL == page && model.activeTab == nil &&
            !model.isVideoFullscreen && !model.isPictureInPictureActive
        }
        guard current() else { return }
        info = nil
        message = nil
        defer { if current() { finished = job.id } }
        if job.action != .inspect {
            let result = await model.playerAction(job.action, value: job.value, token: job.token)
            guard current() else { return }
            guard result == "ok" else {
                message = "The player changed or declined the adjustment. Refresh to try again."
                return
            }
            if job.action == .seek {
                message = "Requested a jump to " + NowPlayingFormat.time(job.value) + "."
            }
        }
        // WebKit can report seeking briefly. Retry only the read, never the command.
        var json: String?
        for delay in (job.action == .seek ? [150, 300, 600] : [0]) {
            if delay > 0 {
                do { try await Task.sleep(for: .milliseconds(delay)) } catch { return }
            }
            guard current() else { return }
            json = await model.playerAction(.inspect, token: job.bookmarkKey == nil ? "" : job.token)
            if json != nil { break }
        }
        guard current() else { return }
        guard let json, json.utf8.count < 32768,
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: Data(json.utf8)),
              UUID(uuidString: snapshot.token) != nil, (0...604800).contains(snapshot.position),
              snapshot.start >= 0, snapshot.start <= snapshot.end, snapshot.end <= 604800,
              (snapshot.chapters?.count ?? 0) <= 50,
              Set((snapshot.chapters ?? []).map { $0.second }).count == (snapshot.chapters?.count ?? 0),
              (snapshot.chapters ?? []).allSatisfy({ (0...604800).contains($0.second) && $0.title.count <= 96 }),
              snapshot.rate > 0 else {
            if message == nil { message = "Open a regular YouTube video and wait for playback to load." }
            return
        }
        target = max(snapshot.lower, min(snapshot.position.rounded(), snapshot.upper))
        info = snapshot
        if let key = job.bookmarkKey, owner?.id == accountID {
            updateMoment(Int(snapshot.position), key: key, saved: true)
        }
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

/// Lists the registered platforms in their registry order. Choosing one hands it to `onSelect`.
struct PlatformSwitcherSheet: View {
    let platforms: [Platform]
    let currentID: String
    let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""

    // Search this local list, never a provider or the user's browsing history.
    static func matches(_ platforms: [Platform], query: String) -> [Platform] {
        let words = query.split(whereSeparator: { $0.isWhitespace }).map { String($0) }
        guard !words.isEmpty else { return platforms }
        return platforms.filter { platform in
            let name = platform.name + " " + platform.id.replacingOccurrences(of: "_", with: " ")
            return words.allSatisfy { name.localizedCaseInsensitiveContains($0) }
        }
    }

    /// "1 Platform" or "N Platforms"; kept here so the brand row and tests share one wording.
    static func countTitle(_ count: Int) -> String {
        count == 1 ? "1 Platform" : "\(count) Platforms"
    }

    var body: some View {
        let results = Self.matches(platforms, query: query)
        NavigationStack {
            List {
                ForEach(results) { item in
                    Button {
                        onSelect(item.id)
                        dismiss()
                    } label: {
                        HStack(spacing: Space.s12) {
                            PlatformBrandIcon(platformID: item.id, size: 28)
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
            .overlay {
                if results.isEmpty { ContentUnavailableView.search(text: query) }
            }
            .searchable(text: $query, prompt: "Find a platform")
            .navigationTitle(Self.countTitle(results.count))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(ObsidianGlass.panel)
    }
}

/// A short glass notice over a Facebook reel that stalled, failed or lost the network (QF-FB-REELS-001).
/// Retry reloads only the visible reel's own video; offline needs no button, the reel resumes on reconnect.
private struct FacebookReelNotice: View {
    let state: FacebookReels.PlaybackState
    let onRetry: () -> Void

    private var message: String {
        switch state {
        case .offline: "You're offline. The reel continues when you reconnect."
        case .stalled: "This reel is taking a while to load."
        default: "This reel couldn't play."
        }
    }

    var body: some View {
        HStack(spacing: Space.s8) {
            Image(systemName: state == .offline ? "wifi.slash" : "exclamationmark.triangle")
                .accessibilityHidden(true)
            Text(message)
                .font(.subheadline)
                .fixedSize(horizontal: false, vertical: true)
            if state != .offline {
                Button("Retry", action: onRetry)
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: Layout.minTap)
            }
        }
        .foregroundStyle(ObsidianGlass.primaryText)
        .padding(.horizontal, Space.s16)
        .padding(.vertical, Space.s8)
        .platformTintedGlass(Capsule(style: .continuous), accent: PlatformAccentProvider.color(for: "facebook"))
        .padding(.horizontal, Space.s12)
        .accessibilityElement(children: .combine)
    }
}

/// Glass playback controls over a reel, shown with the header for a few seconds after a tap. Short reels
/// (under 30 s) get no skip buttons. Every control acts on Facebook's own video element.
private struct FacebookReelControls: View {
    let snapshot: FacebookReels.Snapshot?
    let onToggle: () -> Void
    let onSkip: (Double) -> Void
    let onSeek: (Double) -> Void
    let onMute: () -> Void
    let onScrubbing: () -> Void
    @State private var scrub: Double?

    var body: some View {
        VStack {
            Spacer(minLength: 0)
            if let snapshot {
                HStack(spacing: Space.s24) {
                    if snapshot.offersSkip {
                        GlassCircleButton(symbol: "gobackward.10", label: "Back 10 seconds") { onSkip(-10) }
                    }
                    GlassCircleButton(symbol: snapshot.paused ? "play.fill" : "pause.fill",
                                      label: snapshot.paused ? "Play" : "Pause", size: 68, action: onToggle)
                    if snapshot.offersSkip {
                        GlassCircleButton(symbol: "goforward.10", label: "Forward 10 seconds") { onSkip(10) }
                    }
                }
                .sensoryFeedback(.impact(weight: .light), trigger: snapshot.paused)
            }
            Spacer(minLength: 0)
            if let snapshot, snapshot.duration > 0 {
                VStack(spacing: 6) {
                    HStack {
                        Text("\(FacebookReels.Snapshot.clock(scrub.map { $0 * snapshot.duration } ?? snapshot.time)) / \(FacebookReels.Snapshot.clock(snapshot.duration))")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.6), radius: 2)
                        Spacer()
                        GlassCircleButton(symbol: snapshot.muted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                                          label: snapshot.muted ? "Unmute" : "Mute", size: 44, action: onMute)
                    }
                    Slider(value: Binding(get: { scrub ?? snapshot.progress }, set: { scrub = $0; onScrubbing() }),
                           in: 0...1) { editing in
                        if !editing, let scrub {
                            onSeek(scrub * snapshot.duration)
                            self.scrub = nil
                        }
                    }
                    .tint(ObsidianGlass.cyan)
                    .accessibilityLabel("Playback position")
                    .accessibilityValue(FacebookReels.Snapshot.clock(scrub.map { $0 * snapshot.duration } ?? snapshot.time))
                }
                .padding(.horizontal, Space.s16)
                .padding(.vertical, Space.s8)
                .glassEffect(.clear.tint(.black.opacity(0.3)), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .padding(.horizontal, Space.s12)
            }
        }
    }
}

/// A one-time glass note: Facebook draws its pages light unless its own Dark mode setting is on.
private struct FacebookDarkModeTip: View {
    let onShow: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Space.s12) {
            Image(systemName: "moon.stars.fill")
                .foregroundStyle(ObsidianGlass.cyan)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Make Facebook dark").font(.subheadline.weight(.semibold))
                Text("Facebook's own Dark mode setting (Menu → Settings & privacy → Dark mode) matches QuietFeed's Obsidian look.")
                    .font(.caption)
                    .foregroundStyle(ObsidianGlass.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Facebook Menu", action: onShow)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ObsidianGlass.cyan)
                    .frame(minHeight: Layout.minTap)
            }
            Spacer(minLength: 0)
            Button(action: onDismiss) {
                Image(systemName: "xmark").font(.caption.weight(.bold))
                    .frame(width: Layout.minTap, height: Layout.minTap)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss")
        }
        .foregroundStyle(ObsidianGlass.primaryText)
        .padding(.leading, Space.s16)
        .padding(.top, Space.s12)
        .glassEffect(.clear.tint(.black.opacity(0.5)), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(ObsidianGlass.cyan.opacity(0.3), lineWidth: 1) }
        .padding(.horizontal, Space.s12)
        .accessibilityElement(children: .contain)
    }
}

/// Facebook's header: one floating Obsidian Glass capsule (the reference design's header). Back (off Home),
/// Facebook's mark on Home or the page's title elsewhere, Search, Notifications (cyan dot for Facebook's own
/// unread count), the person's profile picture, then Close (long-press for page actions). Facebook's composer
/// row stays in the feed.
private struct FacebookHeader: View {
    /// The page's name ("Friends", "Marketplace", "Search", "Reels"); nil on Home and unrecognized pages.
    let title: String?
    /// Home shows Facebook's name, so the platform is always identified.
    var showsWordmark = false
    var avatar: URL? = nil
    /// Facebook's own unread notification count; a cyan dot marks the bell while there are any.
    var alertsBadge = 0
    var alertsActive = false
    let composer: WebModel.FacebookComposer?
    let onCompose: (Bool) -> Void
    let onSearch: () -> Void
    let onAlerts: () -> Void
    let onProfile: () -> Void
    let onClose: () -> Void
    let pageActions: AnyView

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if showsWordmark {
                    ViewThatFits(in: .horizontal) {
                        Text("Facebook").font(.title3.weight(.semibold)).fixedSize()
                        Image(systemName: "f.circle.fill")
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundStyle(ObsidianGlass.cyan)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Facebook")
                } else if let title {
                    Text(title).font(.title3.weight(.semibold))
                } else {
                    Color.clear.frame(height: 1)
                }
            }
            .foregroundStyle(ObsidianGlass.primaryText)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.leading, Space.s8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            headerButton("magnifyingglass", label: "Search Facebook", action: onSearch)
            if let composer {
                Menu {
                    Button("Create post", systemImage: "square.and.pencil") { onCompose(false) }
                    if composer.hasPhotos {
                        Button("Add photos", systemImage: "photo.on.rectangle") { onCompose(true) }
                    }
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 23, weight: .medium))
                        .foregroundStyle(ObsidianGlass.cyan)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Create post")
            }
            alertsButton
            profileButton
            headerButton("xmark", label: "Close Facebook", action: onClose)
                .contextMenu { pageActions }
                .accessibilityHint("Touch and hold for page actions.")
        }
        .buttonStyle(.plain)
        .padding(.leading, 6)
        .padding(.trailing, 2)
        // About 54 pt: 44 pt controls plus 5 pt above and below.
        .padding(.vertical, 5)
        // Nearly opaque so the page never shows through (reference: #18232F at 90%).
        .background(FacebookGlass.surface, in: Capsule(style: .continuous))
        .glassEffect(.regular.tint(ObsidianGlass.glassSurface.opacity(0.8)), in: Capsule(style: .continuous))
        .overlay { Capsule(style: .continuous).strokeBorder(FacebookGlass.border, lineWidth: 1) }
        .shadow(color: ObsidianGlass.restrainedShadow, radius: 12, y: 4)
        .padding(.horizontal, Space.s12)
        .padding(.vertical, Space.s4)
    }

    private var alertsButton: some View {
        Button(action: onAlerts) {
            Image(systemName: alertsActive ? "bell.fill" : "bell")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(alertsActive ? ObsidianGlass.cyan : ObsidianGlass.primaryText)
                .overlay(alignment: .topTrailing) {
                    if let text = PlatformTabs.facebookBadgeText(alertsBadge) {
                        FacebookBadge(text: text).offset(x: 10, y: -8)
                    }
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(alertsBadge > 0 ? "Notifications, \(PlatformTabs.facebookBadgeText(alertsBadge) ?? "") new" : "Notifications")
    }

    /// The person's own picture once Facebook has shown it; a generic symbol until then.
    private var profileButton: some View {
        Button(action: onProfile) {
            Group {
                if let avatar {
                    AsyncImage(url: avatar) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Image(systemName: "person.crop.circle.fill").resizable()
                            .foregroundStyle(ObsidianGlass.secondaryText)
                    }
                    .frame(width: 28, height: 28)
                    .clipShape(Circle())
                    .overlay { Circle().strokeBorder(ObsidianGlass.cyan.opacity(0.6), lineWidth: 1) }
                } else {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(ObsidianGlass.primaryText)
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Your Facebook profile")
    }

    private func headerButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ObsidianGlass.primaryText)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}

/// Pearl surface for the Facebook header and tab bar with a subtle
/// hairline, so feed content never shows through.
private enum FacebookGlass {
    static let surface = ObsidianGlass.glassSurface.opacity(0.96)
    static let border = ObsidianGlass.hairline
}

/// Platform search as a glass bar beneath the header: one field, this platform's recent searches, and
/// navigation through PlatformSearchRoute. Additional routes are opt-in and labeled.
private struct PlatformSearchBar: View {
    let platform: Platform
    let accountID: UUID?
    let panelHeight: CGFloat
    let filterResults: (() -> Void)?
    @State private var detailsHeight: CGFloat = 100
    let cancelWebsite: () -> Void
    let liveSuggestions: @MainActor @Sendable (String) async -> ProviderSuggestionResult
    let cancelSuggestions: @MainActor @Sendable (Bool) -> Void
    @State private var loader: ProviderSuggestionLoader?
    @State private var handoff: Task<Void, Never>?
    private var history: PlatformSearchHistory? {
        accountID.map { PlatformSearchHistory(accountID: $0) }
    }
    let websiteSearch: (String) async -> Bool
    let open: (URL, String) -> Void
    let onClose: () -> Void
    @State private var query = ""
    @State private var libraryQuery = ""
    @State private var searchingLibrary = false
    @State private var recent: [PlatformSearchHistoryEntry] = []
    @AppStorage(PlatformSearchHistory.enabledKey) private var remember = true
    @AppStorage(PlatformSearchRoute.experimentalKey) private var experimental = false
    @Environment(ConnectivityMonitor.self) private var connectivity
    @State private var notice: String?
    private var usesWebsiteSearch: Bool {
        !PlatformSearchRoute.supports(platform.id, includeCandidates: experimental || PlatformSearchRoute.candidatesEnabledAtLaunch)
    }
    @State private var presentingWebsite = false
    @State private var submittedSearch = false
    @FocusState private var focused: Bool

    var body: some View {
        let field = searchingLibrary ? $libraryQuery : $query
        VStack(alignment: .leading, spacing: Space.s8) {
            HStack(spacing: Space.s8) {
                #if os(iOS)
                VoiceSearchButton(query: field)
                    .id(searchingLibrary)
                #else
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(ObsidianGlass.secondaryText)
                    .accessibilityHidden(true)
                #endif
                TextField(searchingLibrary ? "Search my videos" : "Search \(platform.name)", text: field)
                    .id(searchingLibrary ? "library-field" : "provider-field")
                    .focused($focused)
                    .submitLabel(searchingLibrary ? .done : .search)
                    .autocorrectionDisabled()
                    .foregroundStyle(ObsidianGlass.primaryText)
                    .onSubmit {
                        if searchingLibrary { focused = false } else { run(query) }
                    }
                if !field.wrappedValue.isEmpty {
                    Button {
                        field.wrappedValue = ""
                        focused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(ObsidianGlass.secondaryText)
                            .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
                Button { cancelHandoff(); onClose() } label: {
                    Image(systemName: "chevron.up")
                        .frame(width: Layout.minTap, height: Layout.minTap)
                }
                .accessibilityLabel("Cancel search")
                .foregroundStyle(ObsidianGlass.cyan)
            }
            .padding(.horizontal, Space.s16)
            .frame(minHeight: Layout.minTap)
            .background(ObsidianGlass.glassSurface, in: Capsule())
            .overlay { Capsule().strokeBorder(ObsidianGlass.cyan.opacity(0.4), lineWidth: 0.8) }

            ScrollView {
                VStack(alignment: .leading, spacing: Space.s8) {
                    if platform.id == "youtube", accountID != nil {
                        Picker("Search in", selection: $searchingLibrary) {
                            Text("YouTube").tag(false)
                            Text("My Videos").tag(true)
                        }
                        .pickerStyle(.segmented)
                    }
                    if !searchingLibrary, let filterResults {
                        Button("Filter current results", systemImage: "line.3.horizontal.decrease.circle") {
                            focused = false
                            filterResults()
                        }.frame(minHeight: Layout.minTap)
                    }
                    if searchingLibrary, let accountID {
                        YouTubeLibraryResults(platform: platform, accountID: accountID, query: libraryQuery,
                                              remember: remember) {
                            focused = false
                            submittedSearch = true
                            onClose()
                        }
                    } else {
                        searchDetails
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { detailsHeight = $0 }
            }
            .frame(height: min(panelHeight, detailsHeight))
            .accessibilityHidden(panelHeight <= 0)
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
        }
        // Opening search lowers the page's top inset, and video providers' web views are black under the
        // page, so a transparent panel showed a solid black band (YouTube, simulator). The panel brings its
        // own pearl backing.
        .padding(Space.s8)
        .background(ObsidianGlass.background.opacity(0.97), in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(.white.opacity(0.85), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(color: ObsidianGlass.electricBlue.opacity(0.12), radius: 10, y: 4)
        .frame(maxWidth: 640)
        .padding(.horizontal, 12)
        .padding(.bottom, Space.s8)
        .onAppear {
            focused = true
            if loader == nil, ProviderSuggestionResult.supports(platform.id) {
                loader = ProviderSuggestionLoader(fetch: liveSuggestions, onCancel: cancelSuggestions)
            }
        }
        .onChange(of: remember, initial: true) { _, enabled in
            recent = enabled ? (history?.entries(for: platform.id) ?? []) : []
        }
        .onChange(of: query) { _, text in
            guard !searchingLibrary else { return }
            cancelHandoff(); notice = nil
            loader?.update(text, online: connectivity.isOnline)
        }
        .onChange(of: searchingLibrary) { _, local in
            cancelHandoff()
            notice = nil
            if local { loader?.cancel() }
            else { loader?.update(query, online: connectivity.isOnline) }
            focused = true
        }
        .onChange(of: connectivity.isOnline) { _, online in
            guard !searchingLibrary else { return }
            if !online { cancelHandoff() }
            loader?.update(query, online: online)
        }
        .onDisappear {
            if !submittedSearch { cancelHandoff(); loader?.cancel() }
        }
    }

    private func cancelHandoff() {
        handoff?.cancel()
        handoff = nil
        cancelWebsite()
        presentingWebsite = false
    }

    private var searchDetails: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            Button {
                handOffToProvider(query)
            } label: {
                Label(query.isEmpty ? "Use website suggestions" : "Send query to website for suggestions", systemImage: "globe")
                    .font(.subheadline)
                    .frame(minHeight: Layout.minTap)
            }
            .disabled(presentingWebsite)
            .foregroundStyle(ObsidianGlass.cyan)
            if usesWebsiteSearch {
                Text("Search sends your text to \(platform.name)’s search field when available. You may need to sign in.").font(.caption)
            } else if !PlatformSearchRoute.supports(platform.id) {
                Text("Experimental search · Results may require sign-in.").font(.caption)
            }
            if !usesWebsiteSearch {
                Button { run(query) } label: {
                    Label("Search \(platform.name)", systemImage: "magnifyingglass")
                        .frame(minHeight: Layout.minTap)
                }
                .disabled(query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !connectivity.isOnline)
                .foregroundStyle(ObsidianGlass.cyan)
            }
            if let notice { Text(notice).font(.footnote) }
            if loader != nil { liveSection }
            let matches = PlatformSearchHistory.suggestions(for: query, in: remember ? recent : [])
            if !matches.isEmpty {
                VStack(alignment: .leading, spacing: Space.s4) {
                    Text(loader == nil ? "Recent searches" : "Recent on this device")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ObsidianGlass.secondaryText)
                        .padding(.top, Space.s8)
                        .accessibilityAddTraits(.isHeader)
                    VStack(spacing: 0) {
                        ForEach(matches, id: \.query) { entry in
                            HStack(spacing: Space.s8) {
                                Button { run(entry.query) } label: {
                                    HStack(spacing: Space.s8) {
                                        Image(systemName: "clock").accessibilityHidden(true)
                                        Text(highlighted(entry.query)).lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                    .frame(minHeight: Layout.minTap)
                                    .contentShape(Rectangle())
                                }
                                .accessibilityLabel("Search again for \(entry.query)")
                                Button {
                                    guard let history else { return }
                                    history.remove(entry, platformID: platform.id)
                                    recent = history.entries(for: platform.id)
                                } label: {
                                    Image(systemName: "xmark")
                                        .frame(width: Layout.minTap, height: Layout.minTap)
                                        .contentShape(Rectangle())
                                }
                                .accessibilityLabel("Remove \(entry.query) from recent searches")
                            }
                        }
                    }
                    if query.isEmpty {
                        Button("Clear recent searches") {
                            history?.clear(platformIDs: [platform.id])
                            recent = []
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(ObsidianGlass.destructive)
                        .frame(minHeight: Layout.minTap)
                    }
                }
                .buttonStyle(.plain)
                .padding(.horizontal, Space.s16)
                .background(ObsidianGlass.glassSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    /// Bold the typed text inside a suggestion, as the provider apps do.
    private func highlighted(_ text: String) -> AttributedString {
        var styled = AttributedString(text)
        for range in ProviderSuggestionResult.matches(of: query, in: text) {
            guard let lower = AttributedString.Index(range.lowerBound, within: styled),
                  let upper = AttributedString.Index(range.upperBound, within: styled) else { continue }
            styled[lower..<upper].font = .body.weight(.bold)
            styled[lower..<upper].foregroundColor = ObsidianGlass.primaryText
        }
        return styled
    }

    /// Suggestions the provider rendered for this query in the signed-in page. Labeled with the
    /// provider's name; local history is a separate, labeled section below.
    @ViewBuilder private var liveSection: some View {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, let loader {
            VStack(alignment: .leading, spacing: Space.s4) {
                Text("\(platform.name) suggestions")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ObsidianGlass.secondaryText)
                    .padding(.top, Space.s8)
                    .accessibilityAddTraits(.isHeader)
                switch loader.phase {
                case .idle:
                    if !connectivity.isOnline {
                        Label("Offline. Showing searches saved on this device.", systemImage: "wifi.slash")
                            .font(.footnote).frame(minHeight: Layout.minTap)
                    }
                case .loading:
                    HStack(spacing: Space.s8) {
                        ProgressView()
                        Text("Getting suggestions…").font(.footnote)
                    }
                    .frame(minHeight: Layout.minTap)
                    .accessibilityElement(children: .combine)
                case .done(let asked, let result):
                    switch result {
                    case .live(let items):
                        VStack(spacing: 0) {
                            ForEach(items, id: \.self) { item in suggestionRow(item, stale: asked != trimmed) }
                        }
                    case .empty:
                        Text("No suggestions from \(platform.name). Press Search to see results.")
                            .font(.footnote).frame(minHeight: Layout.minTap)
                    case .unavailable, .stale:
                        HStack {
                            Text("\(platform.name) suggestions aren’t available on this page.").font(.footnote)
                            Spacer(minLength: 0)
                            Button("Retry") { loader.update(query, online: connectivity.isOnline) }
                                .font(.footnote.weight(.semibold))
                                .frame(minHeight: Layout.minTap)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Space.s16)
            .background(ObsidianGlass.glassSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func suggestionRow(_ item: ProviderSearchSuggestion, stale: Bool) -> some View {
        HStack(spacing: Space.s8) {
            Button { guard !stale else { return }; run(item.text) } label: {
                HStack(spacing: Space.s8) {
                    Image(systemName: item.isAccountHistory ? "clock.arrow.circlepath" : "magnifyingglass")
                        .accessibilityHidden(true)
                    Text(highlighted(item.text)).lineLimit(2)
                    Spacer(minLength: 0)
                }
                .frame(minHeight: Layout.minTap)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(item.isAccountHistory
                ? "Search \(item.text), from your \(platform.name) history"
                : "Search \(item.text)")
            Button { guard !stale else { return }; query = item.text } label: {
                Image(systemName: "arrow.up.left")
                    .frame(width: Layout.minTap, height: Layout.minTap)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Edit \(item.text) in the search field")
        }
        .disabled(stale)
        .opacity(stale ? 0.6 : 1)
    }

    private func handOffToProvider(_ text: String) {
        guard !searchingLibrary, !presentingWebsite else { return }
        guard connectivity.isOnline else { notice = "Connect to search this website."; return }
        guard text.count <= 200 else { notice = "Use 200 characters or fewer."; return }
        focused = false
        presentingWebsite = true
        loader?.cancel(restorePage: false)
        handoff = Task { @MainActor in
            guard !Task.isCancelled else { return }
            let opened = await websiteSearch(text)
            guard !Task.isCancelled else { return }
            handoff = nil
            presentingWebsite = false
            if opened {
                submittedSearch = true // Preserve the provider field during successful handoff.
                onClose()
            }
            else { notice = "Website search is unavailable here. Open the website’s search field and try again." }
        }
    }

    /// Validation and encoding stay in `PlatformSearchRoute`; blank or unsupported input does nothing.
    private func run(_ text: String) {
        guard !searchingLibrary, !submittedSearch else { return }
        if presentingWebsite { cancelHandoff() }
        guard connectivity.isOnline else { notice = "Connect to search this website."; return }
        if usesWebsiteSearch { handOffToProvider(text); return }
        guard let url = PlatformSearchRoute.url(for: platform.id, query: text,
                                                includeCandidates: experimental || PlatformSearchRoute.candidatesEnabledAtLaunch) else {
            notice = "Enter a valid search of up to 200 characters."
            return
        }
        submittedSearch = true
        focused = false
        cancelHandoff()
        loader?.cancel(restorePage: false)
        open(url, text)
        onClose()
    }
}

private struct YouTubeCreatorsPanel: View {
    let model: WebModel
    let owner: UUID
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(PlayerSession.self) private var session
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(FocusSessionStore.self) private var focus
    @Query private var accounts: [Account]
    @State private var query = ""
    @State private var discovered: [YouTubeCreator] = []
    @State private var notice: String?
    @State private var request: UUID?

    private var account: Account? {
        guard model.dataStoreID == owner, session.activeDataStoreID == owner,
              session.platform?.id == "youtube", !session.cleanupPlatformIDs.contains("youtube") else { return nil }
        return accounts.first { $0.id == owner && $0.platformID == "youtube" && $0.isActive }
    }

    private func matches(_ creator: YouTubeCreator) -> Bool {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty || creator.name.localizedStandardContains(text) || creator.path.localizedStandardContains(text)
    }

    var body: some View {
        NavigationStack {
            List {
                if let notice { Text(notice).foregroundStyle(.secondary) }
                if let account {
                    let pinned = account.pinnedCreators
                    let ids = Set(pinned.map { $0.id })
                    let results = discovered.filter { !ids.contains($0.id) && matches($0) }
                    Button("Open YouTube subscriptions", systemImage: "play.square.stack") {
                        open(URL(string: "https://m.youtube.com/feed/subscriptions"))
                    }
                    Section {
                        ForEach(pinned.filter(matches)) { creator in row(creator, pinned: true) }
                        if pinned.isEmpty { Text("Pin a channel to find it here.").foregroundStyle(.secondary) }
                    } header: { Text("Pinned") } footer: {
                        Text("Pins personalize Up Next → For You on this device. Your YouTube subscriptions stay unchanged.")
                    }
                    Section("From this page") {
                        if request != nil { ProgressView("Finding creators") }
                        else if results.isEmpty {
                            Text(query.isEmpty ? "Open a channel or browse videos, then refresh." : "No other matching channels.")
                                .foregroundStyle(.secondary)
                        }
                        ForEach(results) { creator in row(creator, pinned: false) }
                    }
                } else { Text("Reopen Creators from the active YouTube account.") }
            }
            .navigationTitle("Creators")
            .searchable(text: $query, prompt: "Name or handle")
            .refreshable { await refresh() }
            .task(id: model.currentURL) { await refresh() }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private func row(_ creator: YouTubeCreator, pinned: Bool) -> some View {
        HStack {
            Button { open(creator.url()) } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(creator.name).font(.headline).lineLimit(2)
                    if creator.path != creator.name {
                        Text(creator.path).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button { toggle(creator, pinned: pinned) } label: {
                Image(systemName: pinned ? "pin.fill" : "pin").frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel((pinned ? "Unpin " : "Pin ") + creator.name)
            Menu {
                Button("Videos", systemImage: "play.rectangle") { open(creator.url(.videos)) }
                Button("Playlists", systemImage: "list.bullet.rectangle") { open(creator.url(.playlists)) }
            } label: {
                Image(systemName: "ellipsis.circle").frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
            }.buttonStyle(.borderless).accessibilityLabel("More from " + creator.name)
        }
    }

    private func refresh() async {
        guard account != nil else { return }
        let id = UUID()
        let generation = session.playbackSnapshot.generation
        request = id
        discovered = []
        defer { if request == id { request = nil } }
        let rows = await model.youtubeCreators()
        guard !Task.isCancelled, request == id, account != nil,
              session.playbackSnapshot.generation == generation else { return }
        discovered = rows
    }

    private func toggle(_ creator: YouTubeCreator, pinned: Bool) {
        guard let account else { return }
        let previous = account.pinnedCreatorsData
        do {
            try account.setPinnedCreator(creator, pinned: !pinned)
            try context.save()
            notice = nil
        } catch {
            account.pinnedCreatorsData = previous
            notice = "Couldn’t update pinned channels. Try again."
        }
    }

    private func open(_ url: URL?) {
        guard let url, account != nil, model.activeTab == nil, !session.isMinimized else { return }
        guard connectivity.isOnline else { notice = "Connect to open YouTube."; return }
        guard !(focus.isActive && focus.blocksPlatforms) else { notice = "Focus Mode is blocking playback."; return }
        dismiss()
        model.open(url)
    }
}

private struct YouTubeQueuePicks<Row: View>: View {
    let platform: Platform
    let owner: UUID
    let cards: [WebModel.QueueCard]
    let queue: [WebModel.QueueCard]
    let row: (LocalSearch.QueuePick) -> Row
    @Environment(PlayerSession.self) private var session
    @AppStorage(PlatformSearchHistory.enabledKey) private var remember = true
    @AppStorage(PlatformSearchHistory.preferenceKey("youtube")) private var rememberYouTube = true
    @Query private var accounts: [Account]
    @Query(filter: #Predicate<WatchLaterItem> { $0.platformID == "youtube" },
           sort: \WatchLaterItem.savedAt, order: .reverse) private var saved: [WatchLaterItem]
    @Query private var history: [PlaybackHistoryItem]

    init(platform: Platform, owner: UUID, cards: [WebModel.QueueCard], queue: [WebModel.QueueCard],
         row: @escaping (LocalSearch.QueuePick) -> Row) {
        self.platform = platform
        self.owner = owner
        self.cards = cards
        self.queue = queue
        self.row = row
        let account: UUID? = owner
        _history = Query(filter: #Predicate<PlaybackHistoryItem> {
            $0.platformID == "youtube" && $0.accountID == account
        }, sort: \PlaybackHistoryItem.updatedAt, order: .reverse)
    }

    var body: some View {
        if session.platform?.id == "youtube", session.activeDataStoreID == owner,
           !session.cleanupPlatformIDs.contains("youtube"),
           let activeAccount = accounts.first(where: { $0.id == owner && $0.platformID == "youtube" && $0.isActive }) {
            let library = LocalSearch.youtubeVideos(matching: "", saved: Array(saved.prefix(40)),
                history: remember && rememberYouTube ? Array(history.prefix(40)) : [],
                accountID: owner, platform: platform)
            let pins = Set(activeAccount.pinnedCreators.map { $0.id })
            let picks = LocalSearch.queuePicks(cards: cards, queue: queue, library: library, pinned: pins)
            Text(remember && rememberYouTube
                 ? "Matched on this device using pins, your queue, Watch Later and Continue Watching."
                 : "Matched on this device using pins, your queue and Watch Later.")
                .font(.footnote).foregroundStyle(.secondary)
            if picks.isEmpty {
                Text("No new matches here. Try Page order or refresh on another video.")
                    .foregroundStyle(.secondary)
            }
            ForEach(picks) { pick in row(pick) }
        }
    }
}

private struct YouTubeLibraryResults: View {
    let platform: Platform
    let accountID: UUID
    let query: String
    let remember: Bool
    let onOpen: () -> Void
    @Environment(PlayerSession.self) private var session
    @Environment(ConnectivityMonitor.self) private var connectivity
    @Environment(FocusSessionStore.self) private var focus
    @AppStorage(PlatformSearchHistory.preferenceKey("youtube")) private var rememberYouTube = true
    @Query(filter: #Predicate<WatchLaterItem> { $0.platformID == "youtube" },
           sort: \WatchLaterItem.savedAt, order: .reverse) private var saved: [WatchLaterItem]
    @Query private var history: [PlaybackHistoryItem]
    @Query private var accounts: [Account]

    init(platform: Platform, accountID: UUID, query: String, remember: Bool, onOpen: @escaping () -> Void) {
        self.platform = platform
        self.accountID = accountID
        self.query = query
        self.remember = remember
        self.onOpen = onOpen
        let owner: UUID? = accountID
        _history = Query(filter: #Predicate<PlaybackHistoryItem> {
            $0.platformID == "youtube" && $0.accountID == owner
        }, sort: \PlaybackHistoryItem.updatedAt, order: .reverse)
    }

    private var active: Bool {
        session.platform?.id == platform.id && session.activeDataStoreID == accountID &&
        accounts.contains { $0.id == accountID && $0.platformID == platform.id && $0.isActive } &&
        !session.cleanupPlatformIDs.contains(platform.id)
    }

    var body: some View {
        let rows = active ? LocalSearch.youtubeVideos(matching: query, saved: saved,
            history: remember && rememberYouTube ? history : [], accountID: accountID, platform: platform) : []
        let blocked = focus.isActive && focus.blocksPlatforms
        VStack(alignment: .leading, spacing: Space.s8) {
            Label(remember && rememberYouTube ? "Watch Later and this account’s history" : "Watch Later only",
                  systemImage: "iphone")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ObsidianGlass.secondaryText)
            if !connectivity.isOnline {
                Text("Offline. Connect to play a video.").font(.footnote)
            } else if blocked {
                Text("Playback is blocked by Focus Mode.").font(.footnote)
            }
            if rows.isEmpty {
                Text(query.isEmpty ? "Save a YouTube video to Watch Later to find it here." : "No matching videos on this device.")
                    .font(.subheadline).padding(.vertical, Space.s8)
            }
            ForEach(rows.prefix(24)) { row in
                Button {
                    guard active, connectivity.isOnline, !(focus.isActive && focus.blocksPlatforms) else { return }
                    onOpen()
                    session.open(platform, at: row.url, resumePosition: row.resume, resumeShouldPlay: true)
                } label: {
                    HStack(spacing: Space.s12) {
                        Image(systemName: row.saved ? "bookmark.fill" : "clock.arrow.circlepath")
                            .foregroundStyle(ObsidianGlass.cyan).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: Space.s4) {
                            Text(row.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                            if let creator = row.creator, !creator.isEmpty {
                                Text(creator).font(.caption).lineLimit(1)
                            }
                            if let seconds = row.resume {
                                Text("Resume at \(Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond)))")
                                    .font(.caption.monospacedDigit()).foregroundStyle(ObsidianGlass.secondaryText)
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "play.circle.fill").font(.title2).accessibilityHidden(true)
                    }
                    .frame(minHeight: Layout.minTap)
                    .contentShape(Rectangle())
                }
                .disabled(!connectivity.isOnline || blocked)
                .accessibilityHint(row.saved ? "Open saved video" : "Open video from history")
            }
            if rows.count > 24 {
                Text("Showing 24 of \(rows.count) matches. Type more to narrow the list.").font(.caption)
            }
        }
        .buttonStyle(.plain)
        .padding(Space.s12)
        .background(ObsidianGlass.glassSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

private struct PlaybackDiagnosticsSheet: View {
    let summary: String
    let report: PlatformHealthReport
    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    let model: WebModel?
    let filtersPaused: Bool
    let recoveryHint: String?
    @State private var request: UUID?
    @State private var result: PlatformPageCheck?
    @Environment(ConnectivityMonitor.self) private var connectivity

    private func invalidateCheck() {
        if request != nil || result != nil {
            request = nil
            result = .changed
        }
    }

    @ViewBuilder private var pageCheckSection: some View {
        Section {
            Button {
                result = nil
                request = UUID()
            } label: {
                if request != nil {
                    HStack { ProgressView(); Text("Checking page…") }
                } else {
                    Label(result == nil ? "Check current page" : "Check again", systemImage: "waveform.path.ecg")
                }
            }
            .disabled(request != nil || model == nil || !connectivity.isOnline)
            if filtersPaused {
                Label("Filters are paused for this page.", systemImage: "pause.circle")
            }
            if case .snapshot(let rows)? = result {
                ForEach(rows) { row in
                    LabeledContent(row.title) {
                        Text(row.value).multilineTextAlignment(.trailing)
                    }
                }
            } else if let hint = result?.guidance, connectivity.isOnline {
                Text(hint).font(.callout)
            }
        } header: {
            Text("Current page")
        } footer: {
            Text("Checks the main page once. Embedded players may be invisible to the check. Results stay here and are excluded from shared diagnostics.")
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if let recoveryHint {
                    Section("What to try") {
                        Label(recoveryHint, systemImage: "lightbulb")
                    }
                }
                pageCheckSection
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
            .task(id: request) {
                guard let id = request, let model else { return }
                let checked = await model.checkCurrentPage()
                guard !Task.isCancelled, request == id else { return }
                result = checked
                request = nil
            }
            .onChange(of: model?.currentURL) { _, _ in invalidateCheck() }
            .onChange(of: model?.authCheckGeneration) { _, _ in invalidateCheck() }
            .onChange(of: model?.dataStoreID) { _, _ in invalidateCheck() }
            .onChange(of: model?.activeTabID) { _, _ in invalidateCheck() }
            .onChange(of: filtersPaused) { _, _ in invalidateCheck() }
            .onChange(of: connectivity.isOnline) { _, _ in invalidateCheck() }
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
    let healthModel: WebModel?
    let recoveryHint: String?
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
                PlaybackDiagnosticsSheet(summary: diagnosticsSummary, report: healthReport, model: healthModel,
                                         filtersPaused: filtersPaused, recoveryHint: recoveryHint)
            }
            .sheet(isPresented: $showFilters) {
                NavigationStack {
                    Form {
                        PlaybackSleepTimerSection()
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
    /// The platform's own colour, tinted into the glass so each app's controls carry it.
    var accent: Color? = nil
    let onClose: () -> Void
    var closeFocusRequest = 0
    var onMove: (() -> Void)? = nil
    var accessibilityValue: String? = nil
    /// Offered as a long-press on Close when QuietFeed's capsule (and its page actions) is not shown.
    var closeMenu: AnyView? = nil

    var body: some View {
        GlassEffectContainer(spacing: Space.s4) {
            HStack(spacing: 0) {
                button("xmark", label: "Close \(platformName)", action: onClose)
                    .contextMenu { if let closeMenu { closeMenu } }
                    .accessibilityHint(closeMenu == nil ? "" : "Touch and hold for page actions")
                    .accessibilityValue(accessibilityValue ?? "")
                    .modifier(ProviderCloseFocus(request: closeFocusRequest))
                    .accessibilityAction(named: "Move to next corner") {
                        onMove?()
                    }
            }
        }
        .padding(.vertical, Space.s4)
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
                .glassEffect(.clear.tint(.black.opacity(0.26)).interactive(), in: .circle)
                // Clear glass with the platform's colour as its border.
                .overlay { if let accent { Circle().strokeBorder(accent, lineWidth: 1.5).frame(width: 36, height: 36) } }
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

/// Where the edge-to-edge Back/Close pill rests (QF-SOCIAL-005). Pure, so snapping and memory are testable.
enum EdgeControlsPlacement {
    struct Corner: Equatable {
        var isTop = true
        var isLeading = true

        /// Stored per platform as "top-leading", "bottom-trailing", …; anything else is the default top leading.
        init(isTop: Bool = true, isLeading: Bool = true) { self.isTop = isTop; self.isLeading = isLeading }
        init(rawValue: String?) {
            self.init(isTop: rawValue?.hasPrefix("bottom") != true, isLeading: rawValue?.hasSuffix("trailing") != true)
        }
        var rawValue: String { (isTop ? "top" : "bottom") + "-" + (isLeading ? "leading" : "trailing") }
        var accessibilityLabel: String {
            "\(isTop ? "Top" : "Bottom") \(isLeading ? "leading" : "trailing")"
        }
        /// Clockwise, for the menu action and VoiceOver: top leading, top trailing, bottom trailing, bottom leading.
        var next: Corner {
            switch (isTop, isLeading) {
            case (true, true): Corner(isTop: true, isLeading: false)
            case (true, false): Corner(isTop: false, isLeading: false)
            case (false, false): Corner(isTop: false, isLeading: true)
            case (false, true): Corner(isTop: true, isLeading: true)
            }
        }
    }

    /// Close is 44 pt with 4 pt above and below.
    static let size = CGSize(width: 88, height: 52)
    static let margin: CGFloat = 8
    /// A bottom pill stays above the site's own tab bar.
    static let bottomClearance: CGFloat = 72

    static func defaultsKey(_ platformID: String) -> String { "edgeControlsCorner.\(platformID)" }

    static func center(_ corner: Corner, in bounds: CGSize, rightToLeft: Bool = false) -> CGPoint {
        let physicalLeading = rightToLeft ? !corner.isLeading : corner.isLeading
        return CGPoint(x: physicalLeading ? margin + size.width / 2 : bounds.width - margin - size.width / 2,
                       y: corner.isTop ? size.height / 2 : bounds.height - bottomClearance - size.height / 2)
    }

    static func nearest(to point: CGPoint, in bounds: CGSize, rightToLeft: Bool = false) -> Corner {
        let physicalLeading = point.x < bounds.width / 2
        return Corner(
            isTop: point.y < bounds.height / 2,
            isLeading: rightToLeft ? !physicalLeading : physicalLeading
        )
    }
}

/// A compact remote for the existing provider page. No alternate audio source.
private struct MusicDock: View {
    @AccessibilityFocusState private var transportFocused: Bool
    let state: WebModel.MusicState
    let platformID: String
    let window: MiniPlayerLayout.Window
    let expand: () -> Void
    let close: () -> Void
    let command: (WebModel.PlayerAction, Double, String) -> Void
    @State private var drag: Double?
    @State private var dragToken: String?

    private var providerAccent: Color { PlatformAccentProvider.color(for: platformID) }

    private var safePosition: Double {
        let value = dragToken == state.token ? (drag ?? state.position) : state.position
        return value.isFinite ? max(0, value) : 0
    }

    private var showsProgress: Bool {
        state.duration.isFinite && state.duration > 0 && !window.compact && !window.besideFooter
    }

    var body: some View {
        VStack(spacing: 0) {
            let transport = MiniPlayerLayout.CompactTransport(width: window.dock.width)
            if transport == .menu {
                Menu {
                    Button("Expand music", action: expand)
                    Button(state.playing ? "Pause" : "Play") { command(.toggle, 0, state.token) }
                    skipActions
                    Button("Close music player", action: close)
                } label: {
                    Image(systemName: "ellipsis.circle").frame(width: Layout.minTap, height: Layout.minTap)
                }
                .accessibilityLabel("Music controls")
                .accessibilityFocused($transportFocused)
            } else if window.compact {
                HStack(spacing: 0) {
                    Button(action: expand) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .frame(width: Layout.minTap, height: Layout.minTap)
                    }.accessibilityLabel("Expand \(state.title), \(state.artist)")
                    if transport == .full {
                        control("backward.fill", "Previous track", .previous).disabled(!state.previous)
                        playButton
                        control("forward.fill", "Next track", .next).disabled(!state.next)
                    } else if state.previous || state.next {
                        playButton
                            .contextMenu { skipActions }
                            .accessibilityActions { skipActions }
                    } else {
                        playButton
                    }
                    closeButton
                }
            } else {
                let layout = window.stacked ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
                layout {
                    trackButton
                    if waveformInline && !window.besideFooter {
                        HolographicWaveform(playing: state.playing).frame(width: 96, height: 36)
                    }
                    HStack(spacing: 0) {
                        control("backward.fill", "Previous track", .previous).disabled(!state.previous)
                        playButton
                        control("forward.fill", "Next track", .next).disabled(!state.next)
                        #if os(iOS)
                        if window.dock.width >= 660 {
                            MusicVolume().frame(width: 112, height: 32).padding(.horizontal, 8)
                        }
                        #endif
                        closeButton
                    }
                }
            }
            if showsProgress {
                HStack(spacing: 8) {
                    if window.showsTimes { Text(NowPlayingFormat.time(min(safePosition, state.duration))) }
                    if state.seekable {
                        Slider(value: Binding(get: { min(safePosition, state.duration) },
                                              set: { drag = $0; dragToken = state.token }),
                               in: 0...state.duration) { editing in
                            if !editing, let drag, let dragToken, dragToken == state.token {
                                command(.seek, drag, dragToken)
                                self.drag = nil
                                self.dragToken = nil
                            }
                        }
                        .id(state.token)
                        .accessibilityLabel("Playback position")
                        .accessibilityValue(
                            "\(NowPlayingFormat.time(min(safePosition, state.duration))) of \(NowPlayingFormat.time(state.duration))"
                        )
                    } else {
                        ProgressView(value: min(safePosition / state.duration, 1))
                    }
                    if window.showsTimes { Text(NowPlayingFormat.time(state.duration)) }
                }.font(.caption2.monospacedDigit()).tint(providerAccent)
            }
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .foregroundStyle(ObsidianGlass.primaryText)
        .padding(.horizontal, window.compact ? 0 : 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(MusicDockSurface(accent: providerAccent))
        .onAppear { transportFocused = true }
        .onChange(of: state.token) { _, _ in drag = nil; dragToken = nil }
        .onChange(of: showsProgress && state.seekable) { _, visible in
            if !visible { drag = nil; dragToken = nil }
        }
    }

    @ViewBuilder private var skipActions: some View {
        if state.previous {
            Button("Previous track") { command(.previous, 0, state.token) }
        }
        if state.next {
            Button("Next track") { command(.next, 0, state.token) }
        }
    }

    /// Single-row docks show the ribbon waveform: inline when wide, otherwise behind the track text so all
    /// four controls keep their room. Compact and stacked docks keep the small badge on the artwork.
    private var showsWaveform: Bool { !window.compact && !window.stacked }
    private var waveformInline: Bool { showsWaveform && window.dock.width >= 400 }

    private var trackButton: some View {
        Button(action: expand) {
            HStack(spacing: 8) {
                AsyncImage(url: state.coverURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Image(systemName: "music.note").foregroundStyle(ObsidianGlass.cyan)
                }
                .frame(width: 38, height: 38)
                .background(ObsidianGlass.elevatedSurface)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white, providerAccent.opacity(0.55), .white.opacity(0.7)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: providerAccent.opacity(0.18), radius: 5, y: 2)
                .overlay(alignment: .bottomTrailing) {
                    if state.playing && !showsWaveform {
                        Image(systemName: "waveform").font(.caption2.bold())
                            .foregroundStyle(.white).padding(3)
                            .background(providerAccent, in: Circle())
                            .accessibilityHidden(true)
                    }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.title).font(.subheadline.bold())
                    Text(state.artist).font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
                }.lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: Layout.minTap, alignment: .leading)
            .background(alignment: .trailing) {
                if showsWaveform && !waveformInline {
                    HolographicWaveform(playing: state.playing)
                        .frame(height: 30).padding(.leading, 46).opacity(0.7)
                }
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Expand \(state.title), \(state.artist)")
    }

    private var playButton: some View {
        control(state.playing ? "pause.fill" : "play.fill", state.playing ? "Pause" : "Play", .toggle)
            .foregroundStyle(.white)
            .background(ObsidianGlass.cyan.gradient, in: Circle())
            .accessibilityValue(state.playing ? "Playing" : "Paused")
            .accessibilityHint(state.playing ? "Double-tap to pause" : "Double-tap to play")
            .accessibilityFocused($transportFocused)
    }

    private var closeButton: some View {
        Button(action: close) {
            Image(systemName: "xmark").frame(width: Layout.minTap, height: Layout.minTap)
        }.accessibilityLabel("Close music player")
    }

    private func control(_ symbol: String, _ label: String, _ action: WebModel.PlayerAction) -> some View {
        Button { command(action, 0, state.token) } label: {
            Image(systemName: symbol).frame(width: Layout.minTap, height: Layout.minTap)
        }.accessibilityLabel(Text(label))
    }
}

/// Back for YouTube's landscape watch page, which has no footer: centred in the free side area below the
/// header, clear of the Dynamic Island (which is vertically centred).
private struct LandscapeWatchBackButton: View {
    let sideWidth: CGFloat
    let top: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.backward")
                .font(.body.weight(.semibold))
                .crystalCircle()
                .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(ObsidianGlass.primaryText)
        .accessibilityLabel("Back")
        .padding(.leading, max(Space.s8, (sideWidth - Layout.minTap) / 2))
        .padding(.top, top)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .transition(.opacity)
    }
}

#if os(iOS)
private struct MusicVolume: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView { MPVolumeView(frame: .zero) }
    func updateUIView(_ view: MPVolumeView, context: Context) {}
}
#endif

private struct MusicDockSurface: ViewModifier {
    let accent: Color

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
        content
            .background {
                shape
                    .fill(.ultraThinMaterial)
                    .overlay {
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.62),
                                accent.opacity(0.10),
                                ObsidianGlass.highlight.opacity(0.72)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .clipShape(shape)
                    }
            }
            .overlay {
                shape
                    .strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.95), accent.opacity(0.34), .white.opacity(0.58)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                    .allowsHitTesting(false)
            }
            .clipShape(shape)
            .shadow(color: accent.opacity(0.12), radius: 10, y: 5)
    }
}

#if os(iOS) && canImport(AVKit)
/// Apple's route picker presents only OS-discovered destinations. Never choose
/// a receiver for the user or override a provider or vehicle restriction.
struct QuietFeedVideoRoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = true
        picker.tintColor = .white
        picker.activeTintColor = .systemCyan
        picker.accessibilityLabel = "Choose AirPlay display"
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
#endif

#Preview("Sapphire provider docks") {
    VStack(spacing: 40) {
        Spacer()
        UnifiedFooter(items: [
            .init(id: "home", title: "Home", symbol: "house", isActive: true) {},
            .init(id: "tv", title: "TV", symbol: "tv") {},
            .init(id: "movies", title: "Movies", symbol: "square.stack.3d.up") {},
            .init(id: "downloads", title: "Downloads", symbol: "arrow.down.to.line") {},
            .init(id: "account", title: "My Hulu", symbol: "person") {}
        ])
        UnifiedFooter(items: [
            .init(id: "home", title: "Home", symbol: "house") {},
            .init(id: "search", title: "Search", symbol: "magnifyingglass") {},
            .init(id: "create", title: "Create", symbol: "plus.square") {},
            .init(id: "reels", title: "Reels", symbol: "play.rectangle", isActive: true) {},
            .init(id: "profile", title: "Profile", symbol: "person.crop.circle") {}
        ])
    }
    .padding(.bottom, 20)
    .background(ObsidianGlassBackground())
}
