import AppIntents
import Foundation
import Observation

/// Hands "Open a platform" requests from Siri and Shortcuts to the running UI.
@MainActor
@Observable
final class IntentRouter {
    /// Set by an intent; RootView opens it and clears it.
    var pendingPlatformID: String?
    var pendingLauncherDestination: LauncherDestination?
    var pendingWatchLaterURL: URL?
    var pendingDeepLink: QuietFeedDeepLink?
    var pendingLibrarySearchQuery: String?
}

/// A platform, as Siri and Shortcuts see it. `id` is the platform's id from rules.json,
/// which is stable across launches and devices.
struct PlatformEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Platform"
    static let defaultQuery = PlatformEntityQuery()

    let id: String
    let name: String
    let symbol: String
    @Property(title: "Available") var isAvailable: Bool
    @Property(title: "Favorite") var isFavorite: Bool
    @Property(title: "Supports Search") var supportsSearch: Bool

    init(id: String, name: String, symbol: String, isAvailable: Bool = true,
         isFavorite: Bool = false, supportsSearch: Bool = false) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.isAvailable = isAvailable
        self.isFavorite = isFavorite
        self.supportsSearch = supportsSearch
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }
}

struct PlatformEntityQuery: EntityQuery {
    private func allPlatforms() async -> [PlatformEntity] {
        await MainActor.run {
            let snapshot = LauncherSnapshot.sharedSnapshot()
            let shared = Dictionary(uniqueKeysWithValues: (snapshot?.platforms ?? []).map { ($0.id, $0) })
            return BundledRuleProvider.loadNow().platforms.map {
                PlatformEntity(id: $0.id, name: $0.name, symbol: $0.symbol,
                               isAvailable: shared[$0.id] != nil,
                               isFavorite: shared[$0.id]?.isFavorite ?? false,
                               supportsSearch: PlatformSearchRoute.supports($0.id))
            }
        }
    }

    func entities(for identifiers: [String]) async throws -> [PlatformEntity] {
        let wanted = Set(identifiers)
        return await allPlatforms().filter { wanted.contains($0.id) }
    }

    func suggestedEntities() async throws -> [PlatformEntity] {
        await allPlatforms()
    }
}

struct MediaEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Saved Media"
    static let defaultQuery = MediaEntityQuery()

    let id: String
    @Property(title: "Title") var title: String
    @Property(title: "Platform") var platformName: String

    init(id: String, title: String, platformName: String) {
        self.id = id
        self.title = title
        self.platformName = platformName
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)", subtitle: "\(platformName)", image: .init(systemName: "play.rectangle"))
    }
}

struct MediaEntityQuery: EntityStringQuery {
    @MainActor private func entities() -> [MediaEntity] {
        guard let snapshot = LauncherSnapshot.sharedSnapshot(), !snapshot.privacy.hidePlaybackHistory else { return [] }
        return snapshot.continueWatching.prefix(20).map {
            MediaEntity(id: $0.canonicalKey, title: $0.title ?? "Saved media", platformName: $0.platformName)
        }
    }

    func entities(for identifiers: [String]) async throws -> [MediaEntity] {
        let wanted = Set(identifiers)
        return await entities().filter { wanted.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [MediaEntity] {
        await entities().filter { $0.title.localizedStandardContains(string) || $0.platformName.localizedStandardContains(string) }
    }

    func suggestedEntities() async throws -> [MediaEntity] { await Array(entities().prefix(8)) }
}

struct CollectionEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Collection"
    static let defaultQuery = CollectionEntityQuery()

    let id: UUID
    @Property(title: "Name") var name: String
    @Property(title: "Items") var itemCount: Int

    init(id: UUID, name: String, itemCount: Int) {
        self.id = id
        self.name = name
        self.itemCount = itemCount
    }

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", subtitle: "\(itemCount) items", image: .init(systemName: "rectangle.stack"))
    }
}

struct CollectionEntityQuery: EntityStringQuery {
    @MainActor private func entities() -> [CollectionEntity] {
        (LauncherSnapshot.sharedSnapshot()?.collections ?? []).prefix(20).map {
            CollectionEntity(id: $0.id, name: $0.name, itemCount: $0.itemCount)
        }
    }

    func entities(for identifiers: [UUID]) async throws -> [CollectionEntity] {
        let wanted = Set(identifiers)
        return await entities().filter { wanted.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [CollectionEntity] {
        await entities().filter { $0.name.localizedStandardContains(string) }
    }

    func suggestedEntities() async throws -> [CollectionEntity] { await entities() }
}

struct QuietModeEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Mode"
    static let defaultQuery = QuietModeEntityQuery()

    let id: UUID
    let name: String
    let symbol: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }
}

