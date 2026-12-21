import SwiftUI
import SwiftData

struct ObsidianSessionSwitcher: View {
    @Environment(PlayerSession.self) private var session
    @Environment(RuleStore.self) private var ruleStore
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var accounts: [Account]
    @State private var query = ""
    @State private var confirmsCloseAll = false

    private var sessions: [BrowserSessionSummary] {
        guard !query.isEmpty else { return session.sessionSummaries }
        return session.sessionSummaries.filter {
            $0.platformName.localizedStandardContains(query)
                || ($0.pageTitle?.localizedStandardContains(query) ?? false)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if sessions.isEmpty {
                    ContentUnavailableView(
                        query.isEmpty ? "No parked sessions" : "No matching sessions",
                        systemImage: "rectangle.stack",
                        description: Text(query.isEmpty
                            ? "Pages you close or switch away from can stay ready here within the cache limit."
                            : "Try a platform name or page title.")
                    )
                } else {
                    ScrollView {
                        LazyVStack(spacing: Space.s12) {
                            ForEach(sessions) { summary in
                                ObsidianSessionCard(
                                    summary: summary,
                                    restore: { restore(summary) },
                                    setPinned: { session.setPinned($0, key: summary.key) },
                                    close: { session.closeCachedSession(summary.key) }
                                )
                            }
                        }
                        .padding(Layout.screenPadding)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .background { ObsidianGlassBackground() }
            .navigationTitle("Browser Sessions")
            .searchable(text: $query, prompt: "Search sessions")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                if !session.sessionSummaries.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("Close inactive sessions", systemImage: "xmark.rectangle.stack") {
                                confirmsCloseAll = true
                            }
                        } label: {
                            Image(systemName: "ellipsis.circle")
                        }
                        .accessibilityLabel("Session actions")
                    }
                }
            }
        }
        .confirmationDialog("Close inactive sessions?", isPresented: $confirmsCloseAll) {
            Button("Close Sessions", role: .destructive) { session.closeInactiveSessions() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Pinned sessions stay available. Website sign-in data is not deleted.")
        }
    }

    private func restore(_ summary: BrowserSessionSummary) {
        guard let platform = ruleStore.platform(id: summary.key.platformID),
              let account = AccountSelection.restorationAccount(for: summary.key, in: accounts) else {
            session.closeCachedSession(summary.key)
            return
        }
        AccountSelection.select(account, in: accounts)
        do {
            try context.save()
        } catch {
            context.rollback()
            return
        }
        session.open(platform, at: summary.lastSafeURL, forceNewVisit: true)
        dismiss()
    }
}

private struct ObsidianSessionCard: View {
    let summary: BrowserSessionSummary
    let restore: () -> Void
    let setPinned: (Bool) -> Void
    let close: () -> Void

    var body: some View {
        Button(action: restore) {
            SessionCardContent(summary: summary)
            .padding(Space.s12)
            .obsidianGlassSurface(
                cornerRadius: Radius.lg,
                ambientColor: PlatformAccentProvider.color(for: summary.key.platformID)
            )
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(summary.isPinned ? "Unpin" : "Pin", systemImage: summary.isPinned ? "pin.slash" : "pin") {
                setPinned(!summary.isPinned)
            }
            Button("Close Session", systemImage: "xmark", role: .destructive, action: close)
        }
        .accessibilityLabel("\(summary.platformName), \(summary.pageTitle ?? "parked session")")
        .accessibilityHint("Opens without reloading when the session is still cached")
        .accessibilityAction(named: summary.isPinned ? "Unpin" : "Pin") { setPinned(!summary.isPinned) }
        .accessibilityAction(named: "Close") { close() }
    }
}

private struct SessionCardContent: View {
    let summary: BrowserSessionSummary

    var body: some View {
        HStack(spacing: Space.s12) {
            PlatformBrandIcon(platformID: summary.key.platformID, size: 38)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: Space.s8) {
                    Text(summary.platformName)
                        .font(.headline)
                        .foregroundStyle(ObsidianGlass.primaryText)
                    if summary.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption)
                            .foregroundStyle(ObsidianGlass.cyan)
                            .accessibilityLabel("Pinned")
                    }
                }
                Text(summary.pageTitle ?? summary.sanitizedHost ?? "Ready to restore")
                    .font(.subheadline)
                    .foregroundStyle(ObsidianGlass.secondaryText)
                    .lineLimit(1)
                Text(summary.lastAccessedAt, style: .relative)
                    .font(.caption)
                    .foregroundStyle(ObsidianGlass.secondaryText)
            }
            Spacer(minLength: Space.s8)
            Image(systemName: "chevron.right")
                .foregroundStyle(ObsidianGlass.cyan)
                .accessibilityHidden(true)
        }
    }
}

struct BrowserSessionSettingsScreen: View {
    @Environment(PlayerSession.self) private var session
    @AppStorage(BrowserSessionPreferences.restoreKey) private var restoresSessions = true
    @AppStorage(BrowserSessionPreferences.maximumCachedKey) private var maximumCachedSessions = 2
    @AppStorage(BrowserSessionPreferences.prewarmingKey) private var allowsPrewarming = false
    @AppStorage(BrowserSessionPreferences.previewsKey) private var showsPreviews = true
    @State private var showSessions = false

    var body: some View {
        Form {
            ThemedSection("Session Management", footer: "A larger cache makes switching faster but uses more memory. QuietFeed never keeps every platform live.") {
                Toggle("Restore previous platforms", isOn: $restoresSessions)
                Picker("Cached sessions", selection: $maximumCachedSessions) {
                    ForEach(1...5, id: \.self) { count in
                        Text("\(count)").tag(count)
                    }
                }
                Toggle("Prewarm a favorite platform", isOn: $allowsPrewarming)
                Toggle("Show session previews", isOn: $showsPreviews)
                Button("Manage Open Sessions") { showSessions = true }
            }

            ThemedSection("Diagnostics") {
                LabeledContent("Cached sessions", value: "\(session.sessionSummaries.count)")
                LabeledContent("WebViews created", value: "\(session.webViewCreationCount)")
                LabeledContent("WebViews reused", value: "\(session.webViewReuseCount)")
                LabeledContent("WebViews evicted", value: "\(session.webViewEvictionCount)")
                Text("Session diagnostics contain counts and lifecycle state only. Cookies, credentials, and full browsing URLs are excluded.")
                    .font(.footnote)
                    .foregroundStyle(ObsidianGlass.secondaryText)
            }

            ThemedSection("Private Browsing") {
                Label("Private sessions are not yet enabled", systemImage: "hand.raised.slash")
                Text("QuietFeed will not claim private isolation until account separation and nonpersistent WebKit storage are verified for every supported sign-in flow.")
                    .font(.footnote)
                    .foregroundStyle(ObsidianGlass.secondaryText)
            }
        }
        .scrollContentBackground(.hidden)
        .background { ObsidianGlassBackground() }
        .navigationTitle("Browser Sessions")
        .sheet(isPresented: $showSessions) { ObsidianSessionSwitcher() }
        .onChange(of: restoresSessions) { _, enabled in
            session.restorationPreferenceDidChange(enabled)
        }
        .onChange(of: maximumCachedSessions) { _, maximum in
            session.cacheLimitDidChange(to: maximum)
        }
    }
}
