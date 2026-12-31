import CoreGraphics
import Foundation
import Testing
@testable import QuietFeed

@Suite struct MediaPlaybackEngineTests {

    @Test func primeIsolationFlagsAreExplicitAndProviderScoped() {
        let flags = ["-QFPrimeUnfiltered", "-QFPrimeNoNetworkRules", "-QFPrimeNoPlaybackBridge"]
        for flag in flags {
            #expect(!WebModel.primeIsolationEnabled(platformID: "amazon_prime", arguments: [], flag: flag))
            #expect(!WebModel.primeIsolationEnabled(platformID: "amazon_prime", arguments: [flag + "-other"], flag: flag))
            for provider in ["youtube", "youtube_music", "netflix", "spotify"] {
                #expect(!WebModel.primeIsolationEnabled(platformID: provider, arguments: flags, flag: flag))
            }
            #if DEBUG
            #expect(WebModel.primeIsolationEnabled(platformID: "amazon_prime", arguments: [flag], flag: flag))
            #else
            #expect(!WebModel.primeIsolationEnabled(platformID: "amazon_prime", arguments: [flag], flag: flag))
            #endif
        }
    }

    @Test func stalePlaybackEventsCannotReplaceTheActiveSession() {
        var machine = PlaybackStateMachine()
        let first = machine.begin(platformID: "youtube", mediaKey: "first")
        let second = machine.begin(platformID: "youtube", mediaKey: "second")

        let rejected = machine.transition(to: .playing, generation: first, position: 90, duration: 100)
        let accepted = machine.transition(to: .playing, generation: second, position: 5, duration: 100)
        #expect(!rejected)
        #expect(accepted)
        #expect(machine.snapshot.mediaKey == "second")
        #expect(machine.snapshot.position == 5)
        #expect(machine.rejectedTransitionCount == 1)
    }

    @Test func closedSessionRejectsLatePictureInPicturePresentation() {
        var machine = PlaybackStateMachine()
        let generation = machine.begin(platformID: "youtube")
        machine.end()
        let closed = machine.snapshot
        let late = machine.present(.pictureInPicture, generation: generation)
        let idle = machine.present(.pictureInPicture, generation: closed.generation)
        #expect(!late)
        #expect(!idle)
        #expect(machine.snapshot == closed)
    }

    @Test func replacedSessionRejectsLatePictureInPicturePresentation() {
        var machine = PlaybackStateMachine()
        let previous = machine.begin(platformID: "youtube")
        let current = machine.begin(platformID: "youtube")
        let before = machine.snapshot
        let late = machine.present(.pictureInPicture, generation: previous)
        #expect(!late)
        #expect(machine.snapshot == before)
        let accepted = machine.present(.pictureInPicture, generation: current)
        #expect(accepted)
        #expect(machine.snapshot.presentation == .pictureInPicture)
    }

    @Test func presentationChangesPreserveTransportAndProgress() {
        var machine = PlaybackStateMachine()
        let generation = machine.begin(platformID: "youtube")
        let started = machine.transition(to: .playing, generation: generation, position: 42, duration: 120)
        #expect(started)

        let minimized = machine.present(.minimized, generation: generation)
        let pip = machine.present(.pictureInPicture, generation: generation)
        let restored = machine.present(.inline, generation: generation)
        #expect(minimized)
        #expect(pip)
        #expect(restored)

        #expect(machine.snapshot.phase == .playing)
        #expect(machine.snapshot.position == 42)
        #expect(machine.snapshot.presentation == .inline)
    }

    @Test func deliberatelyPausedPlaybackDoesNotRetainResumeIntent() {
        var machine = PlaybackStateMachine()
        let generation = machine.begin(platformID: "youtube")
        let started = machine.transition(to: .playing, generation: generation)
        #expect(started)
        #expect(machine.snapshot.userIntendsPlayback)
        let paused = machine.transition(to: .paused, generation: generation)
        #expect(paused)
        #expect(!machine.snapshot.userIntendsPlayback)
    }

