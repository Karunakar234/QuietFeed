import SwiftUI
import WebKit

/// The in-app tab browser over a platform page (QF-AUTH-BROWSER-001): a pop-up the page opened, a
/// sign-in tab, or Open in New Tab. The provider's page, including any sign-in form, is shown as it is;
/// only QuietFeed's bars around it are Obsidian Glass. The page underneath keeps running, so playback
/// and navigation there are untouched.
struct BrowserTabsScreen: View {
    let model: WebModel
    let platform: Platform
    @State private var showsTabList = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    private var accent: Color { PlatformAccentProvider.color(for: platform.id) }
    private var isShort: Bool { verticalSizeClass == .compact }

    var body: some View {
        VStack(spacing: 0) {
            if let tab = model.activeTab {
                header(tab)
                ZStack {
                    BrowserTabWebView(tab: tab)
                        .id(tab.id)
                    if let error = tab.loadError {
                        errorPanel(error, tab: tab)
                    }
                }
                .overlay(alignment: .top) {
                    if tab.isLoading {
                        ProgressView(value: tab.progress)
                            .tint(ObsidianGlass.cyan)
                            .accessibilityLabel("Loading")
                    }
                }
                footer(tab)
            }
        }
        .background(ObsidianGlassBackground())
        .sheet(isPresented: $showsTabList) {
            BrowserTabListSheet(model: model, platform: platform)
        }
    }

    // MARK: Header: Back, verified domain with connection state, tabs, Close

    private func header(_ tab: BrowserTab) -> some View {
        HStack(spacing: 2) {
            Button {
                if tab.canGoBack { tab.webView.goBack() } else { model.selectTab(nil) }
            } label: {
                Label(tab.canGoBack ? "Back" : "Back to \(platform.name)", systemImage: "chevron.backward")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
            }

            HStack(spacing: Space.s4) {
                Image(systemName: tab.isSecure ? "lock.fill" : "exclamationmark.triangle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tab.isSecure ? ObsidianGlass.secondaryText : .orange)
                    .accessibilityLabel(tab.isSecure ? "Secure connection" : "Not every part of this page is secure")
                Text(tab.host.isEmpty ? "Loading" : tab.host)
                    .font(TypeRole.footnote.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)

            Button { showsTabList = true } label: {
                Label("Tabs, \(model.tabs.count + 1) open", systemImage: "square.on.square")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
            }
            Button("Close Tab", systemImage: "xmark") {
                AuthLog.result(platform.id, kind: tab.kind, outcome: tab.kind == .page ? "closed" : "cancelled")
                model.closeTab(tab.id)
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
        }
        .padding(.horizontal, 4)
        .frame(height: isShort ? 40 : 48)
        .foregroundStyle(ObsidianGlass.primaryText)
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .platformCapsuleGlass(accent: accent)
        .frame(maxWidth: isShort ? 560 : .infinity)
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, Space.s4)
    }

    // MARK: Footer: Back, Forward, Refresh, Tabs, More

    private func footer(_ tab: BrowserTab) -> some View {
        HStack {
            Button("Back", systemImage: "chevron.backward") { tab.webView.goBack() }
                .disabled(!tab.canGoBack)
            Spacer()
            Button("Forward", systemImage: "chevron.forward") { tab.webView.goForward() }
                .disabled(!tab.canGoForward)
            Spacer()
            Button("Refresh", systemImage: "arrow.clockwise") { tab.reload() }
            Spacer()
            Button("Tabs", systemImage: "square.on.square") { showsTabList = true }
            Spacer()
            Menu {
                Button("Return to \(platform.name)", systemImage: "arrow.uturn.backward") { model.selectTab(nil) }
                if let url = tab.webView.url, url.scheme?.lowercased() == "https" {
                    Button("Open in Safari", systemImage: "safari") { model.openOutsideApp(url) }
                }
                Button("Close All Tabs", systemImage: "xmark.square", role: .destructive) { model.closeAllTabs() }
            } label: {
                Label("More", systemImage: "ellipsis.circle")
            }
        }
        .labelStyle(.iconOnly)
        .font(.system(size: 19, weight: .medium))
        .padding(.horizontal, Space.s24)
        .frame(height: isShort ? 40 : 48)
        .foregroundStyle(ObsidianGlass.primaryText)
        .buttonStyle(.plain)
        .platformCapsuleGlass(accent: accent, underlineWidth: 0)
        .frame(maxWidth: isShort ? 560 : .infinity)
        .padding(.horizontal, 12)
        .padding(.vertical, Space.s4)
    }

    private func errorPanel(_ message: String, tab: BrowserTab) -> some View {
        VStack(spacing: Space.s12) {
            CrystalSymbol(symbol: "wifi.exclamationmark", size: 56)
            Text(message)
                .font(TypeRole.body)
                .multilineTextAlignment(.center)
            HStack(spacing: Space.s12) {
                Button("Retry") { tab.reload() }
                    .buttonStyle(.borderedProminent)
                    .tint(ObsidianGlass.cyan)
                Button("Return to \(platform.name)") { model.selectTab(nil) }
                    .buttonStyle(.bordered)
            }
        }
        .foregroundStyle(ObsidianGlass.primaryText)
        .padding(Space.s24)
        .frame(maxWidth: 420)
        // Opaque under the glass so the message stays legible over the page.
        .background(ObsidianGlass.panel, in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .obsidianGlassSurface(cornerRadius: Radius.lg)
        .padding(Space.s24)
    }
}

/// The page and its tabs, with the provider icon and a sanitised title for each.
private struct BrowserTabListSheet: View {
    let model: WebModel
    let platform: Platform
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                row(title: "\(platform.name) page", subtitle: "Original page", isActive: model.activeTabID == nil) {
                    model.selectTab(nil)
                }
                ForEach(model.tabs) { tab in
                    row(title: tab.title.isEmpty ? "New Tab" : tab.title,
                        subtitle: [kindLabel(tab.kind), tab.host].filter { !$0.isEmpty }.joined(separator: " · "),
                        isActive: model.activeTabID == tab.id) {
                        model.selectTab(tab.id)
                    }
                    .swipeActions {
                        Button("Close", role: .destructive) { model.closeTab(tab.id) }
                    }
                }
                if !model.tabs.isEmpty {
                    Button("Close All Tabs", role: .destructive) {
                        model.closeAllTabs()
                        dismiss()
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ObsidianGlassBackground())
            .navigationTitle("Tabs")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(ObsidianGlass.panel)
    }

    private func row(title: String, subtitle: String, isActive: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            dismiss()
        } label: {
            HStack(spacing: Space.s12) {
                PlatformBrandIcon(platformID: platform.id, size: 26)
                    .frame(width: 40, height: 40)
                    .crystalTile(tint: PlatformAccentProvider.color(for: platform.id), cornerRadius: 12)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.medium)).lineLimit(1)
                    Text(subtitle).font(.caption).foregroundStyle(ObsidianGlass.secondaryText).lineLimit(1)
                }
                Spacer()
                if isActive {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(ObsidianGlass.cyan).accessibilityLabel("Showing")
                }
            }
            .padding(.vertical, Space.s8)
            .padding(.horizontal, Space.s12)
            // The tab being shown is the selected Sapphire glass card.
            .obsidianGlassSurface(cornerRadius: Radius.md, isSelected: isActive)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(ObsidianGlass.primaryText)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private func kindLabel(_ kind: BrowserTabKind) -> String {
        switch kind {
        case .popup: return "Opened by the page"
        case .authentication: return "Sign-in"
        case .page: return "Tab"
        }
    }
}

/// How to sign in to this platform (QF-AUTH-BROWSER-001). The last choice is remembered per platform.
struct LoginMethodSheet: View {
    let platform: Platform
    let onChoose: (LoginMethod) -> Void
    @Environment(\.dismiss) private var dismiss

