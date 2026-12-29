import Foundation
import Testing
@testable import QuietFeed

@MainActor
@Suite struct QuietModeTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()

    /// 2026-12-28 is a Monday.
    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 12, year: Int = 2026) -> Date {
        Self.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func makeDefaults() -> UserDefaults {
        UserDefaults(suiteName: "QuietFeedTests.Modes.\(UUID().uuidString)")!
    }

    private func makeStore(_ defaults: UserDefaults? = nil, now: Date) -> QuietModeStore {
        QuietModeStore(defaults: defaults ?? makeDefaults(), calendar: Self.calendar, now: now)
    }

    private func schedule(_ name: String, in store: QuietModeStore, now: Date) -> QuietMode {
        var mode = store.modes.first { $0.name == name }!
        mode.isScheduled = true
        store.update(mode, now: now)
        return mode
    }

    @Test func startsWithModesButNoneOn() {
        let store = makeStore(now: at(28, 12))
        #expect(store.modes.map(\.name) == ["Work", "Family", "Night", "Weekend"])
        #expect(store.active == nil)
        #expect(store.nextChange == nil)
        #expect(!store.blocks("instagram"))
    }

    @Test func aChosenModeStaysOnAcrossLaunchesUntilTurnedOff() {
        let defaults = makeDefaults()
        let store = makeStore(defaults, now: at(28, 12))
        #expect(store.turnOn(store.modes[0].id, now: at(28, 12)))
        #expect(store.blocks("instagram"))
        #expect(!store.blocks("youtube"))
        let later = makeStore(defaults, now: at(30, 12))
        #expect(later.active?.name == "Work")
        later.turnOff(now: at(30, 12))
        #expect(later.active == nil)
        #expect(makeStore(defaults, now: at(30, 13)).active == nil)
    }

    @Test func anUnknownModeIsRefused() {
        let store = makeStore(now: at(28, 12))
        #expect(!store.turnOn(UUID(), now: at(28, 12)))
        #expect(store.active == nil)
    }

    @Test func aScheduleRunsPastMidnight() {
        let store = makeStore(now: at(28, 12))
        _ = schedule("Night", in: store, now: at(28, 12))
        #expect(store.active == nil)
        #expect(store.nextChange == at(28, 22))
        store.refresh(now: at(28, 22))
        #expect(store.active?.name == "Night")
        #expect(store.nextChange == at(29, 6))
        store.refresh(now: at(29, 5, 59))
        #expect(store.active?.name == "Night")
        store.refresh(now: at(29, 6))
        #expect(store.active == nil)
    }

    @Test func aNightBelongsToTheDayItStartsOn() {
        let store = makeStore(now: at(28, 12))
        var night = schedule("Night", in: store, now: at(28, 12))
        night.schedule.weekdays = [2]
        store.update(night, now: at(28, 12))
        store.refresh(now: at(29, 1))
        #expect(store.active?.name == "Night")
        store.refresh(now: at(29, 23))
        #expect(store.active == nil)
        #expect(store.nextChange == at(4, 22, month: 1, year: 2027))
    }

    @Test func workRunsOnWeekdaysOnly() {
        let store = makeStore(now: at(28, 8))
        _ = schedule("Work", in: store, now: at(28, 8))
        store.refresh(now: at(28, 10))
        #expect(store.active?.name == "Work")
        store.refresh(now: at(27, 10))
        #expect(store.active == nil)
    }

    @Test func turningOffLastsOnlyForThisNight() {
        let defaults = makeDefaults()
        let store = makeStore(defaults, now: at(28, 23))
        _ = schedule("Night", in: store, now: at(28, 23))
        #expect(store.active?.name == "Night")
        store.turnOff(now: at(28, 23))
        #expect(store.active == nil)
        #expect(makeStore(defaults, now: at(29, 3)).active == nil)
        // QuietFeed was not opened in between.
        #expect(makeStore(defaults, now: at(29, 23)).active?.name == "Night")
    }

    @Test func aChosenModeGivesWayToTheNextSchedule() {
        let store = makeStore(now: at(28, 20))
        _ = schedule("Night", in: store, now: at(28, 20))
        store.turnOn(store.modes[3].id, now: at(28, 20))
        #expect(store.active?.name == "Weekend")
        #expect(store.nextChange == at(28, 22))
        store.refresh(now: at(28, 22))
        #expect(store.active?.name == "Night")
    }

    @Test func theFirstModeWinsAnOverlap() {
        let store = makeStore(now: at(28, 12))
        _ = schedule("Family", in: store, now: at(28, 12))
        var night = schedule("Night", in: store, now: at(28, 12))
        night.schedule.start = 19 * 60
        store.update(night, now: at(28, 12))
        store.refresh(now: at(28, 19, 30))
        #expect(store.active?.name == "Family")
        #expect(store.nextChange == at(28, 20))
        store.refresh(now: at(28, 20))
        #expect(store.active?.name == "Night")
    }

    @Test func equalTimesMeanTheWholeDay() {
        let store = makeStore(now: at(26, 12))
        _ = schedule("Weekend", in: store, now: at(26, 12))
        #expect(store.active?.name == "Weekend")
        store.refresh(now: at(27, 23, 59))
        #expect(store.active?.name == "Weekend")
        store.refresh(now: at(28, 0))
        #expect(store.active == nil)
    }

    @Test func noWeekdaysMeansNever() {
        let store = makeStore(now: at(28, 23))
        var night = schedule("Night", in: store, now: at(28, 23))
        night.schedule.weekdays = []
        store.update(night, now: at(28, 23))
        #expect(store.active == nil)
        #expect(store.nextChange == nil)
    }

    @Test func schedulesSurviveClockChanges() {
        // The clocks go forward at 2:00 on 14 March 2027 and back on 7 November 2027.
        let store = makeStore(now: at(13, 23, month: 3, year: 2027))
        _ = schedule("Night", in: store, now: at(13, 23, month: 3, year: 2027))
        #expect(store.nextChange == at(14, 6, month: 3, year: 2027))
        store.refresh(now: at(6, 23, month: 11, year: 2027))
        #expect(store.nextChange == at(7, 6, month: 11, year: 2027))
    }

    @Test func openAnywayLastsUntilTheModeEnds() {
        let store = makeStore(now: at(28, 23))
        _ = schedule("Night", in: store, now: at(28, 23))
        #expect(store.blocks("instagram"))
        store.allow("instagram")
        #expect(!store.blocks("instagram"))
        store.refresh(now: at(29, 1))
        #expect(!store.blocks("instagram"))
        // The next night, with the app never refreshed in between.
        store.refresh(now: at(29, 23))
        #expect(store.blocks("instagram"))
    }

    @Test func editsApplyToTheModeThatIsOn() {
        let store = makeStore(now: at(28, 12))
        store.turnOn(store.modes[0].id, now: at(28, 12))
        var work = store.modes[0]
        work.apps = nil
        work.name = "  "
        store.update(work, now: at(28, 12))
        #expect(!store.blocks("instagram"))
        #expect(store.active?.name == "Work")
    }

    @Test func deletingTheModeThatIsOnTurnsItOff() {
        let store = makeStore(now: at(28, 12))
        let id = store.modes[0].id
        store.turnOn(id, now: at(28, 12))
        store.delete(id, now: at(28, 12))
        #expect(store.active == nil)
        #expect(store.modes.count == 3)
    }

    @Test func thereIsALimitToTheList() {
        let store = makeStore(now: at(28, 12))
        for _ in 0..<20 { _ = store.add(now: at(28, 12)) }
        #expect(store.modes.count == QuietModeStore.maximumCount)
        #expect(store.add(now: at(28, 12)) == nil)
    }

    @Test func damagedDataGivesTheStartingSet() {
        let defaults = makeDefaults()
        defaults.set(Data("nonsense".utf8), forKey: "quietModes")
        defaults.set(Data("nonsense".utf8), forKey: "quietModeChoice")
        let store = makeStore(defaults, now: at(28, 12))
        #expect(store.modes == QuietModeStore.starters)
        #expect(store.active == nil)
    }

    @Test func resetForgetsEverything() {
        let defaults = makeDefaults()
        let store = makeStore(defaults, now: at(28, 12))
        store.delete(store.modes[1].id, now: at(28, 12))
        store.turnOn(store.modes[0].id, now: at(28, 12))
        store.reset(now: at(28, 12))
        #expect(store.active == nil)
        #expect(makeStore(defaults, now: at(28, 12)).modes == QuietModeStore.starters)
    }

    @Test func aModeAddsToOtherSettingsWithoutChangingThem() {
        let defaults = makeDefaults()
        let feeds = FeedEndSettings(defaults: defaults)
        feeds.isOnByMode = true
        #expect(feeds.configuration.enabled)
        #expect(!feeds.isEnabled)
        #expect(FeedEndSettings.configuration(in: defaults).enabled)
        #expect(!FeedEndSettings(defaults: defaults).isEnabled)
        feeds.isOnByMode = false
        #expect(!FeedEndSettings.configuration(in: defaults).enabled)

        let promises = TimePromiseStore(defaults: defaults, calendar: Self.calendar)
        promises.isOnByMode = true
        #expect(!promises.isEnabled)
        #expect(promises.phase(for: "youtube", now: at(28, 12)) == .asking)
        promises.choose(minutes: 5, for: "youtube", now: at(28, 12))
        promises.isOnByMode = false
        #expect(promises.phase(for: "youtube", now: at(28, 12)) == .off)
        promises.isOnByMode = true
        #expect(promises.phase(for: "youtube", now: at(28, 12)) == .asking)
    }
}
