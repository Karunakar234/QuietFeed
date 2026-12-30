// Design-system primitives. Built once, in isolation, before any screen.
// Every component reads Theme tokens only (no raw colours or sizes).
// Open DesignGallery in Xcode previews (light, dark, XXL text) as the design check.
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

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
    let symbol: String          // generic SF Symbol, used when no platform mark is supplied
    var subtitle: String? = nil
    /// When set, the provider's mark from `PlatformBrandIcon` (the app's single logo source) is shown on a
    /// Sapphire crystal tile in its brand tint instead of the generic symbol.
    var platformID: String? = nil
    var state: TileState = .enabled
    var isSelected = false      // onboarding picker mode
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Space.s8) {
                HStack {
                    if let platformID {
                        PlatformBrandIcon(platformID: platformID, size: 30)
                            .frame(width: 46, height: 46)
                            .crystalTile(tint: PlatformAccentProvider.color(for: platformID), cornerRadius: 14)
                            .accessibilityHidden(true)
                    } else {
                        Image(systemName: symbol)
                            .font(.title2)
                            .foregroundStyle(Theme.color.accent)
                            .accessibilityHidden(true)
                    }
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
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: Radius.lg, style: .continuous)
                        .strokeBorder(Theme.color.accent.opacity(0.55), lineWidth: 1.2)
                        .allowsHitTesting(false)
                }
            }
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

    /// A late media event must not replace a page load, network failure or filter status.
    var reportingMediaFailure: WebState {
        switch self {
        case .loaded, .buffering: return .playbackError
        default: return self
        }
    }
}

struct WebStateOverlay: View {
    let state: WebState
    var platformID = ""
    var platformName = "Platform"
    var retry: () -> Void = {}
    var openInSafari: (() -> Void)? = nil
    var copyDiagnostics: (() -> Void)? = nil
    var report: () -> Void = {}

