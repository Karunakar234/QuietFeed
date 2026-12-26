import SwiftUI

struct AutomationCenterScreen: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(NativeIntegrationPreferences.spotlightEnabled) private var spotlightEnabled = true
    @AppStorage(NativeIntegrationPreferences.indexPlaybackHistory) private var indexPlaybackHistory = false
    @AppStorage(NativeIntegrationPreferences.personalizedSuggestions) private var personalizedSuggestions = true

    var body: some View {
        ScrollView {
            LazyVStack(spacing: Space.s16) {
                AutomationHeader()
                AutomationIntegrationCard(
                    title: "Siri and Shortcuts", symbol: "waveform",
                    detail: "Open platforms, resume media, search YouTube, open collections, apply filter presets, and view statistics.",
                    status: "Available", tint: ObsidianGlass.cyan
                )
                AutomationIntegrationCard(
                    title: "Action Button", symbol: "button.programmable",
                    detail: "In Settings, choose Action Button → Shortcut, then select a QuietFeed action.",
                    status: "Setup required", tint: ObsidianGlass.warning
                )
                AutomationIntegrationCard(
                    title: "Back Tap", symbol: "hand.tap",
                    detail: "Create a QuietFeed shortcut, then assign it in Accessibility → Touch → Back Tap.",
                    status: "Setup required", tint: ObsidianGlass.warning
                )
                ObsidianGlassCard {
                    VStack(alignment: .leading, spacing: Space.s12) {
                        Label("Spotlight Privacy", systemImage: "magnifyingglass")
                            .font(.headline).foregroundStyle(ObsidianGlass.primaryText)
                        Toggle("Index platforms, saved media, and collections", isOn: $spotlightEnabled)
                        Toggle("Include playback history", isOn: $indexPlaybackHistory)
                            .disabled(!spotlightEnabled)
                        Text("Private browsing, cookies, account data, and authentication details are never indexed.")
                            .font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
                    }
                }
                ObsidianGlassCard {
                    VStack(alignment: .leading, spacing: Space.s12) {
                        Label("Local Suggestions", systemImage: "sparkles")
                            .font(.headline).foregroundStyle(ObsidianGlass.primaryText)
                        Toggle("Personalize Quick Actions on this device", isOn: $personalizedSuggestions)
                        Text("Ranking uses favorites and non-private recent activity only. No external AI service is contacted.")
                            .font(.footnote).foregroundStyle(ObsidianGlass.secondaryText)
                    }
                }
                AutomationIntegrationCard(
                    title: "Share Extension", symbol: "square.and.arrow.down",
                    detail: "Use Save to QuietFeed from Safari or Messages to validate and add supported media links to Watch Later.",
                    status: "Available", tint: ObsidianGlass.cyan
                )
                AutomationIntegrationCard(
                    title: "Control Center", symbol: "switch.2",
                    detail: "Use a Shortcut control to run any discoverable QuietFeed action. Dedicated controls require device verification.",
                    status: "Shortcuts available", tint: ObsidianGlass.cyan
                )
                AutomationIntegrationCard(
                    title: "Troubleshooting", symbol: "wrench.and.screwdriver",
                    detail: "If a new action is missing, open QuietFeed once, then reopen Shortcuts or Spotlight so iOS can refresh its index.",
                    status: "Guide", tint: ObsidianGlass.secondaryText
                )
            }
            .padding(Layout.screenPadding)
            .padding(.bottom, 40)
            .frame(maxWidth: 720)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background { ObsidianGlassBackground() }
        .navigationTitle("Automation & Shortcuts")
        // Inline: the large title was cut to "Automation & Shortcu…" on an iPhone 18 Pro (simulator pass).
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
        }
    }
}

private struct AutomationHeader: View {
    var body: some View {
        ObsidianGlassCard {
            HStack(spacing: Space.s12) {
                CrystalSymbol(symbol: "apple.intelligence", size: 44)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Native iOS Integrations").font(.headline).foregroundStyle(ObsidianGlass.primaryText)
                    Text("Private, local actions powered by Apple system frameworks.")
                        .font(.subheadline).foregroundStyle(ObsidianGlass.secondaryText)
                }
            }
        }
    }
}

private struct AutomationIntegrationCard: View {
    let title: LocalizedStringResource
    let symbol: String
    let detail: LocalizedStringResource
    let status: LocalizedStringResource
    let tint: Color
    var statusSymbol = "info.circle"

    var body: some View {
        ObsidianGlassCard {
            HStack(alignment: .top, spacing: Space.s12) {
                CrystalSymbol(symbol: symbol, tint: tint, size: 36)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.headline).foregroundStyle(ObsidianGlass.primaryText)
                    Text(detail).font(.subheadline).foregroundStyle(ObsidianGlass.secondaryText)
                    Label(status, systemImage: statusSymbol)
                        .font(.caption.weight(.semibold)).foregroundStyle(tint)
                }
                Spacer(minLength: 0)
            }
        }
    }
}

