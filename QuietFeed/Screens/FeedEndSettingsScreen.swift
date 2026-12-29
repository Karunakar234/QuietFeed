import SwiftUI

struct FeedEndSettingsScreen: View {
    @Environment(FeedEndSettings.self) private var feedEnd
    @Environment(RuleStore.self) private var ruleStore

    private var platformNames: String {
        FeedEndSettings.supportedPlatformIDs
            .compactMap { ruleStore.platform(id: $0)?.name }
            .formatted(.list(type: .and))
    }

    var body: some View {
        Form {
            ThemedSection(
                "A Feed That Ends",
                footer: "When you reach the end, choose Done to go back to QuietFeed, or see 10 more posts once."
            ) {
                Toggle("End feeds after a number of posts", isOn: Binding(
                    get: { feedEnd.isEnabled },
                    set: { feedEnd.isEnabled = $0 }
                ))
                Picker("Stop after", selection: Binding(
                    get: { feedEnd.postCount },
                    set: { feedEnd.setPostCount($0) }
                )) {
                    ForEach(FeedEndSettings.postCounts, id: \.self) { count in
                        Text("\(count) posts").tag(count)
                    }
                }
                .disabled(!feedEnd.configuration.enabled)
            }

            ThemedSection("Where It Works") {
                Text(platformNames)
                Text("Home feeds, and communities on Reddit. Single posts, messages and search are not limited. Posts hidden by your filters don’t count.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(ObsidianGlass.secondaryText)
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, UnifiedFooterMetrics.scrollContentClearance, for: .scrollContent)
        .background { ObsidianGlassBackground() }
        .navigationTitle("A Feed That Ends")
    }
}

/// Connects an open platform page to the feed's end: a changed setting reaches the page, and Done on the
/// card closes the platform.
struct FeedEndPageBridge: ViewModifier {
    let model: WebModel?
    let settingsChanged: () -> Void
    let done: () -> Void
    @Environment(FeedEndSettings.self) private var feedEnd

    func body(content: Content) -> some View {
        content
            .onChange(of: feedEnd.configuration) { _, _ in settingsChanged() }
            .onChange(of: model?.feedEndDone ?? false) { _, isDone in
                guard isDone else { return }
                model?.acknowledgeFeedEnd()
                done()
            }
    }
}

#Preview("Feed end") {
    NavigationStack { FeedEndSettingsScreen() }.previewEnvironment()
}
