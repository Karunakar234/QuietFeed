import Foundation

struct HomePlatformLayout: Identifiable, Equatable {
    let id: String
    let name: String
    let symbol: String
    var isEnabled: Bool
    var isFavorite: Bool
    var sortOrder: Int
}

struct HomeLayoutDraft: Equatable {
    var platforms: [HomePlatformLayout]
    var showsContinueWatching: Bool = true
    var showsFavorites: Bool = true
    var showsSavedLibrary: Bool = true
    var showsRecents: Bool
    var showsInsights: Bool

    var favorites: [HomePlatformLayout] {
        platforms
            .filter { $0.isEnabled && $0.isFavorite }
            .sorted { $0.sortOrder < $1.sortOrder }
    }

    var visiblePlatforms: [HomePlatformLayout] {
        platforms.filter(\.isEnabled).sorted {
            if $0.isFavorite != $1.isFavorite {
                return $0.isFavorite
            }
            return $0.sortOrder < $1.sortOrder
        }
    }

    mutating func moveFavorites(from source: IndexSet, to destination: Int) {
        var orderedFavorites = favorites
        let moving = source.sorted().map { orderedFavorites[$0] }
        for index in source.sorted(by: >) { orderedFavorites.remove(at: index) }
        let removedBeforeDestination = source.count { $0 < destination }
        let insertion = min(max(0, destination - removedBeforeDestination), orderedFavorites.count)
        orderedFavorites.insert(contentsOf: moving, at: insertion)
        assignOrder(favoriteIDs: orderedFavorites.map(\.id))
    }

    mutating func moveFavorite(id: String, by offset: Int) {
        let ordered = favorites
        guard let source = ordered.firstIndex(where: { $0.id == id }) else { return }
        let destination = source + offset
        guard ordered.indices.contains(destination) else { return }
        var ids = ordered.map(\.id)
        ids.swapAt(source, destination)
        assignOrder(favoriteIDs: ids)
    }

    @MainActor
    func apply(to settings: [PlatformSetting]) {
        for layout in platforms {
            guard let setting = settings.first(where: { $0.platformID == layout.id }) else { continue }
            setting.isEnabled = layout.isEnabled
            setting.isFavorite = layout.isFavorite
            setting.sortOrder = layout.sortOrder
        }
    }

    private mutating func assignOrder(favoriteIDs: [String]) {
        let favoriteSet = Set(favoriteIDs)
        let remainingIDs = platforms
            .filter { !favoriteSet.contains($0.id) }
            .sorted { $0.sortOrder < $1.sortOrder }
            .map(\.id)
        let order = favoriteIDs + remainingIDs
        let positions = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($0.element, $0.offset) })
        for index in platforms.indices {
            platforms[index].sortOrder = positions[platforms[index].id] ?? platforms[index].sortOrder
        }
    }
}
