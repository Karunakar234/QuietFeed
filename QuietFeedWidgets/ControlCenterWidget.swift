import AppIntents
import SwiftUI
import WidgetKit

enum QuietFeedControlDestination: String, AppEnum {
    case app
    case youtube
    case youtubeMusic
    case lastMedia
    case watchLater
    case library

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "QuietFeed Destination"
    static let caseDisplayRepresentations: [Self: DisplayRepresentation] = [
        .app: "QuietFeed",
        .youtube: "YouTube",
        .youtubeMusic: "YouTube Music",
        .lastMedia: "Resume Last Media",
        .watchLater: "Watch Later",
        .library: "Saved Library"
    ]

    var route: URL? {
        switch self {
        case .app: LauncherShared.homeURL
        case .youtube: URL(string: "quietfeed://platform/youtube")
        case .youtubeMusic: URL(string: "quietfeed://platform/youtube_music")
        case .lastMedia:
            LauncherShared.snapshot().continueWatching.first.flatMap(LauncherShared.resumeURL)
        case .watchLater: LauncherShared.watchLaterURL
        case .library: LauncherShared.libraryURL
        }
    }
}

struct OpenQuietFeedControlIntent: AppIntent {
    static let title: LocalizedStringResource = "Open QuietFeed Control"
    static let isDiscoverable = false
    static var supportedModes: IntentModes { .foreground }

    @Parameter(title: "Destination") var destination: QuietFeedControlDestination

    init() { destination = .app }
    init(destination: QuietFeedControlDestination) { self.destination = destination }

    func perform() async throws -> some IntentResult {
        if let route = destination.route {
            UserDefaults(suiteName: FocusShared.appGroup)?.set(route.absoluteString,
                                                               forKey: "nativeIntegrationPendingRoute")
        }
        return .result()
    }
}

struct QuietFeedControlCenterWidget: ControlWidget {
    static let kind = "QuietFeedControlCenter"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenQuietFeedControlIntent(destination: .app)) {
                Label("Open QuietFeed", systemImage: "play.rectangle.fill")
            }
        }
        .displayName("Open QuietFeed")
        .description("Open QuietFeed from Control Center.")
    }
}

