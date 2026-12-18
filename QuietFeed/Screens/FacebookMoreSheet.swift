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

    @State private var query = ""
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var destinations: [PlatformTabs.FacebookDestination] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return PlatformTabs.facebookMoreOrder.compactMap { id -> PlatformTabs.FacebookDestination? in
            guard let item = PlatformTabs.facebookDestinations.first(where: { $0.id == id }) else { return nil }
            if term.isEmpty { return pinnedIDs.contains(id) ? nil : item }
            let keywords = [item.title, item.footerTitle, Self.detail(for: id) ?? ""].joined(separator: " ")
            return keywords.localizedCaseInsensitiveContains(term) ? item : nil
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
            ScrollView {
                VStack(spacing: 16) {
                    if destinations.isEmpty {
                        ContentUnavailableView.search(text: query)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: dynamicTypeSize.isAccessibilitySize ? 300 : 142),
                                                      spacing: 10)], spacing: 10) {
                            ForEach(destinations, id: \.id) { destination in
                                tile(destination)
                            }
                        }
                    }
                    VStack(spacing: 0) {
                        row("menu", title: "Facebook Menu", symbol: "square.grid.2x2")
                            .padding(14)
                        Divider()
                        NavigationLink {
                            FacebookTabEditor(storedTabs: $storedTabs)
                        } label: {
                            HStack {
                                Label("Customize Tabs", systemImage: "slider.horizontal.3")
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption)
                            }
                            .padding(16)
                            .contentShape(Rectangle())
                        }
                    }
                    .foregroundStyle(ObsidianGlass.primaryText)
                    .background(ObsidianGlass.glassSurface, in: RoundedRectangle(cornerRadius: 20))
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.immediately)
            .searchable(text: $query, prompt: "Find a Facebook destination")
            .background(ObsidianGlassBackground())
            .navigationTitle("More")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(ObsidianGlass.panel)
    }

    private func tile(_ destination: PlatformTabs.FacebookDestination) -> some View {
        let id = destination.id
        let selected = id == activeID
        let badge = PlatformTabs.facebookBadgeText(badges[id] ?? 0)
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return Button {
            dismiss()
            onOpen(id)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: destination.symbol)
                        .font(.title3.weight(.medium))
                        .foregroundStyle(ObsidianGlass.cyan)
                        .frame(width: 36, height: 36)
                        .background(ObsidianGlass.cyan.opacity(0.12), in: Circle())
                    Spacer()
                    if let badge { FacebookBadge(text: badge) }
                    if selected { Image(systemName: "checkmark").foregroundStyle(ObsidianGlass.cyan) }
                }
                Text(destination.title).font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if id == "messages" {
                    Label("Opens Messenger", systemImage: "arrow.up.right")
                        .font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .topLeading)
            .padding(14)
            .background(ObsidianGlass.glassSurface, in: shape)
            .overlay { shape.strokeBorder(ObsidianGlass.cyan.opacity(selected ? 0.65 : 0.12), lineWidth: 1) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .foregroundStyle(ObsidianGlass.primaryText)
        .accessibilityLabel(badge.map { "\(destination.title), \($0) new" } ?? destination.title)
        .accessibilityHint(Self.detail(for: id) ?? "")
        .accessibilityAddTraits(selected ? .isSelected : [])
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

/// Chooses and orders the Facebook tabs (up to four; More always closes the bar).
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
