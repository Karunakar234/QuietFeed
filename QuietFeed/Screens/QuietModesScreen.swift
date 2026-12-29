import SwiftData
import SwiftUI

/// Applies the mode that is on to the stores that act on it, and moves on when a schedule starts or ends.
struct QuietModeRunner: ViewModifier {
    @Environment(QuietModeStore.self) private var modes
    @Environment(RuleStore.self) private var ruleStore
    @Environment(TimePromiseStore.self) private var promises
    @Environment(FeedEndSettings.self) private var feedEnd
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: modes.active, initial: true) { _, mode in
                let filters = mode?.calmFilters ?? false
                let time = mode?.asksForTime ?? false
                let feeds = mode?.endsFeeds ?? false
                if ruleStore.addsCalmFilters != filters { ruleStore.addsCalmFilters = filters }
                if promises.isOnByMode != time { promises.isOnByMode = time }
                if feedEnd.isOnByMode != feeds { feedEnd.isOnByMode = feeds }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { modes.refresh() }
            }
            .task(id: modes.nextChange) {
                // A sleep can end a moment early, so check again until the change has happened.
                while let next = modes.nextChange, !Task.isCancelled {
                    do { try await Task.sleep(for: .seconds(max(1, next.timeIntervalSinceNow))) } catch { return }
                    modes.refresh()
                }
            }
    }
}

/// Home's one-tap switch between modes.
struct QuietModeMenu: View {
    @Environment(QuietModeStore.self) private var modes

