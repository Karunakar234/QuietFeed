import SwiftData
import SwiftUI

/// One switch per filter, grouped by platform. Changes apply to an open page at once.
struct FiltersScreen: View {
    @Query(sort: \PlatformSetting.sortOrder) private var settings: [PlatformSetting]
    @AppStorage("showFocusModeCard") private var showFocusModeCard = true

    private var activeSettings: [PlatformSetting] {
        settings.filter(\.isEnabled)
    }

    var body: some View {
        NavigationStack {
            Form {
                ThemedSection("Home") {
                    Toggle("Show Focus Mode card", isOn: $showFocusModeCard)
                }

                if activeSettings.isEmpty {
                    ContentUnavailableView(
                        "No Platforms Enabled",
                        systemImage: "line.3.horizontal.decrease.circle",
                        description: Text("Turn on a platform in Settings to configure its filters.")
                    )
                } else {
                    ForEach(activeSettings) { setting in
                        FilterPlatformSection(setting: setting)
                    }
                }
            }
            .navigationTitle("Filters")
        }
    }
}

struct FilterPlatformSection: View {
    let setting: PlatformSetting
    @Environment(RuleStore.self) private var ruleStore

    private var platformName: String {
        ruleStore.platform(id: setting.platformID)?.name ?? setting.platformID
    }

    private var toggles: [RuleToggle] {
        let priority = ["hide_shorts", "clean_player_controls", "skip_ads", "stay_in_quietfeed", "hide_open_app_prompt"]
        return ruleStore.toggles(for: setting.platformID).sorted { lhs, rhs in
            let left = priority.firstIndex(of: lhs.key) ?? priority.count
            let right = priority.firstIndex(of: rhs.key) ?? priority.count
            return left == right ? lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending : left < right
        }
    }

    var body: some View {
        ThemedSection(verbatim: platformName) {
            ForEach(toggles) { toggle in
                Toggle(
                    isOn: Binding(
                        get: { setting.ruleToggles[toggle.key] ?? toggle.defaultOn },
                        set: { setting.ruleToggles[toggle.key] = $0 }
                    )
                ) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(toggle.title)
                        if let detail = toggle.detail {
                            Text(detail)
                                .font(.footnote)
                                .foregroundStyle(Theme.color.textMuted)
                        }
                    }
                }
            }
            Button("Restore defaults", systemImage: "arrow.counterclockwise") {
                ruleStore.restoreDefaults(for: setting)
            }
            .disabled(setting.ruleToggles.isEmpty)
        }
    }
}
