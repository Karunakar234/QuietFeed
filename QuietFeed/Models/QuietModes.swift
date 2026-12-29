import Foundation
import Observation

/// One mode, such as Work or Night: which apps belong to it and what it adds while it is on.
/// A mode only adds calm to the person's own settings and never writes to them, so leaving one puts
/// everything back. It can't switch off Approved Channels, a filter or Focus.
struct QuietMode: Codable, Identifiable, Hashable {
    struct Schedule: Codable, Hashable {
        /// `Calendar` weekdays, 1 for Sunday. A time that runs past midnight belongs to the day it starts on.
        var weekdays: Set<Int>
        /// Minutes after midnight. An end at or before the start is on the next day.
        var start: Int
        var end: Int
    }

    static let maximumNameLength = 24

    var id = UUID()
    var name: String
    var symbol: String
    /// nil means every app.
    var apps: Set<String>?
    var calmFilters = false
    var endsFeeds = false
    var asksForTime = false
    /// Kept while `isScheduled` is off, so turning it on again brings the old times back.
    var schedule = Schedule(weekdays: Set(1...7), start: 22 * 60, end: 6 * 60)
    var isScheduled = false

    func includes(_ platformID: String) -> Bool { apps?.contains(platformID) ?? true }
}

/// The person's modes and the one that is on now. A mode is on because the person chose it or because of
/// its schedule. A choice, including "off", lasts until the next scheduled start or end; without schedules,
/// until it is changed. Everything takes an explicit `now` so it can be tested.
@MainActor
@Observable
final class QuietModeStore {
    static let maximumCount = 12
    static let symbols = ["briefcase.fill", "house.fill", "moon.stars.fill", "sun.max.fill", "book.fill",
                          "figure.run", "airplane", "music.note", "gamecontroller.fill", "leaf.fill"]

    private enum Key {
        static let modes = "quietModes"
        static let choice = "quietModeChoice"
    }

    private struct Choice: Codable, Equatable {
        /// nil is "off".
        var modeID: UUID?
        var until: Date?
    }

    private(set) var modes: [QuietMode]
    private(set) var active: QuietMode?
    /// When the mode that is on now changes by itself.
    private(set) var nextChange: Date?
    /// Apps let in with "Open anyway". Forgotten when the mode ends.
    private var allowedApps: Set<String> = []
    private var choice: Choice?
    /// Tells one night from the next, although both are the same mode.
    @ObservationIgnored private var activeSince: Date?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let calendar: Calendar

    init(defaults: UserDefaults = .standard, calendar: Calendar = .autoupdatingCurrent, now: Date = .now) {
        self.defaults = defaults
        self.calendar = calendar
        modes = Self.savedModes(in: defaults)
        choice = defaults.data(forKey: Key.choice).flatMap { try? JSONDecoder().decode(Choice.self, from: $0) }
        refresh(now: now)
    }

    /// The saved modes, for Shortcuts. Missing or unreadable data gives the starting set.
    static func savedModes(in defaults: UserDefaults = .standard) -> [QuietMode] {
        guard let data = defaults.data(forKey: Key.modes),
              let saved = try? JSONDecoder().decode([QuietMode].self, from: data) else { return starters }
        return saved.map(repaired)
    }

    /// Fixed ids, so a Shortcut made before the first edit keeps working.
    static let starters: [QuietMode] = [
        QuietMode(id: starterID(1), name: "Work", symbol: "briefcase.fill",
                  apps: ["youtube", "youtube_music", "spotify", "amazon_music", "pandora", "linkedin"],
                  calmFilters: true, asksForTime: true,
                  schedule: .init(weekdays: Set(2...6), start: 9 * 60, end: 17 * 60)),
        QuietMode(id: starterID(2), name: "Family", symbol: "house.fill",
                  apps: ["youtube", "netflix", "amazon_prime", "disney_plus", "hulu", "hbo_max", "paramount_plus",
                         "peacock", "apple_tv", "youtube_music", "spotify"],
                  calmFilters: true,
                  schedule: .init(weekdays: Set(1...7), start: 17 * 60, end: 20 * 60)),
        QuietMode(id: starterID(3), name: "Night", symbol: "moon.stars.fill",
                  apps: ["youtube_music", "spotify", "amazon_music", "pandora", "netflix", "amazon_prime",
                         "disney_plus", "hulu", "hbo_max", "apple_tv"],
                  calmFilters: true, asksForTime: true,
                  schedule: .init(weekdays: Set(1...7), start: 22 * 60, end: 6 * 60)),
        QuietMode(id: starterID(4), name: "Weekend", symbol: "sun.max.fill", apps: nil, endsFeeds: true,
                  schedule: .init(weekdays: [1, 7], start: 0, end: 0))
    ]

    private static func starterID(_ number: UInt8) -> UUID {
        UUID(uuid: (0x51, 0x46, 0x4D, 0x4F, 0x44, 0x45, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, number))
    }

    // MARK: Turning on and off

    @discardableResult
    func turnOn(_ id: UUID, now: Date = .now) -> Bool {
        guard modes.contains(where: { $0.id == id }) else { return false }
        choose(id, now: now)
        return true
    }

