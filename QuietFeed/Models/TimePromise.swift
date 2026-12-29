import Foundation
import Observation

/// "Time promise": the person decides how long to stay as they open an app, instead of by a limit set
/// weeks ago. Off by default, chosen per platform.
///
/// Each platform is in one of these states (no stored state means the door asks):
///
///     asking ──choose──▶ open ──time is up──▶ ended ──done──▶ finished ──ask again (after a wait)──▶ asking
///       │                 ▲                     │                 └──10 minutes──▶ asking
///       └──no limit──▶ noLimit (this day)       └──extend, once (after a wait)──▶ open
///
/// Time counts only between `enter` and `leave`, and only by what `tick` sees, so an app left open in the
/// background or a clock set backwards adds nothing. Leaving early keeps the rest of the promise for ten
/// minutes; after that it is settled as kept. Everything takes an explicit `now` so it can be tested.
@MainActor
@Observable
final class TimePromiseStore {
    static let choices = [5, 15, 30]
    nonisolated static let extensionMinutes = 5
    /// How long an unfinished promise can be picked up again, and how long a finished one is remembered.
    static let returnWindow: TimeInterval = 10 * 60
    /// The pause before "5 more minutes" or a new promise can be tapped.
    static let wait: TimeInterval = 10
    static let noticeTime: TimeInterval = 60
    /// Counted time is written to disk at least this often, so a crash loses only seconds.
    private static let saveInterval: TimeInterval = 10

    private enum Key {
        static let enabled = "timePromiseEnabled"
        static let platforms = "timePromisePlatforms"
        static let states = "timePromiseStates"
        static let outcomes = "timePromiseOutcomes"
    }

    private struct Promise: Codable, Equatable {
        var minutes: Int
        var used: TimeInterval = 0
        var extended = false
        /// When the platform was last in front.
        var seenAt: Date

        var limit: TimeInterval {
            TimeInterval((minutes + (extended ? TimePromiseStore.extensionMinutes : 0)) * 60)
        }
    }

    private enum State: Codable, Equatable {
        case open(Promise)
        case ended(Promise, at: Date)
        case finished(minutes: Int, at: Date)
        case noLimit(day: Date)
    }

    /// One settled promise. Deliberately without the platform: the weekly count doesn't need it.
    private struct Outcome: Codable, Equatable {
        var date: Date
        var kept: Bool
    }

    /// A platform that is in front right now. Never stored.
    private struct Visit {
        var lastTick: Date
        /// Time not yet added to the stored promise.
        var pending: TimeInterval = 0
        /// How long the end cover has been on screen.
        var waited: TimeInterval = 0
    }

    enum Offer: Equatable {
        case unavailable
        case waiting(seconds: Int)
        case ready
    }

    /// What the platform's screen should show.
    enum Phase: Equatable {
        case off
        case asking
        case noLimit
        case running(lastMinute: Bool)
        case ended(minutes: Int, extended: Bool, more: Offer)
        case recentlyFinished(minutes: Int, again: Offer)
        /// The mode that is on leaves this app out. Set by the screen, not by this store.
        case outsideMode(name: String)

        /// Whether a cover is up and the page must stay paused.
        var holdsPage: Bool {
            switch self {
            case .asking, .ended, .recentlyFinished, .outsideMode: true
            case .off, .noLimit, .running: false
            }
        }
    }

    struct WeeklyCount: Equatable {
        var kept: Int
        var total: Int
    }

    private(set) var isEnabled: Bool
    /// The mode that is on asks for time, whether or not the person's own switch is on. Never stored.
    var isOnByMode = false {
        didSet { if oldValue && !isOnByMode && !isEnabled { Array(states.keys).forEach(abandon) } }
    }
    /// The person's own switches; anything not listed follows its category.
    private var platformChoices: [String: Bool]
    private var states: [String: State]
    private var outcomes: [Outcome]
    /// Keyed by platform because two iPad windows can each have one in front.
    @ObservationIgnored private var visits: [String: Visit] = [:]
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let calendar: Calendar

    init(defaults: UserDefaults = .standard, calendar: Calendar = .current) {
        self.defaults = defaults
        self.calendar = calendar
        isEnabled = defaults.object(forKey: Key.enabled) as? Bool ?? false
        platformChoices = defaults.dictionary(forKey: Key.platforms) as? [String: Bool] ?? [:]
        // Unreadable data is dropped: the worst outcome is being asked again.
        let decoder = JSONDecoder()
        let savedStates = defaults.data(forKey: Key.states)
            .flatMap { try? decoder.decode([String: State].self, from: $0) } ?? [:]
        states = savedStates.compactMapValues(Self.repaired)
        outcomes = defaults.data(forKey: Key.outcomes)
            .flatMap { try? decoder.decode([Outcome].self, from: $0) } ?? []
    }