    @Test func invalidProgressCannotProduceAPercentage() {
        var machine = PlaybackStateMachine()
        let generation = machine.begin(platformID: "youtube")
        let started = machine.transition(to: .playing, generation: generation, position: 10, duration: .nan)
        #expect(started)
        #expect(machine.snapshot.progress == nil)
    }

    @Test func progressPersistenceIsThrottledButPauseCanForceASave() {
        var policy = PlaybackProgressPersistencePolicy(minimumInterval: 15, minimumPositionChange: 5)
        let start = Date(timeIntervalSince1970: 1_000)

        let initial = policy.shouldPersist(position: 10, at: start)
        let tooSoon = policy.shouldPersist(position: 12, at: start.addingTimeInterval(5))
        let stillTooSoon = policy.shouldPersist(position: 20, at: start.addingTimeInterval(10))
        let intervalElapsed = policy.shouldPersist(position: 20, at: start.addingTimeInterval(15))
        let forced = policy.shouldPersist(position: 21, at: start.addingTimeInterval(16), force: true)
        #expect(initial)
        #expect(!tooSoon)
        #expect(!stillTooSoon)
        #expect(intervalElapsed)
        #expect(forced)
    }

    @Test func capabilityMatrixHidesUnsupportedControls() {
        let youtube = PlatformPlaybackCapabilities.forPlatform("youtube")
        let spotify = PlatformPlaybackCapabilities.forPlatform("spotify")
        let instagram = PlatformPlaybackCapabilities.forPlatform("instagram")

        #expect(youtube.inAppMiniPlayer == .verified)
        #expect(youtube.pictureInPicture.isAvailable)
        #expect(spotify.pictureInPicture == .unavailable)
        #expect(spotify.inAppMiniPlayer == .providerControlled)
        #expect(PlatformPlaybackCapabilities.forPlatform("youtube_music").inAppMiniPlayer == .providerControlled)
        let expected: Set<String> = ["youtube_music", "spotify", "pandora", "amazon_music"]
        #expect(PlatformPlaybackCapabilities.musicDockIDs == expected)
        for id in expected {
            let features = PlatformPlaybackCapabilities.forPlatform(id)
            #expect(features.inAppMiniPlayer == .providerControlled)
            #expect(features.pictureInPicture.isAvailable == (id == "youtube_music"))
        }
        #expect(instagram.externalControls == .unavailable)
    }

    @MainActor @Test func streamingMiniPlayerIsSeparateFromSystemPiP() throws {
        let ids = PlatformPlaybackCapabilities.streamingVideoIDs
        #expect(ids.count == 17)
        #expect(ids.isDisjoint(with: PlatformPlaybackCapabilities.musicDockIDs))
        for id in ids {
            let features = PlatformPlaybackCapabilities.forPlatform(id)
            #expect(features.inAppMiniPlayer == .providerControlled)
            #expect(features.pictureInPicture.isAvailable == ["twitch", "tubi", "pluto_tv", "dailymotion"].contains(id))
        }
        let channel = try #require(URL(string: "https://www.twitch.tv/channel_7"))
        #expect(WebModel.isLiveChannel(platformID: "twitch", url: channel))
        #expect(!WebModel.isLiveChannel(platformID: "netflix", url: channel))
        for path in ["https://www.twitch.tv/directory", "https://twitch.tv/search", "https://twitch.tv/e/a",
                     "https://twitch.tv.example.org/channel_7", "http://twitch.tv/test"] {
            let url = try #require(URL(string: path))
            #expect(!WebModel.isLiveChannel(platformID: "twitch", url: url))
        }
    }

    @Test func backgroundMusicRemainsProviderControlled() {
        for id in ["youtube", "youtube_music", "spotify", "amazon_music", "pandora", "twitch"] {
            #expect(PlatformPlaybackCapabilities.forPlatform(id).backgroundAudio == .providerControlled)
        }
        for id in ["amazon_prime", "netflix", "instagram", "tubi", "pluto_tv", "unknown"] {
            #expect(PlatformPlaybackCapabilities.forPlatform(id).backgroundAudio == .unavailable)
        }
    }