    var body: some View {
        switch state {
        case .loading(let p):
            PlatformLoadingView(platformID: platformID, platformName: platformName, progress: p)
        case .loaded:
            EmptyView()
        case .offline:
            EmptyState(symbol: "wifi.slash", title: "You're offline",
                       message: "The page reloads by itself when you're back online. Your filters stay on.",
                       actionTitle: "Try again", action: retry)
        case .buffering:
            // The provider's player already shows its own buffering state, and Back and Close never
            // go away, so QuietFeed adds nothing over the page. The state still reaches diagnostics.
            EmptyView()
        case .playbackError:
            VStack(spacing: Space.s12) {
                EmptyState(symbol: "play.slash", title: "Playback stopped",
                           message: "The provider could not continue this video.",
                           actionTitle: "Retry", action: retry)
                if let openInSafari { Button("Open in Safari", systemImage: "safari", action: openInSafari) }
                if let copyDiagnostics { Button("Platform Health", systemImage: "waveform.path.ecg", action: copyDiagnostics) }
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

/// A lightweight native loading state. It uses no timer or animated gradient and leaves the
/// persistent browser toolbar outside this overlay reachable throughout navigation.
struct PlatformLoadingView: View {
    let platformID: String
    let platformName: String
    let progress: Double

    private var accent: Color { PlatformAccentProvider.color(for: platformID) }

    var body: some View {
        VStack(spacing: 14) {
            PlatformBrandIcon(platformID: platformID, size: 42)
            Text("Opening \(platformName)")
                .font(.headline)
                .foregroundStyle(ObsidianGlass.primaryText)
            ProgressView(value: progress)
                .tint(accent)
                .frame(maxWidth: 180)
        }
        .padding(22)
        .obsidianGlassSurface(cornerRadius: 20, ambientColor: accent)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ObsidianGlass.background.opacity(0.84))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Loading \(platformName)")
        .accessibilityValue("\(Int(progress * 100)) percent")
    }
}

// MARK: - Web top bar (S07–S09)

/// Account facts QuietFeed can state without asking the provider. A saved account is only a local
/// label; it proves nothing about a live session, so the status stays `unknown` until the page
/// confirms it. Names and emails are never invented.
struct PlatformAccountSummary: Equatable {
    let platformName: String
    let label: String
    let initial: String
    /// Provider-side state from the page's read-only check. Unknown unless a check reported it.
    let status: ProviderAuthStatus

    init(platformName: String, label: String?, status: ProviderAuthStatus = .unknown) {
        self.platformName = platformName
        let trimmed = label?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.label = trimmed.isEmpty ? "Account" : trimmed
        self.initial = String(self.label.prefix(1)).uppercased()
        self.status = status
    }
}

/// The account panel opened from the header avatar: a native popover, which becomes a bottom sheet
/// on iPhone. It shows only actions the app already implements; each one is hidden when unavailable.
struct PlatformAccountPanel: View {
    let summary: PlatformAccountSummary
    var onSwitchAccount: (() -> Void)? = nil
    var onOpenInSafari: (() -> Void)? = nil
    var onSignOut: (() -> Void)? = nil
    /// Opens the provider's own page, where its sign-in runs. Shown only for signed-out or challenged states.
    var onSignIn: (() -> Void)? = nil
    /// Returns to QuietFeed's page actions. Used where page actions also open this panel (no avatar in the header).
    var onPageActions: (() -> Void)? = nil
    /// Offers Sign In while the status is unknown too. Used where the provider's own signed-out control
    /// is hidden and a verified sign-in route exists (YouTube), so sign-in is never out of reach.
    var offersSignInWhileUnknown = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s12) {
            Text("Account")
                .font(.title3.weight(.bold))
                .foregroundStyle(ObsidianGlass.primaryText)
                .accessibilityAddTraits(.isHeader)
            Text("\(summary.platformName) · QuietFeed")
                .font(.footnote)
                .foregroundStyle(ObsidianGlass.secondaryText)
                .padding(.bottom, Space.s4)

            // The label is the QuietFeed account's own name, not the provider's. The status comes from the
            // provider page's structure. No name, email, or token is read from either.
            HStack(spacing: Space.s12) {
                Text(summary.initial)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(ObsidianGlass.primaryText)
                    .frame(width: 52, height: 52)
                    .background(ObsidianGlass.elevatedSurface, in: Circle())
                    .overlay { Circle().strokeBorder(ObsidianGlass.cyan.opacity(0.4), lineWidth: 0.8) }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.label)
                        .font(.headline)
                        .foregroundStyle(ObsidianGlass.primaryText)
                    Text("QuietFeed account")
                        .font(.caption)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Self.statusColor(summary.status))
                            .frame(width: 8, height: 8)
                            .accessibilityHidden(true)
                        Text(Self.statusTitle(summary.status))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ObsidianGlass.primaryText)
                    }
                    .padding(.horizontal, Space.s8)
                    .padding(.vertical, 3)
                    .background(ObsidianGlass.elevatedSurface, in: Capsule())
                    .accessibilityElement(children: .combine)
                }
                Spacer(minLength: 0)
            }
            .padding(Space.s12)
            .background(ObsidianGlass.glassSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityElement(children: .combine)

            VStack(spacing: Space.s8) {
                if let onSignIn, summary.status == .signedOut || summary.status == .authenticationRequired
                    || (offersSignInWhileUnknown && summary.status == .unknown) {
                    if summary.status == .authenticationRequired {
                        row("Re-authenticate", subtitle: "Sign in again on the provider's page",
                            symbol: "arrow.triangle.2.circlepath", action: onSignIn)
                    } else {
                        row("Sign In", subtitle: "Open \(summary.platformName) to sign in on its own page",
                            symbol: "person.crop.circle.badge.plus", action: onSignIn)
                    }
                }
                if let onPageActions {
                    // Stays open: the page actions replace this panel in the same presentation.
                    row("Page Actions", subtitle: "Filters, sessions, sharing, and provider settings",
                        symbol: "ellipsis.circle", dismissesFirst: false, action: onPageActions)
                }
                if let onSwitchAccount {
                    row("Switch Account", subtitle: "Use another account in QuietFeed",
                        symbol: "person.2", action: onSwitchAccount)
                }
                if let onOpenInSafari {
                    row("Open in Safari", subtitle: "Continue this page in Safari",
                        symbol: "safari", action: onOpenInSafari)
                }
                if let onSignOut {
                    row("Sign Out…", subtitle: "Remove this account from QuietFeed",
                        symbol: "rectangle.portrait.and.arrow.right", isDestructive: true, action: onSignOut)
                }
            }

            Button("Cancel") { dismiss() }
                .font(.body.weight(.semibold))
                .foregroundStyle(ObsidianGlass.primaryText)
                .frame(maxWidth: .infinity, minHeight: Layout.minTap)
                .background(ObsidianGlass.glassSurface, in: Capsule())
                .overlay { Capsule().strokeBorder(ObsidianGlass.cyan.opacity(0.6), lineWidth: 0.8) }
                .padding(.top, Space.s4)
        }
        .padding(Space.s20)
        .frame(minWidth: 280)
        .presentationCompactAdaptation(.sheet)
        // Obsidian Glass behind the sheet, not the system grey material.
        .presentationBackground(ObsidianGlass.panel)
    }

    static func statusTitle(_ status: ProviderAuthStatus) -> String {
        switch status {
        case .signedIn: return "Signed in"
        case .signedOut: return "Signed out"
        case .authenticationRequired: return "Authentication required"
        case .authenticating: return "Signing in"
        case .unknown: return "Account status unknown"
        }
    }

    static func statusColor(_ status: ProviderAuthStatus) -> Color {
        switch status {
        case .signedIn: return ObsidianGlass.success
        case .authenticationRequired: return ObsidianGlass.destructive
        case .authenticating: return ObsidianGlass.cyan
        case .signedOut, .unknown: return ObsidianGlass.secondaryText
        }
    }

    /// Each action dismisses the panel first, then runs. Subtitles say what the action does, so
    /// "Sign Out…" is not mistaken for an immediate sign-out; the account screen asks to confirm.
    private func row(_ title: String, subtitle: String, symbol: String, isDestructive: Bool = false,
                     dismissesFirst: Bool = true, action: @escaping () -> Void) -> some View {
        Button {
            if dismissesFirst { dismiss() }
            action()
        } label: {
            HStack(spacing: Space.s12) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .medium))
                    .frame(width: 28)
                    .foregroundStyle(isDestructive ? ObsidianGlass.destructive : ObsidianGlass.cyan)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.medium))
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ObsidianGlass.secondaryText)
            }
            .foregroundStyle(isDestructive ? ObsidianGlass.destructive : ObsidianGlass.primaryText)
            .frame(minHeight: Layout.minTap)
            .padding(.horizontal, Space.s16)
            .padding(.vertical, Space.s8)
            .background(ObsidianGlass.glassSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct ProviderCloseFocus: ViewModifier {
    let request: Int
    @AccessibilityFocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .accessibilityFocused($focused)
            .onChange(of: request) { focused = true }
    }
}

