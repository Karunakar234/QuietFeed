import CoreGraphics
import Testing
@testable import QuietFeed

@Suite struct UnifiedFooterMetricsTests {
    @Test func exactHeightsAndRadii() {
        #expect(UnifiedFooterMetrics.height(showsLabels: true) == 64)
        #expect(UnifiedFooterMetrics.height(showsLabels: false) == 54)
        #expect(UnifiedFooterMetrics.itemHeight(showsLabels: true) == 54)
        #expect(UnifiedFooterMetrics.itemHeight(showsLabels: false) == 44)
        #expect(UnifiedFooterMetrics.cornerRadius(showsLabels: true) == 32)
        #expect(UnifiedFooterMetrics.cornerRadius(showsLabels: false) == 27)
    }

    @Test func labelPolicyIsSharedByFooterAndLayoutReservations() {
        #expect(UnifiedFooterMetrics.showsLabels(dynamicTypeIsAccessibilitySize: false, compactHeight: false))
        #expect(!UnifiedFooterMetrics.showsLabels(dynamicTypeIsAccessibilitySize: false, compactHeight: true))
        #expect(!UnifiedFooterMetrics.showsLabels(dynamicTypeIsAccessibilitySize: true, compactHeight: false))
        #expect(!UnifiedFooterMetrics.showsLabels(dynamicTypeIsAccessibilitySize: true, compactHeight: true))
    }

    @Test func widthUsesSharedMarginsAndMaximumAcrossDeviceClasses() {
        #expect(UnifiedFooterMetrics.width(availableWidth: 320) == 296)
        #expect(UnifiedFooterMetrics.width(availableWidth: 393) == 369)
        #expect(UnifiedFooterMetrics.width(availableWidth: 1_024) == 640)
    }

    @Test func bottomPositionDistinguishesHomeIndicatorDevices() {
        #expect(UnifiedFooterMetrics.bottomDistance(safeAreaBottom: 34) == 14)
        #expect(UnifiedFooterMetrics.bottomDistance(safeAreaBottom: 0) == 4)
        #expect(UnifiedFooterMetrics.safeAreaPadding(safeAreaBottom: 34) == -20)
        #expect(UnifiedFooterMetrics.safeAreaPadding(safeAreaBottom: 0) == 4)
    }

    @Test func itemCountDoesNotChangeOuterGeometry() {
        for count in 3...6 {
            #expect(UnifiedFooterMetrics.width(availableWidth: 393) == 369, "\(count) items")
            #expect(UnifiedFooterMetrics.height(showsLabels: true) == 64, "\(count) items")
        }
    }

    @Test func miniPlayerClearanceKeepsTheRequiredGap() {
        #expect(UnifiedFooterMetrics.contentClearance(
            showsLabels: true,
            safeAreaBottom: 34,
            hasMiniPlayer: true
        ) == 86)
        #expect(UnifiedFooterMetrics.contentClearance(
            showsLabels: false,
            safeAreaBottom: 0,
            hasMiniPlayer: true
        ) == 66)
    }

    @Test func profileAndBadgeGeometryStayAligned() {
        #expect(UnifiedFooterMetrics.profileImageSize == 24)
        #expect(UnifiedFooterMetrics.badgeMinimumSize == 18)
        #expect(UnifiedFooterMetrics.badgeOffset.width == 12)
        #expect(UnifiedFooterMetrics.badgeOffset.height == -7)
    }

    @Test func badgeOffsetMirrorsForRtlWithoutChangingVerticalPlacement() {
        #expect(UnifiedFooterMetrics.badgeOffset(rightToLeft: false).width == 12)
        #expect(UnifiedFooterMetrics.badgeOffset(rightToLeft: true).width == -12)
        #expect(UnifiedFooterMetrics.badgeOffset(rightToLeft: true).height == -7)
    }
}
