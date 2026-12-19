import SwiftUI

/// Facebook's Menu tab in QuietFeed's footer: every destination not pinned to the tab bar, Facebook's own Menu
/// (Saved, Memories, Pages, Events, Settings & privacy, Log out stay Facebook's), and Customize Tabs.
/// Destinations open in the same signed-in page; nothing here is simulated.
struct FacebookMoreSheet: View {
    private var pinnedIDs: [String] { PlatformTabs.facebookFooterIDs(stored: storedTabs) }
    let activeID: String?
    let badges: [String: Int]
    @Binding var storedTabs: String
    let onOpen: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric(relativeTo: .subheadline) private var cardWidth: CGFloat = 150
    private var columns: [GridItem] {
        if dynamicTypeSize.isAccessibilitySize { return [GridItem(.flexible(minimum: 0))] }
        return [GridItem(.adaptive(minimum: max(150, min(cardWidth, 212))), spacing: 10)]
    }

    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var destinations: [PlatformTabs.FacebookDestination] {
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
        case "saved": "Collections, saved posts, videos and links"
        case "pages": "Pages you manage and follow"
        case "events": "Upcoming events and invitations"
        case "settings": "Facebook's own account, privacy and dark mode settings"
        case "profile": "Your profile, photos, friends and activity"
        default: nil
        }
    }

    var body: some View {
        let matches = destinations
        let menuKeywords = "Facebook Menu " + (Self.detail(for: "menu") ?? "")
        let showMenu = term.isEmpty || menuKeywords.localizedCaseInsensitiveContains(term)
        let showEditor = term.isEmpty || "Customize Tabs pin reorder tab bar".localizedCaseInsensitiveContains(term)
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if showMenu || showEditor {
                        VStack(spacing: 0) {
                            if showMenu {
                                row("menu", title: "Facebook Menu", symbol: "square.grid.2x2")
                                    .padding(14)
                            }
                            if showMenu && showEditor { Divider() }
                            if showEditor {
                                NavigationLink {
                                    FacebookTabEditor(storedTabs: $storedTabs)
                                } label: {
                                    HStack(spacing: Space.s12) {
                                        Image(systemName: "slider.horizontal.3")
                                            .foregroundStyle(ObsidianGlass.cyan)
                                            .frame(width: 28)
                                        Text("Customize Tabs").font(.body.weight(.medium))
                                        Spacer()
                                        Image(systemName: "chevron.right").font(.caption)
                                    }
                                    .padding(14)
                                    .contentShape(Rectangle())
                                }
                            }
                        }
                        .foregroundStyle(ObsidianGlass.primaryText)
                        .background(ObsidianGlass.glassSurface, in: RoundedRectangle(cornerRadius: 20))
                    }
                    if !matches.isEmpty {
                        LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                            ForEach(matches, id: \.id) { destination in
                                tile(destination)
                            }
                        }
                    } else if !showMenu && !showEditor {
                        ContentUnavailableView.search(text: term)
                    }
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
        .presentationDetents(dynamicTypeSize.isAccessibilitySize ? [.large] : [.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(ObsidianGlass.panel)
    }

    private func tile(_ destination: PlatformTabs.FacebookDestination) -> some View {
        let id = destination.id
        let selected = id == activeID
        let pinned = pinnedIDs.contains(id)
        let badge = PlatformTabs.facebookBadgeText(badges[id] ?? 0)
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return Button {
            dismiss()
            onOpen(id)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 5) {
                    Image(systemName: destination.symbol)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(ObsidianGlass.cyan)
                        .frame(width: 36, height: 36)
                        .background(ObsidianGlass.cyan.opacity(0.12), in: Circle())
                    Spacer(minLength: 2)
                    if let badge { FacebookBadge(text: badge) }
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18)).foregroundStyle(ObsidianGlass.cyan)
                    }
                }
                Text(destination.title).font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
                if pinned {
                    Label("On tab bar", systemImage: "pin.fill")
                        .font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
                } else if id == "saved" {
                    Text("Posts and collections")
                        .font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                } else if id == "messages" {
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
        .accessibilityValue(pinned ? "On tab bar as \(destination.footerTitle)" : "")
        .accessibilityHint(Self.detail(for: id) ?? "")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .contextMenu { pinActions(for: destination) }
        .accessibilityActions { pinActions(for: destination) }
    }

    @ViewBuilder private func pinActions(for destination: PlatformTabs.FacebookDestination) -> some View {
        let id = destination.id
        if PlatformTabs.facebookPinnableIDs.contains(id) {
            if pinnedIDs.contains(id) {
                if pinnedIDs.count > 1 {
                    Button("Remove from tab bar", systemImage: "pin.slash") {
                        storedTabs = PlatformTabs.facebookUnpin(id, stored: storedTabs)
                    }
                }
            } else {
                FacebookPinChoices(destination: destination, storedTabs: $storedTabs)
            }
        }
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

/// The same pin and replacement actions are available in More and Customize Tabs.
private struct FacebookPinChoices: View {
    let destination: PlatformTabs.FacebookDestination
    @Binding var storedTabs: String
    private var pinned: [String] { PlatformTabs.facebookFooterIDs(stored: storedTabs) }

    var body: some View {
        if pinned.count < PlatformTabs.facebookMaxPinnedTabs {
            Button("Add to tab bar", systemImage: "pin") {
                storedTabs = PlatformTabs.facebookPin(destination.id, stored: storedTabs)
            }
        } else {
            ForEach(pinned, id: \.self) { id in
                if let tab = PlatformTabs.facebookDestinations.first(where: { $0.id == id }) {
                    Button("Replace \(tab.footerTitle)", systemImage: tab.symbol) {
                        storedTabs = PlatformTabs.facebookPin(destination.id, replacing: id, stored: storedTabs)
                    }
                }
            }
        }
    }
}

/// Chooses and orders the Facebook tabs (up to four; More always closes the bar).
struct FacebookTabEditor: View {
    @Binding var storedTabs: String

    private var pinned: [String] { PlatformTabs.facebookFooterIDs(stored: storedTabs) }
    private var available: [PlatformTabs.FacebookDestination] {
        PlatformTabs.facebookPinnableIDs.filter { !pinned.contains($0) }.compactMap { Self.destination($0) }
    }

    private static func destination(_ id: String) -> PlatformTabs.FacebookDestination? {
        PlatformTabs.facebookDestinations.first { $0.id == id }
    }

    private func option(_ item: PlatformTabs.FacebookDestination, symbol: String) -> some View {
        HStack {
            Label(item.footerTitle, systemImage: item.symbol)
                .foregroundStyle(ObsidianGlass.primaryText)
                .multilineTextAlignment(.leading)
            Spacer()
            Image(systemName: symbol).foregroundStyle(ObsidianGlass.cyan).accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func save(_ ids: [String]) { storedTabs = ids.joined(separator: ",") }

    var body: some View {
        List {
            Section {
                ForEach(pinned, id: \.self) { id in
                    if let destination = Self.destination(id) {
                        Label(destination.footerTitle, systemImage: destination.symbol)
                            .frame(minHeight: 44)
                            .accessibilityValue("Position \((pinned.firstIndex(of: id) ?? 0) + 1) of \(pinned.count)")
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
                Text("Tab Bar · \(pinned.count) of \(PlatformTabs.facebookMaxPinnedTabs)")
            } footer: {
                Text("Drag to reorder. More stays at the end.")
            }
            if !available.isEmpty {
                Section {
                    ForEach(available, id: \.id) { destination in
                        if pinned.count < PlatformTabs.facebookMaxPinnedTabs {
                            Button {
                                storedTabs = PlatformTabs.facebookPin(destination.id, stored: storedTabs)
                            } label: {
                                option(destination, symbol: "plus.circle")
                            }
                            .accessibilityLabel("Add \(destination.footerTitle) to tab bar")
                            .listRowBackground(ObsidianGlass.glassSurface)
                        } else {
                            Menu {
                                FacebookPinChoices(destination: destination, storedTabs: $storedTabs)
                            } label: {
                                option(destination, symbol: "arrow.left.arrow.right.circle")
                            }
                            .accessibilityLabel("Pin \(destination.footerTitle)")
                            .accessibilityHint("Choose the tab to replace.")
                            .listRowBackground(ObsidianGlass.glassSurface)
                        }
                    }
                } header: {
                    Text(pinned.count < PlatformTabs.facebookMaxPinnedTabs ? "Add a tab" : "Choose a replacement")
                }
            }
            Section {
                Button("Restore Default Tabs") { storedTabs = "" }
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
