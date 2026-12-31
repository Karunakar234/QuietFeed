import CryptoKit
import WebKit

/// Blocks known ad requests natively, before they download (restored from version 7; removed in
/// `df4aecf`). The rules are bundled with the app, not fetched from a server, so they're reviewed with
/// each release like FilterEngine.js. They cover Google's ad networks and YouTube's ad endpoints. They
/// can't stop ads a provider serves from the same stream as the video (Prime Video, see AD_HANDLING.md).
@MainActor
enum AdBlocker {
    /// Includes a fingerprint of the rules, so editing them compiles a fresh list
    /// instead of reusing a stale one from WebKit's store.
    static let identifier: String = {
        let digest = SHA256.hash(data: Data(rules.utf8))
        return "quietfeed-ads-" + digest.prefix(6).map { String(format: "%02x", $0) }.joined()
    }()

    /// The compiled rules, kept after the first load so every page attaches them instantly.
    private(set) static var compiled: WKContentRuleList?

    /// Built from `network_blocks` in rules.json, so block rules are reviewed with the other bundled rules.
    static let rules: String = encode(BundledRuleProvider.loadNow())

    /// Global blocks apply on every page. Provider blocks apply only while that provider's own page
    /// (one of its allowed hosts) is the top document, so a shared ad SDK stays reachable elsewhere.
    static func encode(_ set: RuleSet) -> String {
        var list: [[String: Any]] = (set.networkBlocks ?? []).map {
            ["trigger": ["url-filter": $0], "action": ["type": "block"]]
        }
        for block in set.providerNetworkBlocks ?? [] {
            guard let platform = set.platforms.first(where: { $0.id == block.platformId }) else { continue }
            let tops = platform.allowedHosts.map {
                "^https?://([a-z0-9-]+\\.)*" + NSRegularExpression.escapedPattern(for: $0) + "/"
            }
            for filter in block.urlFilters {
                list.append(["trigger": ["url-filter": filter, "if-top-url": tops], "action": ["type": "block"]])
            }
        }
        guard let data = try? JSONSerialization.data(withJSONObject: list, options: [.sortedKeys]) else { return "[]" }
        return String(data: data, encoding: .utf8) ?? "[]"
    }

    /// Attaches the rules to a page's controller without holding up its load: at once when already
    /// compiled (the usual case, see `prepare`), otherwise as soon as they are, for the page's next requests.
    static func install(into controller: WKUserContentController) {
        if let compiled {
            controller.add(compiled)
            return
        }
        Task { @MainActor in
            if let list = await ruleList() { controller.add(list) }
        }
    }

    /// Called at launch so pages find the rules ready.
    static func prepare() async {
        _ = await ruleList()
    }

    /// From memory if already loaded; else from WebKit's on-disk store (saved by an earlier
    /// launch); compiled only when neither has this version of the rules.
    static func ruleList() async -> WKContentRuleList? {
        if let compiled { return compiled }
        let store = WKContentRuleListStore.default()
        if let saved = try? await store?.contentRuleList(forIdentifier: identifier) {
            compiled = saved
            return saved
        }
        do {
            let list = try await store?.compileContentRuleList(forIdentifier: identifier, encodedContentRuleList: rules)
            compiled = list
            return list
        } catch {
            assertionFailure("Ad block rules failed to compile: \(error)")
            return nil
        }
    }
}
