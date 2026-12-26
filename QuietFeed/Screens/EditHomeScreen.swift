import SwiftData
import SwiftUI

struct EditHomeScreen: View {
    let settings: [PlatformSetting]
    let platforms: [Platform]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @AppStorage("showHomeContinueWatching") private var savedShowsContinueWatching = true
    @AppStorage("showHomeFavorites") private var savedShowsFavorites = true
    @AppStorage("showHomeSavedLibrary") private var savedShowsSavedLibrary = true
    @AppStorage("showHomeRecents") private var savedShowsRecents = true
    @AppStorage("showHomeInsights") private var savedShowsInsights = true
    @State private var draft: HomeLayoutDraft
    @State private var saveError: String?

    init(
        settings: [PlatformSetting],
        platforms: [Platform],
        showsContinueWatching: Bool,
        showsFavorites: Bool,
        showsSavedLibrary: Bool,
        showsRecents: Bool,
        showsInsights: Bool
    ) {
        self.settings = settings
        self.platforms = platforms
        let platformByID = Dictionary(uniqueKeysWithValues: platforms.map { ($0.id, $0) })
        let layouts = settings.compactMap { setting -> HomePlatformLayout? in
            guard let platform = platformByID[setting.platformID] else { return nil }
            return HomePlatformLayout(
                id: setting.platformID,
                name: platform.name,
                symbol: platform.symbol,
                isEnabled: setting.isEnabled,
                isFavorite: setting.isFavorite,
                sortOrder: setting.sortOrder
            )
        }
        _draft = State(initialValue: HomeLayoutDraft(
            platforms: layouts,
            showsContinueWatching: showsContinueWatching,
            showsFavorites: showsFavorites,
            showsSavedLibrary: showsSavedLibrary,
            showsRecents: showsRecents,
            showsInsights: showsInsights
        ))
    }

    var body: some View {
        NavigationStack {
            List {
                ThemedSection("Preview") {
                    HomeLayoutPreview(
                        platforms: draft.visiblePlatforms,
                        showsRecents: draft.showsRecents,
                        showsInsights: draft.showsInsights
                    )
                }

                ThemedSection("Favorite Order",
                              footer: "Drag the handles or use Move Up and Move Down. Home and Favorite Apps use this order.") {
                    if draft.favorites.isEmpty {
                        GlassEmptyState(symbol: "star", title: "No Favorites",
                                        message: "Use the star buttons below to add favorite platforms.")
                    } else {
                        ForEach(draft.favorites) { platform in
                            FavoriteOrderRow(
                                platform: platform,
                                canMoveUp: draft.favorites.first?.id != platform.id,
                                canMoveDown: draft.favorites.last?.id != platform.id,
                                moveUp: { draft.moveFavorite(id: platform.id, by: -1) },
                                moveDown: { draft.moveFavorite(id: platform.id, by: 1) }
                            )
                        }
                        .onMove { source, destination in
                            draft.moveFavorites(from: source, to: destination)
                        }
                    }
                }

                ThemedSection("Platform Tiles") {
                    ForEach($draft.platforms) { $platform in
                        PlatformVisibilityRow(platform: $platform)
                    }
                }

                ThemedSection("Home Sections") {
                    Toggle("Continue Watching", isOn: $draft.showsContinueWatching)
                    Toggle("Favorites", isOn: $draft.showsFavorites)
                    Toggle("Saved Library", isOn: $draft.showsSavedLibrary)
                    Toggle("Recently Opened", isOn: $draft.showsRecents)
                    Toggle("Usage Insights", isOn: $draft.showsInsights)
                }
            }
            .scrollContentBackground(.hidden)
            .background { ObsidianGlassBackground() }
            .tint(ObsidianGlass.cyan)
            .navigationTitle("Edit Home")
            .environment(\.editMode, .constant(.active))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: save)
                }
            }
        }
        .alert("Couldn’t Save Home", isPresented: Binding(
            get: { saveError != nil },
            set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(saveError ?? "Please try again.")
        }
    }

    private func save() {
        draft.apply(to: settings)
        do {
            try context.save()
            savedShowsContinueWatching = draft.showsContinueWatching
            savedShowsFavorites = draft.showsFavorites
            savedShowsSavedLibrary = draft.showsSavedLibrary
            savedShowsRecents = draft.showsRecents
            savedShowsInsights = draft.showsInsights
            LauncherSnapshot.publish(settings: settings, platforms: platforms)
            dismiss()
        } catch {
            context.rollback()
            saveError = "QuietFeed couldn’t save the new layout. Your previous Home layout is still active."
        }
    }
}

