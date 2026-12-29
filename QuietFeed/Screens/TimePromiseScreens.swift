import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Shows the Time Promise door, last-minute notice and end cover over an open platform, and counts its time.
/// `PlatformScreen` is the only view a platform ever opens in, whatever asked for it (Home, links, widgets,
/// Shortcuts, search, resume, sessions), so attaching this there covers every way in. The Focus block is
/// checked before a platform opens and therefore always comes first.
struct TimePromiseGate: ViewModifier {
    let platform: Platform
    /// The mini-player isn't in front: it is neither counted nor covered.
    var isMinimized = false
    /// Called with true when a cover goes up and the page must be quiet, and with false when it comes down.
    let onHold: (Bool) -> Void
    /// Closes the platform, exactly like its Close button.
    let onDone: () -> Void

    @Environment(TimePromiseStore.self) private var promises
    @Environment(QuietModeStore.self) private var modes
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Refreshed once a second; nil until the platform first comes to the front.
    @State private var latest: TimePromiseStore.Phase?
    @State private var showsNotice = false

    private var phase: TimePromiseStore.Phase {
        if isMinimized { return .off }
        if let mode = modes.active, modes.blocks(platform.id) { return .outsideMode(name: mode.name) }
        return latest ?? promises.phase(for: platform.id)
    }
    private var isInFront: Bool { !isMinimized && scenePhase == .active }

    func body(content: Content) -> some View {
        let current = phase
        content
            .accessibilityHidden(current.holdsPage)
            .overlay(alignment: .bottom) {
                ZStack {
                    if showsNotice && !current.holdsPage { notice }
                }
                .animation(fade, value: showsNotice)
            }
            .overlay {
                // Animated here, never on the page itself: animating a live web view can break its video.
                ZStack {
                    if current.holdsPage { cover(current) }
                }
                .animation(fade, value: current.holdsPage)
            }
            .onChange(of: current.holdsPage, initial: true) { _, holds in
                if holds { dismissKeyboard() }
                onHold(holds)
            }
            .onChange(of: isMinimized) { _, _ in latest = nil }
            .task(id: isInFront) { await countTime() }
            .task(id: current == .running(lastMinute: true)) { await showNotice(current == .running(lastMinute: true)) }
            .onDisappear { promises.leave(platform.id) }
    }

    private var fade: Animation? { reduceMotion ? nil : .easeInOut(duration: Motion.base) }

    private func cover(_ current: TimePromiseStore.Phase) -> some View {
        TimePromiseCover(
            platform: platform, phase: current,
            choose: { minutes in act { promises.choose(minutes: minutes, for: platform.id) } },
            chooseNoLimit: { act { promises.chooseNoLimit(for: platform.id) } },
            extend: { act { promises.extend(platform.id) } },
            askAgain: { act { promises.askAgain(platform.id) } },
            openAnyway: { act { modes.allow(platform.id) } },
            done: {
                promises.finish(platform.id)
                onDone()
            }
        )
        .transition(.opacity)
    }

    /// Runs only while the platform is in front of an active app.
    private func countTime() async {
        guard isInFront else {
            promises.leave(platform.id)
            return
        }
        promises.enter(platform.id)
        while !Task.isCancelled {
            // Time under a mode's cover isn't time in the app.
            if modes.blocks(platform.id) { promises.leave(platform.id) } else { promises.tick(platform.id) }
            refresh()
            do { try await Task.sleep(for: .seconds(1)) } catch { return }
        }
    }

    private func refresh() {
        let new = promises.phase(for: platform.id)
        if latest != new { latest = new }
    }

    private func act(_ change: () -> Void) {
        change()
        refresh()
    }

    private var notice: some View {
        Label("1 minute left", systemImage: "hourglass")
            .font(TypeRole.footnote.weight(.semibold))
            .foregroundStyle(ObsidianGlass.primaryText)
            .padding(.horizontal, Space.s16)
            .padding(.vertical, Space.s8)
            .glassEffect(.regular, in: .capsule)
            .padding(.bottom, UnifiedFooterMetrics.scrollContentClearance)
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
            .transition(.opacity)
    }

    private func showNotice(_ isLastMinute: Bool) async {
        guard isLastMinute else {
            showsNotice = false
            return
        }
        showsNotice = true
        AccessibilityNotification.Announcement("1 minute left in \(platform.name)").post()
        do { try await Task.sleep(for: .seconds(8)) } catch { return }
        showsNotice = false
    }

    /// The keyboard would stay above the cover. What was typed stays in the page.
    private func dismissKeyboard() {
        #if canImport(UIKit)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        #endif
    }
}

/// The door ("How long do you want?") and the end cover, on one calm surface.
private struct TimePromiseCover: View {
    let platform: Platform
    let phase: TimePromiseStore.Phase
    let choose: (Int) -> Void
    let chooseNoLimit: () -> Void
    let extend: () -> Void
    let askAgain: () -> Void
    let openAnyway: () -> Void
    let done: () -> Void

    @AccessibilityFocusState private var isTitleFocused: Bool

