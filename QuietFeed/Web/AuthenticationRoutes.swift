import Foundation

/// In-app sign-in rules (QF-AUTH-BROWSER-001). Pure, so navigation and tab decisions are testable
/// without a web view. Nothing here reads, stores, or logs credentials, cookies, or tokens.
enum AuthenticationRoutes {
    /// Identity providers a platform's own sign-in hands off to, beyond its `allowed_hosts`. Exact hosts
    /// only (no suffix matching), so a lookalike such as `accounts.google.com.example.net` never matches.
    /// A navigation to one of these stays inside QuietFeed instead of opening Safari.
    static func identityHosts(for platformID: String) -> Set<String> {
        let google: Set<String> = ["accounts.google.com", "accounts.youtube.com"]
        let apple: Set<String> = ["appleid.apple.com", "idmsa.apple.com"]
        let facebook: Set<String> = ["www.facebook.com", "m.facebook.com"]
        switch platformID {
        case "youtube", "youtube_music":
            return google
        case "spotify":
            // "Continue with Google / Facebook / Apple" on Spotify's own login page.
            return google.union(facebook).union(apple)
        case "instagram":
            return facebook
        case "tiktok":
            // TikTok's web sign-in offers Google, Apple and Facebook alongside its own account.
            return google.union(apple).union(facebook)
        case "x", "reddit", "linkedin":
            // "Sign in with Google / Apple" on these providers' own login pages.
            return google.union(apple)
        // Facebook signs in on facebook.com itself; Threads through instagram.com, both already allowed hosts.
        case "tubi":
            // Tubi's own page offers "Sign in to Tubi with Google" (seen on the simulator, 2026-12-08).
            return google
        case "apple_tv":
            // tv.apple.com signs in with an Apple Account.
            return apple
        case "disney_plus", "hulu":
            // The Disney account used by Disney+ and the Hulu bundle.
            return ["registerdisney.go.com"]
        default:
            return []
        }
    }

    static func isIdentityHost(_ host: String?, platformID: String) -> Bool {
        guard let host = host?.lowercased() else { return false }
        return identityHosts(for: platformID).contains(host)
    }

    /// Paths of the provider's own sign-in and verification pages. Landing on a platform page that is
    /// not one of these, after a sign-in tab was opened, is the cue to recheck the session. It is not
    /// treated as proof of success: the original page's own status check decides that.
    static func isSignInPage(_ url: URL?, platformID: String) -> Bool {
        guard let url else { return false }
        if isIdentityHost(url.host, platformID: platformID) { return true }
        // Whole path segments only, so /authors or /loginhelp-articles are not taken for sign-in.
        let segments = Set(url.path.lowercased().split(separator: "/").map(String.init))
        let markers: Set<String> = ["signin", "sign-in", "login", "log-in", "servicelogin", "identity",
                                    "auth", "challenge", "verify", "mfa", "cvf", "two_factor"]
        return !segments.isDisjoint(with: markers)
    }

    /// The provider's own sign-in page, where one is verified. Elsewhere sign-in starts from the home page.
    static func signInURL(for platformID: String, fallback: URL) -> URL {
        ProviderSignInRoute.url(for: platformID) ?? fallback
    }

    /// `https://host` only: no path, query, fragment, or port. The only form of a URL that diagnostics log.
    static func sanitizedOrigin(_ url: URL?) -> String {
        guard let url, let scheme = url.scheme?.lowercased(), let host = url.host?.lowercased() else { return "none" }
        return "\(scheme)://\(host)"
    }
}

/// How a person prefers to sign in to one platform. Remembered per platform, never per account,
/// and holds no account data.
enum LoginMethod: String, CaseIterable, Identifiable {
    /// The provider's sign-in page in the current page.
    case currentTab
    /// The provider's sign-in page in a separate in-app tab; the original page stays as it was.
    case newTab
    /// Safari or the default browser. Its session is not shared with QuietFeed.
    case externalBrowser

    var id: String { rawValue }

    var title: String {
        switch self {
        case .currentTab: return "Sign In Inside QuietFeed"
        case .newTab: return "Open Login in New Tab"
        case .externalBrowser: return "Open in Safari or Default Browser"
        }
    }

    var detail: String {
        switch self {
        case .currentTab: return "Uses this page. You return here when sign-in finishes."
        case .newTab: return "Keeps this page and any playback as they are."
        case .externalBrowser: return "Signs in there only. QuietFeed stays signed out."
        }
    }

    var symbol: String {
        switch self {
        case .currentTab: return "person.crop.circle.badge.checkmark"
        case .newTab: return "plus.square.on.square"
        case .externalBrowser: return "safari"
        }
    }

    private static func key(_ platformID: String) -> String { "loginMethod.\(platformID)" }

    static func preferred(for platformID: String, defaults: UserDefaults = .standard) -> LoginMethod? {
        defaults.string(forKey: key(platformID)).flatMap(LoginMethod.init(rawValue:))
    }

    static func remember(_ method: LoginMethod, for platformID: String, defaults: UserDefaults = .standard) {
        defaults.set(method.rawValue, forKey: key(platformID))
    }
}

/// The platform page's extra tabs: pop-ups the page opened and tabs opened from QuietFeed (sign-in,
/// Open in New Tab). Bounded, never persisted (their URLs can carry sign-in parameters), and closed
/// with their children so no orphaned pop-up keeps a reference to its opener.
struct BrowserTabList<ID: Hashable> {
    struct Entry: Equatable {
        let id: ID
        let parent: ID?
        let kind: BrowserTabKind
    }

    /// Each tab is a full WKWebView, so a page that opens pop-ups in a loop cannot exhaust memory.
    static var limit: Int { 4 }

    private(set) var entries: [Entry] = []

    var isFull: Bool { entries.count >= Self.limit }

    /// False when full; the caller then refuses the pop-up rather than replacing an open tab.
    mutating func add(_ id: ID, parent: ID?, kind: BrowserTabKind) -> Bool {
        guard !isFull, !entries.contains(where: { $0.id == id }) else { return false }
        entries.append(Entry(id: id, parent: parent, kind: kind))
        return true
    }

    /// Removes the tab and every tab it opened, and returns all removed IDs.
    @discardableResult
    mutating func remove(_ id: ID) -> [ID] {
        guard entries.contains(where: { $0.id == id }) else { return [] }
        var removed = [id]
        var index = 0
        while index < removed.count {
            let current = removed[index]
            removed.append(contentsOf: entries.filter { $0.parent == current }.map(\.id))
            index += 1
        }
        entries.removeAll { removed.contains($0.id) }
        return removed
    }

    @discardableResult
    mutating func removeAll() -> [ID] {
        defer { entries.removeAll() }
        return entries.map(\.id)
    }
}

enum BrowserTabKind: String, Equatable {
    /// Opened by the page itself (`window.open`, `target="_blank"`), with WebKit's related configuration.
    case popup
    /// Opened by QuietFeed for sign-in.
    case authentication
    /// Opened by QuietFeed's Open in New Tab.
    case page
}
