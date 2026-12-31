import Foundation

/// A platform Stillfeed can open. Decoded from rules.json (snake_case keys).
struct Platform: Codable, Identifiable, Hashable {
    enum LaunchMethod: String, Codable {
        case embeddedWebsite
        case websiteWithAppFallback
    }

    enum DeepLinkBehavior: String, Codable {
        case quietFeedRoute
        case providerWebsiteOnly
    }

    let id: String
    let name: String
    let baseUrl: URL
    let allowedHosts: [String]
    let symbol: String
    let tagline: String?
    let isPro: Bool

    /// QuietFeed always tries the supported website first. Services known to restrict some
    /// WebKit playback clearly advertise that their official app may be required.
    var preferredLaunchMethod: LaunchMethod {
        let appFallbackPlatforms: Set<String> = [
            "netflix", "amazon_prime", "hbo_max", "disney_plus", "hulu",
            "paramount_plus", "peacock",
            "aha", "etv_win", "sun_nxt", "apple_tv", "tubi", "pluto_tv", "zee5", "crunchyroll"
        ]
        return appFallbackPlatforms.contains(id) ? .websiteWithAppFallback : .embeddedWebsite
    }

    var deepLinkBehavior: DeepLinkBehavior { .quietFeedRoute }

    var category: PlatformCategory { PlatformCategory.of(id) }
}

/// How platform lists are grouped on Home and in the Platforms sheet. Order here is display order.
enum PlatformCategory: String, CaseIterable, Identifiable {
    case social, video, live, streaming, indian, music, more

    var id: Self { self }

    var title: String {
        switch self {
        case .social: String(localized: "Social", comment: "Platform category heading")
        case .video: String(localized: "Video", comment: "Platform category heading")
        case .live: String(localized: "Live", comment: "Platform category heading")
        case .streaming: String(localized: "Streaming", comment: "Platform category heading")
        case .indian: String(localized: "Indian", comment: "Platform category heading")
        case .music: String(localized: "Music", comment: "Platform category heading")
        case .more: String(localized: "More", comment: "Platform category heading")
        }
    }

    var symbol: String {
        switch self {
        case .social: "person.2.fill"
        case .video: "play.rectangle.fill"
        case .live: "dot.radiowaves.left.and.right"
        case .streaming: "tv.fill"
        case .indian: "film.stack.fill"
        case .music: "music.note"
        case .more: "square.grid.2x2.fill"
        }
    }

    /// A platform added later without a category appears under More rather than being hidden.
    static func of(_ platformID: String) -> PlatformCategory {
        switch platformID {
        case "instagram", "facebook", "x", "reddit", "threads", "tiktok", "linkedin": .social
        case "youtube", "tubi", "dailymotion": .video
        // Live channels and streams.
        case "twitch", "pluto_tv": .live
        case "netflix", "amazon_prime", "hbo_max", "disney_plus", "hulu", "paramount_plus", "peacock",
             "apple_tv", "crunchyroll": .streaming
        case "aha", "etv_win", "sun_nxt", "zee5": .indian
        case "youtube_music", "spotify", "pandora", "amazon_music": .music
        default: .more
        }
    }

    /// Groups items by category in display order, keeping each list's existing order within a group
    /// (so favourites and the person's own ordering still apply). Empty categories are left out.
    static func grouped<Item>(_ items: [Item], platformID: (Item) -> String) -> [(category: PlatformCategory, items: [Item])] {
        let buckets = Dictionary(grouping: items) { of(platformID($0)) }
        return allCases.compactMap { category in
            guard let items = buckets[category], !items.isEmpty else { return nil }
            return (category, items)
        }
    }
}

/// One filter rule. Rules are data: selectors, patterns and an action from a fixed set.
struct FilterRule: Codable, Hashable {
    enum Action {
        static let hide = "hide"
        static let remove = "remove"
        static let redirect = "redirect"
        static let blockNavigation = "block_navigation"
        static let disableScroll = "disable_scroll"
        static let skipAds = "skip_ads"
        /// Clicks only a provider's visible, enabled Skip Ad control named by the rule, while the rule's
        /// ad indicator is visible. Never seeks, changes speed, or mutes (QF-AD).
        static let skipAdButton = "skip_ad_button"
        static let autoHideTop = "autohide_top"
        static let autoHideBottom = "autohide_bottom"
        static let click = "click"
    }

