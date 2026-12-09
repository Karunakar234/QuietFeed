import SwiftData
import SwiftUI

/// One switch per bundled capability. Presets only modify existing RuleStore switches and never
/// imply unsupported system-wide filtering.
struct FiltersScreen: View {
    @Environment(RuleStore.self) private var ruleStore
    @Environment(\.modelContext) private var context
    @Query(sort: \PlatformSetting.sortOrder) private var settings: [PlatformSetting]
    @AppStorage("showFocusModeCard") private var showFocusModeCard = true
    @AppStorage(WebModel.primeAdModeKey) private var primeAdMode = WebModel.defaultPrimeAdMode.rawValue
    @State private var query = ""
    @State private var presetToPreview: FilterPresetKind?

    private var activeSettings: [PlatformSetting] { settings.filter(\.isEnabled) }
    private var enabledFilterCount: Int {
        activeSettings.reduce(0) { result, setting in
            result + ruleStore.toggles(for: setting.platformID).count { toggle in
                setting.ruleToggles[toggle.key] ?? toggle.defaultOn
            }
        }
    }
    private var filteredSettings: [PlatformSetting] {
        guard !query.isEmpty else { return activeSettings }
        return activeSettings.filter { setting in
            let name = ruleStore.platform(id: setting.platformID)?.name ?? setting.platformID
            return name.localizedStandardContains(query)
                || ruleStore.toggles(for: setting.platformID).contains { $0.title.localizedStandardContains(query) }
        }
    }
    private var quickControls: [FilterQuickControl] {
        ["hide_shorts", "hide_reels", "hide_suggested", "clean_player_controls", "hide_upsells"].compactMap { key in
            activeSettings.lazy.compactMap { setting -> FilterQuickControl? in
                guard let toggle = ruleStore.toggles(for: setting.platformID).first(where: { $0.key == key }) else { return nil }
                return FilterQuickControl(setting: setting, toggle: toggle,
                    platformName: ruleStore.platform(id: setting.platformID)?.name ?? setting.platformID)
            }.first
        }
    }

    private var primeAdModeDetail: String {
        switch WebModel.PrimeAdMode(rawValue: primeAdMode) ?? WebModel.defaultPrimeAdMode {
        case .standard: return "Presses Prime's Skip button when one appears. Other ads play normally."
        case .conceal: return "Detected ads still play behind a cover in QuietFeed's inline and in-app mini-player views. System fullscreen and Picture in Picture may show ads; return to inline playback for the cover. Audio may continue. Ads are not removed."
        case .strict: return "Detected ads without Skip are paused once when possible, with a choice to leave or watch them."
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: Space.s16) {
                    FilterOverviewCard(enabledCount: enabledFilterCount, platformCount: activeSettings.count)
                    GlassSectionCard("Home", symbol: "house") {
                        ToggleRow(title: "Show Focus Mode card", subtitle: "Controls only the Focus card on Home.",
                                  isOn: $showFocusModeCard)
                    }
                    GlassSectionCard("Prime Video ads", symbol: "rectangle.slash") {
                        VStack(alignment: .leading, spacing: Space.s8) {
                            Picker("Prime Video ads", selection: $primeAdMode) {
                                ForEach(WebModel.PrimeAdMode.allCases) { Text($0.title).tag($0.rawValue) }
                            }
                            .pickerStyle(.segmented)
                            Text("Requires Prime Video → Skip ads to be enabled. Saved mode choices are preserved.")
                                .font(TypeRole.footnote)
                                .foregroundStyle(ObsidianGlass.secondaryText)
                            Text(primeAdModeDetail)
                                .font(TypeRole.footnote)
                                .foregroundStyle(ObsidianGlass.secondaryText)
                        }
                    }
                    if !quickControls.isEmpty {
                        GlassSectionCard("Quick controls", symbol: "slider.horizontal.3") {
                            ForEach(quickControls) { control in
                                FilterToggleRow(setting: control.setting, toggle: control.toggle,
                                                platformName: control.platformName)
                            }
                        }
                    }
                    FilterPresetsCard { presetToPreview = $0 }
                    if activeSettings.isEmpty {
                        GlassEmptyState(symbol: "line.3.horizontal.decrease.circle", title: "No Platforms Enabled",
                                        message: "Turn on a platform in Settings to configure its filters.")
                    } else if filteredSettings.isEmpty {
                        GlassEmptyState(symbol: "magnifyingglass", title: "No Filter Matches",
                                        message: "Try another platform or filter name.")
                    } else {
                        ForEach(filteredSettings) { FilterPlatformCard(setting: $0) }
                    }
                }
                .padding(.horizontal, Layout.screenPadding)
                .padding(.vertical, Space.s16)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .background { ObsidianGlassBackground() }
            .navigationTitle("Filters")
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Platforms and filters")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Filter options", systemImage: "ellipsis.circle") {
                        Button("Restore all defaults", systemImage: "arrow.counterclockwise") {
                            activeSettings.forEach(ruleStore.restoreDefaults)
                            try? context.save()
                        }
                    }
                    .labelStyle(.iconOnly)
                    .accessibilityLabel("Filter options")
                }
            }
        }
        .confirmationDialog(presetToPreview?.rawValue ?? "Apply preset?",
            isPresented: Binding(get: { presetToPreview != nil }, set: { if !$0 { presetToPreview = nil } }),
            titleVisibility: .visible) {
            if let presetToPreview { Button("Apply \(presetToPreview.rawValue)") { apply(presetToPreview) } }
            Button("Cancel", role: .cancel) { presetToPreview = nil }
        } message: {
            if let presetToPreview {
                Text("\(presetToPreview.detail) Only enabled platforms change; saved content and browser sessions are untouched.")
            }
        }
    }

    private func apply(_ preset: FilterPresetKind) {
        for setting in activeSettings {
            let toggles = ruleStore.toggles(for: setting.platformID)
            setting.ruleToggles = FilterPresetLogic.values(for: preset, toggles: toggles)
        }
        try? context.save()
        presetToPreview = nil
    }
}

