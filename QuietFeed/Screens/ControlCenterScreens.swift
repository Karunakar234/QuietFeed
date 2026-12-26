import Charts
import SwiftData
import SwiftUI

struct BlockingScreen: View {
    @Environment(FocusSessionStore.self) private var focus
    @State private var notificationMessage: String?

    var body: some View {
        GlassScreen(
            title: "Blocking",
            subtitle: "Local Focus controls for platforms opened inside QuietFeed.",
            symbol: "hand.raised.fill"
        ) {
            BlockingProtectionCard()
            BlockingSessionControls(notificationMessage: $notificationMessage)
            BlockingScopeCard()
        }
    }
}

private struct BlockingProtectionCard: View {
    @Environment(FocusSessionStore.self) private var focus

    private var stateTitle: String {
        if !focus.isEnabled { return "Disabled" }
        if focus.isActive { return "Active" }
        if focus.isPaused { return "Paused" }
        return "Ready"
    }

    var body: some View {
        ObsidianGlassCard {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s16) { BlockingStatusContent(title: stateTitle) }
                VStack(alignment: .leading, spacing: Space.s16) { BlockingStatusContent(title: stateTitle) }
            }
        }
    }
}

private struct BlockingStatusContent: View {
    @Environment(FocusSessionStore.self) private var focus
    let title: String

    var body: some View {
        SapphireShieldHero(progress: focus.isActive ? 1 : (focus.isEnabled ? 0.35 : 0), active: focus.isActive)



        VStack(alignment: .leading, spacing: Space.s4) {
            Text("Protection \(title)").font(.title3.bold()).foregroundStyle(ObsidianGlass.primaryText)
            Text(focus.isActive ? "Platform opening is paused for this Focus session." :
                    "Ready to pause platform opening during a timed Focus session.")
                .font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
            Label("Inside QuietFeed only", systemImage: "iphone")
                .font(.caption.weight(.semibold)).foregroundStyle(ObsidianGlass.cyan)
        }
    }
}

private struct BlockingSessionControls: View {
    @Environment(FocusSessionStore.self) private var focus
    @Binding var notificationMessage: String?

    var body: some View {
        GlassSectionCard("Session controls", symbol: "timer") {
            ToggleRow(title: "Block QuietFeed platforms",
                      subtitle: "Stops platform launchers while a Focus session is active.",
                      isOn: Binding(get: { focus.blocksPlatforms }, set: { focus.blocksPlatforms = $0 }))

            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s8) { durationButtons }
                VStack(spacing: Space.s8) { durationButtons }
            }

            if focus.isActive {
                Button("Pause session", systemImage: "pause.fill") { focus.pause() }
                    .buttonStyle(.app(.secondary, .md))
                Button("End focus session", role: .destructive) { focus.stop() }
                    .buttonStyle(.app(.danger, .md))
            } else if focus.isPaused {
                Button("Resume session", systemImage: "play.fill") { Task { await focus.resume() } }
                    .buttonStyle(.app(.primary, .md))
                Button("End focus session", role: .destructive) { focus.stop() }
                    .buttonStyle(.app(.danger, .md))
            }

            ToggleRow(title: "Completion alert", subtitle: "Ask iOS to notify you when the session finishes.",
                      isOn: Binding(get: { focus.completionNotifications }, set: updateNotification))
            if let notificationMessage {
                Text(notificationMessage).font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
            }
        }
    }

    @ViewBuilder private var durationButtons: some View {
        ForEach([15, 25, 50], id: \.self) { minutes in
            Button("\(minutes) min") { Task { await focus.start(minutes: minutes) } }
                .buttonStyle(.app(.secondary, .sm))
        }
    }

    private func updateNotification(_ enabled: Bool) {
        Task {
            let accepted = await focus.setNotificationsEnabled(enabled)
            if enabled && !accepted { notificationMessage = "Notifications are disabled in system settings." }
        }
    }
}

private struct BlockingScopeCard: View {
    var body: some View {
        GlassSectionCard("Protection scope", symbol: "info.circle") {
            Label("Timed platform blocking", systemImage: "checkmark.circle.fill")
                .labelStyle(SapphireCheckLabelStyle())
            Label("Local notification support", systemImage: "checkmark.circle.fill")
                .labelStyle(SapphireCheckLabelStyle())
            Label("Provider apps and system-wide websites are not blocked", systemImage: "minus.circle")
                .foregroundStyle(ObsidianGlass.secondaryText)
            Text("QuietFeed does not record page titles, URLs, or sensitive content in a blocking activity log.")
                .font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
        }
    }
}