private struct HomeLayoutPreview: View {
    let platforms: [HomePlatformLayout]
    let showsRecents: Bool
    let showsInsights: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s12) {
            ScrollView(.horizontal) {
                HStack(spacing: Space.s8) {
                    ForEach(platforms.prefix(6)) { platform in
                        VStack(spacing: Space.s4) {
                            PlatformBrandIcon(platformID: platform.id, size: 28)
                                .frame(width: 44, height: 44)
                                .crystalTile(tint: PlatformAccentProvider.color(for: platform.id), cornerRadius: 13)
                                .accessibilityHidden(true)
                            Text(platform.name)
                                .font(TypeRole.caption)
                                .lineLimit(1)
                        }
                        .frame(width: 72)
                        .frame(minHeight: 72)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()

            HStack(spacing: Space.s8) {
                if showsRecents { Label("Recents", systemImage: "clock") }
                if showsInsights { Label("Insights", systemImage: "chart.bar") }
                if !showsRecents && !showsInsights { Text("Optional sections hidden") }
            }
            .font(TypeRole.caption)
            .foregroundStyle(Theme.color.textMuted)
        }
        .padding(.vertical, Space.s4)
        .accessibilityElement(children: .contain)
    }
}

private struct FavoriteOrderRow: View {
    let platform: HomePlatformLayout
    let canMoveUp: Bool
    let canMoveDown: Bool
    let moveUp: () -> Void
    let moveDown: () -> Void

    var body: some View {
        Label {
            Text(platform.name)
        } icon: {
            PlatformBrandIcon(platformID: platform.id, size: 26).accessibilityHidden(true)
        }
            .frame(minHeight: Layout.minTap)
            .contextMenu {
                Button("Move Up", systemImage: "arrow.up", action: moveUp).disabled(!canMoveUp)
                Button("Move Down", systemImage: "arrow.down", action: moveDown).disabled(!canMoveDown)
            }
            .accessibilityAction(named: "Move Up", moveUp)
            .accessibilityAction(named: "Move Down", moveDown)
    }
}

private struct PlatformVisibilityRow: View {
    @Binding var platform: HomePlatformLayout

    var body: some View {
        HStack(spacing: Space.s12) {
            Toggle(isOn: $platform.isEnabled) {
                Label {
                    Text(platform.name)
                } icon: {
                    PlatformBrandIcon(platformID: platform.id, size: 26).accessibilityHidden(true)
                }
            }
            Button {
                platform.isFavorite.toggle()
            } label: {
                Image(systemName: platform.isFavorite ? "star.fill" : "star")
                    .foregroundStyle(platform.isFavorite ? ObsidianGlass.warning : Theme.color.textMuted)
                    .frame(width: Layout.minTap, height: Layout.minTap)
            }
            .buttonStyle(.plain)
            .disabled(!platform.isEnabled)
            .accessibilityLabel(platform.isFavorite ? "Remove \(platform.name) from Favorites" : "Add \(platform.name) to Favorites")
        }
    }
}

#if DEBUG
#Preview("Sapphire Edit Home") {
    let platforms = Array(PreviewSupport.rules.platforms.prefix(6))
    let settings = platforms.enumerated().map { index, platform in
        PlatformSetting(platformID: platform.id, isEnabled: index < 5, sortOrder: index)
    }
    settings.first?.isFavorite = true
    return EditHomeScreen(settings: settings, platforms: platforms, showsContinueWatching: true, showsFavorites: true,
                          showsSavedLibrary: true, showsRecents: true, showsInsights: false)
        .previewEnvironment()
}
#endif