struct WebTopBar: View {
    let title: String
    var platformID = ""
    var accountLabel: String? = nil
    var isCompact = false
    /// False for a logo-only capsule (YouTube, YouTube Music): the platform's symbol without its name,
    /// the local account label, or the status line (QF-UNIFIED-HEADER-010).
    var showsTitle = true
    /// QuietFeed's local account avatar and status dot. Without it, page actions open the account panel
    /// in the same presentation, through an "Account and Status" entry.
    var showsAccountAvatar = true
    /// The provider has a verified sign-in route (`ProviderSignInRoute`); see `offersSignInWhileUnknown`.
    var hasProviderSignInRoute = false
    var showsForward = false
    var onClose: (() -> Void)? = nil
    var closeFocusRequest = 0
    var onPost: (() -> Void)? = nil
    var onMinimize: (() -> Void)? = nil
    var onPictureInPicture: (() -> Void)? = nil
    var onFilters: (() -> Void)? = nil
    var onSave: (() -> Void)? = nil
    var onSessions: (() -> Void)? = nil
    var onDiagnostics: (() -> Void)? = nil
    var onForward: () -> Void = {}
    var onExpand: () -> Void = {}
    var onAccount: () -> Void = {}
    var onReload: () -> Void = {}
    var filtersPaused = false
    var onToggleFilters: () -> Void = {}
    var onOpenInSafari: (() -> Void)? = nil
    /// Shown only where the platform has a verified search route; nil hides the control.
    var onSearch: (() -> Void)? = nil
    /// Provider sign-in state. The avatar shows it; Sign In or Re-authenticate lives in the account panel.
    var authStatus: ProviderAuthStatus = .unknown
    var onSignIn: (() -> Void)? = nil
    /// Opens the list of platforms. The brand row that used to hold it has been removed.
    var onSwitchPlatform: (() -> Void)? = nil
    /// Opens the provider's own settings through its ⋮ menu (YouTube Music). Nil where it is not verified.
    var onProviderSettings: (() -> Void)? = nil
    /// Opens the provider's language and location settings through its Settings sheet. Nil where not verified.
    var onLanguageRegion: (() -> Void)? = nil
    var currentURL: URL? = nil
    /// A Search button in the capsule, before page actions (it then leaves the page-actions list).
    var showsInlineSearch = false
    /// The provider's own profile control, just before Close (YouTube Music). It presses the page's
    /// control; no provider name or picture is read.
    var onProviderProfile: (() -> Void)? = nil
    /// Verified live website controls moved out of a safely replaced provider header.
    var providerHeaderButtons: [ProviderHeaderButton] = []
    /// The provider's name beside its symbol in logo-only headers (never an account name).
    var showsWordmark = false
    /// Sapphire's lighter header: no capsule, a soft pearl fade behind crystal circle buttons.
    var integrated = false
    /// The provider's own menus, reached through its hidden top bar, listed first in the provider section.
    var providerMenuEntries: [OverflowEntry] = []

