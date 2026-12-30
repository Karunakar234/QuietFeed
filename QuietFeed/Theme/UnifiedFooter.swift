import SwiftUI

/// The only QuietFeed navigation footer. Home and every provider supply items to this view.
struct UnifiedFooter: View {
    let items: [UnifiedFooterItem]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Namespace private var selectedPill

    private var usesPlainSurface: Bool {
        reducedEffects || reduceTransparency || contrast == .increased
    }

    private var showsLabels: Bool {
        UnifiedFooterMetrics.showsLabels(
            dynamicTypeIsAccessibilitySize: dynamicTypeSize.isAccessibilitySize,
            compactHeight: verticalSizeClass == .compact
        )
    }

    private var selectionTrigger: String? {
        items.first(where: \.isActive)?.id
    }

    var body: some View {
        HStack(spacing: UnifiedFooterMetrics.tabSpacing) {
            ForEach(items) { item in
                UnifiedFooterButton(
                    item: item,
                    showsLabel: showsLabels,
                    usesPlainSurface: usesPlainSurface,
                    selectedPill: selectedPill
                )
            }
        }
        .buttonStyle(.plain)
        .padding(UnifiedFooterMetrics.internalPadding)
        .frame(height: UnifiedFooterMetrics.height(showsLabels: showsLabels), alignment: .bottom)
        .modifier(UnifiedFooterSurface(showsLabels: showsLabels, usesPlainSurface: usesPlainSurface))
        .animation(
            reduceMotion || usesPlainSurface ? nil : .spring(response: 0.28, dampingFraction: 0.85),
            value: selectionTrigger
        )
        .sensoryFeedback(.selection, trigger: selectionTrigger)
    }
}

private struct UnifiedFooterButton: View {
    let item: UnifiedFooterItem
    let showsLabel: Bool
    let usesPlainSurface: Bool
    let selectedPill: Namespace.ID
    @Environment(\.layoutDirection) private var layoutDirection

    var body: some View {
        Button(action: item.action) {
            VStack(spacing: UnifiedFooterMetrics.iconLabelSpacing) {
                UnifiedFooterIcon(item: item)
                    .overlay(alignment: layoutDirection == .rightToLeft ? .topLeading : .topTrailing) {
                        if let badge = item.badge, badge > 0 {
                            UnifiedFooterBadge(value: badge)
                                .offset(UnifiedFooterMetrics.badgeOffset(
                                    rightToLeft: layoutDirection == .rightToLeft
                                ))
                        }
                    }
                    .accessibilityHidden(true)
                if showsLabel {
                    item.labelText
                        .font(.caption2.weight(item.isActive ? .bold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .foregroundStyle(item.isActive ? ObsidianGlass.cyan : ObsidianGlass.primaryText)
            .frame(
                minWidth: UnifiedFooterMetrics.minimumTouchTarget,
                maxWidth: .infinity,
                minHeight: UnifiedFooterMetrics.itemHeight(showsLabels: showsLabel)
            )
            .contentShape(Rectangle())
            .modifier(UnifiedFooterSelection(
                isActive: item.isActive,
                usesPlainSurface: usesPlainSurface,
                namespace: selectedPill
            ))
        }
        .accessibilityLabel(item.localizedTitle == nil ? Text(item.accessibilityTitle) : item.labelText)
        .accessibilityValue(spokenBadgeValue)
        .accessibilityAddTraits(item.isActive ? .isSelected : [])
    }

    private var spokenBadgeValue: String {
        guard let badge = item.badge, badge > 0 else { return "" }
        return badge > 99 ? "99 or more unread" : "\(badge) unread"
    }
}

private struct UnifiedFooterIcon: View {
    let item: UnifiedFooterItem

    var body: some View {
        if let url = item.imageURL {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                symbol
            }
            .frame(width: UnifiedFooterMetrics.profileImageSize,
                   height: UnifiedFooterMetrics.profileImageSize)
            .clipShape(Circle())
            .overlay {
                if item.isActive {
                    Circle().strokeBorder(ObsidianGlass.cyan, lineWidth: 2)
                }
            }
        } else {
            symbol
        }
    }

    private var symbol: some View {
        Image(systemName: item.symbol)
            .symbolVariant(item.isActive ? .fill : .none)
            .font(.system(
                size: UnifiedFooterMetrics.iconSize,
                weight: item.isActive ? .semibold : .regular
            ))
    }
}

private struct UnifiedFooterBadge: View {
    let value: Int

    var body: some View {
        Text(value > 99 ? "99+" : String(value))
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, UnifiedFooterMetrics.badgeHorizontalPadding)
            .frame(minWidth: UnifiedFooterMetrics.badgeMinimumSize,
                   minHeight: UnifiedFooterMetrics.badgeMinimumSize)
            .background(Color.red, in: Capsule())
            .accessibilityHidden(true)
    }
}