    // MARK: Settings

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        defaults.set(enabled, forKey: Key.enabled)
        if !enabled && !isOnByMode { Array(states.keys).forEach(abandon) }
    }

    /// The per-platform switch, whether or not the master switch is on.
    func isSelected(_ platformID: String) -> Bool {
        platformChoices[platformID] ?? [.social, .video].contains(PlatformCategory.of(platformID))
    }

    func setSelected(_ selected: Bool, platformID: String) {
        platformChoices[platformID] = selected
        defaults.set(platformChoices, forKey: Key.platforms)
        if !selected { abandon(platformID) }
    }

    /// Whether opening this platform asks for a promise.
    func covers(_ platformID: String) -> Bool { (isEnabled || isOnByMode) && isSelected(platformID) }

    /// Back to first launch: switched off, nothing remembered.
    func reset() {
        isEnabled = false
        platformChoices = [:]
        states = [:]
        outcomes = []
        visits = [:]
        for key in [Key.enabled, Key.platforms, Key.states, Key.outcomes] { defaults.removeObject(forKey: key) }
    }

    // MARK: What to show

    func phase(for platformID: String, now: Date = .now) -> Phase {
        guard covers(platformID) else { return .off }
        guard let state = states[platformID] else { return .asking }
        let visit = visits[platformID]
        if visit == nil && isStale(state, now: now) { return .asking }
        let offer = Self.offer(waited: visit?.waited ?? 0)
        switch state {
        case .open(let promise):
            let left = promise.limit - promise.used - (visit?.pending ?? 0)
            return .running(lastMinute: left <= Self.noticeTime)
        case .ended(let promise, _):
            return .ended(minutes: promise.minutes, extended: promise.extended,
                          more: promise.extended ? .unavailable : offer)
        case .finished(let minutes, _):
            return .recentlyFinished(minutes: minutes, again: offer)
        case .noLimit(let day):
            return calendar.isDate(day, inSameDayAs: now) ? .noLimit : .asking
        }
    }

    /// Promises settled this week, including ones left behind but not yet written down.
    func weeklyCount(now: Date = .now) -> WeeklyCount {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: now) else { return WeeklyCount(kept: 0, total: 0) }
        let waiting = states.compactMap { id, state in
            visits[id] == nil && isStale(state, now: now) ? Self.outcome(of: state) : nil
        }
        let thisWeek = (outcomes + waiting).filter { $0.date >= week.start && $0.date < week.end }
        return WeeklyCount(kept: thisWeek.filter(\.kept).count, total: thisWeek.count)
    }

    // MARK: Time in front

    /// The platform came to the front of an active app.
    func enter(_ platformID: String, now: Date = .now) {
        guard covers(platformID) else { return }
        if visits[platformID] != nil { leave(platformID, now: now) }
        settle(now: now)
        visits[platformID] = Visit(lastTick: now)
    }

    /// Called about once a second while the platform is in front.
    func tick(_ platformID: String, now: Date = .now) {
        guard covers(platformID) else { return }
        // Another window may have closed the same platform.
        guard var visit = visits[platformID] else { return enter(platformID, now: now) }
        // A clock set backwards adds nothing and simply counts on from its new time.
        let elapsed = max(0, now.timeIntervalSince(visit.lastTick))
        visit.lastTick = now
        switch states[platformID] {
        case .open(var promise):
            visit.pending += elapsed
            if promise.used + visit.pending >= promise.limit {
                promise.used = promise.limit
                promise.seenAt = now
                visit.pending = 0
                visit.waited = 0
                states[platformID] = .ended(promise, at: now)
                save()
            } else if visit.pending >= Self.saveInterval {
                promise.used += visit.pending
                promise.seenAt = now
                visit.pending = 0
                states[platformID] = .open(promise)
                save()
            }
        case .ended, .finished:
            visit.waited += elapsed
        case .noLimit(let day):
            if !calendar.isDate(day, inSameDayAs: now) {
                states[platformID] = nil
                save()
            }
        case nil:
            break
        }
        visits[platformID] = visit
    }

    /// The platform is no longer in front: closed, minimized, replaced, or the app stopped being active.
    func leave(_ platformID: String, now: Date = .now) {
        guard visits[platformID] != nil else { return }
        tick(platformID, now: now)
        guard let visit = visits.removeValue(forKey: platformID),
              case .open(var promise) = states[platformID] else { return }
        promise.used += visit.pending
        promise.seenAt = now
        states[platformID] = .open(promise)
        save()
    }

    // MARK: Choices

    func choose(minutes: Int, for platformID: String, now: Date = .now) {
        guard Self.choices.contains(minutes), phase(for: platformID, now: now) == .asking else { return }
        begin(.open(Promise(minutes: minutes, seenAt: now)), for: platformID, now: now)
    }

    /// No limit until the end of the day. Nothing is counted.
    func chooseNoLimit(for platformID: String, now: Date = .now) {
        guard phase(for: platformID, now: now) == .asking else { return }
        begin(.noLimit(day: calendar.startOfDay(for: now)), for: platformID, now: now)
    }

    /// "5 more minutes": once per promise, and only after the wait.
    func extend(_ platformID: String, now: Date = .now) {
        guard case .ended(_, _, .ready) = phase(for: platformID, now: now),
              case .ended(var promise, _) = states[platformID] else { return }
        promise.extended = true
        promise.seenAt = now
        begin(.open(promise), for: platformID, now: now)
    }

    /// "I'm done" on the end cover. The caller closes the platform.
    func finish(_ platformID: String, now: Date = .now) {
        visits[platformID] = nil
        // Leaving the gentle cover keeps its original time, so looking in never prolongs it.
        guard covers(platformID), case .ended(let promise, _) = states[platformID] else { return }
        outcomes.append(Outcome(date: now, kept: !promise.extended))
        states[platformID] = .finished(minutes: promise.minutes, at: now)
        save()
    }

    /// After a recently finished promise and the wait, the door asks again.
    func askAgain(_ platformID: String, now: Date = .now) {
        guard case .recentlyFinished(_, .ready) = phase(for: platformID, now: now) else { return }
        states[platformID] = nil
        save()
    }

    // MARK: Internals

    private func begin(_ state: State, for platformID: String, now: Date) {
        settle(now: now)
        states[platformID] = state
        // Only a platform in front starts counting; the door is only ever shown there.
        if visits[platformID] != nil { visits[platformID] = Visit(lastTick: now) }
        save()
    }

    private static func offer(waited: TimeInterval) -> Offer {
        waited >= wait ? .ready : .waiting(seconds: Int((wait - waited).rounded(.up)))
    }

    /// Whether a platform that isn't in front has nothing left to come back to.
    private func isStale(_ state: State, now: Date) -> Bool {
        switch state {
        case .open(let promise): now.timeIntervalSince(promise.seenAt) >= Self.returnWindow
        case .ended(_, let date), .finished(_, let date): now.timeIntervalSince(date) >= Self.returnWindow
        case .noLimit(let day): !calendar.isDate(day, inSameDayAs: now)
        }
    }

    /// How a promise counts once it is over. Finished ones were counted at "I'm done".
    private static func outcome(of state: State) -> Outcome? {
        switch state {
        case .open(let promise): Outcome(date: promise.seenAt, kept: !promise.extended)
        case .ended(let promise, let date): Outcome(date: date, kept: !promise.extended)
        case .finished, .noLimit: nil
        }
    }

    /// Writes down what was left behind. Dates in the future mean the clock was set back; they are moved
    /// to now, so nobody waits longer than the window.
    private func settle(now: Date) {
        for (id, state) in states where visits[id] == nil {
            if isStale(state, now: now) {
                if let outcome = Self.outcome(of: state) { outcomes.append(outcome) }
                states[id] = nil
                continue
            }
            switch state {
            case .open(var promise) where promise.seenAt > now:
                promise.seenAt = now
                states[id] = .open(promise)
            case .ended(let promise, let date) where date > now:
                states[id] = .ended(promise, at: now)
            case .finished(let minutes, let date) where date > now:
                states[id] = .finished(minutes: minutes, at: now)
            default:
                break
            }
        }
        // Only this week is ever shown, so older outcomes are not kept.
        if let week = calendar.dateInterval(of: .weekOfYear, for: now) {
            outcomes.removeAll { $0.date < week.start }
        }
        save()
    }

    /// Switching the feature off drops an unfinished promise uncounted, unless its extension was already used.
    private func abandon(_ platformID: String) {
        if let state = states[platformID], let outcome = Self.outcome(of: state), !outcome.kept {
            outcomes.append(outcome)
        }
        states[platformID] = nil
        visits[platformID] = nil
        save()
    }

    private static func repaired(_ state: State) -> State? {
        switch state {
        case .open(var promise):
            guard choices.contains(promise.minutes) else { return nil }
            promise.used = min(max(0, promise.used), promise.limit)
            return .open(promise)
        case .ended(let promise, _):
            return choices.contains(promise.minutes) ? state : nil
        case .finished(let minutes, _):
            return choices.contains(minutes) ? state : nil
        case .noLimit:
            return state
        }
    }

    private func save() {
        let encoder = JSONEncoder()
        defaults.set(try? encoder.encode(states), forKey: Key.states)
        defaults.set(try? encoder.encode(outcomes), forKey: Key.outcomes)
    }
}