struct QuietModeEntityQuery: EntityStringQuery {
    @MainActor private func entities() -> [QuietModeEntity] {
        QuietModeStore.savedModes().map { QuietModeEntity(id: $0.id, name: $0.name, symbol: $0.symbol) }
    }

    func entities(for identifiers: [UUID]) async throws -> [QuietModeEntity] {
        let wanted = Set(identifiers)
        return await entities().filter { wanted.contains($0.id) }
    }

    func entities(matching string: String) async throws -> [QuietModeEntity] {
        await entities().filter { $0.name.localizedStandardContains(string) }
    }

    func suggestedEntities() async throws -> [QuietModeEntity] { await entities() }
}

enum FilterPresetIntentValue: String, AppEnum {
    case minimal
    case balanced
    case distractionFree

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Filter Preset"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .minimal: "Minimal",
        .balanced: "Balanced",
        .distractionFree: "Distraction Free"
    ]
}

enum QuietFeedIntentError: Error, CustomLocalizedStringResourceConvertible {
    case focusDisabled
    case focusBlocksPlatforms
    case unknownPlatform
    case missingMode
    case unsupportedLink
    case missingMedia
    case missingCollection
    case invalidSearch
    case shareUnavailable

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .focusDisabled: "Focus Mode is turned off in QuietFeed's Settings."
        case .focusBlocksPlatforms: "A focus session is active, so platforms can't be opened in QuietFeed right now."
        case .unknownPlatform: "QuietFeed doesn't know that platform."
        case .missingMode: "That mode is no longer in QuietFeed."
        case .unsupportedLink: "This link isn't from a supported QuietFeed platform."
        case .shareUnavailable: "QuietFeed could not save this link. Try again."
        case .missingMedia: "That saved media item is no longer available in QuietFeed."
        case .missingCollection: "That collection is no longer available in QuietFeed."
        case .invalidSearch: "Enter a search containing between 1 and 200 characters."
        }
    }
}

struct StartFocusSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "Start Focus Session"
    static let description = IntentDescription("Starts a QuietFeed focus session. Platforms can be blocked inside QuietFeed until it ends.")
    static var supportedModes: IntentModes { .background }

    @Parameter(title: "Minutes", default: 25, inclusiveRange: (1, 240))
    var minutes: Int

    @Dependency private var focus: FocusSessionStore

    static var parameterSummary: some ParameterSummary {
        Summary("Start a \(\.$minutes) minute focus session")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let enabled = await focus.isEnabled
        guard enabled else { throw QuietFeedIntentError.focusDisabled }
        await focus.start(minutes: minutes)
        return .result(dialog: "Focus session started for \(minutes) minutes.")
    }
}

struct EndFocusSessionIntent: AppIntent {
    static let title: LocalizedStringResource = "End Focus Session"
    static let description = IntentDescription("Ends the current QuietFeed focus session.")
    static var supportedModes: IntentModes { .background }

    @Dependency private var focus: FocusSessionStore

    func perform() async throws -> some IntentResult & ProvidesDialog {
        await focus.stop()
        return .result(dialog: "Focus session ended.")
    }
}

struct TurnOnModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Turn On Mode"
    static let description = IntentDescription("Turns on one of your QuietFeed modes. It stays on until the next scheduled change, or until you turn it off.")
    static var supportedModes: IntentModes { .background }

    @Parameter(title: "Mode") var mode: QuietModeEntity
    @Dependency private var modes: QuietModeStore

    static var parameterSummary: some ParameterSummary { Summary("Turn on \(\.$mode)") }

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard modes.turnOn(mode.id) else { throw QuietFeedIntentError.missingMode }
        return .result(dialog: "\(mode.name) is on.")
    }
}

struct TurnOffModeIntent: AppIntent {
    static let title: LocalizedStringResource = "Turn Off Mode"
    static let description = IntentDescription("Turns off the QuietFeed mode that is on.")
    static var supportedModes: IntentModes { .background }

    @Dependency private var modes: QuietModeStore

    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        modes.turnOff()
        return .result(dialog: "No mode is on.")
    }
}

