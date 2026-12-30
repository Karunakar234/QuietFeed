import Foundation
#if canImport(CoreSpotlight)
import CoreSpotlight
import UniformTypeIdentifiers
#endif
#if canImport(UIKit)
import UIKit
#endif

enum NativeIntegrationPreferences {
    static let spotlightEnabled = "nativeIntegrations.spotlightEnabled"
    static let indexPlaybackHistory = "nativeIntegrations.indexPlaybackHistory"
    static let personalizedSuggestions = "nativeIntegrations.personalizedSuggestions"
    static let pendingQuickAction = "nativeIntegrations.pendingQuickAction"
}

struct SpotlightRecord: Equatable, Sendable {
    let id: String
    let domain: String
    let title: String
    let subtitle: String?
    let keywords: [String]
    let route: QuietFeedDeepLink
}

#if canImport(CoreSpotlight)
@MainActor
final class QuietSpotlightIndexer {
    static let shared = QuietSpotlightIndexer()
    private let index = CSSearchableIndex.default()
    private let indexedIDsKey = "nativeIntegrations.spotlightIDs"

    func update(records: [SpotlightRecord], enabled: Bool) async {
        guard enabled else {
            await deleteAll()
            return
        }
        let bounded = Array(records.prefix(500))
        let items = bounded.compactMap { record -> CSSearchableItem? in
            guard let route = LauncherSnapshot.deepLinkURL(for: record.route) else { return nil }
            let attributes = CSSearchableItemAttributeSet(contentType: .content)
            attributes.title = record.title
            attributes.contentDescription = record.subtitle
            attributes.keywords = record.keywords
            attributes.contentURL = route
            return CSSearchableItem(uniqueIdentifier: record.id, domainIdentifier: record.domain,
                                    attributeSet: attributes)
        }
        let defaults = UserDefaults.standard
        let previous = Set(defaults.stringArray(forKey: indexedIDsKey) ?? [])
        let current = Set(items.map(\.uniqueIdentifier))
        let removed = Array(previous.subtracting(current))
        if !removed.isEmpty { try? await index.deleteSearchableItems(withIdentifiers: removed) }
        if !items.isEmpty { try? await index.indexSearchableItems(items) }
        defaults.set(Array(current).sorted(), forKey: indexedIDsKey)
    }

    func deleteAll() async {
        let defaults = UserDefaults.standard
        let ids = defaults.stringArray(forKey: indexedIDsKey) ?? []
        if !ids.isEmpty { try? await index.deleteSearchableItems(withIdentifiers: ids) }
        defaults.removeObject(forKey: indexedIDsKey)
    }
}
#endif

#if canImport(UIKit)
@MainActor
enum QuietQuickActionManager {
    static func update(platforms: [LauncherPlatform], hasResumableMedia: Bool) {
        var items: [UIApplicationShortcutItem] = []
        if let youtube = platforms.first(where: { $0.id == "youtube" }) {
            items.append(item(type: "platform:\(youtube.id)", title: "Open YouTube", symbol: "play.rectangle.fill"))
        }
        if hasResumableMedia {
            items.append(item(type: "resume-last", title: "Resume Last Media", symbol: "play.fill"))
        }
        items.append(item(type: "watch-later", title: "Open Watch Later", symbol: "bookmark.fill"))
        if let favorite = platforms.first(where: \.isFavorite), favorite.id != "youtube" {
            items.append(item(type: "platform:\(favorite.id)", title: "Open Favorite Platform", symbol: "star.fill"))
        }
        UIApplication.shared.shortcutItems = Array(items.prefix(4))
    }

    static func route(for type: String) -> QuietFeedDeepLink? {
        if type == "resume-last",
           let item = LauncherSnapshot.sharedSnapshot()?.continueWatching.max(by: { $0.lastPlayedAt < $1.lastPlayedAt }) {
            return .resumeMedia(item.canonicalKey)
        }
        if type == "watch-later" { return .watchLater }
        if type.hasPrefix("platform:") {
            let id = String(type.dropFirst("platform:".count))
            guard id.range(of: "^[A-Za-z0-9_-]{1,80}$", options: .regularExpression) != nil else { return nil }
            return .platform(id)
        }
        return nil
    }

    private static func item(type: String, title: String, symbol: String) -> UIApplicationShortcutItem {
        UIApplicationShortcutItem(type: type, localizedTitle: title, localizedSubtitle: nil,
                                  icon: UIApplicationShortcutIcon(systemImageName: symbol), userInfo: nil)
    }
}

final class QuietFeedAppDelegate: NSObject, UIApplicationDelegate {
    /// OrientationManager owns the mask; outside full screen video it equals the Info.plist set.
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        #if os(iOS)
        OrientationManager.shared.mask
        #else
        .all
        #endif
    }

    func application(_ application: UIApplication, performActionFor shortcutItem: UIApplicationShortcutItem,
                     completionHandler: @escaping (Bool) -> Void) {
        UserDefaults.standard.set(shortcutItem.type, forKey: NativeIntegrationPreferences.pendingQuickAction)
        NotificationCenter.default.post(name: .quietFeedQuickAction, object: nil)
        completionHandler(QuietQuickActionManager.route(for: shortcutItem.type) != nil)
    }
}

extension Notification.Name {
    static let quietFeedQuickAction = Notification.Name("QuietFeedQuickAction")
}
#endif