    private var preferred: LoginMethod? { LoginMethod.preferred(for: platform.id) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(LoginMethod.allCases) { method in
                        Button {
                            LoginMethod.remember(method, for: platform.id)
                            AuthLog.auth(platform.id, method: method.rawValue, url: nil)
                            dismiss()
                            onChoose(method)
                        } label: {
                            HStack(spacing: Space.s12) {
                                Image(systemName: method.symbol)
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundStyle(ObsidianGlass.cyan)
                                    .frame(width: 28)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(method.title).font(.body.weight(.medium))
                                    Text(method.detail).font(.caption).foregroundStyle(ObsidianGlass.secondaryText)
                                }
                                Spacer()
                                if method == preferred {
                                    Text("Last used").font(.caption2.weight(.semibold)).foregroundStyle(ObsidianGlass.cyan)
                                }
                            }
                        }
                        .foregroundStyle(ObsidianGlass.primaryText)
                        .listRowBackground(ObsidianGlass.glassSurface)
                    }
                } footer: {
                    Text("Sign-in happens on \(platform.name)'s own page. QuietFeed never sees your password or codes.")
                }
                Section {
                    // Not offered as a button: there is no provider-approved system sign-in to call.
                    Label {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Secure System Sign-In").font(.body.weight(.medium))
                            Text("Not available for \(platform.name). It needs a sign-in integration the provider offers to apps, and none is available.")
                                .font(.caption)
                                .foregroundStyle(ObsidianGlass.secondaryText)
                        }
                    } icon: {
                        Image(systemName: "lock.shield").foregroundStyle(ObsidianGlass.secondaryText)
                    }
                    .listRowBackground(ObsidianGlass.glassSurface.opacity(0.6))
                }
            }
            .scrollContentBackground(.hidden)
            .background(ObsidianGlassBackground())
            .navigationTitle("Sign In to \(platform.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(ObsidianGlass.panel)
    }
}

#if canImport(UIKit)
/// Hosts a tab's own web view. The view belongs to the tab, so switching tabs never reloads a page.
private struct BrowserTabWebView: UIViewRepresentable {
    let tab: BrowserTab

    func makeUIView(context: Context) -> WKWebView {
        tab.webView.overrideUserInterfaceStyle = .dark
        return tab.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
#elseif canImport(AppKit)
private struct BrowserTabWebView: NSViewRepresentable {
    let tab: BrowserTab

    func makeNSView(context: Context) -> WKWebView { tab.webView }
    func updateNSView(_ nsView: WKWebView, context: Context) {}
}
#endif