    @Test func homeLayoutUsesCurrentWindowAndAccessibilitySize() {
        func mode(_ w: CGFloat, _ h: CGFloat, phone: Bool = false, accessible: Bool = false) -> SapphireViewport.Mode {
            SapphireViewport(size: CGSize(width: w, height: h), phone: phone, accessible: accessible).mode
        }
        #expect(mode(393, 852, phone: true) == .stacked)
        #expect(mode(780, 370, phone: true) == .phoneWide)
        #expect(mode(834, 1194) == .tablet)
        #expect(mode(1194, 834) == .sidebar)
        #expect(mode(860, 690) == .tablet)
        #expect(mode(504, 834) == .stacked)
        #expect(mode(1194, 834, accessible: true) == .stacked)
    }

    @Test func musicClearsNavigationOnBothReadingDirections() {
        for size in [CGSize(width: 640, height: 320), CGSize(width: 852, height: 393),
                     CGSize(width: 834, height: 1194), CGSize(width: 1194, height: 834)] {
            let viewport = SapphireViewport(size: size, phone: size.height < 500, accessible: false)
            for rtl in [false, true] {
                let window = MiniPlayerLayout.Window(bounds: size, keyboard: false, largeText: false,
                                                     viewport: viewport, rightToLeft: rtl)
                let center = rtl ? size.width - window.dockCenter.x : window.dockCenter.x
                #expect(center - window.dock.width / 2 >= viewport.sidebarWidth)
                #expect(center + window.dock.width / 2 <= size.width)
                #expect(window.dockCenter.y + window.dock.height / 2 <= size.height)
                if viewport.phoneWide {
                    #expect(window.besideFooter)
                    #expect(center + window.dock.width / 2 < size.width / 2)
                    #expect(window.dock.height == UnifiedFooterMetrics.compactHeight)
                } else if viewport.mode == .tablet {
                    #expect(window.dockCenter.y + window.dock.height / 2 <= size.height - window.insets.bottom)
                }
                let keyboard = MiniPlayerLayout.Window(bounds: size, keyboard: true, largeText: false,
                                                       viewport: viewport, rightToLeft: rtl)
                #expect(!keyboard.besideFooter)
            }
        }
    }

    @Test func videoDragRespectsTheSidebarAcrossWindowResizes() {
        for width: CGFloat in [834, 959, 960, 1194, 1366] {
            let bounds = CGSize(width: width, height: 768)
            let viewport = SapphireViewport(size: bounds, phone: false, accessible: false)
            for rtl in [false, true] {
                let window = MiniPlayerLayout.Window(bounds: bounds, keyboard: false, largeText: false,
                                                     viewport: viewport, rightToLeft: rtl)
                let left = rtl ? 0 : viewport.sidebarWidth
                let right = width - (rtl ? viewport.sidebarWidth : 0)
                for x in [-width, 2 * width] {
                    let center = MiniPlayerLayout.clampedCenter(
                        CGPoint(x: x, y: 300), size: window.video,
                        in: CGRect(origin: .zero, size: bounds), insets: window.insets)
                    let inset = 12 + window.video.width / 2
                    let expected = x < 0 ? left + inset : right - inset
                    #expect(abs(center.x - expected) < 0.001)
                }
            }
        }
    }

    @Test func rtlSidebarMiniPlayerStaysInsideTheTrailingContentColumn() {
        let bounds = CGSize(width: 1194, height: 834)
        let viewport = SapphireViewport(size: bounds, phone: false, accessible: false)
        let sidebar = viewport.sidebarWidth
        let rtl = MiniPlayerLayout.Window(
            bounds: bounds, keyboard: false, largeText: false,
            viewport: viewport, rightToLeft: true
        )
        let ltr = MiniPlayerLayout.Window(
            bounds: bounds, keyboard: false, largeText: false,
            viewport: viewport, rightToLeft: false
        )
        #expect(rtl.dockCenter.x + rtl.dock.width / 2 <= bounds.width - sidebar)
        #expect(ltr.dockCenter.x - ltr.dock.width / 2 >= sidebar)
    }