    let platformId: String
    let key: String
    let title: String
    let detail: String?
    let action: String
    let selectors: [String]?
    let urlPatterns: [String]?
    let textMatches: [String]?
    let redirectTo: String?
    let isPro: Bool
    let defaultOn: Bool
    /// For skip_ad_button: selectors for a visible ad indicator. Both lists are required for that action.
    var adSelectors: [String]? = nil
    /// Selectors hidden with visibility while an ad shows (skip-button rules). Never display:none, so playback and layout stay the same.
    var adHideSelectors: [String]? = nil
    /// Keys removed from the provider's player response while this rule is on, so no ad is scheduled (YouTube).
    var adResponseKeys: [String]? = nil
    /// For skip_ads: press the provider's Skip control only; never seek, mute, or speed up its media.
    var mediaUntouched: Bool? = nil
    /// For hide/remove: hide a matched container only when one of its short labels (an element's own text
    /// or an `aria-label`) matches exactly, e.g. a feed post's "Sponsored" tag. Unlike `textMatches`, the
    /// post's own words never count.
    var labelMatches: [String]? = nil
}

/// A network block that applies only on one provider's pages (WebKit `if-top-url`), for ad servers that
/// other providers may need for playback, such as Google's IMA SDK.
struct ProviderNetworkBlock: Codable, Hashable {
    let platformId: String
    let urlFilters: [String]
}

struct RuleSet: Codable {
    let version: Int
    let platforms: [Platform]
    let rules: [FilterRule]
    /// URL filters for requests blocked natively before they download (`AdBlocker`, a WKContentRuleList).
    /// Only independently delivered ad resources belong here; a provider's own stream never does.
    var networkBlocks: [String]? = nil
    /// Blocks applied only while a provider's own page is the top document (`AdBlocker`).
    var providerNetworkBlocks: [ProviderNetworkBlock]? = nil

    static let empty = RuleSet(version: 0, platforms: [], rules: [])

    /// Global ad protection (QF-ZERO-ADS-001): every platform without its own ad rule, including any added
    /// later, gets the generic check in press-only mode. It presses a Skip control the provider shows during an
    /// ad and otherwise leaves the ad playing, or stops playback in Strict Ad-Free Mode. It never seeks,
    /// mutes, hides, or alters a stream, so DRM services and subscriptions are untouched.
    func withGlobalAdProtection() -> RuleSet {
        let adActions: Set = [FilterRule.Action.skipAds, FilterRule.Action.skipAdButton]
        let covered = Set(rules.filter { adActions.contains($0.action) }.map(\.platformId))
        let added = platforms.filter { !covered.contains($0.id) }.map { platform in
            FilterRule(platformId: platform.id, key: "skip_ads", title: "Skip ads",
                       detail: "Presses \(platform.name)'s own Skip control when an ad offers one. Ads without one play normally, or stop playback in Strict Ad-Free Mode.",
                       action: FilterRule.Action.skipAds, selectors: [], urlPatterns: [], textMatches: [],
                       redirectTo: nil, isPro: false, defaultOn: true, mediaUntouched: true)
        }
        return RuleSet(version: version, platforms: platforms, rules: rules + added, networkBlocks: networkBlocks,
                       providerNetworkBlocks: providerNetworkBlocks)
    }