struct OpenPlatformIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Platform"
    static let description = IntentDescription("Opens a platform in QuietFeed with your filters on.")
    // The platform appears on screen, so the app must be in front before perform() runs.
    static var supportedModes: IntentModes { .foreground }

    @Parameter(title: "Platform")
    var platform: PlatformEntity

    @Dependency private var focus: FocusSessionStore
    @Dependency private var router: IntentRouter

    static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$platform)")
    }

    @MainActor func perform() async throws -> some IntentResult {
        let blocked = await MainActor.run { focus.isActive && focus.blocksPlatforms }
        guard !blocked else { throw QuietFeedIntentError.focusBlocksPlatforms }
        let id = platform.id
        await MainActor.run { router.pendingPlatformID = id }
        return .result()
    }
}

struct SaveToQuietFeedIntent: AppIntent {
    static let title: LocalizedStringResource = "Save to QuietFeed"
    static let description = IntentDescription("Adds a supported entertainment link to Watch Later without starting playback.")
    static var supportedModes: IntentModes { .foreground }

    @Parameter(title: "Link")
    var url: URL

    @Dependency private var router: IntentRouter

    static var parameterSummary: some ParameterSummary { Summary("Save \(\.$url) to Watch Later") }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let validated = await MainActor.run {
            WatchLaterLinkValidator.validate(url, platforms: BundledRuleProvider.loadNow().platforms)
        }
        guard let validated else { throw QuietFeedIntentError.unsupportedLink }
        let queued = await MainActor.run {
            guard WatchLaterInbox.enqueue(validated.url) != .failed else { return false }
            router.pendingWatchLaterURL = validated.url
            return true
        }
        guard queued else { throw QuietFeedIntentError.shareUnavailable }
        return .result(dialog: "Queued for Watch Later in QuietFeed.")
    }
}

private enum IntentValidation {
    nonisolated static func search(_ value: String) throws -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 200 else { throw QuietFeedIntentError.invalidSearch }
        return trimmed
    }
}

struct OpenFavoritePlatformIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Favorite Platform"
    static let description = IntentDescription("Opens your first available favorite platform in QuietFeed.")
    static var supportedModes: IntentModes { .foreground }
    @Dependency private var router: IntentRouter

    @MainActor func perform() async throws -> some IntentResult {
        guard let id = LauncherSnapshot.sharedSnapshot()?.platforms.first(where: \.isFavorite)?.id else {
            throw QuietFeedIntentError.unknownPlatform
        }
        await MainActor.run { router.pendingPlatformID = id }
        return .result()
    }
}

struct OpenRecentlyUsedPlatformIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Recently Used Platform"
    static let description = IntentDescription("Opens the most recently used non-private platform in QuietFeed.")
    static var supportedModes: IntentModes { .foreground }
    @Dependency private var router: IntentRouter

    @MainActor func perform() async throws -> some IntentResult {
        guard let id = LauncherSnapshot.sharedSnapshot()?.platforms
            .filter({ $0.lastOpenedAt != nil })
            .max(by: { ($0.lastOpenedAt ?? .distantPast) < ($1.lastOpenedAt ?? .distantPast) })?.id else {
            throw QuietFeedIntentError.unknownPlatform
        }
        await MainActor.run { router.pendingPlatformID = id }
        return .result()
    }
}

struct ResumeMediaIntent: AppIntent {
    static let title: LocalizedStringResource = "Resume Media"
    static let description = IntentDescription("Opens a saved media item and resumes it where the provider supports seeking.")
    static var supportedModes: IntentModes { .foreground }
    @Parameter(title: "Media") var media: MediaEntity
    @Dependency private var router: IntentRouter

    static var parameterSummary: some ParameterSummary { Summary("Resume \(\.$media)") }

    @MainActor func perform() async throws -> some IntentResult {
        guard LauncherSnapshot.sharedSnapshot()?.continueWatching.contains(where: { $0.canonicalKey == media.id }) == true else {
            throw QuietFeedIntentError.missingMedia
        }
        await MainActor.run { router.pendingDeepLink = .resumeMedia(media.id) }
        return .result()
    }
}

struct ResumeLastPlayedIntent: AppIntent {
    static let title: LocalizedStringResource = "Resume Last Played"
    static let description = IntentDescription("Resumes the latest supported media item in QuietFeed.")
    static var supportedModes: IntentModes { .foreground }
    @Dependency private var router: IntentRouter

    @MainActor func perform() async throws -> some IntentResult {
        guard let item = LauncherSnapshot.sharedSnapshot()?.continueWatching.max(by: { $0.lastPlayedAt < $1.lastPlayedAt }) else {
            throw QuietFeedIntentError.missingMedia
        }
        await MainActor.run { router.pendingDeepLink = .resumeMedia(item.canonicalKey) }
        return .result()
    }
}

