import Foundation
import Observation

/// "A feed that ends": after a chosen number of posts, a social feed stops and shows a closing card
/// (`Web/Scripts/FeedEnd.js`). Off until the person turns it on.
@MainActor
@Observable
final class FeedEndSettings {
    /// What the page script needs from these settings.
    struct Configuration: Equatable, Encodable {
        let enabled: Bool
        let limit: Int
    }

    private enum Key {
        static let enabled = "feedEndEnabled"
        static let postCount = "feedEndPostCount"
        static let onByMode = "feedEndOnByMode"
    }

    static let postCounts = [10, 20, 30, 50]
    static let defaultPostCount = 20
    /// Platforms whose feed posts and home address the page script recognises.
    static let supportedPlatformIDs = ["facebook", "instagram", "x", "reddit", "threads", "linkedin"]

    var isEnabled: Bool {
        didSet { defaults.set(isEnabled, forKey: Key.enabled) }
    }
    private(set) var postCount: Int
    /// The mode that is on ends feeds, whether or not the person's own switch is on.
    var isOnByMode: Bool {
        didSet { defaults.set(isOnByMode, forKey: Key.onByMode) }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = Self.configuration(in: defaults)
        isEnabled = defaults.object(forKey: Key.enabled) as? Bool ?? false
        isOnByMode = defaults.bool(forKey: Key.onByMode)
        postCount = saved.limit
    }

    var configuration: Configuration { Configuration(enabled: isEnabled || isOnByMode, limit: postCount) }

    func setPostCount(_ count: Int) {
        postCount = Self.clamped(count)
        defaults.set(postCount, forKey: Key.postCount)
    }

    func reset() {
        isEnabled = false
        postCount = Self.defaultPostCount
        defaults.removeObject(forKey: Key.enabled)
        defaults.removeObject(forKey: Key.postCount)
    }

    /// The saved settings, for a page that is being created away from any screen.
    static func configuration(in defaults: UserDefaults = .standard) -> Configuration {
        Configuration(
            enabled: (defaults.object(forKey: Key.enabled) as? Bool ?? false) || defaults.bool(forKey: Key.onByMode),
            limit: clamped(defaults.object(forKey: Key.postCount) as? Int ?? defaultPostCount))
    }

    /// The nearest offered count; a tie goes to the smaller one.
    static func clamped(_ count: Int) -> Int {
        let bounded = min(max(count, 0), 1_000)
        return postCounts.min { abs($0 - bounded) < abs($1 - bounded) } ?? defaultPostCount
    }
}