struct StatsScreen: View {
    private enum Range: String, CaseIterable, Identifiable {
        case today = "Today", week = "Week", month = "Month", all = "All Time"
        var id: Self { self }
    }

    @Environment(WeeklyInsightsStore.self) private var insights
    @Environment(UsageStore.self) private var usage
    @Environment(RuleStore.self) private var ruleStore
    @Query private var savedItems: [WatchLaterItem]
    @State private var range: Range = .week
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var startDate: Date {
        let calendar = Calendar.current
        switch range {
        case .today: return calendar.startOfDay(for: .now)
        case .week: return calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        case .month: return calendar.dateInterval(of: .month, for: .now)?.start ?? .now
        case .all: return usage.records.map(\.startedAt).min() ?? .now
        }
    }
    private func metricLabel(_ metric: ProviderAdMetric) -> String {
        switch metric {
        case .detected: "Detected breaks"
        case .ended: "Breaks ended"
        case .skipAttempt: "Skip attempts"
        case .skipUnconfirmed: "Skip not confirmed"
        case .noSkipAvailable: "No enabled Skip"
        case .concealRequested: "Conceal requested"
        case .hidden: "Filtered items"
        }
    }

    private var records: [PlatformUsageRecord] { usage.records.filter { $0.endedAt >= startDate } }
    private var total: TimeInterval { usage.duration(since: startDate) }
    private var platformRows: [PlatformUsageSummary] {
        ruleStore.platforms.compactMap { platform in
            let matching = records.filter { $0.platformID == platform.id }
            let duration = matching.reduce(0) { $0 + $1.duration }
            guard duration > 0 else { return nil }
            return PlatformUsageSummary(id: platform.id, name: platform.name, duration: duration, sessions: matching.count)
        }.sorted { $0.duration > $1.duration }
    }
    private var dailyRows: [DailyUsageSummary] {
        let calendar = Calendar.current
        return Dictionary(grouping: records) { calendar.startOfDay(for: $0.startedAt) }
            .map { DailyUsageSummary(date: $0.key, duration: $0.value.reduce(0) { $0 + $1.duration }) }
            .sorted { $0.date < $1.date }
    }

    /// The daily chart's date range: the whole selected week or month (and at least a week for All Time), so a
    /// single recorded day isn't stretched into an hourly axis (seen in the simulator pass).
    private var chartDomain: ClosedRange<Date> {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let end = calendar.date(byAdding: .day, value: 1, to: today) ?? .now
        var start = calendar.startOfDay(for: startDate)
        if range == .all {
            let weekBack = calendar.date(byAdding: .day, value: -6, to: today) ?? today
            start = min(dailyRows.first?.date ?? today, weekBack)
        }
        return start...max(start, end)
    }

    var body: some View {
        GlassScreen(title: "Stats", subtitle: "Private activity measured only while platforms are open in QuietFeed.",
                    symbol: "chart.bar.fill") {
            Picker("Time range", selection: $range) {
                ForEach(Range.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Statistics time range")

            // One column at accessibility sizes: two columns hyphenated the tile titles at AX3 (simulator pass).
            LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 300 : 145), spacing: Space.s12)],
                      spacing: Space.s12) {
                ObsidianMetricCard(title: "Usage", value: Duration.seconds(total).formatted(.time(pattern: .hourMinute)), symbol: "hourglass")
                ObsidianMetricCard(title: "Sessions", value: records.count.formatted(), symbol: "rectangle.stack")
                ObsidianMetricCard(title: "Saved", value: savedItems.count.formatted(), symbol: "bookmark.fill")
                ObsidianMetricCard(title: "Filtered this week", value: insights.totalHidden.formatted(), symbol: "line.3.horizontal.decrease.circle")
            }

