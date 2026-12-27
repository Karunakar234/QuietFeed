import SwiftUI

/// The Home dock's Sapphire Liquid Glass appearance, shared by every footer.
struct UnifiedFooterSurface: ViewModifier {
    let showsLabels: Bool
    let usesPlainSurface: Bool

    func body(content: Content) -> some View {
        let radius = UnifiedFooterMetrics.cornerRadius(showsLabels: showsLabels)
        if usesPlainSurface {
            let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
            content
                .background(ObsidianGlass.panel, in: shape)
                .overlay {
                    shape.strokeBorder(ObsidianGlass.primaryText, lineWidth: 1)
                        .allowsHitTesting(false)
                }
        } else {
            content.sapphireDock(cornerRadius: radius)
        }
    }
}

struct UnifiedFooterSelection: ViewModifier {
    let isActive: Bool
    let usesPlainSurface: Bool
    let namespace: Namespace.ID

    func body(content: Content) -> some View {
        content.background {
            if isActive {
                if usesPlainSurface {
                    Capsule().strokeBorder(ObsidianGlass.cyan, lineWidth: 2)
                } else {
                    Capsule()
                        .fill(LinearGradient(
                            colors: [.white.opacity(0.88), ObsidianGlass.electricBlue.opacity(0.12), .white.opacity(0.64)],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                        .overlay { Capsule().strokeBorder(SpatialCard.spectrum, lineWidth: 1) }
                        .shadow(color: ObsidianGlass.electricBlue.opacity(0.15), radius: 4, y: 2)
                        .matchedGeometryEffect(id: "unified-footer-selection", in: namespace)
                }
            }
        }
    }
}

extension View {
    func unifiedFooterPlacement(safeAreaBottom: CGFloat, hostIsSafeAreaInset: Bool = false) -> some View {
        frame(maxWidth: UnifiedFooterMetrics.maximumWidth)
            .padding(.horizontal, UnifiedFooterMetrics.horizontalMargin)
            .frame(maxWidth: .infinity)
            .padding(
                .bottom,
                hostIsSafeAreaInset
                    ? UnifiedFooterMetrics.safeAreaPadding(safeAreaBottom: safeAreaBottom)
                    : UnifiedFooterMetrics.bottomDistance(safeAreaBottom: safeAreaBottom)
            )
    }
}
