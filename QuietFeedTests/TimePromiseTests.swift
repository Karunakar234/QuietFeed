import Foundation
import Testing
@testable import QuietFeed

@MainActor
@Suite struct TimePromiseTests {
    private let youtube = "youtube"
    /// Wednesday 11 March 2026, 12:00 UTC.
    private let start = Date(timeIntervalSince1970: 1_773_230_400)

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.firstWeekday = 2
        return calendar
    }

    /// A store with its own defaults, plus a way to "relaunch" it.
    private func withStore(enabled: Bool = true,
                           _ body: (TimePromiseStore, UserDefaults, () -> TimePromiseStore) -> Void) {
        let suite = "QuietFeedTests.TimePromise.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let make = { TimePromiseStore(defaults: defaults, calendar: self.calendar) }
        let store = make()
        if enabled { store.setEnabled(true) }
        body(store, defaults, make)
    }

    private func at(_ minutes: Double, _ seconds: Double = 0) -> Date {
        start.addingTimeInterval(minutes * 60 + seconds)
    }

    /// Ticks once a second, as the screen does.
    private func run(_ store: TimePromiseStore, _ id: String, from: Date, seconds: Int) {
        for second in 1...seconds { store.tick(id, now: from.addingTimeInterval(TimeInterval(second))) }
    }

    /// Opens at `start` and lets a five-minute promise run out, ending at 5:00.
    private func runOut(_ store: TimePromiseStore, _ id: String) {
        store.enter(id, now: start)
        store.choose(minutes: 5, for: id, now: start)
        run(store, id, from: start, seconds: 300)
    }

    // MARK: Settings

    @Test func offByDefaultAndSelectsSocialAndVideo() {
        withStore(enabled: false) { store, _, _ in
            #expect(!store.isEnabled)
            #expect(store.phase(for: youtube, now: start) == .off)
            store.enter(youtube, now: start)
            store.choose(minutes: 5, for: youtube, now: start)
            #expect(store.phase(for: youtube, now: start) == .off)

            store.setEnabled(true)
            #expect(store.phase(for: youtube, now: start) == .asking)
            #expect(store.covers("instagram"))
            #expect(!store.covers("spotify"))
            #expect(!store.covers("netflix"))
        }
    }

    @Test func switchesPersist() {
        withStore { store, _, relaunch in
            store.setSelected(false, platformID: youtube)
            store.setSelected(true, platformID: "netflix")
            let restored = relaunch()
            #expect(restored.isEnabled)
            #expect(!restored.covers(youtube))
            #expect(restored.covers("netflix"))
            #expect(restored.covers("facebook"))
        }
    }

    @Test func switchingOffDropsAnOpenPromiseUncounted() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            store.choose(minutes: 15, for: youtube, now: start)
            store.setEnabled(false)
            store.setEnabled(true)
            #expect(store.phase(for: youtube, now: at(1)) == .asking)
            #expect(store.weeklyCount(now: at(30)) == .init(kept: 0, total: 0))
        }
    }

    @Test func switchingOffDoesNotHideAUsedExtension() {
        withStore { store, _, _ in
            runOut(store, youtube)
            run(store, youtube, from: at(5), seconds: 10)
            store.extend(youtube, now: at(5, 10))
            store.setSelected(false, platformID: youtube)
            #expect(store.weeklyCount(now: at(6)) == .init(kept: 0, total: 1))
        }
    }

    // MARK: The promise

    @Test func promiseRunsWarnsAndEnds() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            #expect(store.phase(for: youtube, now: start) == .asking)
            #expect(store.phase(for: youtube, now: start).holdsPage)
            store.choose(minutes: 7, for: youtube, now: start)
            #expect(store.phase(for: youtube, now: start) == .asking)
            store.choose(minutes: 5, for: youtube, now: start)
            #expect(store.phase(for: youtube, now: start) == .running(lastMinute: false))
            #expect(!store.phase(for: youtube, now: start).holdsPage)

            run(store, youtube, from: start, seconds: 239)
            #expect(store.phase(for: youtube, now: at(3, 59)) == .running(lastMinute: false))
            store.tick(youtube, now: at(4))
            #expect(store.phase(for: youtube, now: at(4)) == .running(lastMinute: true))
            run(store, youtube, from: at(4), seconds: 59)
            #expect(store.phase(for: youtube, now: at(4, 59)) == .running(lastMinute: true))
            store.tick(youtube, now: at(5))
            #expect(store.phase(for: youtube, now: at(5))
                    == .ended(minutes: 5, extended: false, more: .waiting(seconds: 10)))
            #expect(store.phase(for: youtube, now: at(5)).holdsPage)
        }
    }

    @Test func timeSpentAtTheDoorDoesNotCount() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            run(store, youtube, from: start, seconds: 120)
            store.choose(minutes: 5, for: youtube, now: at(2))
            run(store, youtube, from: at(2), seconds: 239)
            #expect(store.phase(for: youtube, now: at(5, 59)) == .running(lastMinute: false))
        }
    }

    @Test func aSecondChoiceCannotReplaceARunningPromise() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            store.choose(minutes: 5, for: youtube, now: start)
            run(store, youtube, from: start, seconds: 100)
            store.choose(minutes: 30, for: youtube, now: at(1, 40))
            store.chooseNoLimit(for: youtube, now: at(1, 40))
            run(store, youtube, from: at(1, 40), seconds: 200)
            #expect(store.phase(for: youtube, now: at(5)).holdsPage)
        }
    }

    @Test func doneKeepsThePromiseAndRemembersItGently() {
        withStore { store, _, _ in
            runOut(store, youtube)
            #expect(store.weeklyCount(now: at(5)) == .init(kept: 0, total: 0))
            store.finish(youtube, now: at(5, 3))
            #expect(store.weeklyCount(now: at(6)) == .init(kept: 1, total: 1))
            // A second tap counts nothing more.
            store.finish(youtube, now: at(5, 4))
            #expect(store.weeklyCount(now: at(6)) == .init(kept: 1, total: 1))
            #expect(store.phase(for: youtube, now: at(6))
                    == .recentlyFinished(minutes: 5, again: .waiting(seconds: 10)))
        }
    }

    // MARK: Five more minutes

    @Test func extensionNeedsTheWaitAndWorksOnce() {
        withStore { store, _, _ in
            runOut(store, youtube)
            store.extend(youtube, now: at(5))
            #expect(store.phase(for: youtube, now: at(5)).holdsPage)
            run(store, youtube, from: at(5), seconds: 7)
            #expect(store.phase(for: youtube, now: at(5, 7))
                    == .ended(minutes: 5, extended: false, more: .waiting(seconds: 3)))
            store.extend(youtube, now: at(5, 7))
            #expect(store.phase(for: youtube, now: at(5, 7)).holdsPage)
            run(store, youtube, from: at(5, 7), seconds: 3)
            #expect(store.phase(for: youtube, now: at(5, 10))
                    == .ended(minutes: 5, extended: false, more: .ready))

            store.extend(youtube, now: at(5, 10))
            #expect(store.phase(for: youtube, now: at(5, 10)) == .running(lastMinute: false))
            run(store, youtube, from: at(5, 10), seconds: 299)
            #expect(store.phase(for: youtube, now: at(10, 9)) == .running(lastMinute: true))
            store.tick(youtube, now: at(10, 10))
            #expect(store.phase(for: youtube, now: at(10, 10))
                    == .ended(minutes: 5, extended: true, more: .unavailable))
            run(store, youtube, from: at(10, 10), seconds: 30)
            store.extend(youtube, now: at(10, 40))
            #expect(store.phase(for: youtube, now: at(10, 40))
                    == .ended(minutes: 5, extended: true, more: .unavailable))

            store.finish(youtube, now: at(10, 41))
            #expect(store.weeklyCount(now: at(11)) == .init(kept: 0, total: 1))
        }
    }

    @Test func leavingTheEndCoverRestartsItsWait() {
        withStore { store, _, _ in
            runOut(store, youtube)
            run(store, youtube, from: at(5), seconds: 9)
            store.leave(youtube, now: at(5, 9))
            store.enter(youtube, now: at(6))
            #expect(store.phase(for: youtube, now: at(6))
                    == .ended(minutes: 5, extended: false, more: .waiting(seconds: 10)))
        }
    }

    @Test func extendedThenLeftEarlyIsNotKept() {
        withStore { store, _, _ in
            runOut(store, youtube)
            run(store, youtube, from: at(5), seconds: 10)
            store.extend(youtube, now: at(5, 10))
            store.leave(youtube, now: at(6))
            #expect(store.weeklyCount(now: at(20)) == .init(kept: 0, total: 1))
        }
    }

    // MARK: Coming back

    @Test func newPromiseAfterAFinishedOneNeedsTheWait() {
        withStore { store, _, _ in
            runOut(store, youtube)
            store.finish(youtube, now: at(5))
            store.enter(youtube, now: at(8))
            store.choose(minutes: 30, for: youtube, now: at(8))
            store.askAgain(youtube, now: at(8))
            #expect(store.phase(for: youtube, now: at(8))
                    == .recentlyFinished(minutes: 5, again: .waiting(seconds: 10)))
            run(store, youtube, from: at(8), seconds: 10)
            #expect(store.phase(for: youtube, now: at(8, 10)) == .recentlyFinished(minutes: 5, again: .ready))
            store.askAgain(youtube, now: at(8, 10))
            #expect(store.phase(for: youtube, now: at(8, 10)) == .asking)
            store.choose(minutes: 15, for: youtube, now: at(8, 12))
            #expect(store.phase(for: youtube, now: at(8, 12)) == .running(lastMinute: false))
        }
    }

    @Test func finishedPromiseIsForgottenAfterTenMinutesEvenIfLookedAt() {
        withStore { store, _, _ in
            runOut(store, youtube)
            store.finish(youtube, now: at(5))
            store.enter(youtube, now: at(14))
            #expect(store.phase(for: youtube, now: at(14)).holdsPage)
            store.finish(youtube, now: at(14, 5))
            #expect(store.phase(for: youtube, now: at(14, 59)) != .asking)
            #expect(store.phase(for: youtube, now: at(15)) == .asking)
        }
    }

    @Test func returningSoonContinuesTheSamePromise() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            store.choose(minutes: 5, for: youtube, now: start)
            run(store, youtube, from: start, seconds: 125)
            store.leave(youtube, now: at(2, 5))
            // Nine minutes away cost nothing.
            #expect(store.phase(for: youtube, now: at(11)) == .running(lastMinute: false))
            store.enter(youtube, now: at(11))
            run(store, youtube, from: at(11), seconds: 174)
            #expect(store.phase(for: youtube, now: at(13, 54)) == .running(lastMinute: true))
            store.tick(youtube, now: at(13, 55))
            #expect(store.phase(for: youtube, now: at(13, 55)).holdsPage)
        }
    }

    @Test func leavingEarlyIsKeptOnceTheWindowHasPassed() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            store.choose(minutes: 15, for: youtube, now: start)
            store.leave(youtube, now: at(3))
            #expect(store.weeklyCount(now: at(12, 59)) == .init(kept: 0, total: 0))
            #expect(store.weeklyCount(now: at(13)) == .init(kept: 1, total: 1))
            store.enter(youtube, now: at(13))
            #expect(store.phase(for: youtube, now: at(13)) == .asking)
            #expect(store.weeklyCount(now: at(13)) == .init(kept: 1, total: 1))
        }
    }

    @Test func providersCountSeparately() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            store.choose(minutes: 5, for: youtube, now: start)
            run(store, youtube, from: start, seconds: 60)
            // The next page appears before the previous one is gone.
            store.enter("instagram", now: at(1))
            store.leave(youtube, now: at(1))
            #expect(store.phase(for: "instagram", now: at(1)) == .asking)
            store.choose(minutes: 5, for: "instagram", now: at(1))
            run(store, "instagram", from: at(1), seconds: 300)
            #expect(store.phase(for: "instagram", now: at(6)).holdsPage)
            #expect(store.phase(for: youtube, now: at(6)) == .running(lastMinute: false))
        }
    }

    @Test func aTickAfterAnotherWindowLeftPicksUpAgain() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            store.choose(minutes: 5, for: youtube, now: start)
            run(store, youtube, from: start, seconds: 60)
            store.leave(youtube, now: at(1))
            run(store, youtube, from: at(1), seconds: 241)
            #expect(store.phase(for: youtube, now: at(5, 1)).holdsPage)
        }
    }

    // MARK: No limit

    @Test func noLimitLastsTheDayAndCountsNothing() {
        withStore { store, _, relaunch in
            store.enter(youtube, now: start)
            store.chooseNoLimit(for: youtube, now: start)
            #expect(store.phase(for: youtube, now: at(1)) == .noLimit)
            store.leave(youtube, now: at(90))
            let restored = relaunch()
            #expect(restored.phase(for: youtube, now: at(11 * 60 + 59)) == .noLimit)
            #expect(restored.phase(for: "instagram", now: at(1)) == .asking)
            #expect(restored.phase(for: youtube, now: at(12 * 60)) == .asking)
            #expect(restored.weeklyCount(now: at(12 * 60)) == .init(kept: 0, total: 0))
        }
    }

    @Test func noLimitEndsAtMidnightWhileWatching() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            store.chooseNoLimit(for: youtube, now: start)
            store.tick(youtube, now: at(12 * 60, -1))
            #expect(store.phase(for: youtube, now: at(12 * 60, -1)) == .noLimit)
            store.tick(youtube, now: at(12 * 60))
            #expect(store.phase(for: youtube, now: at(12 * 60)) == .asking)
        }
    }

    @Test func aPromiseRunsAcrossMidnight() {
        withStore { store, _, _ in
            let late = at(12 * 60 - 2)
            store.enter(youtube, now: late)
            store.choose(minutes: 5, for: youtube, now: late)
            run(store, youtube, from: late, seconds: 299)
            #expect(store.phase(for: youtube, now: late.addingTimeInterval(299)) == .running(lastMinute: true))
            store.tick(youtube, now: late.addingTimeInterval(300))
            #expect(store.phase(for: youtube, now: late.addingTimeInterval(300)).holdsPage)
        }
    }

    // MARK: Relaunch, weeks, clocks, bad data

    @Test func relaunchKeepsARunningPromise() {
        withStore { store, _, relaunch in
            store.enter(youtube, now: start)
            store.choose(minutes: 5, for: youtube, now: start)
            // Killed without a chance to leave: at most the last ten seconds are lost.
            run(store, youtube, from: start, seconds: 245)
            let restored = relaunch()
            restored.enter(youtube, now: at(6))
            #expect(restored.phase(for: youtube, now: at(6)) == .running(lastMinute: true))
            run(restored, youtube, from: at(6), seconds: 60)
            #expect(restored.phase(for: youtube, now: at(7)).holdsPage)
        }
    }

    @Test func relaunchKeepsTheEndCoverThenSettlesIt() {
        withStore { store, _, relaunch in
            runOut(store, youtube)
            #expect(relaunch().phase(for: youtube, now: at(6))
                    == .ended(minutes: 5, extended: false, more: .waiting(seconds: 10)))
            #expect(relaunch().phase(for: youtube, now: at(15)) == .asking)
            #expect(relaunch().weeklyCount(now: at(15)) == .init(kept: 1, total: 1))
        }
    }

    @Test func aNewWeekStartsAtZeroAndForgetsTheOld() {
        withStore { store, defaults, relaunch in
            runOut(store, youtube)
            store.finish(youtube, now: at(5))
            let sunday = at(4 * 24 * 60)
            let monday = at(5 * 24 * 60)
            #expect(store.weeklyCount(now: sunday) == .init(kept: 1, total: 1))
            #expect(store.weeklyCount(now: monday) == .init(kept: 0, total: 0))
            store.enter(youtube, now: monday)
            #expect(relaunch().weeklyCount(now: start) == .init(kept: 0, total: 0))
            #expect(defaults.data(forKey: "timePromiseOutcomes") == Data("[]".utf8))
        }
    }

    @Test func clockSetBackWhileWatchingNeitherAddsNorFreezesTime() {
        withStore { store, _, _ in
            store.enter(youtube, now: start)
            store.choose(minutes: 5, for: youtube, now: start)
            run(store, youtube, from: start, seconds: 120)
            let back = at(-24 * 60)
            store.tick(youtube, now: back)
            run(store, youtube, from: back, seconds: 179)
            #expect(store.phase(for: youtube, now: back.addingTimeInterval(179)) == .running(lastMinute: true))
            store.tick(youtube, now: back.addingTimeInterval(180))
            #expect(store.phase(for: youtube, now: back.addingTimeInterval(180)).holdsPage)
        }
    }

    @Test func clockSetBackAfterFinishingNeverHoldsLongerThanTheWindow() {
        withStore { store, _, _ in
            runOut(store, youtube)
            store.finish(youtube, now: at(5))
            let back = at(-24 * 60)
            store.enter(youtube, now: back)
            #expect(store.phase(for: youtube, now: back).holdsPage)
            store.leave(youtube, now: back)
            #expect(store.phase(for: youtube, now: back.addingTimeInterval(600)) == .asking)
        }
    }

    @Test func unreadableDataAsksAgainAndKeepsTheSwitches() {
        withStore { store, defaults, relaunch in
            store.enter(youtube, now: start)
            store.choose(minutes: 5, for: youtube, now: start)
            defaults.set(Data("not json".utf8), forKey: "timePromiseStates")
            defaults.set("wrong type", forKey: "timePromiseOutcomes")
            let restored = relaunch()
            #expect(restored.isEnabled)
            #expect(restored.phase(for: youtube, now: at(1)) == .asking)
            #expect(restored.weeklyCount(now: at(1)) == .init(kept: 0, total: 0))
        }
    }

    @Test func impossibleStoredValuesAreRepaired() {
        withStore { store, defaults, relaunch in
            store.enter(youtube, now: start)
            store.choose(minutes: 5, for: youtube, now: start)
            let saved = String(decoding: defaults.data(forKey: "timePromiseStates")!, as: UTF8.self)
            #expect(saved.contains("\"minutes\":5"))

            defaults.set(Data(saved.replacingOccurrences(of: "\"minutes\":5", with: "\"minutes\":-9").utf8),
                         forKey: "timePromiseStates")
            #expect(relaunch().phase(for: youtube, now: start) == .asking)

            defaults.set(Data(saved.replacingOccurrences(of: "\"used\":0", with: "\"used\":-90000").utf8),
                         forKey: "timePromiseStates")
            let restored = relaunch()
            restored.enter(youtube, now: start)
            run(restored, youtube, from: start, seconds: 300)
            #expect(restored.phase(for: youtube, now: at(5)).holdsPage)
        }
    }

    @Test func storesNoPlatformWithAnOutcome() {
        withStore { store, defaults, _ in
            runOut(store, youtube)
            store.finish(youtube, now: at(5))
            let saved = String(decoding: defaults.data(forKey: "timePromiseOutcomes")!, as: UTF8.self)
            #expect(!saved.contains(youtube))
        }
    }

    @Test func resetReturnsToFirstLaunch() {
        withStore { store, _, relaunch in
            store.setSelected(true, platformID: "netflix")
            runOut(store, youtube)
            store.finish(youtube, now: at(5))
            store.reset()
            for current in [store, relaunch()] {
                #expect(!current.isEnabled)
                #expect(!current.isSelected("netflix"))
                #expect(current.weeklyCount(now: at(6)) == .init(kept: 0, total: 0))
                current.setEnabled(true)
                #expect(current.phase(for: youtube, now: at(6)) == .asking)
                current.setEnabled(false)
            }
        }
    }
}
