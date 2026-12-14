import Foundation
import OSLog
import SwiftData

extension ModelContext {
    private static let persistenceLog = Logger(subsystem: Bundle.main.bundleIdentifier ?? "QuietFeed",
                                               category: "persistence")

    /// Saves pending changes. A failure is logged with its source location instead of vanishing, as it
    /// did with `context.saveLoggingFailure()`; the caller's behaviour is otherwise unchanged. The error text is
    /// logged as private because it can describe model values.
    @discardableResult
    func saveLoggingFailure(file: StaticString = #fileID, line: UInt = #line) -> Bool {
        do {
            try save()
            return true
        } catch {
            Self.persistenceLog.error(
                "SwiftData save failed at \(String(describing: file), privacy: .public):\(line, privacy: .public): \(error.localizedDescription, privacy: .private)")
            return false
        }
    }
}
