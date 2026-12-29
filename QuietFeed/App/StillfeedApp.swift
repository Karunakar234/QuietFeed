import AppIntents
import AVFAudio
import SwiftData
import SwiftUI

@main
struct StillfeedApp: App {
    #if canImport(UIKit)
    @UIApplicationDelegateAdaptor(QuietFeedAppDelegate.self) private var appDelegate
    #endif
    private let modelContainer: ModelContainer
    @State private var ruleStore = RuleStore(provider: BundledRuleProvider(), preloaded: BundledRuleProvider.loadNow())
    @State private var insights = WeeklyInsightsStore()
    @State private var focus: FocusSessionStore
    @State private var usage = UsageStore()
    @State private var timePromises = TimePromiseStore()
    @State private var feedEnd = FeedEndSettings()
    @State private var modes: QuietModeStore
    @State private var offlineAudio: OfflineAudioLibrary
    @State private var connectivity = ConnectivityMonitor()
    @State private var approvedChannels = ApprovedChannelsStore(ownerCheck: DeviceOwnerGate.check)
    @State private var appLock: AppLock
    @State private var intentRouter: IntentRouter

    init() {
        let isObsidianDemo = ProcessInfo.processInfo.arguments.contains("--obsidian-demo")
        do {
            modelContainer = try ModelContainer(
                for: PlatformSetting.self, Account.self, WatchLaterItem.self,
                SavedCollection.self, SavedCollectionMembership.self, PlaybackHistoryItem.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: isObsidianDemo)
            )
        } catch {
            fatalError("Unable to open QuietFeed data: \(error.localizedDescription)")
        }
        if isObsidianDemo {
            Self.seedObsidianDemoData(in: modelContainer.mainContext)
        }
        #if canImport(AVFAudio) && !os(macOS)
        // The playback category lets active web media continue when the app is backgrounded.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        #endif
        // Siri and Shortcuts can launch the app without any view appearing, so the stores
        // their intents use are registered here, on every launch, and shared with the UI.
        let focus = FocusSessionStore()
        let router = IntentRouter()
        let modes = QuietModeStore()
        let offlineAudio = OfflineAudioLibrary()
        let appLock = AppLock()
        _offlineAudio = State(initialValue: offlineAudio)
        _appLock = State(initialValue: appLock)
        #if os(iOS) && canImport(CarPlay)
        QuietFeedCarPlayServices.shared.configure(audio: offlineAudio, appLock: appLock, focus: focus)
        #endif
        _focus = State(initialValue: focus)
        _intentRouter = State(initialValue: router)
        _modes = State(initialValue: modes)
        AppDependencyManager.shared.add(dependency: focus)
        AppDependencyManager.shared.add(dependency: router)
        AppDependencyManager.shared.add(dependency: modes)
    }

    var body: some Scene {
        #if os(macOS)
        WindowGroup("QuietFeed") {
            appRoot
                .frame(minWidth: 760, minHeight: 560)
        }
        // The app supplies its own compact 14pt header and window controls on Mac.
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1100, height: 760)
        .modelContainer(modelContainer)
        #else
        WindowGroup {
            appRoot
        }
        .modelContainer(modelContainer)
        #endif
    }

    private var appRoot: some View {
        RootView()
            .environment(ruleStore)
            .environment(insights)
            .environment(focus)
            .environment(usage)
            .environment(timePromises)
            .environment(feedEnd)
            .environment(modes)
            .environment(offlineAudio)
            .environment(connectivity)
            .environment(approvedChannels)
            .environment(appLock)
            .environment(intentRouter)
            .tint(Theme.color.accent)
            // RootView applies QuietFeed's single Obsidian Glass appearance.
    }

    /// Screenshot-only data lives in an in-memory store selected by `--obsidian-demo`.
    /// It never reads or mutates a person's library, accounts, cookies, or preferences.
    private static func seedObsidianDemoData(in context: ModelContext) {
        let favorites = ["youtube", "youtube_music", "spotify", "instagram", "reddit"]
        let favoriteOrder = Dictionary(uniqueKeysWithValues: favorites.enumerated().map { ($1, $0) })
        for (index, platform) in BundledRuleProvider.loadNow().platforms.enumerated() {
            let order = favoriteOrder[platform.id] ?? favorites.count + index
            let setting = PlatformSetting(platformID: platform.id, isEnabled: index < 9, sortOrder: order)
            setting.isFavorite = favorites.contains(platform.id)
            if favorites.contains(platform.id) { setting.lastOpenedAt = .now.addingTimeInterval(Double(-index * 300)) }
            context.insert(setting)
        }

        let firstURL = URL(string: "https://m.youtube.com/watch?v=dQw4w9WgXcQ")!
        let first = PlaybackHistoryItem(
            canonicalKey: "youtube:video:dQw4w9WgXcQ", platformID: "youtube", url: firstURL,
            title: "A calm evening playlist", position: 82, wasPlaying: false, accountID: nil,
            updatedAt: .now.addingTimeInterval(-600)
        )
        first.apply(MediaMetadata(
            canonicalKey: first.canonicalKey, title: first.title,
            thumbnailURL: URL(string: "https://i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg"),
            creatorName: "QuietFeed Demo", creatorArtworkURL: nil, duration: 213,
            mediaType: .video, status: .available
        ))
        context.insert(first)

        let secondURL = URL(string: "https://m.youtube.com/watch?v=jNQXAC9IVRw")!
        let second = PlaybackHistoryItem(
            canonicalKey: "youtube:video:jNQXAC9IVRw", platformID: "youtube", url: secondURL,
            title: "A short video to continue", position: 9, wasPlaying: false, accountID: nil,
            updatedAt: .now.addingTimeInterval(-1_800)
        )
        second.apply(MediaMetadata(
            canonicalKey: second.canonicalKey, title: second.title,
            thumbnailURL: URL(string: "https://i.ytimg.com/vi/jNQXAC9IVRw/mqdefault.jpg"),
            creatorName: "QuietFeed Demo", creatorArtworkURL: nil, duration: 19,
            mediaType: .video, status: .available
        ))
        context.insert(second)
        context.insert(WatchLaterItem(
            canonicalKey: first.canonicalKey, platformID: "youtube", url: firstURL,
            title: "A calm evening playlist"
        ))
        context.saveLoggingFailure()
    }
}
