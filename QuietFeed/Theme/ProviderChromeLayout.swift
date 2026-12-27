import SwiftUI

/// The single source of truth for the provider header's geometry and for who paints the region above it.
/// The footer's counterpart is `UnifiedFooterMetrics`. `PlatformScreen` and `WebTopBar` read these values
/// instead of repeating constants, so the header's top position, height and backdrop cannot drift apart.
///
/// Ownership rules (each region has exactly one owner):
/// - Status bar and Dynamic Island area: `IntegratedHeaderBackdrop` (integrated headers) or, for a floating
///   header over a dark page, the status-bar scrim. Never both.
/// - Header row: `WebTopBar`; its integrated surface paints nothing outside its own frame.
/// - Page top inset: `WKWebView` insets set from `pinnedHeight` once; the web view's SwiftUI frame is not
///   padded for the header as well.
enum ProviderChromeLayout {
    /// Toolbar row height: YouTube and YouTube Music keep their taller 52 pt capsule where height allows.
    static let classicToolbarHeight: CGFloat = 52
    static let standardToolbarHeight: CGFloat = 44
    /// Space between the status bar and the header row.
    static let toolbarTopPadding: CGFloat = 4
    static let horizontalMargin: CGFloat = 12
    static let compactHorizontalMargin: CGFloat = 72
    static let maximumWidth: CGFloat = 720
    static let shortMaximumWidth: CGFloat = 560

    /// The header row's height for a platform; `isShort` is iPhone landscape (compact height).
    static func toolbarHeight(platformID: String, isShort: Bool) -> CGFloat {
        PlatformTabs.usesClassicYouTubeChrome(platformID) && !isShort ? classicToolbarHeight : standardToolbarHeight
    }

    /// Distance from the screen's top edge to the header row. The window's inset covers the case where the
    /// measured safe area reads zero because the screen extends under the status bar. Taking the larger of
    /// the two (never their sum) is what keeps the status bar from being counted twice.
    static func headerTopInset(measuredSafeAreaTop: CGFloat, windowSafeAreaTop: CGFloat?) -> CGFloat {
        max(0, measuredSafeAreaTop, windowSafeAreaTop ?? 0)
    }

    /// Screen top to header bottom: the status bar plus the measured toolbar (which includes its top padding).
    static func pinnedHeight(topInset: CGFloat, measuredToolbarHeight: CGFloat) -> CGFloat {
        max(0, topInset) + max(0, measuredToolbarHeight)
    }

    /// What paints behind the header region.
    enum HeaderBackdrop: Equatable {
        /// Opaque base plus the Sapphire fade, sized to `pinnedHeight` (status bar + toolbar).
        case integratedFade
        /// Opaque base only (a floating header with the search panel open).
        case plain
    }

    /// Integrated headers always own their backdrop; a floating header only gets the plain base while
    /// the search panel is open, so the panel never sits over the web view's black under-page colour.
    static func headerBackdrop(integrated: Bool, searching: Bool) -> HeaderBackdrop? {
        if integrated { return .integratedFade }
        return searching ? .plain : nil
    }

    /// The white status-bar scrim behind dark status icons. It is skipped wherever the header backdrop
    /// already owns that region, so the two never stack.
    static func showsStatusBarScrim(chromeVisible: Bool, integrated: Bool, searching: Bool,
                                    pageTopIsLight: Bool) -> Bool {
        chromeVisible && headerBackdrop(integrated: integrated, searching: searching) == nil && !pageTopIsLight
    }
}
