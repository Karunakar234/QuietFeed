#if os(iOS)
import Foundation
import Testing
@testable import QuietFeed

struct SapphireHeroQualityTests {
    @Test func fullSceneOnlyWhenNothingAsksForLess() {
        #expect(SapphireHeroQuality.current(reducedEffects: false, reduceMotion: false, lowPower: false, thermal: .nominal) == .full)
        #expect(SapphireHeroQuality.current(reducedEffects: false, reduceMotion: false, lowPower: false, thermal: .fair) == .balanced)
    }

    @Test func reduceMotionLowPowerAndHeatFreezeTheScene() {
        for (motion, power, thermal) in [(true, false, ProcessInfo.ThermalState.nominal), (false, true, .nominal), (false, false, .serious)] {
            let quality = SapphireHeroQuality.current(reducedEffects: false, reduceMotion: motion, lowPower: power, thermal: thermal)
            #expect(quality == .frozen)
            #expect(!quality.animates)
        }
    }

    @Test func reducedEffectsAndCriticalHeatUseStaticArtwork() {
        #expect(SapphireHeroQuality.current(reducedEffects: true, reduceMotion: false, lowPower: false, thermal: .nominal) == .still)
        #expect(SapphireHeroQuality.current(reducedEffects: false, reduceMotion: false, lowPower: false, thermal: .critical) == .still)
    }
}
#endif