    private enum Step: Hashable { case door, end, recent, mode }
    private var step: Step {
        switch phase {
        case .ended: .end
        case .recentlyFinished: .recent
        case .outsideMode: .mode
        default: .door
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Space.s24) {
                PlatformBrandIcon(platformID: platform.id, size: 56)
                VStack(spacing: Space.s8) {
                    title
                        .font(TypeRole.title)
                        .foregroundStyle(ObsidianGlass.primaryText)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($isTitleFocused)
                    message
                        .font(TypeRole.body)
                        .foregroundStyle(ObsidianGlass.secondaryText)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: Space.s12) { actions }
            }
            .padding(Space.s24)
            .frame(maxWidth: 420)
            .obsidianGlassSurface(cornerRadius: Radius.lg)
            .padding(Layout.screenPadding)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .defaultScrollAnchor(.center, for: .alignment)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ObsidianGlassBackground().ignoresSafeArea() }
        .contentShape(Rectangle())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { done() }
        .task(id: step) { isTitleFocused = true }
    }

    private var title: Text {
        switch phase {
        case .ended(let minutes, _, _): Text("That's your \(minutes) minutes")
        case .recentlyFinished: Text("You were just here")
        case .outsideMode(let name): Text("Not part of \(name)")
        default: Text("How long do you want?")
        }
    }

    private var message: Text {
        switch phase {
        case .ended(_, false, _):
            Text("A good place to stop. \(platform.name) stays right where you left it.")
        case .ended(_, true, _):
            Text("And the 5 extra ones too. \(platform.name) stays right where you left it.")
        case .recentlyFinished(let minutes, _):
            Text("You finished your \(minutes) minutes in \(platform.name) a little while ago. You can go back in if you like.")
        case .outsideMode(let name):
            Text("\(platform.name) isn't one of your \(name) apps. Open it anyway and it stays available until the mode ends.")
        default:
            Text("Pick a time for \(platform.name). You can leave whenever you like.")
        }
    }

    @ViewBuilder private var actions: some View {
        switch phase {
        case .ended(_, _, let more):
            doneButton
            if more != .unavailable {
                waitingButton("5 more minutes", offer: more, action: extend)
            }
        case .recentlyFinished(_, let again):
            doneButton
            waitingButton("Choose a new time", offer: again, action: askAgain)
        case .outsideMode:
            Button("Not now") { done() }
                .buttonStyle(.app(.primary, .lg))
            Button("Open anyway") { openAnyway() }
                .buttonStyle(.app(.secondary, .lg))
        default:
            ForEach(TimePromiseStore.choices, id: \.self) { minutes in
                Button("\(minutes) minutes") { choose(minutes) }
                    .buttonStyle(.app(.primary, .lg))
            }
            Button("No limit today") { chooseNoLimit() }
                .buttonStyle(.app(.secondary, .lg))
            Button("Not now") { done() }
                .buttonStyle(.app(.ghost, .md))
        }
    }

    private var doneButton: some View {
        Button("I'm done") { done() }
            .buttonStyle(.app(.primary, .lg))
            .accessibilityHint("Closes \(platform.name)")
    }

    /// Becomes tappable after the short wait, with the seconds shown underneath. VoiceOver hears that there
    /// is a wait without a new value every second.
    private func waitingButton(_ title: LocalizedStringKey, offer: TimePromiseStore.Offer,
                               action: @escaping () -> Void) -> some View {
        VStack(spacing: Space.s4) {
            Button(title) { action() }
                .buttonStyle(.app(.secondary, .lg))
                .disabled(offer != .ready)
                .accessibilityHint(offer == .ready ? Text(verbatim: "") : Text("Available after a short wait"))
            // Always laid out, so nothing moves when the wait is over.
            Text(waitText(offer))
                .font(TypeRole.footnote)
                .monospacedDigit()
                .foregroundStyle(ObsidianGlass.secondaryText)
                .accessibilityHidden(true)
        }
    }

    private func waitText(_ offer: TimePromiseStore.Offer) -> LocalizedStringKey {
        if case .waiting(let seconds) = offer { return "Ready in \(seconds) s" }
        return " "
    }
}

/// Settings ▸ Focus ▸ Time Promise.
struct TimePromiseSettingsScreen: View {
    @Environment(TimePromiseStore.self) private var promises
    @Environment(RuleStore.self) private var ruleStore

    var body: some View {
        Form {
            ThemedSection(
                "Time Promise",
                footer: "When you open an app, QuietFeed asks how long you want. Time counts only while the app is in front of you."
            ) {
                Toggle("Ask Me at the Door", isOn: Binding(
                    get: { promises.isEnabled },
                    set: { promises.setEnabled($0) }
                ))
            }
            if promises.isEnabled {
                ThemedSection(
                    "This Week",
                    footer: "Kept means you finished or left before the time, without the 5 extra minutes. No-limit days aren't counted. This stays on your device."
                ) {
                    let week = promises.weeklyCount()
                    if week.total == 0 {
                        Text("No promises yet this week")
                            .foregroundStyle(ObsidianGlass.secondaryText)
                    } else {
                        Text("Promises kept this week: \(week.kept) of \(week.total)")
                    }
                }
                ForEach(PlatformCategory.grouped(ruleStore.platforms, platformID: \.id), id: \.category) { group in
                    ThemedSection(verbatim: group.category.title) {
                        ForEach(group.items) { platform in
                            Toggle(platform.name, isOn: Binding(
                                get: { promises.isSelected(platform.id) },
                                set: { promises.setSelected($0, platformID: platform.id) }
                            ))
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, UnifiedFooterMetrics.scrollContentClearance, for: .scrollContent)
        .background { ObsidianGlassBackground() }
        .navigationTitle("Time Promise")
    }
}

#if DEBUG
#Preview("Settings") {
    NavigationStack { TimePromiseSettingsScreen() }.previewEnvironment()
}
#endif
