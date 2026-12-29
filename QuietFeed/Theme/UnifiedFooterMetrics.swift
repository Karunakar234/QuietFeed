import SwiftUI

/// The single source of truth for footer geometry on every QuietFeed surface.
enum UnifiedFooterMetrics {
    static let labeledHeight: CGFloat = 64
    static let compactHeight: CGFloat = 54
    static let maximumWidth: CGFloat = 640
    static let horizontalMargin: CGFloat = 12
    static let homeIndicatorBottomDistance: CGFloat = 14
    static let edgeBottomDistance: CGFloat = 4
    static let labeledCornerRadius: CGFloat = 32
    static let compactCornerRadius: CGFloat = 27
    static let internalPadding: CGFloat = 5
    static let iconSize: CGFloat = 19
    static let iconLabelSpacing: CGFloat = 2
    static let tabSpacing: CGFloat = 1
    static let minimumTouchTarget: CGFloat = 44
    static let miniPlayerGap: CGFloat = 8
    static let profileImageSize: CGFloat = 24
    static let badgeMinimumSize: CGFloat = 18
    static let badgeHorizontalPadding: CGFloat = 5
    static let badgeOffset = CGSize(width: 12, height: -7)
    /// Extra scroll breathing room beyond the physical footer frame.
    static let scrollContentClearance: CGFloat = labeledHeight + homeIndicatorBottomDistance + 10

    static func height(showsLabels: Bool) -> CGFloat {
        showsLabels ? labeledHeight : compactHeight
    }

    /// Shared label policy for the rendered footer and every layout that reserves its height.
    /// Keeping this in one place prevents Split View/landscape from measuring a different
    /// footer mode than the visible navigation bar.
    static func showsLabels(dynamicTypeIsAccessibilitySize: Bool, compactHeight: Bool) -> Bool {
        !dynamicTypeIsAccessibilitySize && !compactHeight
    }

    static func itemHeight(showsLabels: Bool) -> CGFloat {
        height(showsLabels: showsLabels) - internalPadding * 2
    }

    static func cornerRadius(showsLabels: Bool) -> CGFloat {
        showsLabels ? labeledCornerRadius : compactCornerRadius
    }

    static func width(availableWidth: CGFloat) -> CGFloat {
        min(maximumWidth, max(0, availableWidth - horizontalMargin * 2))
    }

    static func bottomDistance(safeAreaBottom: CGFloat) -> CGFloat {
        safeAreaBottom > 0 ? homeIndicatorBottomDistance : edgeBottomDistance
    }

    /// Converts a physical-screen distance into padding when the host is already inside the safe area.
    static func safeAreaPadding(safeAreaBottom: CGFloat) -> CGFloat {
        bottomDistance(safeAreaBottom: safeAreaBottom) - safeAreaBottom
    }

    static func contentClearance(showsLabels: Bool, safeAreaBottom: CGFloat, hasMiniPlayer: Bool) -> CGFloat {
        height(showsLabels: showsLabels)
            + bottomDistance(safeAreaBottom: safeAreaBottom)
            + (hasMiniPlayer ? miniPlayerGap : 0)
    }

    static func badgeOffset(rightToLeft: Bool) -> CGSize {
        CGSize(width: rightToLeft ? -abs(badgeOffset.width) : abs(badgeOffset.width),
               height: badgeOffset.height)
    }
}