struct OpenWatchLaterIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Watch Later"
    static var supportedModes: IntentModes { .foreground }
    @Dependency private var router: IntentRouter
    func perform() async throws -> some IntentResult {
        await MainActor.run { router.pendingDeepLink = .watchLater }
        return .result()
    }
}

struct OpenSavedLibraryIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Saved Library"
    static var supportedModes: IntentModes { .foreground }
    @Dependency private var router: IntentRouter
    func perform() async throws -> some IntentResult {
        await MainActor.run { router.pendingDeepLink = .library }
        return .result()
    }
}

struct OpenCollectionIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Collection"
    static var supportedModes: IntentModes { .foreground }
    @Parameter(title: "Collection") var collection: CollectionEntity
    @Dependency private var router: IntentRouter
    static var parameterSummary: some ParameterSummary { Summary("Open \(\.$collection)") }

    @MainActor func perform() async throws -> some IntentResult {
        guard LauncherSnapshot.sharedSnapshot()?.collections.contains(where: { $0.id == collection.id }) == true else {
            throw QuietFeedIntentError.missingCollection
        }
        await MainActor.run { router.pendingDeepLink = .collection(collection.id) }
        return .result()
    }
}

struct SearchPlatformIntent: AppIntent {
    static let title: LocalizedStringResource = "Search Platform"
    static let description = IntentDescription("Opens a supported provider search in QuietFeed. Available for YouTube, YouTube Music, Prime Video, and Reddit.")
    static var supportedModes: IntentModes { .foreground }
    @Parameter(title: "Platform") var platform: PlatformEntity
    @Parameter(title: "Search") var query: String
    @Dependency private var router: IntentRouter
    static var parameterSummary: some ParameterSummary { Summary("Search \(\.$platform) for \(\.$query)") }

    func perform() async throws -> some IntentResult {
        let value = try IntentValidation.search(query)
        guard platform.supportsSearch else { throw QuietFeedIntentError.unknownPlatform }
        await MainActor.run { router.pendingDeepLink = .platformSearch(platform.id, value) }
        return .result()
    }
}

struct SearchLocalLibraryIntent: AppIntent {
    static let title: LocalizedStringResource = "Search Local Library"
    static let description = IntentDescription("Searches locally saved QuietFeed titles and collections.")
    static var supportedModes: IntentModes { .foreground }
    @Parameter(title: "Search") var query: String
    @Dependency private var router: IntentRouter
    static var parameterSummary: some ParameterSummary { Summary("Search my QuietFeed library for \(\.$query)") }

    func perform() async throws -> some IntentResult {
        let value = try IntentValidation.search(query)
        await MainActor.run {
            router.pendingLibrarySearchQuery = value
            router.pendingDeepLink = .librarySearch(value)
        }
        return .result()
    }
}

struct ApplyFilterPresetIntent: AppIntent {
    static let title: LocalizedStringResource = "Apply Filter Preset"
    static let description = IntentDescription("Applies a supported QuietFeed content-filter preset to enabled platforms.")
    static var supportedModes: IntentModes { .foreground }
    @Parameter(title: "Preset") var preset: FilterPresetIntentValue
    @Dependency private var router: IntentRouter
    static var parameterSummary: some ParameterSummary { Summary("Apply \(\.$preset) filters") }

    func perform() async throws -> some IntentResult {
        await MainActor.run { router.pendingDeepLink = .filterPreset(preset.rawValue) }
        return .result()
    }
}

struct EnableSupportedContentFiltersIntent: AppIntent {
    static let title: LocalizedStringResource = "Enable Supported Content Filters"
    static var supportedModes: IntentModes { .foreground }
    @Dependency private var router: IntentRouter
    func perform() async throws -> some IntentResult {
        await MainActor.run { router.pendingDeepLink = .filterPreset(FilterPresetIntentValue.distractionFree.rawValue) }
        return .result()
    }
}

struct DisableSupportedContentFiltersIntent: AppIntent {
    static let title: LocalizedStringResource = "Disable Supported Content Filters"
    static var supportedModes: IntentModes { .foreground }
    @Dependency private var router: IntentRouter
    func perform() async throws -> some IntentResult {
        await MainActor.run { router.pendingDeepLink = .filterPreset("disabled") }
        return .result()
    }
}

struct ViewUsageStatisticsIntent: AppIntent {
    static let title: LocalizedStringResource = "View Usage Statistics"
    static var supportedModes: IntentModes { .foreground }
    @Dependency private var router: IntentRouter
    func perform() async throws -> some IntentResult {
        await MainActor.run { router.pendingDeepLink = .statistics }
        return .result()
    }
}