    /// Structural release checks. DOM selectors are exercised by the JavaScript fixture suite.
    var validationIssues: [String] {
        let actions: Set<String> = [FilterRule.Action.hide, FilterRule.Action.remove,
            FilterRule.Action.redirect, FilterRule.Action.blockNavigation,
            FilterRule.Action.disableScroll, FilterRule.Action.skipAds, FilterRule.Action.skipAdButton,
            FilterRule.Action.autoHideTop, FilterRule.Action.autoHideBottom,
            FilterRule.Action.click]
        let platformIDs = Set(platforms.map(\.id))
        var issues: [String] = []
        // A network block may never match a platform's own site, so pages, sign-in, and media stay reachable.
        let scoped = (providerNetworkBlocks ?? []).flatMap { block in
            if !platformIDs.contains(block.platformId) { issues.append("provider network block \(block.platformId): unknown platform") }
            return block.urlFilters
        }
        for filter in (networkBlocks ?? []) + scoped {
            guard filter.hasPrefix("^https?://"), let regex = try? NSRegularExpression(pattern: filter) else {
                issues.append("network block \(filter): must be a valid ^https?:// URL filter")
                continue
            }
            for platform in platforms {
                let home = platform.baseUrl.absoluteString
                if regex.firstMatch(in: home, range: NSRange(home.startIndex..., in: home)) != nil {
                    issues.append("network block \(filter): matches \(platform.id)'s own site")
                }
            }
        }
        var groups: [String: FilterRule] = [:]
        for rule in rules {
            let label = "\(rule.platformId)/\(rule.key)"
            if !platformIDs.contains(rule.platformId) { issues.append("\(label): unknown platform") }
            if !actions.contains(rule.action) { issues.append("\(label): unknown action") }
            if [FilterRule.Action.hide, FilterRule.Action.remove, FilterRule.Action.click].contains(rule.action), rule.selectors?.isEmpty != false {
                issues.append("\(label): action requires selectors")
            }
            if [FilterRule.Action.redirect, FilterRule.Action.blockNavigation].contains(rule.action), rule.urlPatterns?.isEmpty != false {
                issues.append("\(label): action requires URL patterns")
            }
            // The button mode needs both the control to click and the ad indicator that gates it.
            if rule.action == FilterRule.Action.skipAdButton {
                if rule.selectors?.isEmpty != false { issues.append("\(label): skip button requires selectors") }
                if rule.adSelectors?.isEmpty != false { issues.append("\(label): skip button requires ad selectors") }
            }
            if rule.action == FilterRule.Action.redirect, rule.redirectTo?.isEmpty != false {
                issues.append("\(label): redirect requires a destination")
            }
            for pattern in (rule.urlPatterns ?? []) + (rule.textMatches ?? []) + (rule.labelMatches ?? []) where (try? NSRegularExpression(pattern: pattern)) == nil {
                issues.append("\(label): invalid regular expression")
            }
            if let first = groups[label] {
                if first.title != rule.title || first.isPro != rule.isPro || first.defaultOn != rule.defaultOn {
                    issues.append("\(label): inconsistent switch metadata")
                }
            } else { groups[label] = rule }
        }
        return issues
    }
}

/// What the Filters screen shows: one switch per rule key (a key can cover several rules).
struct RuleToggle: Identifiable, Hashable {
    var id: String { key }
    let key: String
    let title: String
    let detail: String?
    let isPro: Bool
    let defaultOn: Bool
}

enum FilterPresetKind: String, CaseIterable, Identifiable {
    case minimal = "Minimal"
    case balanced = "Balanced"
    case distractionFree = "Distraction Free"

    var id: Self { self }
    var detail: String {
        switch self {
        case .minimal: "Hide short-form feeds while leaving most provider content unchanged."
        case .balanced: "Restore QuietFeed’s tested defaults for each supported provider."
        case .distractionFree: "Enable every bundled content-control rule for enabled providers."
        }
    }
}

enum FilterPresetLogic {
    static func values(for preset: FilterPresetKind, toggles: [RuleToggle]) -> [String: Bool] {
        Dictionary(uniqueKeysWithValues: toggles.map { toggle in
            let enabled: Bool
            switch preset {
            case .minimal: enabled = ["hide_shorts", "hide_reels"].contains(toggle.key)
            case .balanced: enabled = toggle.defaultOn
            case .distractionFree: enabled = true
            }
            return (toggle.key, enabled)
        })
    }
}

extension JSONDecoder {
    static var rules: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }
}

extension JSONEncoder {
    static var rules: JSONEncoder {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }
}