    @Test func sharedMusicRowLeavesSixAccessibleFooterTargetsInBothDirections() {
        for width: CGFloat in [640, 667, 736, 780, 852] {
            let bounds = CGSize(width: width, height: 320)
            let viewport = SapphireViewport(size: bounds, phone: true, accessible: false)
            let columnWidth = width / 2
            let footerWidth = UnifiedFooterMetrics.width(availableWidth: columnWidth)
            let count = AppTab.allCases.count
            let itemWidth = (footerWidth - 2 * UnifiedFooterMetrics.internalPadding
                - CGFloat(count - 1) * UnifiedFooterMetrics.tabSpacing) / CGFloat(count)
            #expect(itemWidth >= UnifiedFooterMetrics.minimumTouchTarget)
            #expect(UnifiedFooterMetrics.itemHeight(showsLabels: false)
                >= UnifiedFooterMetrics.minimumTouchTarget)

            for rtl in [false, true] {
                let window = MiniPlayerLayout.Window(
                    bounds: bounds, keyboard: false, largeText: false,
                    footerShowsLabels: false, viewport: viewport, rightToLeft: rtl
                )
                #expect(window.besideFooter)
                // MainTabs places navigation in the trailing half using leading padding.
                let footerCenter = rtl ? width / 4 : width * 3 / 4
                let gap = abs(footerCenter - window.dockCenter.x)
                    - footerWidth / 2 - window.dock.width / 2
                #expect(gap >= UnifiedFooterMetrics.miniPlayerGap)
                #expect(footerCenter - footerWidth / 2 >= 0)
                #expect(footerCenter + footerWidth / 2 <= width)
                #expect(window.dockCenter.x - window.dock.width / 2 >= 0)
                #expect(window.dockCenter.x + window.dock.width / 2 <= width)
            }
        }
    }

    @Test func musicRowFallsBackWhenWindowOrAccessibilityCannotShareNavigation() {
        for width: CGFloat in [568, 639, 640, 667] {
            for accessible in [false, true] {
                for keyboard in [false, true] {
                    let bounds = CGSize(width: width, height: 320)
                    let viewport = SapphireViewport(size: bounds, phone: true, accessible: accessible)
                    let window = MiniPlayerLayout.Window(
                        bounds: bounds, keyboard: keyboard, largeText: accessible,
                        footerShowsLabels: false, viewport: viewport
                    )
                    let shouldShare = width >= 640 && !accessible && !keyboard
                    #expect(window.besideFooter == shouldShare)
                    if !shouldShare {
                        #expect(window.dockCenter.x == width / 2)
                        if !keyboard {
                            #expect(window.dockCenter.y + window.dock.height / 2
                                <= bounds.height - window.insets.bottom)
                        }
                    }
                }
            }
        }
    }

    @Test func playerFitsResizedWindows() {
        let widths: [CGFloat] = [140, 320, 390, 507, 768, 1024, 1366]
        let heights: [CGFloat] = [100, 216, 320, 812, 1024]
        for width in widths {
            for height in heights {
                let bounds = CGSize(width: width, height: height)
                for keyboard in [false, true] {
                    for largeText in [false, true] {
                        let window = MiniPlayerLayout.Window(bounds: bounds, keyboard: keyboard, largeText: largeText)
                        let inset = window.insets
                        let available = width - inset.leading - inset.trailing
                        #expect(window.video.width <= available + 0.001)
                        #expect(abs(window.video.height * 16 - window.video.width * 9) < 0.001)
                        #expect(window.video.height + inset.top + inset.bottom <= height + 0.001)
                        #expect(window.dock.width <= available + 0.001)
                        #expect(window.dock.height + inset.bottom <= height)
                        #expect(!(window.compact && window.stacked))
                    }
                }
            }
        }
    }

    @Test func compactTransportPreservesFullTouchTargets() {
        typealias Transport = MiniPlayerLayout.CompactTransport
        #expect(Transport(width: 131) == .menu)
        #expect(Transport(width: 132) == .essentials)
        #expect(Transport(width: 219) == .essentials)
        #expect(Transport(width: 220) == .full)
        let short = MiniPlayerLayout.Window(bounds: CGSize(width: 320, height: 120),
                                             keyboard: true, largeText: true)
        #expect(short.compact)
        #expect(Transport(width: short.dock.width) == .full)
    }

    @Test func dockAdaptsToWidthTextAndKeyboard() {
        let tablet = CGSize(width: 1024, height: 768)
        let wide = MiniPlayerLayout.Window(bounds: tablet, keyboard: false, largeText: false)
        #expect(wide.video.width == 240)
        #expect(wide.dock.width == UnifiedFooterMetrics.maximumWidth)
        #expect(!wide.stacked && !wide.compact)
        #expect(MiniPlayerLayout.Window(bounds: tablet, keyboard: false, largeText: true).stacked)
        let narrow = MiniPlayerLayout.Window(bounds: CGSize(width: 320, height: 640), keyboard: false, largeText: false)
        #expect(narrow.stacked && narrow.showsTimes)
        let short = MiniPlayerLayout.Window(bounds: CGSize(width: 320, height: 120), keyboard: true, largeText: true)
        #expect(short.compact && !short.showsTimes)
    }

    @Test func dockClearanceTracksUnifiedFooterAndKeyboardVisibility() {
        let bounds = CGSize(width: 393, height: 852)
        let labeled = MiniPlayerLayout.Window(
            bounds: bounds,
            keyboard: false,
            largeText: false,
            footerShowsLabels: true,
            safeAreaBottom: 34
        )
        #expect(labeled.insets.bottom == 86)

        let compact = MiniPlayerLayout.Window(
            bounds: bounds,
            keyboard: false,
            largeText: true,
            footerShowsLabels: false,
            safeAreaBottom: 34
        )
        #expect(compact.insets.bottom == 76)

        let keyboard = MiniPlayerLayout.Window(
            bounds: bounds,
            keyboard: true,
            largeText: false,
            footerShowsLabels: true,
            safeAreaBottom: 34
        )
        #expect(keyboard.insets.bottom == UnifiedFooterMetrics.miniPlayerGap)
    }

    @Test func miniPlayerSizingAndClampingStayInsideSafeBounds() {
        let small = MiniPlayerLayout.size(preferredWidth: 80, availableWidth: 390)
        let large = MiniPlayerLayout.size(preferredWidth: 400, availableWidth: 390)
        #expect(small.width == 160)
        #expect(large.width == 240)

        let size = MiniPlayerLayout.size(preferredWidth: 184, availableWidth: 390)
        let point = MiniPlayerLayout.clampedCenter(
            CGPoint(x: 1_000, y: 1_000),
            size: size,
            in: CGRect(x: 0, y: 0, width: 390, height: 844),
            insets: .init(top: 110, leading: 12, bottom: 80, trailing: 12)
        )
        #expect(point.x <= 390 - 12 - size.width / 2)
        #expect(point.y <= 844 - 80 - size.height / 2)
    }

    @Test func miniPlayerShrinksAndCentersWhenAResizableWindowIsConstrained() {
        let size = MiniPlayerLayout.size(preferredWidth: 184, availableWidth: 140)
        #expect(size.width == 140)
        #expect(size.height == 78.75)

        let point = MiniPlayerLayout.clampedCenter(
            CGPoint(x: 1_000, y: 1_000),
            size: size,
            in: CGRect(x: 0, y: 0, width: 140, height: 120),
            insets: .init(top: 60, leading: 12, bottom: 60, trailing: 12)
        )
        #expect(point == CGPoint(x: 70, y: 60))
    }
}
