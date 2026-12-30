#if os(iOS)
import SceneKit
import UIKit
import SwiftUI
import Testing
@testable import QuietFeed

@MainActor
@Suite struct SapphireCategorySceneTests {
    @Test func cinemaCoverHasTheSamePixelSizeForPortraitAndLandscapeArtwork() throws {
        for size in [CGSize(width: 90, height: 160), CGSize(width: 160, height: 90)] {
            let source = UIGraphicsImageRenderer(size: size).image { renderer in
                UIColor.systemBlue.setFill()
                renderer.fill(CGRect(origin: .zero, size: size))
            }
            let image = try #require(SapphireCinemaCover.render(Image(uiImage: source)))
            #expect(image.size == CGSize(width: 960, height: 540))
            #expect(image.scale == 1)
        }
    }

    @Test func previewFetchesOnlyVisibleArtworkOrAnEligibleCinemaScreen() {
        func needs(_ kind: SapphireHeroKind?, artwork: Bool = false, visible: Bool = true,
                   power: Bool = false, thermal: ProcessInfo.ThermalState = .nominal,
                   reduced: Bool = false, motion: Bool = false) -> Bool {
            let quality = SapphireHeroQuality.current(reducedEffects: reduced, reduceMotion: motion,
                                                     lowPower: power, thermal: thermal)
            let state = SapphirePreviewActivity(quality: quality, active: true, visible: visible,
                                                voiceOver: false, paused: false)
            return state.needsCover(showingArtwork: artwork, kind: kind, lowPower: power, thermal: thermal)
        }
        #expect(needs(.cinema))
        #expect(needs(.cinema, motion: true))
        #expect(!needs(.cinema, reduced: true))
        #expect(!needs(.cinema, power: true))
        #expect(!needs(.cinema, thermal: .serious))
        #expect(!needs(.headphones))
        #expect(!needs(.conversation))
        #expect(!needs(.whale))
        #expect(needs(nil, artwork: true))
        #expect(!needs(nil, artwork: true, visible: false))
        #expect(!needs(nil, artwork: true, thermal: .critical))
    }

    @Test func accessibleRotationWrapsAtOneTurn() {
        let cases: [(Double, Int)] = [
            (0, 0), (.pi / 6, 30), (-.pi / 6, 330), (2 * .pi, 0),
            (-4 * .pi, 0), (6 * .pi + .pi / 2, 90)
        ]
        for (yaw, degrees) in cases {
            let pose = SapphirePreviewPose(yaw: yaw, pitch: 0)
            #expect(pose.rotationDegrees == degrees)
            #expect(pose.tiltDegrees == 0)
        }
    }

    @Test func accessibleTiltActionsFollowTheButtonLimits() {
        var pose = SapphirePreviewPose(pitch: 0)
        pose.tilt(by: -.pi / 12)
        #expect(pose.tiltDegrees == 15)
        pose.tilt(by: -2)
        #expect(!pose.canTiltUp)
        #expect(pose.canTiltDown)
        pose.tilt(by: 2)
        #expect(pose.canTiltUp)
        #expect(!pose.canTiltDown)
        #expect(pose.tiltDegrees == -52)
    }

    @Test func verticalAndDiagonalSwipesRemainScrolls() {
        let origin = SapphirePreviewPose(yaw: 0.6, pitch: -0.2)
        for delta in [CGSize(width: 1, height: 12), CGSize(width: -12, height: 10),
                      CGSize(width: 10, height: -10), CGSize(width: 0, height: -24)] {
            let drag = SapphirePreviewDrag(translation: delta, origin: origin)
            #expect(drag.pose(for: CGSize(width: 180, height: 80)) == nil)
        }
    }

    @Test func rotationUsesInitialAngleAndPreservesTilt() throws {
        let origin = SapphirePreviewPose(yaw: 0.5, pitch: 0.2)
        let drag = SapphirePreviewDrag(translation: CGSize(width: -12, height: 2), origin: origin)
        let left = try #require(drag.pose(for: CGSize(width: -95, height: 15)))
        let right = try #require(drag.pose(for: CGSize(width: 95, height: -18)))
        #expect(left.yaw == -0.5)
        #expect(right.yaw == 1.5)
        #expect(left.pitch == origin.pitch)
        #expect(right.pitch == origin.pitch)
    }

    @Test func previewTiltStaysBoundedAndArtworkStartsFacingForward() {
        var model = SapphirePreviewPose()
        let artwork = SapphirePreviewPose(pitch: 0)
        model.tilt(by: -10)
        #expect(model.pitch == -0.9)
        model.tilt(by: 10)
        #expect(model.pitch == 0.9)
        #expect(artwork.pitch == 0)
    }

    @Test func previewMotionRespectsVisibilityPowerAndManualPause() {
        for quality in [SapphireHeroQuality.full, .balanced, .frozen, .still] {
            for flags in 0..<16 {
                let state = SapphirePreviewActivity(quality: quality, active: flags & 1 != 0,
                                                    visible: flags & 2 != 0, voiceOver: flags & 4 != 0,
                                                    paused: flags & 8 != 0)
                let permitsMotion = quality == .full || quality == .balanced
                #expect(state.spins == (flags == 3 && permitsMotion))
                #expect(state.presented == (flags & 3 == 3))
                #expect(state.offersMotion == (permitsMotion && flags & 4 == 0))
            }
        }
    }

