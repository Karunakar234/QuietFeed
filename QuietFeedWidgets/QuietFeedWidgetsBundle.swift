import SwiftUI
import WidgetKit

@main
struct QuietFeedWidgetsBundle: WidgetBundle {
    var body: some Widget {
        InteractiveFavoriteAppsWidget()
        QuickAppsWidget()
        OpenQuietFeedWidget()
        LibraryWidget()
        InteractiveExtendedLauncherWidget()
        ContinueWatchingWidget()
        SavedLibraryWidget()
        QuietFeedLockScreenWidget()
        QuietFeedControlCenterWidget()
    }
}
