// Design-system primitives. Built once, in isolation, before any screen.
// Every component reads Theme tokens only (no raw colours or sizes).
// Open DesignGallery in Xcode previews (light, dark, XXL text) as the design check.
import SwiftUI

// MARK: - Button

enum ButtonVariant { case primary, secondary, ghost, danger }
enum ButtonSize {
    case sm, md, lg
    var height: CGFloat { switch self { case .sm: 36; case .md: 44; case .lg: 52 } }
    var font: Font { self == .sm ? TypeRole.footnote.weight(.semibold) : TypeRole.headline }
}

struct AppButtonStyle: ButtonStyle {
    var variant: ButtonVariant = .primary
    var size: ButtonSize = .lg
    var isLoading = false
    @Environment(\.isEnabled) private var isEnabled

    private var palette: (bg: Color, fg: Color, stroke: Color?) {
        let c = Theme.color
        switch variant {
        case .primary: return (c.accent, c.onAccent, nil)
        case .secondary: return (c.surface, c.text, c.border)
        case .ghost: return (.clear, c.accent, nil)
        case .danger: return (c.danger, c.onAccent, nil)
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        let fg = palette.fg
        let shape = RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
        ZStack {
            configuration.label.opacity(isLoading ? 0 : 1)   // label stays in the tree for VoiceOver
            if isLoading { ProgressView().tint(fg) }
        }
        .font(size.font)
        .foregroundStyle(fg)
        .frame(maxWidth: .infinity, minHeight: max(size.height, Layout.minTap))
        .padding(.horizontal, Space.s16)
        .contentShape(shape)
        .glassEffect(glass, in: shape)
        .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
        .scaleEffect(configuration.isPressed ? 0.98 : 1)
        .animation(.easeOut(duration: Motion.fast), value: configuration.isPressed)
        .accessibilityAddTraits(isLoading ? .updatesFrequently : [])
    }

    private var glass: Glass {
        switch variant {
        case .primary:
            .regular.tint(Theme.color.accent).interactive()
        case .danger:
            .regular.tint(Theme.color.danger).interactive()
        case .secondary, .ghost:
            .regular.interactive()
        }
    }
}

extension ButtonStyle where Self == AppButtonStyle {
    static func app(_ v: ButtonVariant = .primary, _ s: ButtonSize = .lg, loading: Bool = false) -> AppButtonStyle {
        AppButtonStyle(variant: v, size: s, isLoading: loading)
    }
}

// MARK: - Pro badge

struct ProBadge: View {
    var body: some View {
        Text("PRO")
            .font(TypeRole.caption.weight(.bold))
            .padding(.horizontal, Space.s8).padding(.vertical, Space.s4)
            .foregroundStyle(Theme.color.onAccentSoft)
            .background(Theme.color.accentSoft, in: Capsule())
            .accessibilityLabel("Pro feature")
    }
}

// MARK: - Platform tile (S02, S06)

enum TileState { case enabled, disabled, locked }

struct PlatformTile: View {
    let name: String
    let symbol: String          // generic SF Symbol, never a platform logo redrawn
    var subtitle: String? = nil
    var state: TileState = .enabled
    var isSelected = false      // onboarding picker mode
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Space.s8) {
                HStack {
                    Image(systemName: symbol)
                        .font(.title2)
                        .foregroundStyle(Theme.color.accent)
                        .accessibilityHidden(true)
                    Spacer()
                    if state == .locked { ProBadge() }
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Theme.color.accent)
                            .accessibilityHidden(true)
                    }
                }
                Spacer(minLength: Space.s12)
                Text(name)
                    .font(TypeRole.headline)
                    .foregroundStyle(Theme.color.text)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                if let subtitle {
                    Text(subtitle)
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                        .lineLimit(2)
                }
            }
            .padding(Space.s16)
            .frame(maxWidth: .infinity, minHeight: 120, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
            .glassEffect(
                isSelected
                    ? .regular.tint(Theme.color.accent.opacity(0.26)).interactive()
                    : .regular.interactive(),
                in: .rect(cornerRadius: Radius.lg)
            )
            .opacity(state == .disabled ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint(state == .locked ? "Requires Pro" : "")
    }
}

// MARK: - Toggle row (S12, S13, S16)

