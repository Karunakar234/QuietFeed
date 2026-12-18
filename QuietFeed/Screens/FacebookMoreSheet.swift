import SwiftUI

/// Facebook's Menu tab in QuietFeed's footer: every destination not pinned to the tab bar, Facebook's own Menu
/// (Saved, Memories, Pages, Events, Settings & privacy, Log out stay Facebook's), and Customize Tabs.
/// Destinations open in the same signed-in page; nothing here is simulated.
struct FacebookMoreSheet: View {
    let pinnedIDs: [String]
    let activeID: String?
    let badges: [String: Int]
    @Binding var storedTabs: String
    let onOpen: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    private var destinations: [PlatformTabs.FacebookDestination] {
        PlatformTabs.facebookMoreOrder.filter { !pinnedIDs.contains($0) }.compactMap { id in
            PlatformTabs.facebookDestinations.first { $0.id == id }
        }
    }

    private static func detail(for id: String) -> String? {
        switch id {
        case "messages": "Facebook's website sends conversations to the Messenger app"
        case "menu": "Memories, Birthdays, Feeds, Help and Log out"
        case "groups": "Your groups, their posts, and groups to discover"
        case "home": "Your feed and Stories"
        case "reels": "Short videos"
        case "friends": "Requests, suggestions and your friends"
        case "marketplace": "Listings, saved items and your selling"
        case "notifications": "Your Facebook notifications"
        case "saved": "Posts, videos and links you saved"
        case "pages": "Pages you manage and follow"
        case "events": "Upcoming events and invitations"
        case "settings": "Facebook's own account, privacy and dark mode settings"
        case "profile": "Your profile, photos, friends and activity"
        default: nil
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(destinations, id: \.id) { destination in
                        row(destination.id, title: destination.title, symbol: destination.symbol)
                    }
                }
                Section {
                    row("menu", title: "Facebook Menu", symbol: "square.grid.2x2")
                } footer: {
                    Text("Facebook's own menu, with its settings and account controls.")
                }
                Section {
                    NavigationLink {
                        FacebookTabEditor(storedTabs: $storedTabs)
                    } label: {
                        Label("Customize Tabs", systemImage: "slider.horizontal.3")
                    }
                    .foregroundStyle(ObsidianGlass.primaryText)
                    .listRowBackground(ObsidianGlass.glassSurface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ObsidianGlassBackground())
            .navigationTitle("More")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(ObsidianGlass.panel)
    }

    private func row(_ id: String, title: String, symbol: String) -> some View {
        let badge = PlatformTabs.facebookBadgeText(badges[id] ?? 0)
        return Button {
            dismiss()
            onOpen(id)
        } label: {
            HStack(spacing: Space.s12) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(ObsidianGlass.cyan)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.medium))
                    if let detail = Self.detail(for: id) {
                        Text(detail).font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
                    }
                }
                Spacer(minLength: 0)
                if let badge {
                    FacebookBadge(text: badge)
                }
                if id == activeID {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.semibold))
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .foregroundStyle(ObsidianGlass.primaryText)
        .listRowBackground(ObsidianGlass.glassSurface)
        .accessibilityLabel(badge.map { "\(title), \($0) new" } ?? title)
        .accessibilityAddTraits(id == activeID ? .isSelected : [])
    }
}

/// Chooses and orders the Facebook tabs (up to five; Menu always closes the bar).
struct FacebookTabEditor: View {
    @Binding var storedTabs: String

    private var pinned: [String] { PlatformTabs.facebookFooterIDs(stored: storedTabs) }
    private var available: [PlatformTabs.FacebookDestination] {
        PlatformTabs.facebookPinnableIDs.filter { !pinned.contains($0) }.compactMap(Self.destination)
    }

    private static func destination(_ id: String) -> PlatformTabs.FacebookDestination? {
        PlatformTabs.facebookDestinations.first { $0.id == id }
    }

    private func save(_ ids: [String]) { storedTabs = ids.joined(separator: ",") }

    var body: some View {
        List {
            Section {
                ForEach(pinned, id: \.self) { id in
                    if let destination = Self.destination(id) {
                        Label(destination.title, systemImage: destination.symbol)
                            .foregroundStyle(ObsidianGlass.primaryText)
                            .listRowBackground(ObsidianGlass.glassSurface)
                            .deleteDisabled(pinned.count == 1)
                    }
                }
                .onMove { from, to in
                    var ids = pinned
                    ids.move(fromOffsets: from, toOffset: to)
                    save(ids)
                }
                .onDelete { offsets in
                    var ids = pinned
                    ids.remove(atOffsets: offsets)
                    if !ids.isEmpty { save(ids) }
                }
            } header: {
                Text("Tab Bar")
            } footer: {
                Text("Up to \(PlatformTabs.facebookMaxPinnedTabs) tabs. More is always last and holds everything else.")
            }
            if !available.isEmpty {
                Section("More Destinations") {
                    ForEach(available, id: \.id) { destination in
                        Button {
                            save(pinned + [destination.id])
                        } label: {
                            Label(destination.title, systemImage: destination.symbol)
                        }
                        .disabled(pinned.count >= PlatformTabs.facebookMaxPinnedTabs)
                        .foregroundStyle(ObsidianGlass.primaryText)
                        .listRowBackground(ObsidianGlass.glassSurface)
                        .accessibilityHint(pinned.count >= PlatformTabs.facebookMaxPinnedTabs
                                           ? "Remove a tab first." : "Adds this tab to the tab bar.")
                    }
                }
            }
            Section {
                Button("Restore Facebook's Tabs") { storedTabs = "" }
                    .disabled(pinned == PlatformTabs.facebookDefaultFooterIDs)
                    .listRowBackground(ObsidianGlass.glassSurface)
            }
        }
        .environment(\.editMode, .constant(.active))
        .scrollContentBackground(.hidden)
        .background(ObsidianGlassBackground())
        .navigationTitle("Customize Tabs")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// A small unread count, as Facebook's own tabs show it.
struct FacebookBadge: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(.white)
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 18)
            .background(Capsule(style: .continuous).fill(Color.red))
            .accessibilityHidden(true)
    }
}