    var body: some View {
        Menu {
            ForEach(modes.modes) { mode in
                Toggle(isOn: Binding(
                    get: { modes.active?.id == mode.id },
                    set: { isOn in if isOn { modes.turnOn(mode.id) } else { modes.turnOff() } }
                )) {
                    Label(mode.name, systemImage: mode.symbol)
                }
            }
            if modes.active != nil {
                Divider()
                Button("Turn mode off", systemImage: "xmark.circle") { modes.turnOff() }
            }
        } label: {
            HStack(spacing: Space.s4) {
                if let active = modes.active {
                    Label(active.name, systemImage: active.symbol)
                } else {
                    Label("Modes", systemImage: "circle.lefthalf.filled")
                }
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(modes.active == nil ? ObsidianGlass.secondaryText : ObsidianGlass.cyan)
            .padding(.horizontal, Space.s8)
            .frame(minHeight: Layout.minTap)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Mode")
        .accessibilityValue(modes.active.map { Text(verbatim: $0.name) } ?? Text("Off"))
    }
}

/// Settings › Focus › Modes.
struct QuietModesScreen: View {
    @Environment(QuietModeStore.self) private var modes

    var body: some View {
        Form {
            ThemedSection(
                "Now",
                footer: "A mode shows only its apps and can add calm on top of your own settings. Turn it off and everything is as you left it."
            ) {
                if let active = modes.active {
                    VStack(alignment: .leading, spacing: Space.s4) {
                        Label("\(active.name) is on", systemImage: active.symbol)
                        if let until = modes.nextChange {
                            Text("Until \(until.formatted(date: .omitted, time: .shortened))")
                                .font(TypeRole.footnote)
                                .foregroundStyle(ObsidianGlass.secondaryText)
                        }
                    }
                    Button("Turn Off") { modes.turnOff() }
                } else {
                    Text("No mode is on")
                        .foregroundStyle(ObsidianGlass.secondaryText)
                }
            }

            ThemedSection("Your Modes", footer: "If two schedules overlap, the mode higher in this list is used.") {
                ForEach(modes.modes) { mode in
                    NavigationLink {
                        QuietModeEditor(mode: mode)
                    } label: {
                        VStack(alignment: .leading, spacing: Space.s4) {
                            Label(mode.name, systemImage: mode.symbol)
                            Text(summary(of: mode))
                                .font(TypeRole.footnote)
                                .foregroundStyle(ObsidianGlass.secondaryText)
                        }
                    }
                }
                Button("Add Mode", systemImage: "plus") { _ = modes.add() }
                    .disabled(modes.modes.count >= QuietModeStore.maximumCount)
            }

            ThemedSection("Good to Know") {
                Text("Modes are for you, not a lock: anyone using QuietFeed can change them. To limit what children can watch, use Approved Channels.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(ObsidianGlass.secondaryText)
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, UnifiedFooterMetrics.scrollContentClearance, for: .scrollContent)
        .background { ObsidianGlassBackground() }
        .navigationTitle("Modes")
    }

    private func summary(of mode: QuietMode) -> String {
        var parts = [mode.apps.map { String(localized: "\($0.count) apps") } ?? String(localized: "All apps")]
        if mode.calmFilters { parts.append(String(localized: "calm filters")) }
        if mode.endsFeeds { parts.append(String(localized: "feeds end")) }
        if mode.asksForTime { parts.append(String(localized: "asks for time")) }
        if mode.isScheduled { parts.append(String(localized: "scheduled")) }
        return parts.formatted(.list(type: .and, width: .narrow))
    }
}

private struct QuietModeEditor: View {
    @State var mode: QuietMode
    @Environment(QuietModeStore.self) private var modes
    @Environment(RuleStore.self) private var ruleStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @Query(sort: \PlatformSetting.sortOrder) private var settings: [PlatformSetting]
    @State private var isDeleting = false

    /// Apps on Home, plus any the mode already names.
    private var platforms: [Platform] {
        settings.filter { $0.isEnabled || mode.apps?.contains($0.platformID) == true }
            .compactMap { ruleStore.platform(id: $0.platformID) }
    }

    var body: some View {
        Form {
            ThemedSection("Name") {
                TextField("Name", text: $mode.name)
                    .submitLabel(.done)
                Picker("Icon", selection: $mode.symbol) {
                    ForEach(QuietModeStore.symbols, id: \.self) { symbol in
                        Image(systemName: symbol).tag(symbol)
                    }
                }
            }

            ThemedSection("Adds", footer: "Time Promise asks in the apps you chose in its own settings.") {
                Toggle("Calm filters", isOn: $mode.calmFilters)
                Text("Hides Shorts, Reels, Explore and suggestions where QuietFeed can.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(ObsidianGlass.secondaryText)
                Toggle("Ask how long I want", isOn: $mode.asksForTime)
                Toggle("Feeds that end", isOn: $mode.endsFeeds)
            }

            ThemedSection("Apps", footer: "Other apps leave Home while this mode is on. You can still open one from a link or widget.") {
                Toggle("All apps", isOn: Binding(
                    get: { mode.apps == nil },
                    set: { mode.apps = $0 ? nil : Set(platforms.map(\.id)) }
                ))
                if mode.apps != nil {
                    ForEach(platforms) { platform in
                        Toggle(platform.name, isOn: Binding(
                            get: { mode.includes(platform.id) },
                            set: { isOn in
                                if isOn { mode.apps?.insert(platform.id) } else { mode.apps?.remove(platform.id) }
                            }
                        ))
                    }
                }
            }

            ThemedSection("Schedule", footer: "Turning a mode on or off yourself always wins until the next scheduled change.") {
                Toggle("Turn on by itself", isOn: $mode.isScheduled)
                if mode.isScheduled {
                    DatePicker("From", selection: time(\.start), displayedComponents: .hourAndMinute)
                    DatePicker("To", selection: time(\.end), displayedComponents: .hourAndMinute)
                    ForEach(weekdays, id: \.self) { day in
                        Toggle(calendar.weekdaySymbols[day - 1], isOn: Binding(
                            get: { mode.schedule.weekdays.contains(day) },
                            set: { isOn in
                                if isOn { mode.schedule.weekdays.insert(day) } else { mode.schedule.weekdays.remove(day) }
                            }
                        ))
                    }
                }
            }

            ThemedSection("Delete") {
                Button("Delete Mode", role: .destructive) { isDeleting = true }
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, UnifiedFooterMetrics.scrollContentClearance, for: .scrollContent)
        .background { ObsidianGlassBackground() }
        .navigationTitle(Text(verbatim: mode.name))
        .onChange(of: mode) { _, new in modes.update(new) }
        .confirmationDialog("Delete this mode?", isPresented: $isDeleting, titleVisibility: .visible) {
            Button("Delete Mode", role: .destructive) {
                modes.delete(mode.id)
                dismiss()
            }
        }
    }

    /// In the order the person's calendar starts the week.
    private var weekdays: [Int] { (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 } }

    private func time(_ part: WritableKeyPath<QuietMode.Schedule, Int>) -> Binding<Date> {
        Binding {
            let minutes = mode.schedule[keyPath: part]
            return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            mode.schedule[keyPath: part] = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
        }
    }
}

#if DEBUG
#Preview("Modes") {
    NavigationStack { QuietModesScreen() }.previewEnvironment()
}
#endif