struct ToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool
    var isLocked = false
    var onLockedTap: () -> Void = {}

    var body: some View {
        HStack(spacing: Space.s12) {
            VStack(alignment: .leading, spacing: Space.s4) {
                HStack(spacing: Space.s8) {
                    Text(title).font(TypeRole.body).foregroundStyle(Theme.color.text)
                    if isLocked { ProBadge() }
                }
                if let subtitle {
                    Text(subtitle).font(TypeRole.footnote).foregroundStyle(Theme.color.textMuted)
                }
            }
            Spacer()
            if isLocked {
                Button(action: onLockedTap) { Image(systemName: "lock.fill").foregroundStyle(Theme.color.textMuted) }
                    .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                    .accessibilityLabel("Unlock with Pro")
            } else {
                Toggle("", isOn: $isOn).labelsHidden().tint(Theme.color.accent)
            }
        }
        .frame(minHeight: Layout.minTap)
        .accessibilityElement(children: isLocked ? .contain : .combine)
    }
}

// MARK: - Plan card (S05)

struct PlanCard: View {
    let title: String
    let price: String
    let detail: String
    var badge: String? = nil
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Space.s12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Theme.color.accent : Theme.color.borderInput)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Space.s4) {
                    HStack {
                        Text(title).font(TypeRole.headline)
                        if let badge {
                            Text(badge).font(TypeRole.caption.weight(.bold))
                                .padding(.horizontal, Space.s8).padding(.vertical, Space.s4)
                                .foregroundStyle(Theme.color.onAccent)
                                .background(Theme.color.accent, in: Capsule())
                        }
                    }
                    Text(detail).font(TypeRole.footnote).foregroundStyle(Theme.color.textMuted)
                }
                Spacer()
                Text(price).font(TypeRole.headline)
            }
            .foregroundStyle(Theme.color.text)
            .padding(Space.s16)
            .background(Theme.color.surfaceRaised, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .strokeBorder(isSelected ? Theme.color.accent : Theme.color.border, lineWidth: isSelected ? 2 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

// MARK: - Web container states (S07–S09)

enum WebState: Equatable {
    case loading(progress: Double)
    case loaded
    case offline
    case buffering
    case playbackError
    case error(String)
    case filtersUpdating      // remote rules being applied
    case filterProblem        // engine detected a rule miss
}

struct WebStateOverlay: View {
    let state: WebState
    var retry: () -> Void = {}
    var openInSafari: (() -> Void)? = nil
    var copyDiagnostics: (() -> Void)? = nil
    var report: () -> Void = {}

    var body: some View {
        switch state {
        case .loading(let p):
            VStack { ProgressView(value: p).tint(Theme.color.accent); Spacer() }
                .accessibilityLabel("Loading").accessibilityValue("\(Int(p * 100)) percent")
        case .loaded:
            EmptyView()
        case .offline:
            EmptyState(symbol: "wifi.slash", title: "You're offline",
                       message: "The page reloads by itself when you're back online. Your filters stay on.",
                       actionTitle: "Try again", action: retry)
        case .buffering:
            VStack {
                Banner(kind: .info, text: "The provider is buffering. Back and Close remain available.")
                Spacer()
            }
            .allowsHitTesting(false)
        case .playbackError:
            VStack(spacing: Space.s12) {
                EmptyState(symbol: "play.slash", title: "Playback stopped",
                           message: "The provider could not continue this video.",
                           actionTitle: "Retry", action: retry)
                if let openInSafari { Button("Open in Safari", systemImage: "safari", action: openInSafari) }
                if let copyDiagnostics { Button("Copy playback diagnostics", systemImage: "doc.on.doc", action: copyDiagnostics) }
            }
        case .error(let msg):
            VStack(spacing: Space.s12) {
                EmptyState(symbol: "exclamationmark.triangle", title: "Page didn't load",
                           message: msg, actionTitle: "Reload", action: retry)
                if let openInSafari { Button("Open in Safari", systemImage: "safari", action: openInSafari) }
                if let copyDiagnostics { Button("Playback diagnostics", systemImage: "doc.text", action: copyDiagnostics) }
            }
        case .filtersUpdating:
            VStack { Banner(kind: .info, text: "Updating filters…"); Spacer() }
        case .filterProblem:
            VStack {
                Banner(kind: .warning, text: "Something slipped through? Tell us.", actionTitle: "Report", action: report)
                Spacer()
            }
        }
    }
}

// MARK: - Web top bar (S07–S09)

struct WebTopBar: View {
    let title: String
    var symbol = "globe"
    var accountLabel: String? = nil
    var showsBack = false
    /// The page is a single item someone sent, so Back returns to the chat it came from.
    var backReturnsToChat = false
    var onClose: (() -> Void)? = nil
    var onPost: (() -> Void)? = nil
    var onMinimize: (() -> Void)? = nil
    var onPictureInPicture: (() -> Void)? = nil
    var onFilters: (() -> Void)? = nil
    var onSave: (() -> Void)? = nil
    var onDiagnostics: (() -> Void)? = nil
    var onBack: () -> Void = {}
    var onAccount: () -> Void = {}
    var onReload: () -> Void = {}
    var filtersPaused = false
    var onToggleFilters: () -> Void = {}
    var onOpenInSafari: (() -> Void)? = nil

    /// A minimal header kept apart from the page, so it never sits over the site's own controls:
    /// Back and the platform's name on the leading side, Refresh, Mini Player and Close on the
    /// trailing side. Account and posting live in the name's menu. Each control is its own piece
    /// of Liquid Glass; glass shapes are 36pt, inside full 44pt tap targets.
    var body: some View {
        HStack(spacing: Space.s4) {
            Button(action: onBack) {
                Label(backReturnsToChat ? "Back to chat" : "Back", systemImage: "chevron.backward")
                    .labelStyle(.iconOnly)
            }
            .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
            .disabled(!showsBack)
            .opacity(showsBack ? 1 : 0.35)

            Menu {
                Button(action: onAccount) {
                    Label("Switch Account", systemImage: "person.crop.circle")
                }
                if let onPost {
                    Button(action: onPost) {
                        Label("Post", systemImage: "square.and.pencil")
                    }
                }
            } label: {
                ViewThatFits(in: .horizontal) {
                    titleLabel(showingAccount: true)
                    titleLabel(showingAccount: false)
                }
                .frame(minHeight: Layout.minTap)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(accountLabel.map { "\(title), \($0)" } ?? title)
            .accessibilityHint("Account and posting options")
            .frame(minHeight: Layout.minTap)
            .layoutPriority(1)

            if filtersPaused {
                Button(action: onToggleFilters) {
                    Label("Filters paused", systemImage: "pause.circle.fill")
                        .font(TypeRole.caption)
                        .foregroundStyle(.orange)
                        .padding(.horizontal, Space.s8)
                        .frame(minHeight: 32)
                        .background(.orange.opacity(0.12), in: Capsule())
                }
                .accessibilityHint("Resumes saved filters and reloads this page")
            }

            Spacer(minLength: 0)

            Menu {
                if let onFilters {
                    Button("Filters", systemImage: "line.3.horizontal.decrease.circle", action: onFilters)
                }
                if let onPictureInPicture {
                    Button("Picture in Picture", systemImage: "pip", action: onPictureInPicture)
                }
                if let onSave {
                    Button("Save to QuietFeed", systemImage: "bookmark", action: onSave)
                }
                Button(action: onToggleFilters) {
                    Label(filtersPaused ? "Resume filters and reload this page" : "Pause filters and reload this page",
                          systemImage: filtersPaused ? "line.3.horizontal.decrease.circle.fill" : "pause.circle")
                }
                Button("Reload", systemImage: "arrow.clockwise", action: onReload)
                if let onOpenInSafari {
                    Button("Open in Safari", systemImage: "safari", action: onOpenInSafari)
                }
                if let onDiagnostics {
                    Button("Playback diagnostics", systemImage: "doc.text", action: onDiagnostics)
                }
            } label: {
                Label("Page actions", systemImage: "ellipsis.circle")
                    .labelStyle(.iconOnly)
                    .frame(width: Layout.minTap, height: Layout.minTap)
                    .contentShape(Rectangle())
            }
            .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
            if let onMinimize {
                Button("Shrink to mini player", systemImage: "arrow.down.right.and.arrow.up.left", action: onMinimize)
                    .labelStyle(.iconOnly)
                    .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
            }
            if let onClose {
                Button("Close \(title)", systemImage: "xmark", action: onClose)
                    .labelStyle(.iconOnly)
                    .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
            }
        }
        .foregroundStyle(Theme.color.text)
        .buttonStyle(.borderless)
        .controlSize(.large)
        .padding(.horizontal, Space.s12)
        .frame(minHeight: Layout.webTopBar + Space.s8)
        .background(ObsidianGlass.panel.opacity(0.52), in: RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .glassEffect(.regular, in: .rect(cornerRadius: Radius.lg))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                .strokeBorder(ObsidianGlass.hairline)
        }
        .padding(.horizontal, Space.s8)
        .padding(.top, Space.s4)
    }

    private func titleLabel(showingAccount: Bool) -> some View {
        HStack(spacing: Space.s8) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.color.accent)
                .accessibilityHidden(true)
            Text(title).font(TypeRole.headline)
            if showingAccount, let accountLabel {
                Text("· \(accountLabel)").font(TypeRole.footnote).foregroundStyle(Theme.color.textMuted)
            }
            Image(systemName: "chevron.down")
                .font(.caption2)
                .accessibilityHidden(true)
        }
        .lineLimit(1)
    }

}

// MARK: - Countdown (S11, Live Activity uses the same layout)

struct CountdownView: View {
    let endsAt: Date
    var label = "Quick Post"

    var body: some View {
        VStack(spacing: Space.s4) {
            Text(label.uppercased()).font(TypeRole.caption).foregroundStyle(Theme.color.textMuted)
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let remaining = max(0, Int(endsAt.timeIntervalSince(context.date)))
                Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                    .font(TypeRole.stat)
                    .foregroundStyle(remaining < 60 ? Theme.color.danger : Theme.color.accent)
                    .monospacedDigit()
            }
        }
        .padding(Space.s16)
        .glassEffect(.regular, in: .rect(cornerRadius: Radius.md))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), time remaining")
    }
}

