import SwiftUI

/// One stable navigation destination rendered by `UnifiedFooter`.
struct UnifiedFooterItem: Identifiable {
    let id: String
    let title: String
    var localizedTitle: LocalizedStringResource?
    let symbol: String
    var isActive = false
    var imageURL: URL?
    var badge: Int?
    let action: () -> Void

    init(id: String, title: String, localizedTitle: LocalizedStringResource? = nil, symbol: String,
         isActive: Bool = false, imageURL: URL? = nil, badge: Int? = nil, action: @escaping () -> Void) {
        self.id = id
        self.title = title
        self.localizedTitle = localizedTitle
        self.symbol = symbol
        self.isActive = isActive
        self.imageURL = imageURL
        self.badge = badge
        self.action = action
    }

    var accessibilityTitle: String {
        guard let badge, badge > 0 else { return title }
        return "\(title), \(badge > 99 ? "99 plus" : String(badge)) new"
    }

    var labelText: Text {
        localizedTitle.map(Text.init) ?? Text(title)
    }
}
