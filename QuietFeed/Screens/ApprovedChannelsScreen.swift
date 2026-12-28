import LocalAuthentication
import SwiftUI

/// The device owner's check for Approved channels: the app lock's own system prompt, plus whether the device has
/// a passcode at all. Without one there is nothing to check against, and QuietFeed says so.
enum DeviceOwnerGate {
    nonisolated static func check(reason: String) async -> ApprovedChannelsStore.OwnerCheck {
        switch await AppLock.systemAuthenticate(reason: reason) {
        case .success: return .confirmed
        // Unavailable for any other reason than a missing passcode is a refusal, never a way in.
        case .failure(.unavailable): return hasPasscode ? .refused : .noPasscode
        case .failure: return .refused
        }
    }

    nonisolated static var hasPasscode: Bool {
        var error: NSError?
        if LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) { return true }
        return error?.code != LAError.Code.passcodeNotSet.rawValue
    }
}

/// Settings › Approved channels: the switch, the list and what it doesn't cover.
struct ApprovedChannelsScreen: View {
    @Environment(ApprovedChannelsStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var input = ""
    @State private var message: String?
    @State private var hasPasscode = true

    var body: some View {
        Form {
            ThemedSection(
                "Approved channels",
                footer: "YouTube in QuietFeed plays only videos from the channels below. Anything else, including a video whose channel can’t be confirmed, stays hidden or closed."
            ) {
                Toggle("Only play approved channels", isOn: Binding(
                    get: { store.isEnabled },
                    set: { enabled in Task { await store.setEnabled(enabled) } }
                ))
                .disabled(store.isAuthenticating)
                if hasPasscode {
                    Text("Turning this off or changing the list asks for this device’s Face ID, Touch ID or passcode. Anyone who can unlock the device can change it.")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.textMuted)
                } else {
                    Label("This device has no passcode, so this isn’t protected: anyone holding it can turn this off. Set a passcode in the device’s Settings.",
                          systemImage: "exclamationmark.triangle.fill")
                        .font(TypeRole.footnote)
                        .foregroundStyle(Theme.color.warning)
                }
            }

            ThemedSection("Add a channel") {
                TextField("@handle or channel link", text: $input)
                    .autocorrectionDisabled()
                    #if os(iOS)
                    .textInputAutocapitalization(.never)
                    #endif
                    .submitLabel(.done)
                    .onSubmit(add)
                Button("Add Channel", systemImage: "plus", action: add)
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isAuthenticating)
                Text(message ?? "Use the @handle on the channel’s page, or paste its youtube.com link. Channel names don’t work, because anyone can copy a name.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(message == nil ? Theme.color.textMuted : Theme.color.text)
            }

            ThemedSection("Your channels") {
                if store.channels.isEmpty {
                    Text(store.isEnabled
                         ? "No channels yet, so YouTube shows no videos."
                         : "No channels yet.")
                        .foregroundStyle(Theme.color.textMuted)
                }
                ForEach(store.channels) { channel in
                    HStack(spacing: Space.s12) {
                        VStack(alignment: .leading, spacing: Space.s4) {
                            Text(channel.title)
                            if channel.handle != nil, let channelID = channel.channelID {
                                Text(channelID)
                                    .font(TypeRole.caption)
                                    .foregroundStyle(Theme.color.textMuted)
                            }
                        }
                        Spacer(minLength: Space.s8)
                        Button("Remove", role: .destructive) {
                            Task { await store.remove(channel) }
                        }
                        .buttonStyle(.borderless)
                        .disabled(store.isAuthenticating)
                        .accessibilityLabel("Remove \(channel.title)")
                    }
                    .frame(minHeight: Layout.minTap)
                }
            }

            ThemedSection("What this doesn’t cover") {
                Text("Only the YouTube website inside QuietFeed. YouTube Music, YouTube videos shown inside other platforms, Safari and the YouTube app are not covered. Use Screen Time to limit those.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(Theme.color.textMuted)
                Text("Comments, descriptions and YouTube’s own ads on an approved video still appear unless a filter hides them.")
                    .font(TypeRole.footnote)
                    .foregroundStyle(Theme.color.textMuted)
            }
        }
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, UnifiedFooterMetrics.scrollContentClearance, for: .scrollContent)
        .background { ObsidianGlassBackground() }
        .navigationTitle("Approved Channels")
        .onAppear { hasPasscode = DeviceOwnerGate.hasPasscode }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { hasPasscode = DeviceOwnerGate.hasPasscode }
            if phase == .background { store.endEditing() }
        }
        .onDisappear { store.endEditing() }
    }

    private func add() {
        switch ApprovedChannel.parse(input) {
        case .failure(let error):
            message = error.message
        case .success(let channel):
            Task {
                switch await store.add(channel) {
                case .added:
                    message = "Added \(channel.title)."
                    input = ""
                case .alreadyListed:
                    message = "\(channel.title) is already on the list."
                    input = ""
                case .full:
                    message = "The list holds \(ApprovedChannelsStore.limit) channels. Remove one first."
                case .refused, .noPasscode:
                    message = "Not added. The device’s owner has to confirm."
                }
            }
        }
    }
}

/// Connects an open platform page to the list: passes changes on, and answers the card's "Ask a parent to add it".
/// The page can only ask. The channel shown here has passed the same strict format check as typed text, and nothing
/// is added until the system's own prompt succeeds.
struct ApprovedChannelsPageModifier: ViewModifier {
    let model: WebModel?
    @Environment(ApprovedChannelsStore.self) private var store
    @State private var outcome: String?

    func body(content: Content) -> some View {
        content
            .onChange(of: store.pageOptions) { _, _ in model?.applyApprovedChannels() }
            .alert(
                "Add this channel?",
                isPresented: Binding(
                    get: { model?.approvedChannelRequest != nil },
                    set: { if !$0 { model?.clearApprovedChannelRequest() } }
                ),
                presenting: model?.approvedChannelRequest
            ) { channel in
                Button("Confirm as Parent") { Task { await add(channel) } }
                Button("Cancel", role: .cancel) {}
            } message: { channel in
                Text(verbatim: Self.description(of: channel))
            }
            .alert("Channel not added", isPresented: Binding(
                get: { outcome != nil }, set: { if !$0 { outcome = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(outcome ?? "")
            }
    }

    private static func description(of channel: ApprovedChannel) -> String {
        let id = channel.handle == nil ? nil : channel.channelID
        return [channel.title, id, "Every video from this channel will play. Next, this device asks for its owner."]
            .compactMap { $0 }.joined(separator: "\n")
    }

    private func add(_ channel: ApprovedChannel) async {
        switch await store.addFromPage(channel) {
        case .added, .alreadyListed, .refused: break
        case .full: outcome = "The list holds \(ApprovedChannelsStore.limit) channels. Remove one in Settings first."
        case .noPasscode: outcome = "This device has no passcode, so QuietFeed can’t check who is asking. Set a passcode, or add the channel in Settings › Approved Channels."
        }
    }
}

#if DEBUG
#Preview("Approved channels") {
    NavigationStack { ApprovedChannelsScreen() }.previewEnvironment()
}
#endif