    func turnOff(now: Date = .now) { choose(nil, now: now) }

    /// Whether the mode that is on leaves this app out.
    func blocks(_ platformID: String) -> Bool {
        guard let active else { return false }
        return !active.includes(platformID) && !allowedApps.contains(platformID)
    }

    /// "Open anyway": lets one app in until the mode ends.
    func allow(_ platformID: String) { allowedApps.insert(platformID) }

    /// Brings `active` up to date. Called at launch, on return to the app and at `nextChange`.
    func refresh(now: Date = .now) {
        if let until = choice?.until, until <= now {
            choice = nil
            saveChoice()
        }
        let current: QuietMode?
        let since: Date?
        if let choice {
            current = modes.first { $0.id == choice.modeID }
            since = nil
        } else {
            let running = scheduled(at: now)
            current = running?.mode
            since = running?.period.start
        }
        if current?.id != active?.id || since != activeSince { allowedApps = [] }
        activeSince = since
        if active != current { active = current }
        let next = choice.map(\.until) ?? boundary(after: now)
        if nextChange != next { nextChange = next }
    }

    // MARK: Editing

    func add(now: Date = .now) -> QuietMode? {
        guard modes.count < Self.maximumCount else { return nil }
        let mode = QuietMode(name: "New mode", symbol: Self.symbols[9], apps: nil)
        modes.append(mode)
        edited(now: now)
        return mode
    }

    /// An empty name keeps the old one.
    func update(_ mode: QuietMode, now: Date = .now) {
        guard let index = modes.firstIndex(where: { $0.id == mode.id }) else { return }
        var new = Self.repaired(mode)
        if new.name.isEmpty { new.name = modes[index].name }
        guard new != modes[index] else { return }
        modes[index] = new
        edited(now: now)
    }

    func delete(_ id: UUID, now: Date = .now) {
        modes.removeAll { $0.id == id }
        if choice?.modeID == id { choice = nil }
        edited(now: now)
    }

    /// Back to first launch: the starting set, nothing on.
    func reset(now: Date = .now) {
        modes = Self.starters
        choice = nil
        defaults.removeObject(forKey: Key.modes)
        defaults.removeObject(forKey: Key.choice)
        refresh(now: now)
    }

    // MARK: Internals

    private func choose(_ id: UUID?, now: Date) {
        // "Off" with nothing scheduled needs no record.
        let until = boundary(after: now)
        choice = id == nil && scheduled(at: now) == nil ? nil : Choice(modeID: id, until: until)
        allowedApps = []
        saveChoice()
        refresh(now: now)
    }

    private func edited(now: Date) {
        defaults.set(try? JSONEncoder().encode(modes), forKey: Key.modes)
        // The choice lasts until the next start or end of the schedules as they are now.
        choice?.until = boundary(after: now)
        saveChoice()
        refresh(now: now)
    }

    private func saveChoice() {
        if let choice { defaults.set(try? JSONEncoder().encode(choice), forKey: Key.choice) }
        else { defaults.removeObject(forKey: Key.choice) }
    }

    /// The first mode in the list wins where two schedules overlap.
    private func scheduled(at date: Date) -> (mode: QuietMode, period: DateInterval)? {
        for mode in modes {
            // `DateInterval.contains` includes its end, and a period has ended at its end.
            if let period = periods(of: mode, around: date).last(where: { $0.start <= date && date < $0.end }) {
                return (mode, period)
            }
        }
        return nil
    }

    private func boundary(after date: Date) -> Date? {
        modes.flatMap { periods(of: $0, around: date) }
            .flatMap { [$0.start, $0.end] }
            .filter { $0 > date }
            .min()
    }

    /// Every scheduled period from the day before `date` to a week after it, in order.
    private func periods(of mode: QuietMode, around date: Date) -> [DateInterval] {
        guard mode.isScheduled else { return [] }
        let schedule = mode.schedule
        let today = calendar.startOfDay(for: date)
        return (-1...8).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  schedule.weekdays.contains(calendar.component(.weekday, from: day)),
                  let lastDay = calendar.date(byAdding: .day, value: schedule.end > schedule.start ? 0 : 1, to: day),
                  let start = time(schedule.start, on: day), let end = time(schedule.end, on: lastDay),
                  end > start else { return nil }
            return DateInterval(start: start, end: end)
        }
    }

    /// The clock time on that day, also when the clocks change.
    private func time(_ minutes: Int, on day: Date) -> Date? {
        calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day)
    }

    private static func repaired(_ mode: QuietMode) -> QuietMode {
        var mode = mode
        mode.name = String(mode.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(QuietMode.maximumNameLength))
        if !symbols.contains(mode.symbol) { mode.symbol = "leaf.fill" }
        mode.schedule.weekdays.formIntersection(1...7)
        mode.schedule.start = min(max(0, mode.schedule.start), 24 * 60 - 1)
        mode.schedule.end = min(max(0, mode.schedule.end), 24 * 60 - 1)
        return mode
    }
}
