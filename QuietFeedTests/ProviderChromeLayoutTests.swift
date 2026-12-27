import CoreGraphics
import Testing
@testable import QuietFeed

/// Header geometry and backdrop ownership (layout regression audit, 2026-12-27).
@Suite struct ProviderChromeLayoutTests {
    /// The status bar is counted once: the larger of the measured and window insets, never their sum.
    @Test func headerTopInsetCountsTheStatusBarOnce() {
        // Dynamic Island portrait: both report 59.
        #expect(ProviderChromeLayout.headerTopInset(measuredSafeAreaTop: 59, windowSafeAreaTop: 59) == 59)
        // Under an ignoresSafeArea container the measured value reads 0; the window supplies it.
        #expect(ProviderChromeLayout.headerTopInset(measuredSafeAreaTop: 0, windowSafeAreaTop: 59) == 59)
        // Notch phone, no window yet.
        #expect(ProviderChromeLayout.headerTopInset(measuredSafeAreaTop: 47, windowSafeAreaTop: nil) == 47)
        // Landscape iPhone has no top inset: the header starts at the screen edge.
        #expect(ProviderChromeLayout.headerTopInset(measuredSafeAreaTop: 0, windowSafeAreaTop: 0) == 0)
        // Negative values from a transient layout pass never pull the header off-screen.
        #expect(ProviderChromeLayout.headerTopInset(measuredSafeAreaTop: -4, windowSafeAreaTop: nil) == 0)
    }

    @Test func pinnedHeightIsStatusBarPlusMeasuredToolbar() {
        let toolbar = ProviderChromeLayout.standardToolbarHeight + ProviderChromeLayout.toolbarTopPadding
        #expect(ProviderChromeLayout.pinnedHeight(topInset: 59, measuredToolbarHeight: toolbar) == 107)
        #expect(ProviderChromeLayout.pinnedHeight(topInset: 0, measuredToolbarHeight: toolbar) == 48)
        #expect(ProviderChromeLayout.pinnedHeight(topInset: 59, measuredToolbarHeight: -1) == 59)
    }

    @Test func toolbarHeightsMatchTheSharedDesign() {
        #expect(ProviderChromeLayout.toolbarHeight(platformID: "youtube", isShort: false) == 52)
        #expect(ProviderChromeLayout.toolbarHeight(platformID: "youtube_music", isShort: false) == 52)
        // Landscape iPhone: YouTube shortens to the standard row.
        #expect(ProviderChromeLayout.toolbarHeight(platformID: "youtube", isShort: true) == 44)
        let others = BundledRuleProvider.loadNow().platforms.map(\.id)
            .filter { !PlatformTabs.usesClassicYouTubeChrome($0) } + ["a_future_provider"]
        for id in others {
            #expect(ProviderChromeLayout.toolbarHeight(platformID: id, isShort: false) == 44, "\(id)")
            #expect(ProviderChromeLayout.toolbarHeight(platformID: id, isShort: true) == 44, "\(id)")
        }
        // Every control row is at least a full touch target tall.
        #expect(ProviderChromeLayout.standardToolbarHeight >= UnifiedFooterMetrics.minimumTouchTarget)
    }

    /// One owner for the region above the header: the backdrop or the scrim, never both.
    @Test func statusBarRegionHasASingleOwner() {
        for integrated in [true, false] {
            for searching in [true, false] {
                for light in [true, false] {
                    let backdrop = ProviderChromeLayout.headerBackdrop(integrated: integrated, searching: searching)
                    let scrim = ProviderChromeLayout.showsStatusBarScrim(chromeVisible: true, integrated: integrated,
                                                                         searching: searching, pageTopIsLight: light)
                    #expect(!(backdrop != nil && scrim), "integrated \(integrated) searching \(searching)")
                }
            }
        }
        #expect(ProviderChromeLayout.headerBackdrop(integrated: true, searching: false) == .integratedFade)
        #expect(ProviderChromeLayout.headerBackdrop(integrated: true, searching: true) == .integratedFade)
        #expect(ProviderChromeLayout.headerBackdrop(integrated: false, searching: true) == .plain)
        #expect(ProviderChromeLayout.headerBackdrop(integrated: false, searching: false) == nil)
        // A floating header over a dark page keeps the scrim; over a light page or in fullscreen it does not.
        #expect(ProviderChromeLayout.showsStatusBarScrim(chromeVisible: true, integrated: false, searching: false,
                                                         pageTopIsLight: false))
        #expect(!ProviderChromeLayout.showsStatusBarScrim(chromeVisible: true, integrated: false, searching: false,
                                                          pageTopIsLight: true))
        #expect(!ProviderChromeLayout.showsStatusBarScrim(chromeVisible: false, integrated: false, searching: false,
                                                          pageTopIsLight: false))
    }

    /// Every registered provider style uses the integrated treatment, so every provider gets the backdrop.
    @Test func everyProviderHeaderOwnsItsBackdrop() {
        // The real registry (every provider in rules.json), plus an unknown ID standing in for future ones.
        let ids = BundledRuleProvider.loadNow().platforms.map(\.id) + ["a_future_provider"]
        #expect(ids.count > 20, "registry loaded")
        for id in ids {
            let style = PlatformHeaderStyle.forPlatform(id)
            #expect(ProviderChromeLayout.headerBackdrop(integrated: style.treatment == .integrated,
                                                        searching: false) == .integratedFade, "\(id)")
        }
    }

    /// The header and footer share margins, so their outer edges line up on every width.
    @Test func headerAndFooterShareHorizontalMargins() {
        #expect(ProviderChromeLayout.horizontalMargin == UnifiedFooterMetrics.horizontalMargin)
        #expect(ProviderChromeLayout.maximumWidth >= UnifiedFooterMetrics.maximumWidth)
    }
}
