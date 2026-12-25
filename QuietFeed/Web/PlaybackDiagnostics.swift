import Foundation

enum PlaybackDiagnosticOutcome: String, Sendable {
    case loadStarted = "load started"
    case loadFinished = "load finished"
    case loadTimedOut = "load timed out"
    case offline = "offline"
    case retryScheduled = "retry scheduled"
    case retryStopped = "retry stopped"
    case processTerminated = "web process terminated"
    case signInFailed = "sign-in page failed"
    case buffering = "buffering"
    case playbackResumed = "playback resumed"
    case playbackPaused = "playback paused"
    case playbackFailed = "provider playback failed"
    case audioInterrupted = "audio interrupted"
    case audioInterruptionEnded = "audio interruption ended"
    case audioRouteChanged = "audio route changed"
    // Continuity (QF-247). Fixed strings only: no titles, URLs or account data.
    case resumeRequested = "automatic resume requested"
    case resumeSucceeded = "automatic resume succeeded"
    case resumeFailed = "automatic resume failed; tap Play to continue"
    case resumeBlocked = "automatic resume not allowed"
    case staleInterruptionCleared = "audio active again; interruption cleared"
    // Detail recorded after `playbackFailed`: the standard HTMLMediaElement `MediaError.code` only.
    // Only the category informs recovery guidance. Never display provider error text.
    case mediaErrorAborted = "media error: aborted (1)"
    case mediaErrorNetwork = "media error: network (2)"
    case mediaErrorDecode = "media error: decode (3)"
    case mediaErrorUnsupported = "media error: source not supported (4)"

    /// Maps a page-reported `MediaError.code`; anything outside the four standard codes is ignored.
    static func mediaError(code: Int) -> PlaybackDiagnosticOutcome? {
        switch code {
        case 1: .mediaErrorAborted
        case 2: .mediaErrorNetwork
        case 3: .mediaErrorDecode
        case 4: .mediaErrorUnsupported
        default: nil
        }
    }
}

struct PlaybackDiagnosticEntry: Sendable {
    let outcome: PlaybackDiagnosticOutcome
    let elapsedMilliseconds: Int?
    let recordedAt: Date
}

struct PlaybackDiagnostics: Sendable {
    let platformName: String
    var isOnline: Bool
    var enabledFilterNames: [String]
    private(set) var entries: [PlaybackDiagnosticEntry] = []
    /// Counts every event, including those the bounded `entries` buffer has already dropped.
    private(set) var recordCount = 0

    mutating func record(_ outcome: PlaybackDiagnosticOutcome, elapsed: Duration? = nil, at date: Date = .now) {
        recordCount &+= 1
        let milliseconds = elapsed.map { duration in
            let components = duration.components
            return Int(components.seconds * 1_000 + components.attoseconds / 1_000_000_000_000_000)
        }
        entries.append(PlaybackDiagnosticEntry(outcome: outcome, elapsedMilliseconds: milliseconds, recordedAt: date))
        if entries.count > 12 { entries.removeFirst(entries.count - 12) }
    }

    func summary(bundle: Bundle = .main, operatingSystem: OperatingSystemVersion = ProcessInfo.processInfo.operatingSystemVersion) -> String {
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        let uniqueFilters = Array(Set(enabledFilterNames)).sorted()
        let filters = uniqueFilters.isEmpty ? "None" : uniqueFilters.joined(separator: ", ")
        let events = entries.isEmpty ? "None" : entries.map { entry in
            entry.elapsedMilliseconds.map { "\(entry.outcome.rawValue) (\($0) ms)" } ?? entry.outcome.rawValue
        }.joined(separator: "\n- ")
        return """
        QuietFeed playback diagnostics
        App: \(version) (\(build))
        OS: \(operatingSystem.majorVersion).\(operatingSystem.minorVersion).\(operatingSystem.patchVersion)
        Platform: \(platformName)
        Connection: \(isOnline ? "online" : "offline")
        Enabled filters: \(filters)
        Recent outcomes:
        - \(events)

        Privacy: URLs, titles, accounts, cookies, and browsing history are not included.
        """
    }
}

/// A transient observation. The diagnostic ledger and export never receive these results.
enum PlatformPageCheck: Equatable {
    case loading, unavailable, restricted, obstructed, changed
    case snapshot([PlatformHealthReport.Row])

    var guidance: String? {
        switch self {
        case .loading: "Wait for the page to load, then check again."
        case .unavailable: "Return to the main provider page and try again."
        case .restricted: "Checks are unavailable on sensitive or unrecognized pages. Return to the provider’s main page."
        case .obstructed: "Close the website’s dialog before checking the page."
        case .changed: "The page changed. Run a new check."
        case .snapshot: nil
        }
    }

