#if os(iOS)
import Foundation
import Testing
import SceneKit
import UIKit
@testable import QuietFeed

struct SapphireHeroQualityTests {
    @Test func rimArcRunsLeftToRightInsideTheLowerHero() {
        let arc = SapphireRimProjection.frontArc(aspect: 1.3)
        #expect(arc.count == 49)
        #expect(zip(arc, arc.dropFirst()).allSatisfy { $0.x < $1.x })
        #expect(arc.allSatisfy { (0...1).contains($0.x) && (0.5...1).contains($0.y) })
        // The front of the rim is lower on screen than its ends.
        #expect(arc[24].y > arc[0].y && arc[24].y > arc[48].y)
    }

    @Test func rimDragMapsBackToTheSamePosition() {
        let rect = CGRect(x: 0, y: 0, width: 402, height: 309)
        let points = SapphireRimProjection.frontArc(aspect: 1.3).map { SapphireRimGeometry.place($0, in: rect) }
        for fraction in [0.0, 0.25, 0.62, 1.0] {
            let pearl = SapphireRimGeometry.point(at: fraction, along: points)
            #expect(abs(SapphireRimGeometry.fraction(forX: pearl.x, along: points) - fraction) < 0.03)
        }
    }

    @MainActor @Test func ribbonProjectionIsBoundedAndPinned() {
        for phase in [0.0, 1.7, 3.2, 5.8] {
            for across in [-1.0, 0.0, 1.0] {
                for step in 0...64 {
                    let x = Double(step) / 64
                    let point = SapphireRibbon.sample(x: x, across: across, phase: phase, energy: 1)
                    #expect(point.x == CGFloat(x))
                    #expect(point.y >= 0 && point.y <= 1)
                    if step == 0 || step == 64 { #expect(abs(point.y - 0.5) < 0.00001) }
                }
            }
        }
    }

    @MainActor @Test func ribbonRetainsAmplitudeAcrossRapidPlaybackChanges() {
        let rising = SapphireRibbon.amplitude(from: 0.18, playing: true, elapsed: 0.4)
        #expect(abs(rising - 0.59) < 0.00001)
        #expect(SapphireRibbon.amplitude(from: rising, playing: false, elapsed: 0) == rising)
        #expect(abs(SapphireRibbon.amplitude(from: rising, playing: false, elapsed: 2) - 0.18) < 0.00001)
    }

    @MainActor @Test func contactTracksFaceAndYieldsAtTenPoints() throws {
        let size = CGSize(width: 180, height: 100)
        let center = try #require(CrystalContact(point: CGPoint(x: 90, y: 50), size: size))
        #expect(center.horizontal == 0 && center.vertical == 0)
        let corner = try #require(CrystalContact(point: CGPoint(x: -4, y: 105), size: size))
        #expect(corner.horizontal == -1 && corner.vertical == 1)
        #expect(CrystalContact(point: .zero, size: .zero) == nil)
        #expect(CrystalContact(point: CGPoint(x: CGFloat.nan, y: 0), size: size) == nil)
        #expect(!CrystalContact.isSwipe(CGSize(width: 6, height: 7)))
        #expect(CrystalContact.isSwipe(CGSize(width: -6, height: 8)))
        #expect(CrystalContact.isSwipe(CGSize(width: 0, height: -10)))
    }

    @MainActor @Test func orbitUsesOneClockAndBoundedInteractionNodes() throws {
        let scene = SapphireHeroBuilder.makeScene(particles: 1)
        let root = scene.rootNode
        let ellipse = try #require(root.childNode(withName: "spectralOrbit", recursively: false))
        let carrier = try #require(ellipse.childNode(withName: "orbitCarrier", recursively: false))
        let glint = try #require(carrier.childNode(withName: "orbitGlint", recursively: false))
        let core = try #require(carrier.childNode(withName: "prismCore", recursively: false))
        #expect(glint.position.x == SapphireHeroBuilder.orbitRadius)
        #expect(carrier.action(forKey: "revolution") != nil)
        #expect(core.geometry?.firstMaterial?.readsFromDepthBuffer == true)
        #expect(core.geometry?.firstMaterial?.writesToDepthBuffer == false)
        #expect(core.geometry?.elements.first?.primitiveCount == 160 * 8 * 2)
        let point = SCNVector3(0.35, 0, -0.52)
        for _ in 0..<10 {
            SapphireHeroBuilder.flash(in: root, at: point, strong: false, quality: .full)
        }
        let flashes = ellipse.childNodes.filter { $0.name == "orbitFlash" }
        #expect(flashes.count == 1)
        #expect(flashes.first?.childNode(withName: "responseRibbon", recursively: false) != nil)
        let bursts = root.childNodes { node, _ in node.name == "tapSparkles" }
        #expect(bursts.count == 1)
        #expect(bursts.first?.position.x == point.x)
        #expect(bursts.first?.position.z == point.z)
        #expect(bursts.first?.particleSystems?.first?.loops == false)
    }

    @MainActor @Test func frozenOrbitHasNoAnimationOrTapEffects() throws {
        let root = SapphireHeroBuilder.makeScene(particles: 1, quality: .frozen).rootNode
        SapphireHeroBuilder.flash(in: root, at: nil, strong: true, quality: .frozen)
        let carrier = try #require(root.childNode(withName: "orbitCarrier", recursively: true))
        #expect(carrier.action(forKey: "revolution") == nil)
        for name in ["prismHalo", "orbitFlash", "tapSparkles"] {
            #expect(root.childNode(withName: name, recursively: true) == nil)
        }
    }

    @MainActor @Test func splashAndMistFollowHeroQuality() throws {
        let full = SapphireHeroBuilder.makeScene(particles: 1)
        let spray = try #require(full.rootNode.childNode(withName: "breachSpray", recursively: true))
        #expect(spray.action(forKey: "breachCycle") != nil)
        #expect(spray.childNode(withName: "fineMist", recursively: false) != nil)
        let balanced = SapphireHeroBuilder.makeScene(particles: 0.5, quality: .balanced)
        #expect(balanced.rootNode.childNode(withName: "fineMist", recursively: true) == nil)
        let music = SapphireHeroBuilder.makeScene(particles: 1, headphones: true)
        #expect(music.rootNode.childNode(withName: "breachSpray", recursively: true) == nil)
    }

    @MainActor @Test func atmosphereFollowsSceneAndQuality() throws {
        let scene = SapphireHeroBuilder.makeScene(particles: 0)
        let children = scene.rootNode.childNodes
        let banks = children.filter { $0.name == "cloudVolume" }
        #expect(banks.count == 6)
        #expect(Set(banks.map { $0.position.z }).count == 6)
        #expect(children.filter { $0.name == "skyCity" }.count == 4)
        #expect(children.contains { $0.name == "sunShafts" })
        #expect(scene.fogEndDistance > scene.fogStartDistance)
        for bank in banks {
            let material = try #require(bank.geometry?.firstMaterial)
            #expect(!material.writesToDepthBuffer)
            #expect(material.shaderModifiers?[.surface] == SapphireHeroBuilder.cloudVolumeSurface)
        }
        for tier: SapphireHeroQuality in [.balanced, .frozen] {
            let reduced = SapphireHeroBuilder.makeScene(particles: 0, quality: tier)
            let nodes = reduced.rootNode.childNodes
            #expect(nodes.contains { $0.name == "cloudBillboard" })
            #expect(!nodes.contains { $0.name == "sunShafts" || $0.name == "cloudVolume" })
        }
        let ocean = SapphireHeroBuilder.makeScene(particles: 0, exhibit: .ocean)
        let names = Set(ocean.rootNode.childNodes.compactMap { $0.name })
        #expect(names.isDisjoint(with: ["cloudVolume", "skyCity", "sunShafts", "cloudBillboard"]))
    }

    @MainActor @Test func mirrorUsesSourceTransformsOnlyInFullWhaleScene() throws {
        let scene = SapphireHeroBuilder.makeScene(particles: 0)
        let root = scene.rootNode
        let reflections = root.childNodes { node, _ in node.name == "poolReflection" }
        #expect(reflections.count == 6)
        let shared = try #require(reflections.first?.geometry?.firstMaterial)
        #expect(shared.writesToDepthBuffer == false)
        #expect(shared.shaderModifiers?[.geometry] == SapphireHeroBuilder.mirrorGeometry)
        #expect(shared.shaderModifiers?[.surface] == SapphireHeroBuilder.mirrorSurface)
        for reflection in reflections {
            let source = try #require(reflection.parent?.geometry)
            #expect(source !== reflection.geometry)
            #expect(source.firstMaterial !== shared)
            #expect(reflection.geometry?.firstMaterial === shared)
            #expect(reflection.renderingOrder < 8)
        }
        for tier: SapphireHeroQuality in [.balanced, .frozen] {
            let reduced = SapphireHeroBuilder.makeScene(particles: 0, quality: tier)
            #expect(reduced.rootNode.childNode(withName: "poolReflection", recursively: true) == nil)
        }
        let music = SapphireHeroBuilder.makeScene(particles: 0, headphones: true)
        #expect(music.rootNode.childNode(withName: "poolReflection", recursively: true) == nil)
        let ocean = SapphireHeroBuilder.makeScene(particles: 0, exhibit: .ocean)
        #expect(ocean.rootNode.childNode(withName: "poolReflection", recursively: true) == nil)
    }

    @MainActor @Test func reflectionMapAndPoolGeometry() throws {
        let scene = SapphireHeroBuilder.makeScene(particles: 0)
        let sky = try #require(scene.lightingEnvironment.contents as? UIImage)
        #expect(sky.size.width == 2 * sky.size.height)
        let pool = try #require(scene.rootNode.childNode(withName: "platform", recursively: true))
        let lower = try #require(pool.childNode(withName: "lowerBevel", recursively: false))
        #expect(lower.geometry is SCNTorus)
        #expect(lower.position.y < 0)
        let water = try #require(pool.childNode(withName: "water", recursively: false))
        let material = try #require(water.geometry?.firstMaterial)
        #expect(material.shaderModifiers?[.geometry] == SapphireHeroBuilder.waterGeometry)
        #expect(material.shaderModifiers?[.surface] == SapphireHeroBuilder.waterSurface)
    }

    @MainActor @Test func providerModelsHaveDepthAndIndependentNodes() throws {
        for id in ["netflix", "amazon_prime", "disney_plus", "hulu", "hbo_max", "paramount_plus", "peacock", "tubi"] {
            let scene = try #require(SapphireExhibit(id))
            let stage = SCNScene()
            scene.illuminate(stage)
            #expect(stage.background.contents != nil)
            #expect(stage.lightingEnvironment.contents != nil)
            let rim = stage.rootNode.childNode(withName: "providerRim", recursively: false)
            #expect(rim?.light != nil)
            let model = scene.model()
            #expect(!model.childNodes.isEmpty)
            let bounds = model.boundingBox
            #expect(bounds.max.x > bounds.min.x)
            #expect(bounds.max.y > bounds.min.y)
            #expect(bounds.max.z > bounds.min.z)
            #expect(scene.model() !== model)
        }
        #expect(SapphireExhibit("unknown") == nil)
    }

    @Test func fullSceneOnlyWhenNothingAsksForLess() {
        #expect(SapphireHeroQuality.current(reducedEffects: false, reduceMotion: false, lowPower: false, thermal: .nominal) == .full)
        #expect(SapphireHeroQuality.current(reducedEffects: false, reduceMotion: false, lowPower: false, thermal: .fair) == .balanced)
    }

    @Test func reduceMotionLowPowerAndHeatFreezeTheScene() {
        for (motion, power, thermal) in [(true, false, ProcessInfo.ThermalState.nominal), (false, true, .nominal), (false, false, .serious)] {
            let quality = SapphireHeroQuality.current(reducedEffects: false, reduceMotion: motion, lowPower: power, thermal: thermal)
            #expect(quality == .frozen)
            #expect(!quality.animates)
        }
    }

    @Test func reducedEffectsAndCriticalHeatUseStaticArtwork() {
        #expect(SapphireHeroQuality.current(reducedEffects: true, reduceMotion: false, lowPower: false, thermal: .nominal) == .still)
        #expect(SapphireHeroQuality.current(reducedEffects: false, reduceMotion: false, lowPower: false, thermal: .critical) == .still)
    }
}
#endif