struct OpenPlatformSessionsIntent: AppIntent {
    static let title: LocalizedStringResource = "Open Platform Sessions"
    static var supportedModes: IntentModes { .foreground }
    @Dependency private var router: IntentRouter
    func perform() async throws -> some IntentResult {
        await MainActor.run { router.pendingDeepLink = .platformSessions }
        return .result()
    }
}

#if os(iOS) && canImport(CarPlay)
extension QuietFeedCarPlayVoiceCommand: AppEnum {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "CarPlay Audio Action"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .resume: "Resume", .pause: "Pause", .next: "Next Track", .previous: "Previous Track"
    ]
}

/// Available as actions in Shortcuts. Keep the existing ten automatic app
/// shortcuts; the user can create and name their own Siri shortcut.
struct PlayImportedCarPlayAudioIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Play Imported CarPlay Audio"
    static let description = IntentDescription("Finds a unique imported track by title in a connected QuietFeed CarPlay audio session.")
    static var supportedModes: IntentModes { .background }
    @Parameter(title: "Track Title") var query: String

    static var parameterSummary: some ParameterSummary {
        Summary("Play imported CarPlay audio named \(\.$query)")
    }

    @MainActor func perform() async throws -> some IntentResult {
        try QuietFeedCarPlayServices.shared.playImportedAudio(named: query)
        return .result()
    }
}

struct ControlImportedCarPlayAudioIntent: AudioPlaybackIntent {
    static let title: LocalizedStringResource = "Control Imported CarPlay Audio"
    static let description = IntentDescription("Resumes, pauses or changes the imported track owned by the current QuietFeed CarPlay session.")
    static var supportedModes: IntentModes { .background }
    @Parameter(title: "Action") var command: QuietFeedCarPlayVoiceCommand

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$command) imported CarPlay audio")
    }

    @MainActor func perform() async throws -> some IntentResult {
        try QuietFeedCarPlayServices.shared.controlImportedAudio(command)
        return .result()
    }
}
#endif

struct QuietFeedShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: StartFocusSessionIntent(),
            phrases: [
                "Start a focus session in \(.applicationName)",
                "Start focusing with \(.applicationName)"
            ],
            shortTitle: "Start Focus",
            systemImageName: "leaf.fill"
        )
        AppShortcut(
            intent: SaveToQuietFeedIntent(),
            phrases: ["Save a link to \(.applicationName)"],
            shortTitle: "Save to QuietFeed",
            systemImageName: "bookmark"
        )
        AppShortcut(
            intent: EndFocusSessionIntent(),
            phrases: ["End my focus session in \(.applicationName)"],
            shortTitle: "End Focus",
            systemImageName: "stop.circle"
        )
        AppShortcut(
            intent: OpenPlatformIntent(),
            phrases: [
                "Open \(\.$platform) in \(.applicationName)",
                "Open a platform in \(.applicationName)"
            ],
            shortTitle: "Open Platform",
            systemImageName: "play.rectangle"
        )
        AppShortcut(intent: OpenFavoritePlatformIntent(),
                    phrases: ["Open my favorite platform in \(.applicationName)"],
                    shortTitle: "Open Favorite", systemImageName: "star.fill")
        AppShortcut(intent: ResumeLastPlayedIntent(),
                    phrases: ["Resume my last video in \(.applicationName)"],
                    shortTitle: "Resume Last Media", systemImageName: "play.fill")
        AppShortcut(intent: OpenWatchLaterIntent(),
                    phrases: ["Open my Watch Later in \(.applicationName)"],
                    shortTitle: "Watch Later", systemImageName: "bookmark.fill")
        AppShortcut(intent: OpenSavedLibraryIntent(),
                    phrases: ["Show my \(.applicationName) library"],
                    shortTitle: "Saved Library", systemImageName: "rectangle.stack.fill")
        AppShortcut(intent: SearchPlatformIntent(),
                    phrases: ["Search a platform using \(.applicationName)"],
                    shortTitle: "Search Platform", systemImageName: "magnifyingglass")
        AppShortcut(intent: ApplyFilterPresetIntent(),
                    phrases: ["Enable \(\.$preset) filters in \(.applicationName)"],
                    shortTitle: "Apply Filters", systemImageName: "line.3.horizontal.decrease.circle")
    }
}

#if os(iOS)
/// Lets "Start Focus Session" begin the Focus Live Activity when Siri or Shortcuts runs it
/// with QuietFeed in the background.
extension StartFocusSessionIntent: LiveActivityIntent {}
#endif