    static func evaluate(_ flags: [String: Bool], platformID: String) -> Self {
        if flags["restricted"] == true { return .restricted }
        if flags["obstructed"] == true { return .obstructed }
        let keys: Set<String> = ["search", "launcher", "video", "playing", "videoPaused", "videoNotReady", "videoEnded", "videoError", "pip", "audio", "style", "banner", "shelf"]
        guard Set(flags.keys) == keys else { return .unavailable }
        let videoStates = ["playing", "videoPaused", "videoNotReady", "videoEnded", "videoError"]
        guard videoStates.filter({ flags[$0] == true }).count == (flags["video"] == true ? 1 : 0),
              flags["pip"] != true || flags["playing"] == true else { return .unavailable }
        let features = PlatformPlaybackCapabilities.forPlatform(platformID)
        var rows: [PlatformHealthReport.Row] = []
        func add(_ id: String, _ title: String, _ value: String) {
            rows.append(.init(id: id, title: title, value: value))
        }
        add("search", "Website search", flags["search"] == true ? "Field visible" :
            (flags["launcher"] == true ? "Search button visible" : "Open the website’s search panel and check again."))
        let videoValue: String
        if flags["playing"] == true { videoValue = "Playing" }
        else if flags["videoPaused"] == true { videoValue = "Paused" }
        else if flags["videoNotReady"] == true { videoValue = "Not ready" }
        else if flags["videoError"] == true { videoValue = "Media error detected" }
        else if flags["videoEnded"] == true { videoValue = "Ended" }
        else { videoValue = "None detected" }
        add("video", "Visible video", videoValue)
        #if !os(macOS)
        if features.pictureInPicture.isAvailable {
            add("pip", "Picture in Picture", flags["playing"] != true ? "Start a visible video first." :
                (flags["pip"] == true ? "Website API detected" : "Not confirmed on this player"))
        }
        #endif
        if features.backgroundAudio.isAvailable {
            add("audio", "Unmuted playback", flags["audio"] == true ? "Detected" : "None detected")
        }
        add("style", "Filter stylesheet", flags["style"] == true ? "Present" : "Not detected")
        if flags["banner"] == true { add("banner", "Banner filter", "Hidden banner detected") }
        if flags["shelf"] == true { add("shelf", "Recommendation filter", "Hidden row detected") }
        return .snapshot(rows)
    }
}

/// Passive health for one platform, built only from observations QuietFeed already holds: this
/// recent diagnostic entries, connectivity, switch counts, and capability tiers. It contains no
/// URLs, page titles, or account data, and it never polls or creates a WebView.
struct PlatformHealthReport: Equatable {
    struct Row: Equatable, Identifiable {
        let id: String
        let title: String
        let value: String
    }

    let rows: [Row]

    /// Stop at the latest load or successful playback so old failures do not
    /// suggest repairs on a healthy page. Never pass provider error text to the UI.
    static func recoveryHint(online: Bool, entries: [PlaybackDiagnosticEntry]) -> String? {
        guard online else { return "Reconnect to the internet, then retry the page." }
        for event in entries.reversed() {
            switch event.outcome {
            case .loadStarted, .loadFinished, .playbackResumed, .resumeSucceeded: return nil
            case .resumeFailed:
                return "Playback stayed paused after an interruption. Press Play in the mini-player to continue where you left off."
            case .mediaErrorNetwork, .loadTimedOut:
                return "The connection stalled. Check your connection and retry playback."
            case .mediaErrorDecode:
                return "The player could not decode this video. Try another quality if the provider offers one."
            case .mediaErrorUnsupported:
                return "This player could not use the media source. Try the provider’s website in Safari or its app."
            case .mediaErrorAborted:
                return "Playback was interrupted. Return to the video and press Play."
            case .signInFailed:
                return "The sign-in page failed to load. Try Sign In again from the provider menu."
            case .processTerminated:
                return "The page stopped responding. Reload it when you’re ready."
            case .playbackFailed:
                return "Playback failed. Retry the title or check another video on this service."
            default: continue
            }
        }
        return nil
    }

    /// Outcomes that count as a problem in the recent entries.
    private static let errorOutcomes: Set<PlaybackDiagnosticOutcome> = [
        .loadTimedOut, .offline, .processTerminated, .playbackFailed, .signInFailed
    ]