private struct FilterQuickControl: Identifiable {
    var id: String { "\(setting.platformID):\(toggle.key)" }
    let setting: PlatformSetting
    let toggle: RuleToggle
    let platformName: String
}

private struct FilterOverviewCard: View {
    let enabledCount: Int
    let platformCount: Int
    var body: some View {
        ObsidianGlassCard {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s16) {
                    FilterOverviewContent(enabledCount: enabledCount, platformCount: platformCount)
                }
                VStack(alignment: .leading, spacing: Space.s12) {
                    FilterOverviewContent(enabledCount: enabledCount, platformCount: platformCount)
                }
            }
        }
    }
}

private struct FilterOverviewContent: View {
    let enabledCount: Int
    let platformCount: Int

    var body: some View {
        Label("Filtering Active", systemImage: enabledCount > 0 ? "checkmark.shield.fill" : "shield.slash")
            .font(.headline).foregroundStyle(enabledCount > 0 ? ObsidianGlass.cyan : ObsidianGlass.secondaryText)
        Spacer(minLength: 0)
        metric("Enabled", enabledCount)
        metric("Platforms", platformCount)
    }
    private func metric(_ title: String, _ value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value, format: .number).font(.title2.bold()).foregroundStyle(ObsidianGlass.primaryText)
            Text(title).font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
        }.accessibilityElement(children: .combine)
    }
}

private struct FilterPresetsCard: View {
    let select: (FilterPresetKind) -> Void
    var body: some View {
        GlassSectionCard("Filter presets", symbol: "wand.and.stars") {
            Text("Preview a preset before it changes existing platform switches.")
                .font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
            ForEach(FilterPresetKind.allCases) { preset in
                Button { select(preset) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.rawValue).font(.body.weight(.medium))
                            Text(preset.detail).font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").accessibilityHidden(true)
                    }.contentShape(Rectangle())
                }
                .buttonStyle(.plain).frame(minHeight: Layout.minTap)
            }
        }
    }
}

struct FilterPlatformCard: View {
    let setting: PlatformSetting
    @Environment(RuleStore.self) private var ruleStore
    @State private var isExpanded = false
    private var platformName: String { ruleStore.platform(id: setting.platformID)?.name ?? setting.platformID }
    private var toggles: [RuleToggle] { ruleStore.toggles(for: setting.platformID) }
    private var enabledCount: Int { toggles.count { setting.ruleToggles[$0.key] ?? $0.defaultOn } }
    var body: some View {
        ObsidianGlassCard {
            DisclosureGroup(isExpanded: $isExpanded) {
                VStack(spacing: Space.s8) {
                    ForEach(toggles) { toggle in
                        FilterToggleRow(setting: setting, toggle: toggle, platformName: platformName)
                    }
                    Button("Restore \(platformName) defaults", systemImage: "arrow.counterclockwise") {
                        ruleStore.restoreDefaults(for: setting)
                    }
                    .buttonStyle(.app(.secondary, .sm)).disabled(setting.ruleToggles.isEmpty)
                }.padding(.top, Space.s12)
            } label: {
                HStack(spacing: Space.s12) {
                    PlatformBrandIcon(platformID: setting.platformID, size: 34)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(platformName).font(.headline)
                        Text("\(enabledCount) of \(toggles.count) enabled")
                            .font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
                    }
                    Spacer()
                    Text(enabledCount > 0 ? "Active" : "Disabled")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(enabledCount > 0 ? ObsidianGlass.cyan : ObsidianGlass.secondaryText)
                }
            }.tint(ObsidianGlass.cyan)
        }
    }
}

struct FilterToggleRow: View {
    let setting: PlatformSetting
    let toggle: RuleToggle
    let platformName: String
    var body: some View {
        Toggle(isOn: Binding(get: { setting.ruleToggles[toggle.key] ?? toggle.defaultOn },
                             set: { setting.ruleToggles[toggle.key] = $0 })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(toggle.title).font(.body)
                if let detail = toggle.detail {
                    Text(detail).font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
                }
            }
        }
        .tint(ObsidianGlass.cyan).frame(minHeight: Layout.minTap)
        .accessibilityHint("\(platformName) filter")
    }
}

/// Kept for the in-browser platform filter sheet.
struct FilterPlatformSection: View {
    let setting: PlatformSetting
    @Environment(RuleStore.self) private var ruleStore
    var body: some View {
        ThemedSection(verbatim: ruleStore.platform(id: setting.platformID)?.name ?? setting.platformID) {
            ForEach(ruleStore.toggles(for: setting.platformID)) { toggle in
                FilterToggleRow(setting: setting, toggle: toggle,
                    platformName: ruleStore.platform(id: setting.platformID)?.name ?? setting.platformID)
            }
            Button("Restore defaults", systemImage: "arrow.counterclockwise") {
                ruleStore.restoreDefaults(for: setting)
            }.disabled(setting.ruleToggles.isEmpty)
        }
    }
}