// MARK: - Stat card (S10)

struct StatCard: View {
    let title: String
    let value: String?
    var delta: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s4) {
            Text(title).font(TypeRole.footnote).foregroundStyle(Theme.color.textMuted)
            Text(value ?? "—").font(TypeRole.stat).foregroundStyle(Theme.color.text)
            if let delta {
                Text(delta).font(TypeRole.caption).foregroundStyle(Theme.color.accent)
            }
        }
        .padding(Space.s16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: Radius.md))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Banner (S15)

enum BannerKind { case info, warning, success, error }

struct Banner: View {
    let kind: BannerKind
    let text: String
    var actionTitle: String? = nil
    var action: () -> Void = {}

    private var tint: Color {
        switch kind {
        case .info: Theme.color.accent
        case .warning: Theme.color.warning
        case .success: Theme.color.success
        case .error: Theme.color.danger
        }
    }

    private var symbol: String {
        switch kind {
        case .info: "info.circle.fill"
        case .success: "checkmark.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .error: "xmark.octagon.fill"
        }
    }

    var body: some View {
        HStack(spacing: Space.s8) {
            Image(systemName: symbol)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(text).font(TypeRole.footnote).foregroundStyle(Theme.color.text)
            Spacer(minLength: 0)
            if let actionTitle {
                Button(actionTitle, action: action).font(TypeRole.footnote.weight(.semibold)).tint(Theme.color.accent)
            }
        }
        .padding(Space.s12)
        .glassEffect(.regular, in: .rect(cornerRadius: Radius.md))
        .padding(.horizontal, Space.s16)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Empty state

struct EmptyState: View {
    let symbol: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: () -> Void = {}

    var body: some View {
        VStack(spacing: Space.s12) {
            Image(systemName: symbol).font(.largeTitle).foregroundStyle(Theme.color.textMuted)
                .accessibilityHidden(true)
            Text(title).font(TypeRole.title3).foregroundStyle(Theme.color.text)
            Text(message).font(TypeRole.body).foregroundStyle(Theme.color.textMuted).multilineTextAlignment(.center)
            if let actionTitle {
                Button(actionTitle, action: action).buttonStyle(.app(.primary, .md)).frame(maxWidth: 240)
            }
        }
        .padding(Space.s24)
        .frame(maxWidth: Layout.maxReadableWidth)
        .glassEffect(.regular, in: .rect(cornerRadius: Radius.lg))
    }
}

// MARK: - Gallery (the design-system check)

struct DesignGallery: View {
    @State private var toggleA = true
    @State private var toggleB = false
    @State private var plan = 1

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s24) {
                section("Buttons") {
                    Button("Continue") {}.buttonStyle(.app())
                    Button("Restore purchases") {}.buttonStyle(.app(.secondary))
                    Button("Not now") {}.buttonStyle(.app(.ghost, .md))
                    Button("Log out") {}.buttonStyle(.app(.danger, .md))
                    Button("Purchasing") {}.buttonStyle(.app(loading: true))
                    Button("Disabled") {}.buttonStyle(.app()).disabled(true)
                }
                section("Platform tiles") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: Space.s12) {
                        PlatformTile(name: "Instagram", symbol: "camera", subtitle: "Feed & DMs") {}
                        PlatformTile(name: "YouTube", symbol: "play.rectangle", subtitle: "No Shorts", isSelected: true) {}
                        PlatformTile(name: "Facebook", symbol: "person.2", state: .locked) {}
                        PlatformTile(name: "X", symbol: "text.bubble", state: .disabled) {}
                    }
                }
                section("Toggle rows") {
                    ToggleRow(title: "Hide Reels", subtitle: "Tab, feed and profile grids", isOn: $toggleA)
                    ToggleRow(title: "Hide suggested posts", isOn: $toggleB, isLocked: true)
                }
                section("Plans") {
                    PlanCard(title: "Yearly", price: "$—", detail: "Billed once a year", badge: "Best value", isSelected: plan == 1) { plan = 1 }
                    PlanCard(title: "Monthly", price: "$—", detail: "Cancel anytime", isSelected: plan == 0) { plan = 0 }
                }
                section("Stats & countdown") {
                    HStack { StatCard(title: "Time saved today", value: "1h 12m", delta: "▲ 18m vs. avg"); StatCard(title: "This week", value: nil) }
                    CountdownView(endsAt: .now.addingTimeInterval(600)).frame(maxWidth: .infinity)
                }
                section("Banners") {
                    Banner(kind: .info, text: "Updating filters…")
                    Banner(kind: .warning, text: "Something slipped through?", actionTitle: "Report")
                    Banner(kind: .success, text: "Pro unlocked")
                    Banner(kind: .error, text: "Purchase failed")
                }
                section("Web chrome & states") {
                    WebTopBar(title: "Instagram", accountLabel: "personal", showsBack: true,
                              backReturnsToChat: true, onClose: {}, onMinimize: {})
                    EmptyState(symbol: "wifi.slash", title: "You're offline", message: "Reconnect and try again.", actionTitle: "Try again")
                }
            }
            .padding(Layout.screenPadding)
        }
        .background(Theme.color.bg)
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: Space.s12) {
            Text(title).font(TypeRole.title3).foregroundStyle(Theme.color.text)
            content()
        }
    }
}

#Preview("Light") { DesignGallery() }
#Preview("Dark") { DesignGallery().preferredColorScheme(.dark) }
#Preview("XXL text") { DesignGallery().dynamicTypeSize(.accessibility2) }

// MARK: - Form sections

/// A Form section whose header and footer use the theme's muted text colour. The system's
/// section grey is about 3.3:1 on the grouped background in Light mode, below the 4.5:1
/// WCAG AA asks for; `textMuted` is 5.88:1.
struct ThemedSection<Content: View>: View {
    private let header: Text
    private let footer: Text?
    private let content: Content

    init(_ title: LocalizedStringKey, footer: LocalizedStringKey? = nil, @ViewBuilder content: () -> Content) {
        self.header = Text(title)
        self.footer = footer.map { Text($0) }
        self.content = content()
    }

    /// For titles that are data, such as a platform's name.
    init<S: StringProtocol>(verbatim title: S, @ViewBuilder content: () -> Content) {
        self.header = Text(title)
        self.footer = nil
        self.content = content()
    }

    var body: some View {
        Section {
            content
        } header: {
            header.foregroundStyle(Theme.color.textMuted)
        } footer: {
            if let footer { footer.foregroundStyle(Theme.color.textMuted) }
        }
    }
}
