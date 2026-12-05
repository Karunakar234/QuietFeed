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
}

struct PlaybackDiagnosticEntry: Sendable {
    let outcome: PlaybackDiagnosticOutcome
    let elapsedMilliseconds: Int?
}

struct PlaybackDiagnostics: Sendable {
    let platformName: String
    var isOnline: Bool
    var enabledFilterNames: [String]
    private(set) var entries: [PlaybackDiagnosticEntry] = []

    mutating func record(_ outcome: PlaybackDiagnosticOutcome, elapsed: Duration? = nil) {
        let milliseconds = elapsed.map { duration in
            let components = duration.components
            return Int(components.seconds * 1_000 + components.attoseconds / 1_000_000_000_000_000)
        }
        entries.append(PlaybackDiagnosticEntry(outcome: outcome, elapsedMilliseconds: milliseconds))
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

struct RecoveryGeneration: Equatable, Sendable {
    private(set) var value = 0
    mutating func invalidate() { value &+= 1 }
    func isCurrent(_ captured: Int) -> Bool { captured == value }
    var current: Int { value }
}
