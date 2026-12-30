#if os(iOS)
import SceneKit
import UIKit
import Testing
@testable import QuietFeed

@MainActor
@Suite struct SapphireCategorySceneTests {
    @Test func cinemaUsesOpenFilmAndBundledLandscape() throws {
        let model = SapphireHeroBuilder.cinema()
        let strip = try #require(model.childNode(withName: "cinemaRibbon", recursively: true))
        let mesh = try #require(strip.geometry)
        #expect(mesh.sources(for: .vertex).first?.vectorCount == 258)
        #expect(mesh.sources(for: .texcoord).first?.vectorCount == 258)
        #expect(mesh.elements.first?.primitiveCount == 256)
        #expect(strip.action(forKey: "filmTravel") != nil)
        #expect(UIImage(named: "SapphireCinemaSunset") != nil)
    }

    @Test func switchingKeepsEnvironmentAndRemovesOldHeroes() throws {
        let scene = SapphireHeroBuilder.makeScene(particles: 0, quality: .frozen, kind: .whale)
        let root = scene.rootNode
        let water = try #require(root.childNode(withName: "water", recursively: true))
        let names: [SapphireHeroKind: String] = [.whale: "whale", .cinema: "cinemaScreen",
                                                 .headphones: "ambientBar", .conversation: "heart"]
        for kind in SapphireHeroKind.allCases + [.whale] {
            SapphireHeroBuilder.select(kind, in: root, quality: .frozen, animated: false)
            #expect(root.childNode(withName: "water", recursively: true) === water)
            for (key, name) in names {
                let found = root.childNode(withName: name, recursively: true) != nil
                #expect(found == (key == kind))
            }
            #expect(root.childNode(withName: "breachSpray", recursively: true)?.isHidden == (kind != .whale))
        }
    }

    @Test func interruptedTransitionsHaveOneDestination() throws {
        let root = SapphireHeroBuilder.makeScene(particles: 0, quality: .balanced, kind: .cinema).rootNode
        for kind in [SapphireHeroKind.headphones, .conversation, .cinema, .conversation] {
            SapphireHeroBuilder.select(kind, in: root, quality: .balanced, animated: true)
            #expect(root.childNodes.filter { $0.name == "departingHero" }.count <= 1)
            let slots = root.childNodes.filter { $0.name?.hasPrefix("hero-") == true }
            #expect(slots.count == 1)
            #expect(slots.first?.name == "hero-" + kind.rawValue)
        }
        let chat = try #require(root.childNode(withName: "conversation", recursively: true))
        SapphireHeroBuilder.select(.conversation, in: root, quality: .balanced, animated: true)
        #expect(root.childNode(withName: "conversation", recursively: true) === chat)
    }
}
#endif