            GlassSectionCard("Daily usage", symbol: "chart.xyaxis.line") {
                if dailyRows.isEmpty {
                    Text("No usage recorded for this range.").font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
                } else {
                    Chart(dailyRows) { row in
                        BarMark(x: .value("Day", row.date, unit: .day), y: .value("Minutes", row.duration / 60))
                            .foregroundStyle(SapphireChart.barFill)
                            .clipShape(.rect(cornerRadius: 5))
                            .accessibilityLabel(row.date.formatted(.dateTime.weekday(.wide).month().day()))
                            .accessibilityValue(Duration.seconds(row.duration).formatted(.time(pattern: .hourMinute)))
                    }
                    // Fewer labels at accessibility sizes, where the default count overlapped (AX3 simulator pass).
                    .chartXAxis {
                        AxisMarks(values: .automatic(desiredCount: dynamicTypeSize.isAccessibilitySize ? 3 : 6)) { _ in
                            // Day numbers only at accessibility sizes; "Dec 20" labels still ran together at AX3.
                            if dynamicTypeSize.isAccessibilitySize {
                                AxisValueLabel(format: .dateTime.day()).foregroundStyle(ObsidianGlass.secondaryText)
                            } else {
                                AxisValueLabel().foregroundStyle(ObsidianGlass.secondaryText)
                            }
                        }
                    }
                    .chartYAxis {
                        AxisMarks(values: .automatic(desiredCount: dynamicTypeSize.isAccessibilitySize ? 3 : 5)) { _ in
                            AxisGridLine().foregroundStyle(ObsidianGlass.hairline)
                            AxisValueLabel().foregroundStyle(ObsidianGlass.secondaryText)
                        }
                    }
                    .chartXScale(domain: chartDomain)
                    .frame(minHeight: 190)
                    .chartYAxisLabel("Minutes")
                    .accessibilityLabel("Daily QuietFeed usage")
                }
            }

            GlassSectionCard("Platform breakdown", symbol: "square.grid.2x2") {
                if platformRows.isEmpty {
                    Text("Open a platform to begin recording local usage.")
                        .font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
                } else {
                    ForEach(platformRows) { row in
                        PlatformUsageRow(row: row, total: total)
                    }
                }
            }

            GlassSectionCard("Ad activity this week", symbol: "shield") {
                Text("Observed events, not verified ad removals. Filtered items can include non-ad content.")
                    .font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
                let rows = ruleStore.platforms.filter { platform in
                    ProviderAdMetric.allCases.contains { insights.adCount($0, platformID: platform.id) > 0 }
                }
                if rows.isEmpty {
                    Text("No ad activity recorded yet.").font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
                }
                ForEach(rows) { platform in
                    VStack(alignment: .leading, spacing: Space.s4) {
                        Text(platform.name).font(.headline)
                        ForEach(ProviderAdMetric.allCases, id: \.self) { metric in
                            let count = insights.adCount(metric, platformID: platform.id)
                            if count > 0 {
                                LabeledContent(metricLabel(metric), value: count.formatted()).font(.footnote)
                            }
                        }
                    }
                }
            }

            if let top = platformRows.first {
                GlassSectionCard("Local insight", symbol: "sparkles") {
                    Text("\(top.name) is your most-used platform for this range, across ^[\(top.sessions) session](inflect: true).")
                        .font(.body).foregroundStyle(ObsidianGlass.primaryText)
                }
            }

            ShareLink(item: usage.exportCSV { ruleStore.platform(id: $0)?.name ?? $0 },
                      subject: Text("QuietFeed usage export")) {
                Label("Export usage as CSV", systemImage: "square.and.arrow.up")
            }.buttonStyle(.app(.secondary, .md))
        }
        .task { insights.refresh() }
    }
}

private struct ObsidianMetricCard: View {
    let title: String
    let value: String
    let symbol: String
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s8) {
            Label(title, systemImage: symbol).font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
            Text(value).font(.title2.bold()).foregroundStyle(ObsidianGlass.primaryText)
        }
        .padding(Space.s16).frame(maxWidth: .infinity, alignment: .leading)
        .obsidianGlassSurface(cornerRadius: Radius.lg)
        .accessibilityElement(children: .combine)
    }
}

private struct PlatformUsageSummary: Identifiable {
    let id: String
    let name: String
    let duration: TimeInterval
    let sessions: Int
}

private struct DailyUsageSummary: Identifiable {
    var id: Date { date }
    let date: Date
    let duration: TimeInterval
}

private struct PlatformUsageRow: View {
    let row: PlatformUsageSummary
    let total: TimeInterval
    private var fraction: Double { total > 0 ? row.duration / total : 0 }
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            HStack(spacing: Space.s8) {
                PlatformBrandIcon(platformID: row.id, size: 24)
                Text(row.name).font(.body.weight(.medium))
                Spacer()
                Text(Duration.seconds(row.duration), format: .time(pattern: .hourMinute))
                    .font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
            }
            ProgressView(value: fraction).tint(PlatformAccentProvider.color(for: row.id))
            Text("^[\(row.sessions) session](inflect: true) · \(fraction, format: .percent.precision(.fractionLength(0)))")
                .font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }
}
