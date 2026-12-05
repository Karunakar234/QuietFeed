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
    let recordedAt: Date
}

struct PlaybackDiagnostics: Sendable {
    let platformName: String
    var isOnline: Bool
    var enabledFilterNames: [String]
    private(set) var entries: [PlaybackDiagnosticEntry] = []

    mutating func record(_ outcome: PlaybackDiagnosticOutcome, elapsed: Duration? = nil, at date: Date = .now) {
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

    /// Outcomes that count as a problem in the recent entries.
    private static let errorOutcomes: Set<PlaybackDiagnosticOutcome> = [
        .loadTimedOut, .offline, .processTerminated, .playbackFailed, .signInFailed
    ]

    /// `isOnline` is nil when no page has been opened, so connectivity is unknown.
    static func make(
        capabilities: [PlatformCapabilities.Feature],
        filterCount: Int,
        enabledFilterCount: Int,
        isOnline: Bool?,
        entries: [PlaybackDiagnosticEntry]
    ) -> PlatformHealthReport {
        func time(_ entry: PlaybackDiagnosticEntry) -> String {
            entry.recordedAt.formatted(date: .omitted, time: .shortened)
        }
        func latest(_ outcomes: Set<PlaybackDiagnosticOutcome>) -> PlaybackDiagnosticEntry? {
            entries.last { outcomes.contains($0.outcome) }
        }

        let connection = isOnline.map { $0 ? "Online" : "Offline" } ?? "Unknown until a page opens"
        let switches = filterCount == 0 ? "No switches" : "\(enabledFilterCount) of \(filterCount) on"
        let success = latest([.loadFinished, .playbackResumed])
        let successValue = success.map { "\($0.outcome == .loadFinished ? "Page loaded" : "Playback resumed") at \(time($0))" }
            ?? "None in recent events"
        let signIn = latest([.signInFailed]).map { "Failed at \(time($0))" } ?? "No failure in recent events"
        let errorCount = entries.filter { errorOutcomes.contains($0.outcome) }.count
        let retries = entries.filter { $0.outcome == .retryScheduled }.count
        let implemented = capabilities.filter { $0.availability == .available }.map(\.title)
        let siteDependent = capabilities.filter { $0.availability == .dependsOnSite }.map(\.title)

        return PlatformHealthReport(rows: [
            Row(id: "connection", title: "Connection", value: connection),
            Row(id: "filters", title: "Filters", value: switches),
            Row(id: "lastSuccess", title: "Last successful operation", value: successValue),
            Row(id: "signIn", title: "Sign-in page", value: signIn),
            Row(id: "errors", title: "Observed errors", value: errorCount == 0 ? "None in recent events" : "\(errorCount) in recent events"),
            Row(id: "retries", title: "Automatic retries", value: "\(retries) in recent events"),
            Row(id: "implemented", title: "Implemented", value: implemented.isEmpty ? "None" : implemented.joined(separator: ", ")),
            Row(id: "siteDependent", title: "Depends on the site", value: siteDependent.isEmpty ? "None" : siteDependent.joined(separator: ", ")),
            Row(id: "deviceVerified", title: "Device-verified", value: "Not recorded in the app")
        ])
    }
}

struct RecoveryGeneration: Equatable, Sendable {
    private(set) var value = 0
    mutating func invalidate() { value &+= 1 }
    func isCurrent(_ captured: Int) -> Bool { captured == value }
    var current: Int { value }
}