    private var accent: Color { PlatformAccentProvider.color(for: platformID) }
    // Size and reserved web insets remain provider-specific. Sapphire is shared.
    private var graphite: Bool { false }
    @State private var showsAccountPanel = false
    @State private var showsOverflow = false
    /// The integrated header's account presentation shows the page actions in place of the account panel.
    @State private var accountShowsActions = false
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    /// Landscape iPhone: a shorter capsule, centred at a readable width, like the bottom bar.
    private var isShort: Bool { verticalSizeClass == .compact }

    /// A minimal header kept apart from the page, so it never sits over the site's own controls:
    /// Back and the platform's name on the leading side, Refresh, Mini Player and Close on the
    /// trailing side. Account and posting live in the name's menu. Each control is its own piece
    /// of Liquid Glass; glass shapes are 36pt, inside full 44pt tap targets.
    var body: some View {
        capsuleBar
    }

    private var capsuleBar: some View {
        Group {
            if isCompact { compactBar } else { expandedBar }
        }
        // Chrome, not content: the bar stops growing at the first accessibility size so its controls stay
        // inside the capsule. Larger text still reaches the page and the native sheets.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        // Keep the taller YouTube capsule when vertical space permits.
        .frame(height: ProviderChromeLayout.toolbarHeight(platformID: platformID, isShort: isShort))
        .foregroundStyle(ObsidianGlass.primaryText)
        .buttonStyle(.plain)
        .modifier(HeaderSurface(graphite: graphite, integrated: integrated && !isCompact, accent: accent))
        .frame(maxWidth: isShort ? ProviderChromeLayout.shortMaximumWidth : ProviderChromeLayout.maximumWidth)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, isCompact ? ProviderChromeLayout.compactHorizontalMargin : ProviderChromeLayout.horizontalMargin)
        .padding(.top, ProviderChromeLayout.toolbarTopPadding)
        .animation(Motion.gentle, value: isCompact)
        .accessibilityElement(children: .contain)
    }

    /// QuietFeed's own actions. An approved item also needs a verified route to be offered.
    private var quietFeedEntries: [OverflowEntry] {
        var entries: [OverflowEntry] = []
        if !showsAccountAvatar {
            // No avatar in the header: the account panel opens here, in the same presentation.
            entries.append(OverflowEntry(id: "account", title: "Account and Status",
                                         subtitle: accountLabel.map { "\($0) · \(authStatus.headerLabel)" },
                                         symbol: "person.crop.circle", keepsPanelOpen: true,
                                         action: { accountShowsActions = false }))
        }
        if PlatformOverflowRules.isOffered(.switchAccount, platformID: platformID) {
            entries.append(OverflowEntry(id: "switch-account", title: "Switch Account",
                                         subtitle: "Use another account in QuietFeed", symbol: "person.2", action: onAccount))
        }
        if let onFilters, PlatformOverflowRules.isOffered(.filters, platformID: platformID) {
            entries.append(OverflowEntry(id: "filters", title: "QuietFeed Filters",
                                         subtitle: "Choose what this platform hides", symbol: "line.3.horizontal.decrease.circle", action: onFilters))
        }
        entries.append(OverflowEntry(id: "pause-filters",
                                     title: filtersPaused ? "Resume Filters and Reload" : "Pause Filters and Reload",
                                     symbol: filtersPaused ? "line.3.horizontal.decrease.circle.fill" : "pause.circle",
                                     action: onToggleFilters))
        if let onMinimize, PlatformOverflowRules.isOffered(.minimize, platformID: platformID) {
            entries.append(OverflowEntry(id: "minimize", title: "Shrink to Mini Player",
                                         subtitle: PlatformPlaybackCapabilities.musicDockIDs.contains(platformID) ? "Keep music controls above the tabs" : "Keeps the video in a small window", symbol: "arrow.down.right.and.arrow.up.left", action: onMinimize))
        }
        if let onPictureInPicture {
            entries.append(OverflowEntry(id: "pip", title: "Picture in Picture", symbol: "pip", action: onPictureInPicture))
        }
        if let onSave {
            entries.append(OverflowEntry(id: "save", title: "Save to QuietFeed", symbol: "bookmark", action: onSave))
        }
        if let onSessions {
            entries.append(OverflowEntry(id: "sessions", title: "Browser Sessions", symbol: "rectangle.stack", action: onSessions))
        }
        if let onDiagnostics, PlatformOverflowRules.isOffered(.reportIssue, platformID: platformID) {
            entries.append(OverflowEntry(id: "report", title: "Platform Health",
                                         subtitle: "Check this page or share diagnostics", symbol: "doc.text", action: onDiagnostics))
        }
        if let onClose, PlatformOverflowRules.isOffered(.closePlatform, platformID: platformID) {
            entries.append(OverflowEntry(id: "close", title: "Close \(title)", symbol: "xmark", action: onClose))
        }
        return entries
    }

    /// The provider's page actions. Provider settings stay in the page's own menu.
    private var providerEntries: [OverflowEntry] {
        var entries = providerMenuEntries
        if let onProviderSettings, PlatformOverflowRules.isOffered(.providerSettings, platformID: platformID) {
            entries.append(OverflowEntry(id: "provider-settings", title: "Provider Settings",
                                         subtitle: "\(title)'s own settings page", symbol: "gearshape", action: onProviderSettings))
        }
        if let onSearch, !showsInlineSearch {
            entries.append(OverflowEntry(id: "search", title: "Search \(title)", symbol: "magnifyingglass", action: onSearch))
        }
        if PlatformOverflowRules.isOffered(.refresh, platformID: platformID) {
            entries.append(OverflowEntry(id: "refresh", title: "Refresh Page", symbol: "arrow.clockwise", action: onReload))
        }
        if showsForward {
            entries.append(OverflowEntry(id: "forward", title: "Go Forward", symbol: "chevron.forward", action: onForward))
        }
        if let currentURL {
            entries.append(OverflowEntry(id: "share", title: "Share Page", symbol: "square.and.arrow.up", shareURL: currentURL, action: {}))
            entries.append(OverflowEntry(id: "copy", title: "Copy Page URL", symbol: "doc.on.doc", action: {
                #if canImport(UIKit)
                UIPasteboard.general.url = currentURL
                #elseif canImport(AppKit)
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(currentURL.absoluteString, forType: .string)
                #endif
            }))
        }
        if let onLanguageRegion, PlatformOverflowRules.isOffered(.languageRegion, platformID: platformID) {
            entries.append(OverflowEntry(id: "language-region", title: "Language and Region",
                                         subtitle: "The page's own language and location settings", symbol: "globe", action: onLanguageRegion))
        }
        if let onOpenInSafari, PlatformOverflowRules.isOffered(.openInSafari, platformID: platformID) {
            entries.append(OverflowEntry(id: "safari", title: "Open in Safari",
                                         subtitle: "Opens this page outside QuietFeed", symbol: "safari", action: onOpenInSafari))
        }
        return entries
    }

    private var expandedBar: some View {
        HStack(spacing: 2) {
            Menu {
                if let onSwitchPlatform {
                    Button("Switch Platform", systemImage: "square.grid.2x2", action: onSwitchPlatform)
                }
                Button(action: onAccount) {
                    Label("Switch Account", systemImage: "person.crop.circle")
                }
                if let onPost {
                    Button(action: onPost) {
                        Label("Post", systemImage: "square.and.pencil")
                    }
                }
                Button("Page Actions", systemImage: "slider.horizontal.3") {
                    if showsAccountAvatar { showsOverflow = true } else { openAccountPanel(showingActions: true) }
                }
            } label: {
                Group {
                    if showsTitle {
                        // Widest first. The brand icon goes before the name is ever cut short.
                        ViewThatFits(in: .horizontal) {
                            titleLabel(showingAccount: true, showsIcon: true)
                            titleLabel(showingAccount: false, showsIcon: true)
                            titleLabel(showingAccount: false, showsIcon: false)
                        }
                    } else if showsWordmark {
                        // Widest first: the wordmark goes before the symbol is ever squeezed.
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 6) {
                                PlatformBrandIcon(platformID: platformID, size: 28)
                                Text(title)
                                    .font(.title3.weight(.heavy)).tracking(-0.4)
                                    .foregroundStyle(graphite ? AnyShapeStyle(.primary) : AnyShapeStyle(ProviderWordmark.color(for: platformID)))
                                    .lineLimit(1)
                            }
                            PlatformBrandIcon(platformID: platformID, size: 28)
                        }
                        .padding(.horizontal, Space.s4)
                    } else {
                        PlatformBrandIcon(platformID: platformID, size: 28)
                            .padding(.horizontal, Space.s4)
                    }
                }
                .frame(minHeight: Layout.minTap)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(showsTitle ? (accountLabel.map { "\(title), \($0)" } ?? title) : title)
            .accessibilityHint("Account, page, and posting options")
            .frame(minHeight: Layout.minTap)
            .layoutPriority(1)
            .popover(isPresented: $showsOverflow, arrowEdge: .top) {
                PlatformOverflowPanel(platformName: title, quietFeed: quietFeedEntries, provider: providerEntries)
            }
            // Logo-only headers have no local avatar. Their account panel and page actions share this
            // presentation, so moving between them never chains a second popover.
            .modifier(AccountPanelPresenter(isPresented: showsAccountAvatar ? .constant(false) : $showsAccountPanel,
                                            content: accountPanelContent))

            if filtersPaused {
                Button(action: onToggleFilters) {
                    // Icon only, so it never wraps inside the capsule (QF-UI-012); VoiceOver still reads the label.
                    Label("Filters paused", systemImage: "pause.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(TypeRole.caption)
                        .foregroundStyle(.orange)
                        .padding(.horizontal, Space.s8)
                        .frame(minHeight: 32)
                        .background(.orange.opacity(0.12), in: Capsule())
                }
                .accessibilityHint("Resumes saved filters and reloads this page")
            }

            Spacer(minLength: 0)

            if showsAccountAvatar && accountLabel != nil { accountButton }

            ProviderHeaderButtons(buttons: providerHeaderButtons)

            if showsInlineSearch, let onSearch {
                crystalHeaderButton("Search \(title)", systemImage: "magnifyingglass", action: onSearch)
            }

            if let onProviderProfile {
                crystalHeaderButton("\(title) account on the page", systemImage: "person.crop.circle",
                                    font: .system(size: 22), action: onProviderProfile)
                    .accessibilityHint("Opens \(title)'s own sign-in or account menu")
            }
            if let onClose {
                crystalHeaderButton("Close \(title)", systemImage: "xmark", font: .body.weight(.semibold), action: onClose)
                    .modifier(ProviderCloseFocus(request: closeFocusRequest))
            }
        }
        .padding(.horizontal, 4)
    }

    /// A crystal circle button whose circle and 44 pt frame are inside the label. Styling the Button from
    /// outside left its own bounds, and so its VoiceOver frame and tap area, at the 14 pt glyph (simulator).
    private func crystalHeaderButton(_ label: String, systemImage: String, font: Font? = nil,
                                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(font)
                .crystalCircle(enabled: !graphite)
                .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    /// The account avatar (the QuietFeed account's initial, never provider data) with its sign-in status dot.
    private var accountButton: some View {
        Button {
            openAccountPanel(showingActions: false)
        } label: {
            Text(PlatformAccountSummary(platformName: title, label: accountLabel).initial)
                .font(.footnote.weight(.bold))
                .foregroundStyle(ObsidianGlass.primaryText)
                .frame(width: 32, height: 32)
                .background(ObsidianGlass.elevatedSurface, in: Circle())
                .overlay { Circle().strokeBorder(accent.opacity(0.5), lineWidth: 0.8) }
                .overlay(alignment: .bottomTrailing) {
                    Circle()
                        .fill(PlatformAccountPanel.statusColor(authStatus))
                        .frame(width: 9, height: 9)
                        .overlay { Circle().strokeBorder(ObsidianGlass.background, lineWidth: 1.5) }
                        .offset(x: 1, y: 1)
                        .accessibilityHidden(true)
                }
                .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("\(title) account, \(accountLabel ?? ""), \(PlatformAccountPanel.statusTitle(authStatus))")
        .accessibilityHint("Opens the account panel")
        .modifier(AccountPanelPresenter(isPresented: $showsAccountPanel, content: accountPanelContent))
    }

    private func openAccountPanel(showingActions: Bool) {
        accountShowsActions = showingActions
        showsAccountPanel = true
    }

    /// The account panel, or the page actions in its place, in one presentation.
    @ViewBuilder private var accountPanelContent: some View {
        if accountShowsActions {
            PlatformOverflowPanel(platformName: title, quietFeed: quietFeedEntries, provider: providerEntries)
        } else {
            PlatformAccountPanel(
                summary: PlatformAccountSummary(platformName: title, label: accountLabel, status: authStatus),
                onSwitchAccount: onAccount,
                onOpenInSafari: onOpenInSafari,
                onSignOut: onAccount,
                onSignIn: onSignIn,
                onPageActions: showsAccountAvatar ? nil : { accountShowsActions = true },
                // Sign In is always reachable, since the status can't be verified until the page has loaded.
                offersSignInWhileUnknown: true
            )
        }
    }

    private var compactBar: some View {
        Button(action: onExpand) {
            HStack(spacing: 8) {
                PlatformBrandIcon(platformID: platformID, size: 24)
                if showsTitle {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
                Image(systemName: "chevron.down.circle.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(ObsidianGlass.secondaryText)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Capsule())
        }
        .accessibilityLabel("Show \(title) browser controls")
        .accessibilityHint("Expands the browser toolbar")
    }

    private func titleLabel(showingAccount: Bool, showsIcon: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Space.s8) {
                if showsIcon {
                    PlatformBrandIcon(platformID: platformID, size: 26)
                }
                // Shrinks slightly before it is cut, so the platform name stays readable in the capsule.
                Text(title).font(TypeRole.headline).minimumScaleFactor(0.75)
                if showingAccount, let accountLabel {
                    Text("· \(accountLabel)").font(TypeRole.footnote).foregroundStyle(Theme.color.textMuted)
                }
                Image(systemName: "chevron.down")
                    .font(.caption2)
                    .accessibilityHidden(true)
            }
            // The observed sign-in state, under the title. It is not the saved account's name.
            Text(authStatus.headerLabel)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(PlatformAccountPanel.statusColor(authStatus))
                .lineLimit(1)
        }
        .lineLimit(1)
    }

}

/// One verified provider control rendered in the shared header with stable identity.
struct ProviderHeaderButton: Identifiable {
    let id: ProviderHeaderControl
    let label: String
    let symbol: String
    var badge: String? = nil
    var avatar: URL? = nil
    let action: () -> Void
}

/// Keeps provider-owned header controls in a small, independently invalidated view section.
private struct ProviderHeaderButtons: View {
    let buttons: [ProviderHeaderButton]

    var body: some View {
        ForEach(buttons) { button in
            Button(action: button.action) {
                Group {
                    if let avatar = button.avatar {
                        AsyncImage(url: avatar) { image in image.resizable().scaledToFill() }
                            placeholder: { Image(systemName: button.symbol) }
                            .frame(width: 28, height: 28)
                            .clipShape(Circle())
                    } else {
                        Image(systemName: button.symbol)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if let badge = button.badge {
                        Text(badge)
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(ObsidianGlass.cyan, in: Capsule())
                            .offset(x: 8, y: -7)
                    }
                }
                .frame(minWidth: Layout.minTap, minHeight: Layout.minTap)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(button.label)
        }
    }
}

private struct GraphiteCapsule: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var opaque
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .background {
                if opaque {
                    Capsule().fill(ObsidianGlass.panel)
                } else {
                    Capsule().fill(.regularMaterial).environment(\.colorScheme, .light)
                        .overlay { Capsule().fill(ObsidianGlass.glassSurface.opacity(0.84)) }
                }
            }
            .overlay {
                Capsule().strokeBorder(ObsidianGlass.cyan.opacity(contrast == .increased ? 0.65 : 0.21), lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    @ViewBuilder
    func providerBarSurface(graphite: Bool, accent: Color, header: Bool = false) -> some View {
        if graphite {
            modifier(GraphiteCapsule())
        } else if header {
            platformCapsuleGlass(accent: accent)
        } else {
            platformTintedGlass(RoundedRectangle(cornerRadius: 24, style: .continuous), accent: accent)
        }
    }
}

/// The header's backing: the classic graphite capsule or the floating capsule glass. The integrated
/// treatment draws nothing here: its fade belongs to `IntegratedHeaderBackdrop`, which the screen places
/// once behind the whole header region (status bar included), so no layer reaches outside its own frame.
private struct HeaderSurface: ViewModifier {
    let graphite: Bool
    let integrated: Bool
    let accent: Color

    func body(content: Content) -> some View {
        if graphite || !integrated {
            content.providerBarSurface(graphite: graphite, accent: accent, header: true)
        } else {
            content
        }
    }
}

/// The single owner of the paint behind an integrated header: from the screen's top edge (through the
/// status bar and Dynamic Island) to the header's bottom edge, across the full width. It is opaque, so page
/// content scrolling under the header never shows through, and its fade and accent glow stay inside the
/// frame it is given (no fixed upward or sideways extensions). Replaces the earlier -60 pt / -12 pt
/// extensions in `HeaderSurface`, which were narrower than the screen on iPad and landscape.
struct IntegratedHeaderBackdrop: View {
    let accent: Color
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            ObsidianGlass.background
            LinearGradient(colors: [ObsidianGlass.panel.opacity(reduceTransparency ? 1 : 0.98),
                                    ObsidianGlass.background.opacity(reduceTransparency ? 1 : 0.94),
                                    ObsidianGlass.glassSurface.opacity(reduceTransparency ? 1 : 0.82)],
                           startPoint: .top, endPoint: .bottom)
            if !reduceTransparency {
                RadialGradient(colors: [accent.opacity(0.17), .clear], center: UnitPoint(x: 0, y: 0.8),
                               startRadius: 0, endRadius: 180)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// The platform capsule's Obsidian Glass (radius 24, material under a highlight-to-panel gradient, a
    /// reflective accent border, a faint accent underline, accent shadow). Shared by `WebTopBar` and the
    /// in-app tab browser's bars, so every platform header looks the same.
    func platformCapsuleGlass(accent: Color, underlineWidth: CGFloat = 118) -> some View {
        self
            .platformTintedGlass(RoundedRectangle(cornerRadius: 24, style: .continuous), accent: accent)
    }
}

/// Presents the account panel as a popover (a sheet on iPhone) from whichever control owns it.
private struct AccountPanelPresenter<Panel: View>: ViewModifier {
    @Binding var isPresented: Bool
    let content: Panel

    func body(content view: Content) -> some View {
        view.popover(isPresented: $isPresented, arrowEdge: .top) { content }
    }
}

/// One entry in the platform's overflow panel: a QuietFeed action or a provider page action.
struct OverflowEntry: Identifiable {
    let id: String
    let title: String
    var subtitle: String? = nil
    let symbol: String
    var shareURL: URL? = nil
    /// Swaps the panel's content in place (Account and Status) instead of dismissing it first.
    var keepsPanelOpen = false
    let action: () -> Void
}

/// The platform's overflow menu as an Obsidian Glass panel (QF-HEADER-009). It replaces the system menu,
/// so there is one menu, and it keeps QuietFeed's section apart from the provider's page section.
struct PlatformOverflowPanel: View {
    let platformName: String
    let quietFeed: [OverflowEntry]
    let provider: [OverflowEntry]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.s16) {
                section("QuietFeed", entries: quietFeed, footer: nil)
                section("\(platformName) page", entries: provider,
                        footer: provider.contains { $0.id.hasPrefix("provider-") }
                            ? "Provider settings, account management, and quality or language settings are in \(platformName)'s own menus above."
                            : "Provider settings, account management, and quality or language settings stay in the page's own ⋮ menu.")
            }
            .padding(Space.s16)
        }
        .presentationCompactAdaptation(.sheet)
        .presentationBackground(ObsidianGlass.panel)
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func section(_ title: String, entries: [OverflowEntry], footer: String?) -> some View {
        if !entries.isEmpty {
            VStack(alignment: .leading, spacing: Space.s8) {
                Text(title)
                    .font(TypeRole.footnote.weight(.semibold))
                    .foregroundStyle(ObsidianGlass.secondaryText)
                    .accessibilityAddTraits(.isHeader)
                ForEach(entries) { entry in
                    row(entry)
                }
                if let footer {
                    Text(footer)
                        .font(TypeRole.footnote)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                        .padding(.top, Space.s4)
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ entry: OverflowEntry) -> some View {
        if let shareURL = entry.shareURL {
            ShareLink(item: shareURL) { rowLabel(entry) }
                .buttonStyle(.plain)
        } else {
            Button {
                if !entry.keepsPanelOpen { dismiss() }
                entry.action()
            } label: {
                rowLabel(entry)
            }
            .buttonStyle(.plain)
        }
    }

    private func rowLabel(_ entry: OverflowEntry) -> some View {
        HStack(spacing: Space.s12) {
            Image(systemName: entry.symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(ObsidianGlass.cyan)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title).font(.body.weight(.medium))
                if let subtitle = entry.subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(ObsidianGlass.primaryText)
        .frame(minHeight: Layout.minTap)
        .padding(.horizontal, Space.s16)
        .padding(.vertical, Space.s8)
        .background(ObsidianGlass.glassSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(Rectangle())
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
                    WebTopBar(title: "Instagram", accountLabel: "personal", onClose: {}, onMinimize: {})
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
        .listRowBackground(ObsidianGlass.panel.opacity(0.82))
    }
}