    @Test func snapshotsRequireVisibilityAndReuseMatchingPixels() throws {
        let phone = CGSize(width: 390, height: 248)
        #expect(SapphireSnapshotKey(size: phone, scale: 3, cover: nil, presented: false) == nil)
        #expect(SapphireSnapshotKey(size: .zero, scale: 3, cover: nil, presented: true) == nil)
        let visible = try #require(SapphireSnapshotKey(size: phone, scale: 3, cover: nil, presented: true))
        #expect(visible.pixels == CGSize(width: 1170, height: 744))
        let slightChange = CGSize(width: 390.01, height: 248.01)
        let same = try #require(SapphireSnapshotKey(size: slightChange, scale: 3, cover: nil, presented: true))
        #expect(same == visible)
        let cover = try #require(UIImage(systemName: "play.fill"))
        let updated = try #require(SapphireSnapshotKey(size: phone, scale: 3, cover: cover, presented: true))
        #expect(updated != visible)
        let tablet = CGSize(width: 1200, height: 750)
        let large = try #require(SapphireSnapshotKey(size: tablet, scale: 2, cover: nil, presented: true))
        #expect(large.pixels == CGSize(width: 1600, height: 1000))
    }

    @Test func glassFinishesStayAttachedAcrossCategoryChanges() throws {
        let root = SapphireHeroBuilder.makeScene(particles: 0, quality: .frozen, kind: .whale).rootNode
        let finishes: [(SapphireHeroKind, String, String)] = [
            (.whale, "whaleGlassShell", SapphireHeroBuilder.shellSurface),
            (.cinema, "cinemaScreen", SapphireHeroBuilder.cinemaFinish),
            (.headphones, "sapphireCupLens", SapphireHeroBuilder.crystalSurface),
            (.conversation, "sapphireSpeechGlass", SapphireHeroBuilder.crystalSurface)
        ]
        for (kind, name, shader) in finishes {
            SapphireHeroBuilder.select(kind, in: root, quality: .frozen, animated: false)
            let node = try #require(root.childNode(withName: name, recursively: true))
            let material = try #require(node.geometry?.firstMaterial)
            if kind == .cinema {
                material.diffuse.contents = UIColor.systemIndigo
            }
            #expect(material.shaderModifiers?[.surface] == shader)
        }
    }

    @Test func scrubTrackReservesPlayTargetAndPreservesSeeking() throws {
        for width: CGFloat in [260, 320, 375, 390, 430, 600, 820, 1024] {
            let size = CGSize(width: width, height: width / SapphireRimProjection.aspect)
            for left in [false, true] {
                let arc = try #require(SapphireRimProjection.scrubArc(in: size, playOnLeft: left))
                let points = arc.map { SapphireRimGeometry.place($0, in: CGRect(origin: .zero, size: size)) }
                for point in points {
                    let clearance = left ? point.x : width - point.x
                    #expect(clearance >= 104)
                }
                for fraction: CGFloat in [0, 0.013, 0.4, 0.987, 1] {
                    let pearl = SapphireRimGeometry.point(at: fraction, along: points)
                    let result = SapphireRimGeometry.fraction(forX: pearl.x, along: points)
                    #expect(abs(result - Double(fraction)) < 0.00001)
                }
            }
        }
        #expect(SapphireRimProjection.scrubArc(in: .zero, playOnLeft: false) == nil)
        #expect(SapphireRimProjection.scrubArc(in: CGSize(width: 200, height: 127), playOnLeft: true) == nil)
    }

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

    @Test func interruptedFadeAndPauseLeaveVisibleSelection() throws {
        let root = SapphireHeroBuilder.makeScene(particles: 0, quality: .balanced, kind: .cinema).rootNode
        SapphireHeroBuilder.select(.headphones, in: root, quality: .balanced, animated: true)
        SapphireHeroBuilder.select(.conversation, in: root, quality: .balanced, animated: true)
        let selected = try #require(root.childNode(withName: "hero-Conversation", recursively: false))
        #expect(selected.opacity == 1)
        #expect(root.childNode(withName: "departingHero", recursively: false) == nil)
        SapphireHeroBuilder.select(.cinema, in: root, quality: .balanced, animated: true)
        SapphireHeroBuilder.finishTransition(in: root)
        let cinema = try #require(root.childNode(withName: "hero-Cinema", recursively: false))
        #expect(cinema.opacity == 1)
        #expect(cinema.scale.x == 1)
        #expect(cinema.action(forKey: "heroEntrance") == nil)
        #expect(root.childNode(withName: "departingHero", recursively: false) == nil)
    }

    @Test func frozenWatchPreservesCoverAndRestoresLandscape() throws {
        let root = SapphireHeroBuilder.makeScene(particles: 0, quality: .frozen, kind: .cinema).rootNode
        let face = try #require(root.childNode(withName: "cinemaScreen", recursively: true)?.geometry?.firstMaterial)
        let cover = try #require(UIImage(systemName: "play.fill"))
        SapphireHeroBuilder.applyCover(cover, in: root)
        #expect((face.diffuse.contents as? UIImage) === cover)
        SapphireHeroBuilder.applyCover(nil, in: root)
        #expect((face.diffuse.contents as? UIImage) === SapphireHeroBuilder.sunset)
        #expect(face.shaderModifiers?[.surface] == SapphireHeroBuilder.cinemaFinish)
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
