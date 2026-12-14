import Foundation

/// A throwaway `UserDefaults` suite for one test, so stores never touch the app's real defaults.
/// Callers remove it with `removePersistentDomain(forName:)` using the returned name.
func makeIsolatedDefaults() -> (UserDefaults, String) {
    let suiteName = "QuietFeedTests.Reliability.\(UUID().uuidString)"
    return (UserDefaults(suiteName: suiteName)!, suiteName)
}