    /// `isOnline` is nil when no page has been opened, so connectivity is unknown.
    /// `previousLaunch` holds persisted events from earlier launches. They are used only when this
    /// launch has nothing for the same question, and are labelled as such.
    static func make(
        capabilities: [PlatformCapabilities.Feature],
        filterCount: Int,
        enabledFilterCount: Int,
        isOnline: Bool?,
        entries: [PlaybackDiagnosticEntry],
        previousLaunch: [PlaybackDiagnosticEntry] = []
    ) -> PlatformHealthReport {
        func time(_ entry: PlaybackDiagnosticEntry) -> String {
            entry.recordedAt.formatted(date: .omitted, time: .shortened)
        }
        func latest(_ outcomes: Set<PlaybackDiagnosticOutcome>) -> (entry: PlaybackDiagnosticEntry, earlier: Bool)? {
            if let current = entries.last(where: { outcomes.contains($0.outcome) }) { return (current, false) }
            if let earlier = previousLaunch.last(where: { outcomes.contains($0.outcome) }) { return (earlier, true) }
            return nil
        }
        let earlierNote = { (earlier: Bool) in earlier ? " in an earlier launch" : "" }

        let connection = isOnline.map { $0 ? "Online" : "Offline" } ?? "Unknown until a page opens"
        let switches = filterCount == 0 ? "No switches" : "\(enabledFilterCount) of \(filterCount) on"
        let success = latest([.loadFinished, .playbackResumed]).map { found in
            "\(found.entry.outcome == .loadFinished ? "Page loaded" : "Playback resumed") at \(time(found.entry))\(earlierNote(found.earlier))"
        }
        let signIn = latest([.signInFailed]).map { found in "Failed at \(time(found.entry))\(earlierNote(found.earlier))" }
        let errorCount = entries.filter { errorOutcomes.contains($0.outcome) }.count
        let retries = entries.filter { $0.outcome == .retryScheduled }.count
        let implemented = capabilities.filter { $0.availability == .available }.map(\.title)
        let siteDependent = capabilities.filter { $0.availability == .dependsOnSite }.map(\.title)

        return PlatformHealthReport(rows: [
            Row(id: "connection", title: "Connection", value: connection),
            Row(id: "filters", title: "Filters", value: switches),
            Row(id: "lastSuccess", title: "Last successful operation", value: success ?? "None in recent events"),
            Row(id: "signIn", title: "Sign-in page", value: signIn ?? "No failure in recent events"),
            Row(id: "errors", title: "Observed errors", value: errorCount == 0 ? "None in recent events" : "\(errorCount) in recent events"),
            Row(id: "retries", title: "Automatic retries", value: "\(retries) in recent events"),
            Row(id: "implemented", title: "Implemented", value: implemented.isEmpty ? "None" : implemented.joined(separator: ", ")),
            Row(id: "siteDependent", title: "Depends on the site", value: siteDependent.isEmpty ? "None" : siteDependent.joined(separator: ", ")),
            Row(id: "deviceVerified", title: "Device-verified", value: "Not recorded in the app")
        ])
    }
}

/// One health event kept across launches. Only a fixed outcome name and a time are stored.
struct PersistedHealthEvent: Codable, Equatable {
    let outcome: String
    let recordedAt: Date
    let launchID: String
}

/// Per-platform, bounded history of health-relevant outcomes, kept in UserDefaults like the other
/// small recovery ledgers. Stores no URLs, titles, cookies, or account data.
struct PlatformHealthLedger {
    /// Outcomes worth keeping across launches. High-frequency playback events are left out.
    static let persistedOutcomes: Set<PlaybackDiagnosticOutcome> = [
        .loadFinished, .playbackResumed, .loadTimedOut, .offline, .retryScheduled,
        .processTerminated, .playbackFailed, .signInFailed
    ]
    /// Identifies this process, so earlier launches can be told apart from this one.
    static let launchID = UUID().uuidString
    static let retention = 12

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    private func key(_ platformID: String) -> String { "platformHealth.\(platformID)" }

    func events(for platformID: String) -> [PersistedHealthEvent] {
        guard let data = defaults.data(forKey: key(platformID)),
              let events = try? JSONDecoder().decode([PersistedHealthEvent].self, from: data) else { return [] }
        return events
    }

    /// Appends one event if its outcome is worth keeping, then trims to `retention`.
    func append(_ entry: PlaybackDiagnosticEntry, platformID: String, launchID: String = PlatformHealthLedger.launchID) {
        guard Self.persistedOutcomes.contains(entry.outcome) else { return }
        var events = events(for: platformID)
        events.append(PersistedHealthEvent(outcome: entry.outcome.rawValue, recordedAt: entry.recordedAt, launchID: launchID))
        events = Array(events.suffix(Self.retention))
        if let data = try? JSONEncoder().encode(events) { defaults.set(data, forKey: key(platformID)) }
    }

    /// Events from earlier launches, as diagnostic entries. Unrecognized outcome names are dropped.
    func previousLaunchEntries(for platformID: String, currentLaunch: String = PlatformHealthLedger.launchID) -> [PlaybackDiagnosticEntry] {
        events(for: platformID).compactMap { event in
            guard event.launchID != currentLaunch, let outcome = PlaybackDiagnosticOutcome(rawValue: event.outcome) else { return nil }
            return PlaybackDiagnosticEntry(outcome: outcome, elapsedMilliseconds: nil, recordedAt: event.recordedAt)
        }
    }
}

struct RecoveryGeneration: Equatable, Sendable {
    private(set) var value = 0
    mutating func invalidate() { value &+= 1 }
    func isCurrent(_ captured: Int) -> Bool { captured == value }
    var current: Int { value }
}
