import SwiftUI

/// Geometry belongs to the hosting window, including Split View and Stage Manager.
struct SapphireViewport: Equatable, Sendable {
    enum Mode: Sendable { case stacked, phoneWide, tablet, sidebar }
    let mode: Mode
    let width: CGFloat
    let height: CGFloat

    init(size: CGSize, phone: Bool, accessible: Bool) {
        width = size.width
        height = size.height
        if accessible || width < 640 || height < 270 {
            mode = .stacked
        } else if phone {
            mode = width > height ? .phoneWide : .stacked
        } else if width >= 960 && width > height && height >= 580 {
            mode = .sidebar
        } else {
            mode = width >= 700 && height >= 520 ? .tablet : .stacked
        }
    }

    var tablet: Bool { mode == .tablet || mode == .sidebar }
    var phoneWide: Bool { mode == .phoneWide }
    var sidebarWidth: CGFloat { mode == .sidebar ? min(276, max(216, width * 0.21)) : 0 }
    var appCount: CGFloat { tablet ? 8 : 6 }
    var cardCount: Int { tablet ? 3 : 2 }
    var heroWidth: CGFloat {
        if phoneWide { return min((width - 52) / 2, max(184, height - 188) * 1.3) }
        return min(540, (width - sidebarWidth - 32) * 0.55)
    }
}

extension EnvironmentValues {
    @Entry var sapphireViewport = SapphireViewport(size: .zero, phone: true, accessible: false)
}
