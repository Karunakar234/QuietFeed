#if os(iOS)
import CoreMotion
import Metal
import SceneKit
import SwiftUI
import UIKit
import os

/// Rendering tier for the live Home hero. `still` uses the static artwork; the other tiers render the real scene.
enum SapphireHeroQuality: Equatable {
    case full, balanced, frozen, still

    /// Chooses a tier from the person's effect preferences and the device's current power and thermal state.
    static func current(reducedEffects: Bool, reduceMotion: Bool, lowPower: Bool,
                        thermal: ProcessInfo.ThermalState) -> SapphireHeroQuality {
        if reducedEffects || thermal == .critical { return .still }
        // Reduce Motion and Low Power keep the dimensional geometry but render a single stable frame.
        if reduceMotion || lowPower || thermal == .serious { return .frozen }
        return thermal == .fair ? .balanced : .full
    }

    var animates: Bool { self == .full || self == .balanced }
}

enum SapphireHeroKind: String, CaseIterable {
    case whale = "Whale", cinema = "Cinema", headphones = "Headphones", conversation = "Conversation"
}

/// Use exactly the same 16:9 crop on the Home screen and inside the preview.
@MainActor enum SapphireCinemaCover {
    static func render(_ image: Image) -> UIImage? {
        let art = image.resizable().scaledToFill().frame(width: 960, height: 540).clipped()
        let renderer = ImageRenderer(content: art)
        renderer.scale = 1
        return renderer.uiImage
    }
}

/// No live renderer or network activity when effects are disabled or the device is critical.
struct SapphireStillHero: View {
    let kind: SapphireHeroKind
    private var symbol: String {
        switch kind {
        case .whale: "water.waves"
        case .cinema: "play.rectangle.fill"
        case .headphones: "headphones"
        case .conversation: "bubble.left.and.bubble.right.fill"
        }
    }

    var body: some View {
        Color.clear.overlay {
            if kind == .whale {
                Image("SapphireHero").resizable().scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [.blue.opacity(0.14), .purple.opacity(0.08), .pink.opacity(0.12)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    if kind == .cinema {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(Color.indigo)
                            .aspectRatio(16.0 / 9.0, contentMode: .fit)
                            .overlay {
                                Image(uiImage: SapphireHeroBuilder.sunset).resizable().scaledToFill()
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .strokeBorder(LinearGradient(colors: [.white, .cyan, .indigo],
                                        startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 3)
                            }
                            .overlay {
                                Image(systemName: "play.fill").font(.largeTitle).foregroundStyle(.white)
                                    .shadow(color: .indigo, radius: 6)
                            }
                            .shadow(color: .indigo.opacity(0.35), radius: 12, y: 8)
                            .padding(24)
                    } else {
                        Image(systemName: symbol).resizable().scaledToFit().padding(54)
                            .foregroundStyle(LinearGradient(colors: [.indigo, .blue, .cyan],
                                                            startPoint: .top, endPoint: .bottom))
                    }
                }
            }
        }.clipped().accessibilityHidden(true)
    }
}

extension SapphireHeroBuilder {
    static func select(_ kind: SapphireHeroKind, in root: SCNNode, quality: SapphireHeroQuality,
                       animated: Bool) {
        let name = "hero-" + kind.rawValue
        if root.childNode(withName: name, recursively: false) != nil {
            if !animated { finishTransition(in: root) }
            return
        }
        // An interrupted crossfade may have a nearly invisible destination. Snap to
        // the latest selection instead of fading that partial model out a second time.
        let animateSwitch = animated && quality.animates &&
            root.childNode(withName: "departingHero", recursively: false) == nil
        if !animateSwitch { finishTransition(in: root) }
        if let old = root.childNodes.first(where: { $0.name?.hasPrefix("hero-") == true }) {
            old.removeAllActions()
            old.name = "departingHero"
            if animateSwitch {
                old.runAction(.sequence([.group([.scale(to: 0.84, duration: 0.28), .fadeOut(duration: 0.28)]),
                                         .removeFromParentNode()]))
            } else {
                old.removeFromParentNode()
            }
        }
        if quality == .full {
            root.childNode(withName: "water", recursively: true)?.geometry?.firstMaterial?.transparency =
                kind == .whale ? 0.72 : 0.9
        }
        for effect in ["breachSpray", "whaleBubbles"] {
            let emitter = root.childNode(withName: effect, recursively: true)
            emitter?.isHidden = kind != .whale
            emitter?.isPaused = kind != .whale
        }
        let slot = SCNNode()
        slot.name = name
        let model: SCNNode
        switch kind {
        case .whale:
            guard let whale = makeWhale() else { return }
            if quality == .full { attachMirror(to: whale) }
            model = whale
        case .headphones:
            model = makeHeadphones()
            model.scale = SCNVector3(1.51, 1.51, 1.51)
            model.eulerAngles = SCNVector3(-0.13, -0.36, -0.12)
            model.position = SCNVector3(0.2, -0.04, 0)
        case .cinema: model = cinema()
        case .conversation: model = conversation()
        }
        if kind != .whale {
            cycle(model, .moveBy(x: 0, y: 0.14, z: 0, duration: 3.5))
            cycle(model, .rotateBy(x: 0, y: 0.24, z: 0, duration: 4.5))
        }
        slot.addChildNode(model)
        if animateSwitch {
            slot.opacity = 0
            slot.scale = SCNVector3(0.7, 0.7, 0.7)
            let settle = SCNAction.scale(to: 1, duration: 0.5)
            settle.timingMode = .easeOut
            slot.runAction(.group([settle, .fadeIn(duration: 0.28)]), forKey: "heroEntrance")
            if let carrier = root.childNode(withName: "orbitCarrier", recursively: true) {
                let boost = SCNAction.customAction(duration: 0.56) { node, elapsed in
                    node.action(forKey: "revolution")?.speed = 1 + sin(.pi * elapsed / 0.56)
                }
                carrier.runAction(boost, forKey: "switchPulse")
            }
        }
        root.addChildNode(slot)
    }

    static func finishTransition(in root: SCNNode) {
        root.childNode(withName: "departingHero", recursively: false)?.removeFromParentNode()
        if let slot = root.childNodes.first(where: { $0.name?.hasPrefix("hero-") == true }),
           slot.action(forKey: "heroEntrance") != nil {
            slot.removeAction(forKey: "heroEntrance")
            slot.opacity = 1
            slot.scale = SCNVector3(1, 1, 1)
        }
        if let carrier = root.childNode(withName: "orbitCarrier", recursively: true),
           carrier.action(forKey: "switchPulse") != nil {
            carrier.removeAction(forKey: "switchPulse")
            carrier.action(forKey: "revolution")?.speed = 1
        }
    }

    static func applyCover(_ cover: UIImage?, in root: SCNNode) {
        guard let slot = root.childNode(withName: "hero-" + SapphireHeroKind.cinema.rawValue, recursively: false),
              let face = slot.childNode(withName: "cinemaScreen", recursively: true)?.geometry?.firstMaterial else { return }
        let art = cover ?? sunset
        if (face.diffuse.contents as? UIImage) !== art { face.diffuse.contents = art }
    }

    private static func glass(_ geometry: SCNGeometry, _ color: UIColor, _ position: SCNVector3,
                              in parent: SCNNode, lit: Bool = false) -> SCNNode {
        let m = SCNMaterial()
        m.lightingModel = lit ? .constant : .physicallyBased
        m.diffuse.contents = color
        if !lit {
            m.roughness.contents = 0.14
            m.metalness.contents = 0.24
            m.shaderModifiers = [.surface: crystalSurface]
            m.setValue(NSNumber(value: 1.18), forKey: "glint")
        }
        geometry.materials = [m]
        let node = SCNNode(geometry: geometry)
        node.position = position
        parent.addChildNode(node)
        return node
    }

    private static func cycle(_ node: SCNNode, _ action: SCNAction, delay: TimeInterval = 0) {
        action.timingMode = .easeInEaseOut
        node.runAction(.sequence([.wait(duration: delay), .repeatForever(.sequence([action, action.reversed()]))]))
    }

    private static func relief(_ path: UIBezierPath, depth: CGFloat) -> SCNShape {
        path.flatness = 0.005
        let shape = SCNShape(path: path, extrusionDepth: depth)
        shape.chamferRadius = depth * 0.18
        return shape
    }

    // Local mountain artwork with an offline procedural fallback.
    static let sunset: UIImage = {
        if let image = UIImage(named: "SapphireCinemaSunset") { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 960, height: 540), format: format).image { renderer in
            let c = renderer.cgContext
            let colors = [UIColor.systemIndigo.cgColor, UIColor.systemPink.cgColor, UIColor.orange.cgColor]
            if let gradient = CGGradient(colorsSpace: nil, colors: colors as CFArray, locations: nil) {
                c.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 420), options: .drawsAfterEndLocation)
            }
            c.setFillColor(UIColor.systemYellow.cgColor)
            c.fillEllipse(in: CGRect(x: 158, y: 205, width: 97, height: 97))
            for layer in 0..<4 {
                c.setFillColor(UIColor(red: 0.39 - CGFloat(layer) * 0.1, green: 0.16,
                                       blue: 0.65 - CGFloat(layer) * 0.11, alpha: 1).cgColor)
                c.beginPath()
                c.move(to: CGPoint(x: 0, y: 540))
                for x in stride(from: 0, through: 960, by: 12) {
                    let phase = CGFloat(x) / 90 + CGFloat(layer) * 2
                    let ridge = abs(sin(phase)) * 76 + abs(sin(phase * 3.1)) * 24
                    let height = CGFloat(305 + layer * 59) - CGFloat(x) * 0.12 + ridge
                    c.addLine(to: CGPoint(x: CGFloat(x), y: height))
                }
                c.addLine(to: CGPoint(x: 960, y: 540))
                c.fillPath()
            }
        }
    }()

    private static let film: UIImage = {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 128, height: 64), format: format).image { renderer in
            let c = renderer.cgContext
            c.setFillColor(UIColor.systemIndigo.withAlphaComponent(0.76).cgColor)
            c.fill(CGRect(x: 0, y: 0, width: 128, height: 64))
            c.setFillColor(UIColor.systemCyan.withAlphaComponent(0.65).cgColor)
            c.fill(CGRect(x: 3, y: 12, width: 122, height: 40))
            for x in stride(from: 3, to: 128, by: 16) {
                for y in [2, 55] { c.clear(CGRect(x: x, y: y, width: 10, height: 7)) }
            }
        }
    }()

    static func cinema() -> SCNNode {
        let group = SCNNode()
        group.name = "cinema"
        let frame = glass(SCNBox(width: 4.32, height: 2.53, length: 0.38, chamferRadius: 0.19),
                          .systemBlue, SCNVector3(0.18, 0.12, 0), in: group)
        frame.eulerAngles = SCNVector3(-0.14, -0.32, 0.13)
        let screen = SCNPlane(width: 4, height: 2.25)
        screen.cornerRadius = 0.28
        let bevel = SCNPlane(width: 4.09, height: 2.34)
        bevel.cornerRadius = 0.32
        _ = glass(bevel, .cyan, SCNVector3(0, 0, 0.195), in: frame)
        let display = glass(screen, .white, SCNVector3(0, 0, 0.2), in: frame, lit: true)
        display.name = "cinemaScreen"
        screen.firstMaterial?.diffuse.contents = sunset
        screen.firstMaterial?.shaderModifiers = [.surface: cinemaFinish]
        let path = UIBezierPath()
        path.move(to: CGPoint(x: -0.24, y: 0.42))
        path.addLine(to: CGPoint(x: 0.42, y: 0))
        path.addLine(to: CGPoint(x: -0.24, y: -0.42))
        path.close()
        let play = glass(relief(path, depth: 0.12), .white, SCNVector3(0, 0, 0.33), in: frame, lit: true)
        cycle(play, .scale(by: 1.12, duration: 1.1))
        let strip = cinemaRibbon()
        let ribbon = glass(strip, .white, SCNVector3Zero, in: group, lit: true)
        ribbon.name = "cinemaRibbon"
        let surface = strip.firstMaterial
        surface?.diffuse.contents = film
        surface?.diffuse.wrapS = .repeat
        surface?.isDoubleSided = true
        surface?.writesToDepthBuffer = false
        ribbon.renderingOrder = 12
        // Advance the perforations along the mesh without sweeping the strip across the play control.
        let travel = SCNAction.customAction(duration: 3.5) { node, t in
            node.geometry?.firstMaterial?.diffuse.contentsTransform = SCNMatrix4MakeTranslation(Float(t) / 3.5, 0, 0)
        }
        ribbon.runAction(.repeatForever(travel), forKey: "filmTravel")
        return group
    }

    /// A continuous open strip. Each group of three controls extends the preceding cubic.
    static func cinemaRibbon() -> SCNGeometry {
        let controls: [SIMD3<Float>] = [
            .init(0.7, 1.04, -1.3), .init(-0.3, 2.24, -1.1), .init(-1.8, 2.1, -0.7), .init(-1.8, 1.26, -0.5),
            .init(-1.8, 0.7, -0.3), .init(-2.83, 1.34, -0.2), .init(-2.83, 0.53, 0),
            .init(-2.83, -0.7, -0.2), .init(3.28, 0.36, -1.6), .init(3.21, -0.65, -0.3),
            .init(3.14, -1.46, 0.35), .init(1.02, -1.03, 1.1), .init(1.04, -1.82, 1.22)
        ]
        var vertices: [SCNVector3] = []
        var uv: [CGPoint] = []
        var indices: [Int32] = []
        var distance: Float = 0
        var last = controls[0]
        for i in 0...128 {
            let segment = min(i / 32, 3)
            let start = segment * 3
            let t = Float(i - segment * 32) / 32
            let u = 1 - t
            let a = controls[start] * (u * u * u) + controls[start + 1] * (3 * t * u * u)
            let b = controls[start + 2] * (3 * t * t * u) + controls[start + 3] * (t * t * t)
            let point = a + b
            let delta = point - last
            distance += sqrt(delta.x * delta.x + delta.y * delta.y + delta.z * delta.z)
            last = point
            let twist = sin(Float(i) * 0.09) * 0.95
            for side in 0...1 {
                let w: Float = side == 0 ? 0.24 : -0.24
                vertices.append(SCNVector3(point.x + w * sin(twist), point.y + w * cos(twist), point.z + w * 0.35))
                uv.append(CGPoint(x: CGFloat(distance), y: CGFloat(side)))
            }
            if i > 0 {
                let k = Int32(i * 2)
                indices += [k - 2, k - 1, k, k, k - 1, k + 1]
            }
        }
        return SCNGeometry(sources: [SCNGeometrySource(vertices: vertices), SCNGeometrySource(textureCoordinates: uv)],
                           elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
    }

    static func conversation() -> SCNNode {
        let group = SCNNode()
        group.name = "conversation"
        func bubble(_ color: UIColor, at point: SCNVector3, size: Float) -> SCNNode {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: -0.86, y: -0.85))
            path.addCurve(to: CGPoint(x: 0, y: 1.09), controlPoint1: CGPoint(x: -2.18, y: -0.12),
                          controlPoint2: CGPoint(x: -1.42, y: 1.09))
            path.addCurve(to: CGPoint(x: -0.25, y: -1.04), controlPoint1: CGPoint(x: 2.12, y: 1.09),
                          controlPoint2: CGPoint(x: 2.12, y: -1.18))
            path.addQuadCurve(to: CGPoint(x: -1.27, y: -1.46), controlPoint: CGPoint(x: -0.7, y: -1.42))
            path.close()
            let shell = relief(path, depth: 0.72)
            shell.chamferRadius = 0.20
            let node = glass(shell, color, point, in: group)
            node.name = "sapphireSpeechGlass"
            node.scale = SCNVector3(size, size, size)
            node.opacity = 0.91
            // A rounded optical rim follows the silhouette and leaves the face clear.
            let outline = path.cgPath.copy(strokingWithWidth: 0.034, lineCap: .round, lineJoin: .round,
                                           miterLimit: 2)
            let lip = relief(UIBezierPath(cgPath: outline), depth: 0.03)
            let rim = glass(lip, .white, SCNVector3(0, 0, 0.37), in: node, lit: true)
            rim.opacity = 0.62
            rim.name = "speechHighlight"
            rim.geometry?.firstMaterial?.writesToDepthBuffer = false
            rim.renderingOrder = 6
            return node
        }
        let chat = bubble(.systemBlue, at: SCNVector3(-0.32, -0.06, 0), size: 1.04)
        chat.eulerAngles.y = 0.21
        cycle(chat, .moveBy(x: 0, y: 0.17, z: 0, duration: 2.2))
        for i in 0..<3 {
            let dot = glass(SCNSphere(radius: 0.15), .white, SCNVector3(Float(i - 1) * 0.53, 0, 0.42),
                            in: chat, lit: true)
            dot.name = "typingDot"
            cycle(dot, .moveBy(x: 0, y: 0.16, z: 0, duration: 0.38), delay: Double(i) * 0.16)
        }
        let reply = bubble(UIColor(red: 1, green: 0.28, blue: 0.68, alpha: 1),
                           at: SCNVector3(1.29, 0.96, 0.64), size: 0.68)
        reply.eulerAngles.y = -0.25
        cycle(reply, .moveBy(x: 0.08, y: -0.22, z: 0, duration: 1.7))
        let heart = UIBezierPath()
        heart.move(to: CGPoint(x: 0, y: -0.55))
        heart.addCurve(to: CGPoint(x: 0, y: 0.25), controlPoint1: CGPoint(x: 1.22, y: 0.31),
                       controlPoint2: CGPoint(x: 0.5, y: 1.03))
        heart.addCurve(to: CGPoint(x: 0, y: -0.55), controlPoint1: CGPoint(x: -0.5, y: 1.03),
                       controlPoint2: CGPoint(x: -1.22, y: 0.31))
        heart.close()
        let love = glass(relief(heart, depth: 0.12), .white, SCNVector3(0, 0, 0.46), in: reply, lit: true)
        love.name = "heart"
        cycle(love, .scale(by: 1.14, duration: 0.52))
        for i in 0..<2 {
            let mote = glass(relief(heart, depth: 0.06), .systemPink,
                             SCNVector3(-1.56 + Float(i) * 0.51, 1.08, 0.3), in: group)
            mote.scale = SCNVector3(0.17, 0.17, 0.17)
            mote.opacity = 0
            let drift = SCNAction.moveBy(x: -0.35, y: 0.93, z: 0, duration: 2)
            let glow = SCNAction.sequence([.fadeIn(duration: 0.6), .fadeOut(duration: 1.4)])
            mote.runAction(.sequence([.wait(duration: Double(i) * 1.3),
                                      .repeatForever(.sequence([.group([drift, glow]),
                                          .moveBy(x: 0.35, y: -0.93, z: 0, duration: 0.01), .wait(duration: 0.6)]))]))
        }
        return group
    }
}

/// The live Sapphire category scene behind the Home hero controls. Decorative: hidden from VoiceOver,
/// non-interactive except for a tap ripple, and paused while offscreen, backgrounded or covered by a provider.
struct SapphireHeroScene: View {
    var active: Bool
    /// Increment to send a light pulse around the platform (Play press).
    var pulse: Int = 0
    var kind: SapphireHeroKind = .whale
    var thumbnail: URL? = nil
    @State private var coverURL: URL?
    @State private var cover: UIImage?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @Environment(\.isActiveAppTab) private var isActiveTab
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var thermal = ProcessInfo.processInfo.thermalState
    @State private var visible = true
    @State private var taps = 0
    @State private var tapPoint = CGPoint(x: 0.5, y: 0.75)

    private var quality: SapphireHeroQuality {
        .current(reducedEffects: reducedEffects, reduceMotion: reduceMotion, lowPower: lowPower, thermal: thermal)
    }

    private var isPresented: Bool { active && visible && isActiveTab && phase == .active }

    var body: some View {
        Group {
            if quality == .still {
                SapphireStillHero(kind: kind)
            } else if quality == .frozen {
                SapphireHeroFrozenFrame(kind: kind, presented: isPresented, cover: coverURL == thumbnail ? cover : nil)
                    .id(kind)
                    .id(thumbnail)
            } else {
                SapphireHeroStage(quality: quality, running: isPresented,
                                  pulse: pulse, taps: taps, tapPoint: tapPoint, kind: kind,
                                  cover: coverURL == thumbnail ? cover : nil)
                    .id(quality == .full)
                    .id(quality.animates)
                    .contentShape(Rectangle())
                    .gesture(SpatialTapGesture().onEnded { value in
                        tapPoint = value.location
                        taps += 1
                    }, including: quality.animates ? .all : .subviews)
                    .sensoryFeedback(.impact(weight: .light, intensity: 0.5), trigger: taps)
            }
        }
        .background {
            if kind == .cinema, quality != .still, !lowPower, thermal != .serious,
               isPresented,
               let url = thumbnail, url.scheme?.lowercased() == "https", coverURL != url {
                AsyncImage(url: url) { result in
                    if let image = result.image {
                        Color.clear.task { @MainActor in
                            guard !Task.isCancelled else { return }
                            guard let result = SapphireCinemaCover.render(image) else { return }
                            cover = result
                            coverURL = url
                        }
                    }
                }.id(url).frame(width: 1, height: 1).allowsHitTesting(false)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            cover = nil
            coverURL = nil
        }
        .onChange(of: thumbnail) { _, _ in
            cover = nil
            coverURL = nil
        }
        .onScrollVisibilityChange(threshold: 0.05) { visible = $0 }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            thermal = ProcessInfo.processInfo.thermalState
        }
        .accessibilityHidden(true)
    }
}

/// Where the glass platform's front rim lands in the hero frame, so the SwiftUI progress track can run
/// along it. Mirrors the resting camera and platform transforms in `SapphireHeroBuilder.makeScene`;
/// device-tilt parallax moves the scene a few points away from this at most.
enum SapphireRimProjection {
    static let aspect: CGFloat = 1.57
    static let fieldOfView: CGFloat = 35

    /// The play button sits 24 pt from the edge, with a 48 pt face and a 5 pt glass rim.
    /// Reserve the scrubber's 22 pt touch radius plus a gap on the physical button side.
    static func scrubArc(in size: CGSize, playOnLeft: Bool) -> [CGPoint]? {
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return nil }
        let inset: CGFloat = 24 + 48 + 5 + 22 + 5
        let points = frontArc(aspect: size.width / size.height).filter { point in
            let edgeDistance = playOnLeft ? point.x : 1 - point.x
            return edgeDistance * size.width >= inset
        }
        guard let start = points.first, let end = points.last,
              (end.x - start.x) * size.width >= 88 else { return nil }
        return points
    }

    /// Normalized (0...1) points along the rim's top front edge, left to right, for a frame of `aspect`
    /// (width / height). Angles are around the platform, with 90° facing the camera.
    static func frontArc(aspect: CGFloat, from start: Double = 158, to end: Double = 38, samples: Int = 48) -> [CGPoint] {
        let center = SapphireHeroBuilder.platformCenter
        let radius = Double(SapphireHeroBuilder.platformRadius)
        let tilt = Double(SapphireHeroBuilder.platformTilt)
        // Rig (0.2, -0.2, 0) plus camera (0, 1, 8.6), pitched down 0.12 rad, shared vertical field of view.
        let eye = (x: 0.2, y: 0.8, z: 8.6), pitch = 0.12
        let tanHalf = tan(Double(fieldOfView) * Double.pi / 360)
        return (0...samples).map { index in
            let angle = (start + (end - start) * Double(index) / Double(samples)) * .pi / 180
            let local = (x: radius * cos(angle), y: 0.15, z: radius * sin(angle))
            let world = (x: local.x + Double(center.x),
                         y: local.y * cos(tilt) - local.z * sin(tilt) + Double(center.y),
                         z: local.y * sin(tilt) + local.z * cos(tilt) + Double(center.z))
            let d = (x: world.x - eye.x, y: world.y - eye.y, z: world.z - eye.z)
            let y = d.y * cos(pitch) - d.z * sin(pitch)
            let z = d.y * sin(pitch) + d.z * cos(pitch)
            let ndcX = d.x / (-z * tanHalf * Double(aspect))
            let ndcY = y / (-z * tanHalf)
            return CGPoint(x: (ndcX + 1) / 2, y: (1 - ndcY) / 2)
        }
    }
}

// MARK: - SceneKit stage

/// Reduce Motion, Low Power and serious thermal state: one offscreen render at a fixed scene time, shown as
/// an image. A live SCNView redraws on layout and its shaders advance with scn_frame.time, so the whale kept
/// moving under Reduce Motion even with the scene paused.
struct SapphireSnapshotKey: Equatable {
    let pixels: CGSize
    let artwork: ObjectIdentifier?

    init?(size: CGSize, scale: CGFloat, cover: UIImage?, presented: Bool) {
        guard presented, size.width.isFinite, size.height.isFinite, size.width > 1, size.height > 1,
              scale.isFinite, scale > 0 else { return nil }
        let factor = min(scale, 1600 / max(size.width, size.height))
        let target = CGSize(width: (size.width * factor).rounded(), height: (size.height * factor).rounded())
        guard target.width > 1, target.height > 1 else { return nil }
        pixels = target
        artwork = cover.map { ObjectIdentifier($0) }
    }
}

private struct SapphireHeroFrozenFrame: View {
    let kind: SapphireHeroKind
    let presented: Bool
    let cover: UIImage?
    @Environment(\.displayScale) private var displayScale
    @State private var frame: UIImage?
    @State private var rendered: SapphireSnapshotKey?

    var body: some View {
        GeometryReader { proxy in
            let request = SapphireSnapshotKey(size: proxy.size, scale: displayScale,
                                              cover: cover, presented: presented)
            Color.clear
                .overlay {
                    if let frame { Image(uiImage: frame).resizable() }
                    else { SapphireStillHero(kind: kind) }
                }
                .task(id: request) {
                    guard let request, rendered != request else { return }
                    // Coalesce window resizing without delaying the first frame or a new cover.
                    if let rendered, rendered.artwork == request.artwork {
                        try? await Task.sleep(for: .milliseconds(90))
                    }
                    guard !Task.isCancelled else { return }
                    frame = render(size: request.pixels)
                    rendered = frame == nil ? nil : request
                }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            if !presented {
                frame = nil
                rendered = nil
            }
        }
    }

    private func render(size: CGSize) -> UIImage? {
        guard size.width > 1, size.height > 1 else { return nil }
        let scene = SapphireHeroBuilder.makeScene(particles: 0, quality: .frozen, kind: kind)
        if kind == .cinema { SapphireHeroBuilder.applyCover(cover, in: scene.rootNode) }
        scene.isPaused = true
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.rootNode.childNode(withName: "camera", recursively: true)
        return renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
    }
}

private struct SapphireHeroStage: UIViewRepresentable {
    let quality: SapphireHeroQuality
    let running: Bool
    let pulse: Int
    let taps: Int
    let tapPoint: CGPoint
    let kind: SapphireHeroKind

    let cover: UIImage?

    func makeCoordinator() -> SapphireHeroCoordinator { SapphireHeroCoordinator() }

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.isOpaque = true
        view.isUserInteractionEnabled = false
        view.antialiasingMode = .multisampling4X
        view.rendersContinuously = false
        view.scene = SapphireHeroBuilder.makeScene(particles: quality == .full ? 1 : 0.5,
                                                    quality: quality, kind: kind)
        view.pointOfView = view.scene?.rootNode.childNode(withName: "camera", recursively: true)
        view.delegate = context.coordinator
        context.coordinator.view = view
        context.coordinator.kind = kind
        context.coordinator.lastPulse = pulse
        context.coordinator.lastTap = taps
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        let coordinator = context.coordinator
        let animate = running && quality.animates
        if let root = view.scene?.rootNode {
            if coordinator.kind != kind {
                SapphireHeroBuilder.select(kind, in: root, quality: quality, animated: animate)
                coordinator.kind = kind
                if animate { coordinator.ripple(at: nil, strong: true, quality: quality) }
            }
            if !animate { SapphireHeroBuilder.finishTransition(in: root) }
            if kind == .cinema { SapphireHeroBuilder.applyCover(cover, in: root) }
        }
        view.preferredFramesPerSecond = quality == .full ? 60 : 30
        view.scene?.isPaused = !animate
        view.isPlaying = animate
        coordinator.setMotion(enabled: animate)
        guard animate else {
            coordinator.lastPulse = pulse
            coordinator.lastTap = taps
            view.setNeedsDisplay()
            return
        }
        if pulse != coordinator.lastPulse {
            coordinator.lastPulse = pulse
            coordinator.ripple(at: nil, strong: true, quality: quality)
        }
        if taps != coordinator.lastTap {
            coordinator.lastTap = taps
            // Start the ripple where the tap meets the water; elsewhere it starts at the centre.
            let hit = view.hitTest(tapPoint, options: [.searchMode: SCNHitTestSearchMode.all.rawValue])
                .first { $0.node.name == "water" }
            coordinator.ripple(at: hit?.localCoordinates, strong: false, quality: quality)
            coordinator.lean(toward: tapPoint, in: view.bounds.size)
        }
    }

    static func dismantleUIView(_ view: SCNView, coordinator: SapphireHeroCoordinator) {
        coordinator.setMotion(enabled: false)
        view.isPlaying = false
        view.delegate = nil
        view.scene = nil
    }
}

/// Owns device-motion parallax and per-frame water uniforms. Render callbacks run off the main thread,
/// so the shared ripple state is lock-protected.
final class SapphireHeroCoordinator: NSObject, SCNSceneRendererDelegate {
    weak var view: SCNView?
    var kind: SapphireHeroKind = .whale
    var lastPulse = 0
    var lastTap = 0
    private let motion = CMMotionManager()
    private var leanReset: Task<Void, Never>?
    private var motionGeneration = 0
    private var tilt = SIMD2<Double>(0, 0)
    private var touchLean = SIMD2<Double>(0, 0)

    private struct Ripple { var center = SIMD2<Float>(0, 0); var start: TimeInterval = -100; var pending = false; var strength: Float = 0 }
    private let ripples = OSAllocatedUnfairLock(initialState: Ripple())

    func ripple(at local: SCNVector3?, strong: Bool, quality: SapphireHeroQuality) {
        if let root = view?.scene?.rootNode {
            SapphireHeroBuilder.flash(in: root, at: local, strong: strong, quality: quality)
        }
        ripples.withLock {
            $0.center = local.map { SIMD2(Float($0.x), Float($0.z)) } ?? SIMD2(0, 0)
            $0.pending = true
            $0.strength = strong ? 1 : 0.6
        }
        if strong, let rim = view?.scene?.rootNode.childNode(withName: "rimGlow", recursively: true) {
            // A short light pulse around the platform's outer rim.
            let up = SCNAction.customAction(duration: 0.35) { node, elapsed in
                node.geometry?.firstMaterial?.emission.intensity = 0.35 + elapsed / 0.35 * 1.6
            }
            let down = SCNAction.customAction(duration: 0.9) { node, elapsed in
                node.geometry?.firstMaterial?.emission.intensity = 1.95 - elapsed / 0.9 * 1.6
            }
            rim.runAction(.sequence([up, down]), forKey: "pulse")
        }
        view?.setNeedsDisplay()
    }

    /// Shifts the camera slightly toward a touch, then springs back.
    func lean(toward point: CGPoint, in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        touchLean = SIMD2((point.x / size.width - 0.5) * 2, (point.y / size.height - 0.5) * 2)
        applyRig(duration: 0.35)
        leanReset?.cancel()
        leanReset = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(650))
            guard !Task.isCancelled else { return }
            self?.leanReset = nil
            self?.touchLean = .zero
            self?.applyRig(duration: 0.9)
        }
    }

    func setMotion(enabled: Bool) {
        if enabled, motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive {
            motionGeneration &+= 1
            let generation = motionGeneration
            motion.deviceMotionUpdateInterval = 1.0 / 30
            motion.startDeviceMotionUpdates(to: .main) { [weak self] data, _ in
                guard let self, self.motionGeneration == generation, let gravity = data?.gravity else { return }
                // Low-pass filter removes hand jitter.
                let target = SIMD2(max(-1, min(1, gravity.x * 2.2)), max(-1, min(1, (gravity.z + 0.55) * 2.2)))
                self.tilt += (target - self.tilt) * 0.08
                self.applyRig(duration: 0)
            }
        } else if !enabled {
            motionGeneration &+= 1
            if motion.isDeviceMotionActive { motion.stopDeviceMotionUpdates() }
            leanReset?.cancel()
            leanReset = nil
            guard tilt != .zero || touchLean != .zero else { return }
            tilt = .zero
            touchLean = .zero
            applyRig(duration: 0)
        }
    }

    private func applyRig(duration: TimeInterval) {
        guard let rig = view?.scene?.rootNode.childNode(withName: "rig", recursively: false) else { return }
        let lean = tilt + touchLean * 0.6
        // About ±4° horizontally and ±3° vertically; distant layers move less through real perspective.
        SCNTransaction.begin()
        SCNTransaction.animationDuration = duration
        SCNTransaction.animationTimingFunction = CAMediaTimingFunction(name: .easeOut)
        rig.eulerAngles = SCNVector3(Float(-lean.y * 0.052), Float(-lean.x * 0.07), 0)
        SCNTransaction.commit()
    }

    nonisolated func renderer(_ renderer: any SCNSceneRenderer, updateAtTime time: TimeInterval) {
        // At 2.4 units/sec even an edge tap has crossed the 4.46-unit pool
        // by 2.5 seconds. Clear once, then avoid material writes while idle.
        let sample = ripples.withLock { state -> Ripple? in
            guard state.strength > 0 else { return nil }
            if state.pending { state.start = time; state.pending = false }
            if time - state.start >= 2.5 { state.strength = 0 }
            return state
        }
        guard let state = sample else { return }
        guard let root = renderer.scene?.rootNode else { return }
        let age = NSNumber(value: Float(max(0, time - state.start)))
        let center = NSValue(cgPoint: CGPoint(x: CGFloat(state.center.x), y: CGFloat(state.center.y)))
        let strength = NSNumber(value: state.strength)
        // The reflected parts all use the same material, so only write it once.
        for name in ["water", "poolReflection"] {
            guard let material = root.childNode(withName: name, recursively: true)?.geometry?.firstMaterial else { continue }
            material.setValue(age, forKey: "rippleAge")
            material.setValue(center, forKey: "rippleCenter")
            material.setValue(strength, forKey: "rippleStrength")
        }
    }
}

// MARK: - Scene construction

enum SapphireHeroBuilder {
    /// World-space centre of the floating platform. The SwiftUI progress arc and Play control sit on its front rim.
    static let platformCenter = SCNVector3(0.35, -1.55, 0)
    static let platformRadius: CGFloat = 2.35
    static let poolRadius = Float(platformRadius) - 0.12
    static let platformTilt: Float = 0.05
    static let waterLevel: Float = -0.02
    private static let swimRate: Float = 1.05

    static func makeScene(particles: Float, headphones: Bool = false, exhibit: SapphireExhibit? = nil,
                          quality: SapphireHeroQuality = .full, kind: SapphireHeroKind? = nil) -> SCNScene {
        let scene = SCNScene()
        // The sky is drawn inside the scene so translucent clouds and glass composite against it correctly.
        if let exhibit {
            exhibit.illuminate(scene)
        } else {
            SapphireHeroArt.lightSky(scene)
        }
        let root = scene.rootNode

        let rig = SCNNode()
        rig.name = "rig"
        rig.position = SCNVector3(0.2, -0.2, 0)
        root.addChildNode(rig)
        let camera = SCNNode()
        camera.name = "camera"
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = kind == nil ? 40 : SapphireRimProjection.fieldOfView
        camera.camera?.zNear = 0.1
        camera.camera?.zFar = 60
        // No HDR: tone mapping greys the pearl sky. Glow comes from emissive and additive materials instead.
        camera.position = SCNVector3(0, 1.0, 8.6)
        camera.eulerAngles.x = -0.12
        rig.addChildNode(camera)

        addLights(to: root)
        if exhibit?.usesClouds != false {
            // Haze starts beyond the hero and the outer edge of the glass.
            scene.fogStartDistance = 12
            scene.fogEndDistance = 31
            scene.fogDensityExponent = 1.45
            scene.fogColor = UIColor(red: 0.85, green: 0.86, blue: 1, alpha: 1)
            let volumetric = quality == .full
            addClouds(to: root, volumetric: volumetric)
            if volumetric {
                addCloudVolumes(to: root)
                if exhibit == nil { addSunlight(to: root) }
            }
        }
        if exhibit == nil { addIslands(to: root) }
        let breach = exhibit == nil && !headphones
        let reflectWhale = breach && quality == .full
        addPlatform(to: root, particles: particles, breach: breach, bubbles: breach || exhibit == .ocean,
                    mirror: reflectWhale)
        if let kind {
            select(kind, in: root, quality: quality, animated: false)
        } else if let exhibit {
            let model = exhibit.model()
            model.scale = SCNVector3(1.42, 1.42, 1.42)
            model.position = SCNVector3(0.2, 0.18, 0)
            model.eulerAngles.y = -0.22
            let turn = SCNAction.rotateBy(x: 0, y: 0.44, z: 0, duration: 5)
            turn.timingMode = .easeInEaseOut
            model.runAction(.repeatForever(.sequence([turn, turn.reversed()])))
            root.addChildNode(model)
        } else if headphones {
            let headset = makeHeadphones()
            headset.scale = SCNVector3(1.48, 1.48, 1.48)
            headset.eulerAngles = SCNVector3(-0.13, -0.46, -0.16)
            headset.position = SCNVector3(0.2, 0.1, 0)
            let floatUp = SCNAction.moveBy(x: 0, y: 0.14, z: 0, duration: 3.5)
            floatUp.timingMode = .easeInEaseOut
            headset.runAction(.repeatForever(.sequence([floatUp, floatUp.reversed()])))
            root.addChildNode(headset)
        } else if let whale = makeWhale() {
            if reflectWhale { attachMirror(to: whale) }
            root.addChildNode(whale)
        }
        if exhibit != .eclipse && exhibit != .ocean {
            addOrbit(to: root, particles: particles, quality: quality)
        }
        addSparkles(to: root, particles: particles)
        return scene
    }

    // Tube along a half-circle, open below the cups. Separate optical rims
    // and pads keep the silhouette readable from both sides in the viewer.
    static func makeHeadphones() -> SCNNode {
        let headset = SCNNode()
        headset.name = "crystalHeadphones"
        func piece(_ geometry: SCNGeometry, _ tint: UIColor, _ at: SCNVector3) -> SCNNode {
            let material = SCNMaterial()
            material.lightingModel = .physicallyBased
            material.diffuse.contents = tint
            material.roughness.contents = 0.16
            material.metalness.contents = 0.28
            material.shaderModifiers = [.surface: crystalSurface]
            material.setValue(NSNumber(value: 1.25), forKey: "glint")
            geometry.materials = [material]
            let node = SCNNode(geometry: geometry)
            node.position = at
            headset.addChildNode(node)
            return node
        }
        let violet = UIColor(red: 0.46, green: 0.37, blue: 0.96, alpha: 1)
        let ice = UIColor(red: 0.55, green: 0.89, blue: 1, alpha: 1)
        let path = UIBezierPath()
        path.addArc(withCenter: .zero, radius: 1.12, startAngle: 0, endAngle: .pi, clockwise: true)
        path.addArc(withCenter: .zero, radius: 0.96, startAngle: .pi, endAngle: 0, clockwise: false)
        path.close()
        // SCNShape tessellates curves to the path's flatness; the 0.6 default drew the band as a sharp V (QF-UI-029).
        path.flatness = 0.004
        let arch = SCNShape(path: path, extrusionDepth: 0.34)
        arch.chamferRadius = 0.045
        _ = piece(arch, violet, SCNVector3(0, 0.18, 0))
        for side: Float in [-1, 1] {
            // A rounded yoke caps the band's flat end so it meets the slider without a step.
            _ = piece(SCNBox(width: 0.18, height: 0.24, length: 0.36, chamferRadius: 0.07), violet,
                      SCNVector3(side * 1.04, 0.13, 0))
            _ = piece(SCNCapsule(capRadius: 0.073, height: 0.64), ice, SCNVector3(side * 1.04, 0.05, 0))
            let cup = piece(SCNCylinder(radius: 0.58, height: 0.36), violet, SCNVector3(side * 1.04, -0.49, 0))
            cup.eulerAngles.z = .pi / 2
            let pad = piece(SCNTorus(ringRadius: 0.41, pipeRadius: 0.135), .systemIndigo, SCNVector3(side * 0.81, -0.49, 0))
            pad.eulerAngles.z = .pi / 2
            pad.geometry?.firstMaterial?.emission.contents = UIColor.systemCyan
            pad.geometry?.firstMaterial?.emission.intensity = 0.46
            cycle(pad, .scale(by: 1.055, duration: side > 0 ? 1.6 : 1.25))
            // Speaker cloth fills the cushion so the inner side reads as a solid cup, not an open ring (QF-UI-029).
            let cloth = piece(SCNSphere(radius: 0.36), UIColor(red: 0.3, green: 0.27, blue: 0.7, alpha: 1),
                              SCNVector3(side * 0.84, -0.49, 0))
            cloth.scale.x = 0.16
            let lens = piece(SCNSphere(radius: 0.47), UIColor(red: 0.06, green: 0.67, blue: 0.98, alpha: 1), SCNVector3(side * 1.21, -0.49, 0))
            lens.name = "sapphireCupLens"
            lens.scale.x = 0.23
            lens.geometry?.firstMaterial?.roughness.contents = 0.09
            lens.geometry?.firstMaterial?.emission.contents = UIColor.cyan
            lens.geometry?.firstMaterial?.emission.intensity = 0.19
            for radius: CGFloat in [0.48, 0.56] {
                let ring = piece(SCNTorus(ringRadius: radius, pipeRadius: 0.025), ice, SCNVector3(side * 1.22, -0.49, 0))
                ring.eulerAngles.z = .pi / 2
            }
        }
        // Web providers do not expose PCM. These bars are decorative, never a level meter.
        for index in -5...5 {
            let bar = glass(SCNCapsule(capRadius: 0.029, height: 0.24), .white,
                            SCNVector3(Float(index) * 0.112, -0.22, 0.14), in: headset, lit: true)
            bar.name = "ambientBar"
            let height = Float(6 - abs(index))
            bar.scale.y = 0.58 + height * height * 0.088
            let rise = SCNAction.scale(by: 1.3, duration: 0.28)
            cycle(bar, rise, delay: Double(index + 5) * 0.075)
        }
        for i in 0..<2 {
            let wave = glass(SCNTorus(ringRadius: 0.71, pipeRadius: 0.012), .cyan,
                             SCNVector3Zero, in: headset, lit: true)
            wave.eulerAngles.z = .pi / 2
            wave.opacity = 0
            let glow = SCNAction.sequence([.fadeOpacity(to: 0.52, duration: 0.25), .fadeOut(duration: 1.25)])
            let expand = SCNAction.scale(to: 1.8, duration: 1.5)
            wave.runAction(.sequence([.wait(duration: Double(i) * 0.78),
                                      .repeatForever(.sequence([.group([expand, glow]), .scale(to: 1, duration: 0.06)]))]))
        }
        return headset
    }

    // MARK: Lights

    /// The hero's sun-key rig. Also lights the whale and headphones in 3D Preview, whose materials are tuned for it.
    static func addLights(to root: SCNNode) {
        func light(_ type: SCNLight.LightType, _ color: UIColor, _ intensity: CGFloat, _ position: SCNVector3) {
            let node = SCNNode()
            node.light = SCNLight()
            node.light?.type = type
            node.light?.color = color
            node.light?.intensity = intensity
            node.position = position
            if type == .directional { node.look(at: SCNVector3Zero) }
            root.addChildNode(node)
        }
        light(.ambient, UIColor(red: 0.78, green: 0.78, blue: 1, alpha: 1), 260, SCNVector3Zero)
        light(.directional, UIColor(red: 1, green: 0.96, blue: 0.9, alpha: 1), 950, SCNVector3(-2, 7, 4))     // warm key from the sun above
        light(.omni, UIColor(red: 0.45, green: 0.9, blue: 1, alpha: 1), 520, SCNVector3(4, 0.5, 4))           // cool cyan fill
        light(.omni, UIColor(red: 1, green: 0.62, blue: 0.9, alpha: 1), 700, SCNVector3(-1, 3, -4))          // pink rim from behind
    }

    // MARK: Whale

    private struct Part: Decodable { let name: String; let vertices: [Float]; let normals: [Float]; let indices: [Int32] }

    /// Bends the straight mesh into a breach: the head rises gently along a large radius and the tail sweeps up
    /// along a tight one. Rotation-based, so the body is not stretched. A travelling wave drives the tail.
    static let whaleBend = """
    #pragma arguments
    float swim;
    #pragma body
    float s = _geometry.position.x;
    float y = _geometry.position.y;
    // Blend curvature through the torso so adjacent rings remain continuous.
    float u = saturate((s + 0.45) / 0.9);
    float R = mix(3.4, 1.25, u * u * (3.0 - 2.0 * u));
    float dR = -2.15 * 6.0 * u * (1.0 - u) / 0.9;
    float v = saturate((s - 0.1) / 1.6);
    float tail = v * v * (3.0 - 2.0 * v);
    float dtail = 6.0 * v * (1.0 - v) / 1.6;
    float beat = scn_frame.time * swim;
    float phase = beat - s * 2.2;
    float headPhase = beat * 0.7 + s;
    float stroke = 0.155 * sin(phase) + 0.015 * sin(phase * 2.0);
    float head = 0.025 * sin(headPhase);
    float theta = s / R + mix(head, stroke, tail);
    float dTheta = (R - s * dR) / (R * R) + dtail * (stroke - head);
    dTheta += mix(0.025 * cos(headPhase), -2.2 * (0.155 * cos(phase) + 0.03 * cos(phase * 2.0)), tail);
    float r = R - y;
    float c = cos(theta); float sn = sin(theta);
    _geometry.position.x = r * sn;
    _geometry.position.y = R - r * c;
    // Inverse transpose of the local bend, including curvature and wave rate.
    float dx = dR * sn + r * c * dTheta;
    float dy = dR * (1.0 - c) + r * sn * dTheta;
    float3 n = _geometry.normal;
    _geometry.normal = normalize(float3(c*n.x - dy*n.y, sn*n.x + dx*n.y, (dx*c + dy*sn)*n.z));
    """

    /// Sapphire crystal: deep cobalt body, cyan internal glow, iridescent Fresnel rim and a slow caustic shimmer.
    // Keep the artwork legible beneath a narrow, angled reflection in the front glass.
    // Modify the existing face in place so swapping a cover never adds another draw call.
    static let cinemaFinish = """
    #pragma body
    float2 paneUV = _surface.diffuseTexcoord;
    float paneAxis = paneUV.x + 0.32 * paneUV.y;
    float paneSweep = 0.19 + 0.065 * sin(scn_frame.time * 0.45);
    float paneStrip = 1.0 - smoothstep(0.015, 0.16, abs(paneAxis - paneSweep));
    float2 edgeUV = min(paneUV, 1.0 - paneUV);
    float paneEdge = 1.0 - smoothstep(0.0, 0.034, min(edgeUV.x, edgeUV.y));
    float3 paneLight = mix(float3(0.82, 0.69, 1.0), float3(0.45, 0.96, 1.0), paneUV.x);
    _surface.diffuse.rgb = mix(_surface.diffuse.rgb, paneLight, 0.12 * paneStrip + 0.32 * paneEdge);
    """

    static let crystalSurface = """
    #pragma arguments
    float glint;
    #pragma body
    float3 crystalN = normalize(_surface.normal);
    float3 crystalV = normalize(_surface.view);
    float ndv = saturate(dot(crystalN, crystalV));
    float fres = pow(1.0 - ndv, 2.6);
    float phase = _surface.normal.y * 3.0 + _surface.normal.x * 2.0 + scn_frame.time * 0.35;
    float3 spectral = 0.5 + 0.5 * cos(6.2831 * (float3(0.0, 0.33, 0.67) + phase * 0.25));
    spectral = mix(spectral, float3(0.75, 0.95, 1.0), 0.45);
    // Retain a saturated core while the edge picks up the sky and the cyan pool below.
    float3 poolTint = mix(float3(0.12, 0.86, 1.0), float3(1.0, 0.72, 0.97),
                          smoothstep(-0.65, 0.75, crystalN.y));
    _surface.diffuse.rgb *= mix(float3(0.80, 0.84, 0.96), float3(1.0), fres);
    _surface.emission.rgb += fres * mix(spectral, poolTint, 0.55) * 0.76;
    _surface.emission.rgb += float3(0.02, 0.10, 0.34) * (1.0 - fres) * 0.6;
    float3 reflected = reflect(-crystalV, crystalN);
    // Sample three refracted directions against a narrow virtual light band.
    // This supplies spectral highlights without reading the scene framebuffer.
    float3 redRay = refract(-crystalV, crystalN, 0.681);
    float3 greenRay = refract(-crystalV, crystalN, 0.669);
    float3 blueRay = refract(-crystalV, crystalN, 0.656);
    float3 band = float3(redRay.y, greenRay.y, blueRay.y) + 0.23;
    float3 dispersion = exp(-band * band * 620.0);
    _surface.emission.rgb += dispersion * float3(0.16, 0.20, 0.26) * (0.3 + fres);
    // Two off-axis studio strips roll across the curved surfaces as the model turns.
    float stripAxis = reflected.x + 0.26 * reflected.y + 0.035 * sin(scn_frame.time * 0.48);
    float keyStrip = 1.0 - smoothstep(0.014, 0.105, abs(stripAxis + 0.52));
    float fillStrip = 1.0 - smoothstep(0.008, 0.056, abs(stripAxis - 0.73));
    float falloff = smoothstep(-0.6, 0.48, reflected.y);
    _surface.emission.rgb += float3(0.84, 0.94, 1.0) * keyStrip * falloff * 0.47;
    _surface.emission.rgb += poolTint * fillStrip * (1.0 - 0.65 * falloff) * 0.34;
    float horizon = 1.0 - smoothstep(0.0, 0.085, abs(reflected.y - 0.24));
    float sun = pow(saturate(dot(reflected, normalize(float3(-0.48, 0.72, 0.48)))), 48.0);
    _surface.emission.rgb += spectral * horizon * 0.19 + float3(1.0, 0.86, 0.74) * sun * 0.48;
    float3 p = crystalN * 7.0 + float3(_surface.diffuseTexcoord * 12.0, 0.0);
    float caustic = sin(p.x + scn_frame.time * 0.55 + sin(p.y * 1.4 + scn_frame.time * 0.4)) * sin(p.z * 1.3 - scn_frame.time * 0.45);
    _surface.emission.rgb += pow(saturate(caustic), 8.0) * float3(0.46, 0.65, 0.76) * glint;
    """

    /// Transparent outer shell: only the Fresnel edge is visible, giving the body a polished glass thickness.
    static let shellSurface = """
    #pragma transparent
    #pragma body
    float fres = pow(1.0 - saturate(dot(_surface.normal, _surface.view)), 3.2);
    float3 tint = mix(float3(0.55, 0.92, 1.0), float3(1.0, 0.7, 0.95), saturate(_surface.normal.y * 0.5 + 0.5));
    _surface.diffuse = float4(tint * fres, fres * 0.6);
    _surface.emission = float4(tint * fres * 0.5, 1.0);
    """

    // Home, the viewer and both ocean whales share immutable decoded buffers.
    private static let whaleParts: [Part] = {
        guard let data = NSDataAsset(name: "SapphireWhale")?.data else { return [] }
        return (try? JSONDecoder().decode([Part].self, from: data)) ?? []
    }()

    static let breachPeriod: TimeInterval = 7.2

    static func makeWhale() -> SCNNode? {
        let parts = whaleParts
        guard !parts.isEmpty else { return nil }
        func vectors(_ a: [Float]) -> [SCNVector3] {
            stride(from: 0, to: a.count, by: 3).map { SCNVector3(a[$0], a[$0 + 1], a[$0 + 2]) }
        }
        let whale = SCNNode()
        whale.name = "whale"
        let body = SCNNode()
        whale.addChildNode(body)
        for part in parts {
            // Side projection UVs: u runs head to tail, v runs back to belly, for the ribbed humpback skin.
            let uvs = stride(from: 0, to: part.vertices.count, by: 3).map {
                CGPoint(x: CGFloat((part.vertices[$0] + 1.9) / 3.7), y: CGFloat((0.6 - part.vertices[$0 + 1]) / 1.2))
            }
            let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: vectors(part.vertices)),
                                                 SCNGeometrySource(normals: vectors(part.normals)),
                                                 SCNGeometrySource(textureCoordinates: uvs)],
                                       elements: [SCNGeometryElement(indices: part.indices, primitiveType: .triangles)])
            let material = SCNMaterial()
            material.lightingModel = .physicallyBased
            material.isDoubleSided = part.name != "mantle"
            if part.name == "eye" {
                material.diffuse.contents = UIColor(red: 0.02, green: 0.03, blue: 0.12, alpha: 1)
                material.roughness.contents = 0.1
                material.shaderModifiers = [.geometry: whaleBend]
            } else {
                let fin = part.name == "flipper" || part.name == "fluke"
                material.diffuse.contents = fin ? UIColor(red: 0.30, green: 0.55, blue: 1, alpha: 1) : SapphireHeroArt.whaleSkin
                material.metalness.contents = 0.12
                material.roughness.contents = 0.16
                material.shaderModifiers = [.geometry: whaleBend, .surface: crystalSurface]
                material.setValue(NSNumber(value: fin ? 1.4 : 0.9), forKey: "glint")
            }
            material.setValue(NSNumber(value: swimRate), forKey: "swim")   // ≈6 s tail cycle
            geometry.materials = [material]
            let node = SCNNode(geometry: geometry)
            node.name = part.name
            if part.name == "flipper" {
                // Hinge each pectoral fin where it meets the body and let it drift independently (~8 s).
                let side: Float = part.vertices[2] < 0 ? -1 : 1
                // The root ring is centred at (-0.79, 0.015, ±0.322)
                // before the bend. Pivot near its deformed centre.
                let hinge = SCNVector3(-0.78, 0.106, 0.322 * side)
                node.pivot = SCNMatrix4MakeTranslation(hinge.x, hinge.y, hinge.z)
                node.position = hinge
                let sweep = SCNAction.rotateBy(x: CGFloat(0.15 * side), y: CGFloat(-0.095 * side),
                                               z: 0.04, duration: 3.25)
                let recover = SCNAction.rotateBy(x: CGFloat(-0.15 * side), y: CGFloat(0.095 * side),
                                                 z: -0.04, duration: 4.35)
                sweep.timingMode = .easeInEaseOut
                recover.timingMode = .easeInEaseOut
                node.runAction(.sequence([.wait(duration: side > 0 ? 0 : 0.45),
                                          .repeatForever(.sequence([sweep, recover]))]))
            }
            body.addChildNode(node)
            if part.name == "mantle", let shellGeometry = geometry.copy() as? SCNGeometry {
                let shell = SCNMaterial()
                shell.lightingModel = .constant
                shell.blendMode = .add
                shell.writesToDepthBuffer = false
                shell.shaderModifiers = [.geometry: whaleBend, .surface: shellSurface]
                shell.setValue(NSNumber(value: swimRate), forKey: "swim")
                shellGeometry.materials = [shell]
                let shellNode = SCNNode(geometry: shellGeometry)
                shellNode.name = "whaleGlassShell"
                shellNode.scale = SCNVector3(1.035, 1.06, 1.06)
                shellNode.renderingOrder = 5
                body.addChildNode(shellNode)
            }
        }
        // Head toward the upper left, tail sweeping up on the right, near fin toward the viewer.
        whale.scale = SCNVector3(1.85, 1.85, 1.85)
        whale.eulerAngles = SCNVector3(-0.24, 0.3, -0.34)
        whale.position = SCNVector3(platformCenter.x + 0.1, platformCenter.y + 0.1, 0.1)
        let lift = SCNAction.moveBy(x: 0, y: 0.12, z: 0, duration: breachPeriod / 2)
        lift.timingMode = .easeInEaseOut
        let sway = SCNAction.rotateBy(x: 0, y: 0.05, z: 0.03, duration: 4.4)
        sway.timingMode = .easeInEaseOut
        whale.runAction(.repeatForever(.sequence([lift, lift.reversed()])))
        whale.runAction(.repeatForever(.sequence([sway, sway.reversed()])))
        return whale
    }

    // Mirror each deformed part through the plane at the water's local Y,
    // including the platform's tilt. Both shader stages share this definition.
    private static let mirrorPlane = """
    float3 poolN = float3(0.0, \(cos(platformTilt)), \(sin(platformTilt)));
    float3 poolOrigin = float3(\(platformCenter.x), \(platformCenter.y), \(platformCenter.z)) + poolN * \(waterLevel);
    """

    static let mirrorGeometry = whaleBend + "\n" + mirrorPlane + "\n" + """
    float3 worldPoint = (scn_node.modelTransform * float4(_geometry.position.xyz, 1.0)).xyz;
    float elevation = dot(worldPoint - poolOrigin, poolN);
    float3 mirrored = worldPoint - 2.0 * elevation * poolN;
    // Small cross-wave displacement breaks up the reflected silhouette.
    float shimmer = sin(worldPoint.z * 14.0 + scn_frame.time * 1.7)
                  + sin(worldPoint.y * 21.0 - scn_frame.time * 1.2);
    mirrored.x += 0.025 * shimmer * saturate(elevation);
    _geometry.position.xyz = (scn_node.inverseModelTransform * float4(mirrored, 1.0)).xyz;
    """

    // Only rays that intersect the pool between the camera and virtual
    // geometry are visible. The rim fades out before the physical bevel.
    static let mirrorSurface = """
    #pragma arguments
    float rippleAge;
    float2 rippleCenter;
    float rippleStrength;
    #pragma transparent
    #pragma body
    \(mirrorPlane)
    float3 eyeWorld = scn_frame.inverseViewTransform[3].xyz;
    float3 virtualPoint = (scn_frame.inverseViewTransform * float4(_surface.position.xyz, 1.0)).xyz;
    float3 sight = virtualPoint - eyeWorld;
    float depthBelow = dot(poolOrigin - virtualPoint, poolN);
    float travel = dot(eyeWorld - poolOrigin, poolN) / max(0.001, -dot(sight, poolN));
    float3 offset = eyeWorld + sight * travel - poolOrigin;
    float2 poolUV = float2(offset.x, dot(offset, float3(0.0, -poolN.z, poolN.y)));
    float radius = length(poolUV);
    float mask = smoothstep(0.0, 0.09, depthBelow) * (1.0 - smoothstep(\(poolRadius - 0.19), \(poolRadius), radius));
    float phase = 6.0 * radius - 1.8 * scn_frame.time;
    float rippleDistance = length(poolUV - rippleCenter);
    float delta = (rippleDistance - rippleAge * 2.4) * 3.0;
    float pulse = rippleStrength * exp(-delta * delta - rippleAge * 1.6);
    float wave = 0.5 + 0.5 * sin(phase + 0.32 * sin(poolUV.x * 19.0) + pulse * 5.0);
    float3 blue = _surface.diffuse.rgb * float3(0.32, 0.60, 0.95);
    float3 tint = mix(blue, float3(0.36, 0.83, 1.0), 0.2 * wave + 0.28 * pulse);
    _surface.diffuse = float4(tint, mask * (0.54 + 0.35 * wave) * (1.0 - 0.45 * pulse));
    """

    /// The mirror shares the part's transform, mesh buffers and swim clock.
    /// No second scene, cloned action timeline or render-to-texture pass.
    private static func attachMirror(to whale: SCNNode) {
        let finish = SCNMaterial()
        finish.lightingModel = .constant
        finish.diffuse.contents = SapphireHeroArt.whaleSkin
        finish.blendMode = .alpha
        finish.cullMode = .front // reflection reverses triangle winding
        finish.writesToDepthBuffer = false
        finish.shaderModifiers = [.geometry: mirrorGeometry, .surface: mirrorSurface]
        finish.setValue(NSNumber(value: swimRate), forKey: "swim")
        seedRipples(finish)
        let parts = whale.childNodes.flatMap { $0.childNodes }
        for part in parts {
            guard let name = part.name, ["mantle", "fluke", "flipper", "dorsal"].contains(name),
                  let copy = part.geometry?.copy() as? SCNGeometry else { continue }
            copy.materials = [finish]
            let mirror = SCNNode(geometry: copy)
            mirror.name = "poolReflection"
            mirror.castsShadow = false
            mirror.renderingOrder = 7
            part.addChildNode(mirror)
        }
    }

    private static func seedRipples(_ material: SCNMaterial) {
        material.setValue(NSNumber(value: Float(100)), forKey: "rippleAge")
        material.setValue(NSValue(cgPoint: .zero), forKey: "rippleCenter")
        material.setValue(NSNumber(value: Float(0)), forKey: "rippleStrength")
    }

    // MARK: Platform and water

    /// Animated water: concentric swells, a swirl near the whale and a decaying ripple from taps or Play.
    static let waterGeometry = """
    #pragma arguments
    float rippleAge;
    float2 rippleCenter;
    float rippleStrength;
    #pragma body
    float2 p = _geometry.position.xz;
    float r = length(p);
    float t = scn_frame.time;
    float edge = 1.0 - smoothstep(1.6, 2.1, r);
    // Physical slope of the same height field used for displacement.
    // Fade the spiral into the centre to avoid a pinched vertex at r = 0.
    float2 dir = p / max(r, 0.0001);
    float taper = saturate((r - 1.6) * 2.0);
    float edgeSlope = -12.0 * taper * (1.0 - taper);
    float radialPhase = r * 6.0 - t * 1.8;
    float angle = atan2(p.y, r > 0.0001 ? p.x : 0.0001);
    float spiralPhase = angle * 3.0 + r * 4.0 - t * 1.2;
    float core = saturate(r / 0.4);
    float spiralWeight = core * core * (3.0 - 2.0 * core);
    float spiralSlope = 15.0 * core * (1.0 - core);
    float d = length(p - rippleCenter);
    float delta = (d - rippleAge * 2.4) * 3.0;
    float ring = exp(-delta * delta - rippleAge * 1.6) * rippleStrength;
    float wavePhase = d * 14.0 - rippleAge * 18.0;
    float waves = 0.035 * sin(radialPhase) + 0.02 * spiralWeight * sin(spiralPhase) + 0.11 * ring * sin(wavePhase);
    float mound = 0.16 * exp(-r * r * 3.0);
    _geometry.position.y += waves * edge + mound;
    float slope = 0.21 * cos(radialPhase) + 0.02 * spiralSlope * sin(spiralPhase) + 0.08 * spiralWeight * cos(spiralPhase);
    float2 gradient = dir * (slope * edge + waves * edgeSlope - 6.0 * r * mound);
    gradient += float2(-dir.y, dir.x) * (0.06 * spiralWeight * cos(spiralPhase) * edge / max(r, 0.0001));
    float2 localDir = (p - rippleCenter) / max(d, 0.0001);
    gradient += localDir * (0.11 * ring * edge * (14.0 * cos(wavePhase) - 6.0 * delta * sin(wavePhase)));
    _geometry.normal = normalize(float3(-gradient.x, 1.0, -gradient.y));
    """

    /// Sapphire water with sky reflection, Fresnel brightening and moving white caustics.
    static let waterSurface = """
    #pragma body
    float3 waterN = normalize(_surface.normal);
    float3 waterV = normalize(_surface.view);
    float3 ray = reflect(-waterV, waterN);
    float3 through = refract(-waterV, waterN, 0.7502);
    float2 uv = _surface.diffuseTexcoord * 17.0 + through.xy * 1.3;
    float t = scn_frame.time;
    float field = sin(uv.x + t * 0.6 + sin(uv.y * 1.3 + t * 0.4)) + sin(uv.y * 1.1 - t * 0.5 + sin(uv.x * 0.8 + t * 0.3));
    float lace = 1.0 - smoothstep(0.0, 0.17, abs(field));
    float fres = 0.0204 + 0.9796 * pow(1.0 - saturate(dot(waterN, waterV)), 5.0);
    float sun = pow(saturate(dot(ray, normalize(float3(-0.35, 0.51, -0.79)))), 86.0);
    _surface.emission.rgb += float3(0.34, 0.77, 1.0) * lace * 0.33 * (1.0 - fres);
    _surface.emission.rgb += float3(1.0, 0.84, 0.69) * sun * 0.84 + float3(0.51, 0.68, 1.0) * fres * 0.31;
    """

    /// Glass rim: clear body with a spectral Fresnel edge.
    static let glassSurface = """
    #pragma transparent
    #pragma body
    float fres = pow(1.0 - saturate(dot(_surface.normal, _surface.view)), 2.2);
    float3 spectral = 0.5 + 0.5 * cos(6.2831 * (float3(0.0, 0.33, 0.67) + _surface.normal.x * 0.8 + _surface.normal.z * 0.5));
    spectral = mix(spectral, float3(1.0), 0.35);
    // Clear, premultiplied blue glass. The platform is seen at a grazing angle, so the old near-white
    // tint and physically based sky reflection stacked into a solid white pedestal (QF-UI-029).
    float glassA = 0.05 + fres * 0.2;
    _surface.diffuse = float4(mix(float3(0.5, 0.62, 1.0), spectral, fres) * glassA, glassA);
    float3 inward = refract(-normalize(_surface.view), normalize(_surface.normal), 0.665);
    float facet = 1.0 - smoothstep(0.0, 0.052, abs(inward.y + 0.32));
    _surface.emission.rgb += spectral * (fres * 0.12 + facet * 0.12);
    """

    private static func addPlatform(to root: SCNNode, particles: Float, breach: Bool, bubbles showBubbles: Bool, mirror: Bool) {
        let platform = SCNNode()
        platform.name = "platform"
        platform.position = platformCenter
        platform.eulerAngles.x = platformTilt
        root.addChildNode(platform)

        // Thick transparent glass wall around a recessed pool, with a thin glass floor beneath it.
        let disc = SCNTube(innerRadius: platformRadius - 0.14, outerRadius: platformRadius, height: 0.3)
        disc.radialSegmentCount = 96
        let glass = SCNMaterial()
        // Unlit: the shader draws the edge highlights; lit glass reflected the bright sky as white.
        glass.lightingModel = .constant
        glass.blendMode = .alpha
        glass.writesToDepthBuffer = false
        glass.shaderModifiers = [.surface: glassSurface]
        disc.materials = [glass]
        let discNode = SCNNode(geometry: disc)
        discNode.position.y = -0.15
        discNode.renderingOrder = 10
        platform.addChildNode(discNode)
        let floor = SCNCylinder(radius: platformRadius - 0.02, height: 0.06)
        floor.radialSegmentCount = 96
        floor.materials = [glass]
        let floorNode = SCNNode(geometry: floor)
        floorNode.position.y = -0.3
        floorNode.renderingOrder = mirror ? 6 : 9
        platform.addChildNode(floorNode)

        let bevel = SCNTorus(ringRadius: platformRadius - 0.025, pipeRadius: 0.028)
        bevel.ringSegmentCount = 96
        bevel.pipeSegmentCount = 8
        bevel.materials = [glass]
        let bottomRim = SCNNode(geometry: bevel)
        bottomRim.name = "lowerBevel"
        bottomRim.position.y = -0.294
        bottomRim.renderingOrder = 11
        platform.addChildNode(bottomRim)

        // Concentric crystal rings: a bright outer rim (pulses on Play) and finer inner rings.
        for (index, (radius, pipe)) in [(platformRadius, 0.06), (platformRadius - 0.22, 0.022), (platformRadius - 0.5, 0.014)].enumerated() {
            let torus = SCNTorus(ringRadius: radius, pipeRadius: pipe)
            torus.ringSegmentCount = 120
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = UIColor(white: 1, alpha: 1)
            material.emission.contents = [UIColor(red: 0.85, green: 0.9, blue: 1, alpha: 1),
                                          UIColor(red: 0.6, green: 0.9, blue: 1, alpha: 1),
                                          UIColor(red: 0.95, green: 0.75, blue: 1, alpha: 1)][index]
            material.emission.intensity = index == 0 ? 0.35 : 0.25
            material.shaderModifiers = [.surface: glassSurface]
            material.writesToDepthBuffer = false
            torus.materials = [material]
            let node = SCNNode(geometry: torus)
            node.name = index == 0 ? "rimGlow" : nil
            node.position.y = index == 0 ? 0.0 : -0.01
            node.renderingOrder = 12
            platform.addChildNode(node)
        }

        // Recessed rippling water with real vertex rings so displacement is visible.
        let water = SCNNode(geometry: waterDisc(radius: poolRadius, rings: 36, segments: 96))
        water.name = "water"
        water.position.y = waterLevel
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = waterTexture
        material.metalness.contents = 0.05
        material.roughness.contents = 0.08
        material.transparency = mirror ? 0.72 : 0.9
        material.shaderModifiers = [.geometry: waterGeometry, .surface: waterSurface]
        seedRipples(material)
        water.geometry?.materials = [material]
        water.renderingOrder = 8
        platform.addChildNode(water)

        if breach {
            // Splash where the whale breaks the surface: droplets arc up and fall under gravity.
            let splash = SCNParticleSystem()
            splash.particleImage = SapphireHeroArt.droplet
            splash.birthRate = CGFloat(90 * particles)
            splash.particleLifeSpan = 1.3
            splash.particleLifeSpanVariation = 0.4
            splash.emitterShape = SCNTorus(ringRadius: 0.55, pipeRadius: 0.12)
            splash.birthLocation = .surface
            splash.emittingDirection = SCNVector3(0, 1, 0)
            splash.spreadingAngle = 28
            splash.particleVelocity = 2.1
            splash.particleVelocityVariation = 0.9
            splash.acceleration = SCNVector3(0, -3.8, 0)
            splash.particleSize = 0.045
            splash.particleSizeVariation = 0.035
            splash.particleColor = UIColor(red: 0.85, green: 0.95, blue: 1, alpha: 0.9)
            splash.blendMode = .screen
            splash.isAffectedByGravity = false
            splash.particleColorVariation = SCNVector4(0.05, 0, 0.1, 0.1)
            let splashNode = SCNNode()
            splashNode.name = "breachSpray"
            splashNode.position = SCNVector3(0.1, 0.05, 0.1)
            splashNode.addParticleSystem(splash)
            // Highest spray near the rising waterline, quieter at the apex.
            let period = breachPeriod
            let rate = CGFloat(particles)
            let pulse = SCNAction.customAction(duration: period) { emitter, elapsed in
                let phase = 2 * CGFloat.pi * elapsed / CGFloat(period)
                let impact = 0.5 + 0.5 * cos(phase - 0.45)
                emitter.particleSystems?.first?.birthRate = rate * (24 + 96 * impact * impact)
                emitter.position.y = 0.05 + 0.02 * Float(impact)
            }
            splashNode.runAction(.repeatForever(pulse), forKey: "breachCycle")
            if particles >= 1 {
                let mist = SCNParticleSystem()
                mist.particleImage = SapphireHeroArt.droplet
                mist.birthRate = 24
                mist.particleSize = 0.019
                mist.particleSizeVariation = 0.009
                mist.particleLifeSpan = 0.82
                mist.particleLifeSpanVariation = 0.19
                mist.particleVelocity = 1.36
                mist.particleVelocityVariation = 0.3
                mist.emitterShape = SCNTorus(ringRadius: 0.74, pipeRadius: 0.08)
                mist.emittingDirection = SCNVector3(0, 1, 0)
                mist.spreadingAngle = 53
                mist.acceleration = SCNVector3(0.18, -3.2, 0)
                mist.isAffectedByGravity = false
                mist.blendMode = .screen
                let spray = SCNNode()
                spray.name = "fineMist"
                spray.addParticleSystem(mist)
                splashNode.addChildNode(spray)
            }
            platform.addChildNode(splashNode)
        }
        guard showBubbles else { return }
        // Bubbles drifting up around the whale.
        let bubbles = SCNParticleSystem()
        bubbles.particleImage = SapphireHeroArt.bubble
        bubbles.birthRate = CGFloat(14 * particles)
        bubbles.particleLifeSpan = 4
        bubbles.emitterShape = SCNBox(width: 3.2, height: 0.6, length: 1.2, chamferRadius: 0)
        bubbles.emittingDirection = SCNVector3(0.1, 1, 0)
        bubbles.spreadingAngle = 20
        bubbles.particleVelocity = 0.45
        bubbles.particleSize = 0.05
        bubbles.particleSizeVariation = 0.04
        bubbles.blendMode = .screen
        let bubbleNode = SCNNode()
        bubbleNode.name = "whaleBubbles"
        bubbleNode.position = SCNVector3(-0.3, 0.6, 0.3)
        bubbleNode.addParticleSystem(bubbles)
        platform.addChildNode(bubbleNode)
    }

    /// A disc with concentric vertex rings and planar UVs.
    private static func waterDisc(radius: Float, rings: Int, segments: Int) -> SCNGeometry {
        var positions: [SCNVector3] = [SCNVector3(0, 0, 0)]
        var normals: [SCNVector3] = [SCNVector3(0, 1, 0)]
        var uvs: [CGPoint] = [CGPoint(x: 0.5, y: 0.5)]
        var indices: [Int32] = []
        for ring in 1...rings {
            let r = radius * Float(ring) / Float(rings)
            for segment in 0..<segments {
                let a = Float(segment) / Float(segments) * 2 * .pi
                positions.append(SCNVector3(r * cos(a), 0, r * sin(a)))
                normals.append(SCNVector3(0, 1, 0))
                uvs.append(CGPoint(x: CGFloat(0.5 + 0.5 * r / radius * cos(a)), y: CGFloat(0.5 + 0.5 * r / radius * sin(a))))
            }
        }
        func index(_ ring: Int, _ segment: Int) -> Int32 { Int32(1 + (ring - 1) * segments + segment % segments) }
        for segment in 0..<segments { indices += [0, index(1, segment + 1), index(1, segment)] }
        for ring in 1..<rings {
            for segment in 0..<segments {
                let a = index(ring, segment), b = index(ring, segment + 1)
                let c = index(ring + 1, segment), d = index(ring + 1, segment + 1)
                indices += [a, b, c, b, d, c]
            }
        }
        return SCNGeometry(sources: [SCNGeometrySource(vertices: positions), SCNGeometrySource(normals: normals),
                                     SCNGeometrySource(textureCoordinates: uvs)],
                           elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
    }

    private static let waterTexture: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128)).image { context in
        let colors = [UIColor(red: 0.55, green: 0.85, blue: 1, alpha: 1).cgColor,
                      UIColor(red: 0.06, green: 0.24, blue: 0.82, alpha: 1).cgColor,
                      UIColor(red: 0.42, green: 0.55, blue: 1, alpha: 1).cgColor] as CFArray
        if let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 0.6, 1]) {
            context.cgContext.drawRadialGradient(gradient, startCenter: CGPoint(x: 64, y: 64), startRadius: 0,
                                                 endCenter: CGPoint(x: 64, y: 64), endRadius: 64, options: .drawsAfterEndLocation)
        }
    }

    // MARK: Orbit

    static let orbitRadius: Float = 2.98
    static let orbitPeriod: TimeInterval = 18

    // The glint is at u = 0. Animate the mesh and glint together, then
    // flatten their common parent so both travel along the same ellipse.
    static let orbitSurface = """
    #pragma transparent
    #pragma body
    float arc = _surface.diffuseTexcoord.x * 6.2831853;
    float band = _surface.diffuseTexcoord.y * 6.2831853;
    float facing = saturate(abs(dot(normalize(_surface.normal), normalize(_surface.view))));
    float edge = (1.0 - facing) * (1.0 - facing);
    float hue = 2.0 * arc + 0.56 * sin(band) + 0.34 * edge;
    float3 prism = 0.5 + 0.5 * cos(float3(2.2, 0.1, -1.3) + hue);
    float3 spectrum = mix(float3(0.24,0.38,0.92), float3(1.0,0.9,1.0), prism);
    float peak = pow(saturate(cos(arc)), 84.0);
    float echo = pow(saturate(-cos(arc)), 28.0);
    float3 tint = mix(spectrum, float3(1.0,0.99,0.96), 0.20 + 0.45 * facing);
    tint += peak * float3(0.72,0.65,0.52) + echo * float3(0.12,0.21,0.29);
    _surface.diffuse = float4(tint, 0.72 + 0.28 * peak);
    """

    /// The response arc occupies only the trailing 14% of the orbit.
    /// A smooth opacity envelope leaves both open ends invisible.
    static let flashSurface = """
    #pragma transparent
    #pragma body
    float progress = _surface.diffuseTexcoord.x;
    float envelope = smoothstep(0.0, 0.86, progress) * (1.0 - smoothstep(0.93, 1.0, progress));
    float3 spectral = 0.5 + 0.5 * cos(6.2831853 * (progress + float3(0.0, 0.33, 0.67)));
    _surface.diffuse = float4(mix(spectral, float3(1.0), 0.48), 0.91 * envelope);
    """

    /// Duplicate the full ring seam for continuous shading. For the short
    /// arc, place the final vertex at the same angle as the leading light.
    static func orbitTube(pipe: Float, segments: Int, trailing: Bool = false) -> SCNGeometry {
        precondition(segments >= 3 && pipe > 0 && pipe < orbitRadius)
        let sides = 8
        var vertices: [SCNVector3] = []
        var normals: [SCNVector3] = []
        var uv: [CGPoint] = []
        var indices: [Int32] = []
        for i in 0...segments {
            let turns = trailing ? 0.14 * (Float(i) / Float(segments) - 1) : Float(i % segments) / Float(segments)
            let angle = 2 * Float.pi * turns
            let x = cos(angle), z = -sin(angle)
            for j in 0...sides {
                let section = 2 * Float.pi * Float(j % sides) / Float(sides)
                let radius = orbitRadius + pipe * cos(section)
                vertices.append(SCNVector3(radius * x, pipe * sin(section), radius * z))
                normals.append(SCNVector3(cos(section) * x, sin(section), cos(section) * z))
                uv.append(CGPoint(x: CGFloat(i) / CGFloat(segments), y: CGFloat(j) / CGFloat(sides)))
                if i < segments && j < sides {
                    let a = Int32(i * (sides + 1) + j)
                    let b = a + Int32(sides + 1)
                    indices += [a, b, a+1, a+1, b, b+1]
                }
            }
        }
        return SCNGeometry(sources: [SCNGeometrySource(vertices: vertices),
                                     SCNGeometrySource(normals: normals),
                                     SCNGeometrySource(textureCoordinates: uv)],
                           elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
    }

    private static func addOrbit(to root: SCNNode, particles: Float, quality: SapphireHeroQuality) {
        let ellipse = SCNNode()
        ellipse.name = "spectralOrbit"
        ellipse.position = SCNVector3(platformCenter.x - 0.1, platformCenter.y + 1.65, 0)
        ellipse.eulerAngles = SCNVector3(0.30, 0, 0.24)
        ellipse.scale = SCNVector3(1, 1, 0.62)
        root.addChildNode(ellipse)
        let carrier = SCNNode()
        carrier.name = "orbitCarrier"
        carrier.eulerAngles.y = -0.54
        ellipse.addChildNode(carrier)
        if quality.animates {
            let revolution = SCNAction.rotateBy(x: 0, y: .pi * 2, z: 0, duration: orbitPeriod)
            carrier.runAction(.repeatForever(revolution), forKey: "revolution")
        }

        let full = quality == .full
        for layer in 0..<(full ? 2 : 1) {
            let core = layer == 0
            let tube = orbitTube(pipe: core ? 0.014 : 0.044, segments: full ? 160 : 96)
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = UIColor.white
            material.blendMode = core ? .alpha : .add
            material.transparency = core ? 1 : 0.14
            material.readsFromDepthBuffer = true
            material.writesToDepthBuffer = false   // reads depth, so the whale occludes the far side
            material.shaderModifiers = [.surface: orbitSurface]
            tube.materials = [material]
            let ring = SCNNode(geometry: tube)
            ring.name = core ? "prismCore" : "prismHalo"
            ring.castsShadow = false
            ring.renderingOrder = core ? 20 : 21
            carrier.addChildNode(ring)
        }

        let glint = SCNNode(geometry: SCNSphere(radius: 0.045))
        glint.name = "orbitGlint"
        glint.geometry?.firstMaterial?.lightingModel = .constant
        glint.geometry?.firstMaterial?.diffuse.contents = UIColor.white
        glint.geometry?.firstMaterial?.emission.contents = UIColor(red: 0.8, green: 0.95, blue: 1, alpha: 1)
        glint.position = SCNVector3(orbitRadius, 0, 0)
        glint.castsShadow = false
        carrier.addChildNode(glint)
        guard quality.animates, particles > 0 else { return }
        let trail = SCNParticleSystem()
        trail.particleImage = SapphireHeroArt.sparkle
        trail.birthRate = CGFloat(34 * particles)
        trail.particleLifeSpan = 0.64
        trail.particleSize = 0.056
        trail.particleSizeVariation = 0.025
        trail.particleColor = UIColor(red: 1, green: 0.85, blue: 0.95, alpha: 0.78)
        trail.blendMode = .additive
        trail.particleVelocity = 0
        trail.isLocal = false
        glint.addParticleSystem(trail)
    }

    /// A single transient per surface. Repeated touches replace the previous
    /// burst rather than accumulating nodes or changing playback timing.
    static func flash(in root: SCNNode, at point: SCNVector3?, strong: Bool, quality: SapphireHeroQuality) {
        guard quality.animates else { return }
        if let orbit = root.childNode(withName: "spectralOrbit", recursively: false) {
            orbit.childNode(withName: "orbitFlash", recursively: false)?.removeFromParentNode()
            let pivot = SCNNode()
            pivot.name = "orbitFlash"
            let p = point ?? SCNVector3(1, 0, 0.5)
            pivot.eulerAngles.y = -atan2(p.z / orbit.scale.z, p.x)
            let light = SCNNode(geometry: SCNSphere(radius: strong ? 0.085 : 0.06))
            light.position = SCNVector3(orbitRadius, 0, 0)
            light.geometry?.firstMaterial?.lightingModel = .constant
            light.geometry?.firstMaterial?.diffuse.contents = strong ? UIColor.white : UIColor.cyan
            light.castsShadow = false
            pivot.addChildNode(light)
            if quality == .full {
                let arc = orbitTube(pipe: 0.025, segments: 28, trailing: true)
                let prism = SCNMaterial()
                prism.lightingModel = .constant
                prism.blendMode = .alpha
                prism.writesToDepthBuffer = false
                prism.readsFromDepthBuffer = true
                prism.shaderModifiers = [.surface: flashSurface]
                arc.materials = [prism]
                let ribbon = SCNNode(geometry: arc)
                ribbon.name = "responseRibbon"
                ribbon.castsShadow = false
                ribbon.renderingOrder = 22
                pivot.addChildNode(ribbon)
            }
            orbit.addChildNode(pivot)
            let duration = strong ? 1.6 : 1.25
            let turn = SCNAction.rotateBy(x: 0, y: strong ? .pi * 2 : .pi, z: 0, duration: duration)
            turn.timingMode = .easeOut
            let fade = SCNAction.sequence([.wait(duration: duration * 0.5), .fadeOut(duration: duration * 0.5)])
            pivot.runAction(.sequence([.group([turn, fade]), .removeFromParentNode()]))
        }
        guard quality == .full, let water = root.childNode(withName: "water", recursively: true) else { return }
        water.childNode(withName: "tapSparkles", recursively: false)?.removeFromParentNode()
        let burst = SCNNode()
        burst.name = "tapSparkles"
        burst.position = SCNVector3(point?.x ?? 0, 0.11, point?.z ?? 0)
        let motes = SCNParticleSystem()
        motes.particleImage = SapphireHeroArt.sparkle
        motes.birthRate = strong ? 168 : 96
        motes.emissionDuration = 0.12
        motes.loops = false
        motes.particleLifeSpan = 0.62
        motes.particleLifeSpanVariation = 0.12
        motes.particleSize = 0.085
        motes.particleSizeVariation = 0.035
        motes.particleVelocity = 1.3
        motes.particleVelocityVariation = 0.42
        motes.emittingDirection = SCNVector3(0, 1, 0)
        motes.spreadingAngle = 58
        motes.isAffectedByGravity = false
        motes.acceleration = SCNVector3(0, -3, 0)
        motes.particleColor = UIColor(red: 0.74, green: 0.94, blue: 1, alpha: 0.9)
        motes.blendMode = .additive
        burst.addParticleSystem(motes)
        water.addChildNode(burst)
        burst.runAction(.sequence([.wait(duration: 1), .removeFromParentNode()]))
    }

    // MARK: Environment

    private static func addIslands(to root: SCNNode) {
        // Medium island far left, a small one behind the whale, a large one right and a distant one lower right.
        let layout: [(SCNVector3, Float, Bool)] = [
            (SCNVector3(-5.6, 1.2, -7), 0.74, true),
            (SCNVector3(-3.0, 1.0, -12), 0.5, false),
            (SCNVector3(5.8, 0.9, -7.5), 0.86, true),
            (SCNVector3(4.2, -0.3, -13), 0.5, true)
        ]
        for (index, (position, scale, waterfall)) in layout.enumerated() {
            let island = makeIsland(seed: index, waterfall: waterfall)
            island.name = "skyCity"
            island.position = position
            // Tipped toward the near-level camera so the green crown and city read, as in the reference.
            island.eulerAngles.x = 0.24
            island.scale = SCNVector3(scale, scale, scale)
            let bob = SCNAction.moveBy(x: 0, y: 0.15, z: 0, duration: 5 + Double(index) * 1.3)
            bob.timingMode = .easeInEaseOut
            island.runAction(.repeatForever(.sequence([bob, bob.reversed()])))
            root.addChildNode(island)
        }
    }

    /// A floating cloud-city island: layered strata under a domed green crown, white domed and spired
    /// architecture, small trees, a glass bridge and an optional waterfall falling off the near edge.
    static func makeIsland(seed: Int, waterfall: Bool) -> SCNNode {
        let island = SCNNode()
        func material(_ color: UIColor, roughness: CGFloat, metalness: CGFloat = 0) -> SCNMaterial {
            let material = SCNMaterial()
            material.lightingModel = .physicallyBased
            material.diffuse.contents = color
            material.roughness.contents = roughness
            material.metalness.contents = metalness
            return material
        }
        // Warm grey stone with a lavender cast from the sky, darker on the lower layers.
        // The scene's warm fill light tints stone pink, so these sit darker and more neutral than they render.
        let strata = [UIColor(red: 0.50, green: 0.47, blue: 0.45, alpha: 1),
                      UIColor(red: 0.41, green: 0.39, blue: 0.42, alpha: 1),
                      UIColor(red: 0.33, green: 0.32, blue: 0.40, alpha: 1)]
        var top: Float = -0.04
        for (layer, color) in strata.enumerated() {
            let upper = 1.0 - CGFloat(layer) * 0.24
            let height = 0.34 + CGFloat(layer) * 0.1
            let cone = SCNCone(topRadius: upper, bottomRadius: upper * 0.62, height: height)
            cone.radialSegmentCount = 11 + layer
            cone.materials = [material(color, roughness: 0.9)]
            let node = SCNNode(geometry: cone)
            node.position.y = top - Float(height) / 2
            // A small twist per layer keeps the faceted strata from lining up.
            node.eulerAngles.y = Float(seed + layer) * 0.7
            island.addChildNode(node)
            top -= Float(height) * 0.92
        }
        let keel = SCNCone(topRadius: 0.32, bottomRadius: 0.02, height: 0.7)
        keel.radialSegmentCount = 7
        keel.materials = [material(strata[2], roughness: 0.9)]
        let keelNode = SCNNode(geometry: keel)
        keelNode.position.y = top - 0.3
        island.addChildNode(keelNode)

        // Rocky outcrops hanging off the rim break up the silhouette.
        for i in 0..<6 {
            let angle = Float(i) * 1.047 + Float(seed) * 0.9
            let depth = CGFloat(0.3 + 0.12 * Double((i + seed) % 3))
            let spire = SCNCone(topRadius: 0.2, bottomRadius: 0.01, height: depth)
            spire.radialSegmentCount = 5
            spire.materials = [material(strata[1], roughness: 0.9)]
            let tip = SCNNode(geometry: spire)
            tip.position = SCNVector3(cos(angle) * 0.8, -0.1 - Float(depth) / 2, sin(angle) * 0.8)
            island.addChildNode(tip)
        }

        // Domed lawn crown.
        let grass = material(UIColor(red: 0.38, green: 0.70, blue: 0.40, alpha: 1), roughness: 0.75)
        let crown = SCNSphere(radius: 1.02)
        crown.segmentCount = 28
        crown.materials = [grass]
        let crownNode = SCNNode(geometry: crown)
        crownNode.scale = SCNVector3(1, 0.13, 1)
        island.addChildNode(crownNode)

        // Rounded trees around the rim.
        let leaf = material(UIColor(red: 0.36, green: 0.64, blue: 0.43, alpha: 1), roughness: 0.8)
        for i in 0..<7 {
            let angle = Float(i) * 0.9 + Float(seed) * 1.3
            let radius = CGFloat(0.09 + 0.03 * Double((i + seed) % 3))
            let tree = SCNSphere(radius: radius)
            tree.segmentCount = 10
            tree.materials = [leaf]
            let node = SCNNode(geometry: tree)
            node.position = SCNVector3(cos(angle) * 0.82, 0.1 + Float(radius) * 0.6, sin(angle) * 0.82)
            island.addChildNode(node)
        }

        // White crystal city: slender towers with spires, plus domed halls.
        let white = material(UIColor(red: 0.97, green: 0.97, blue: 1, alpha: 1), roughness: 0.18, metalness: 0.25)
        white.emission.contents = UIColor(red: 0.6, green: 0.74, blue: 1, alpha: 1)
        white.emission.intensity = 0.06
        let heights: [CGFloat] = [1.5, 1.0, 1.9, 0.75, 1.2, 0.6]
        for (index, height) in heights.enumerated() {
            let angle = Float(index + seed) * 1.7
            let distance = Float(index % 3) * 0.2 + 0.08
            let radius = 0.06 + CGFloat(index % 2) * 0.035
            let tower = SCNCylinder(radius: radius, height: height)
            tower.materials = [white]
            let node = SCNNode(geometry: tower)
            node.position = SCNVector3(distance * cos(angle), 0.1 + Float(height) / 2, distance * sin(angle))
            island.addChildNode(node)
            let spire = SCNCone(topRadius: 0, bottomRadius: radius * 1.15, height: radius * 4)
            spire.materials = [white]
            let spireNode = SCNNode(geometry: spire)
            spireNode.position.y = Float(height) / 2 + Float(radius) * 2
            node.addChildNode(spireNode)
        }
        for i in 0..<3 {
            let angle = Float(i) * 2.1 + Float(seed) * 0.5
            let dome = SCNSphere(radius: 0.16 + CGFloat(i) * 0.04)
            dome.segmentCount = 18
            dome.materials = [white]
            let node = SCNNode(geometry: dome)
            node.scale = SCNVector3(1, 0.62, 1)
            node.position = SCNVector3(cos(angle) * 0.5, 0.12, sin(angle) * 0.5)
            island.addChildNode(node)
        }

        // Curved orbital architecture and a transparent bridge reaching off the island.
        let halo = SCNTorus(ringRadius: 0.62, pipeRadius: 0.014)
        halo.firstMaterial?.lightingModel = .constant
        halo.firstMaterial?.diffuse.contents = UIColor(white: 1, alpha: 0.85)
        let haloNode = SCNNode(geometry: halo)
        haloNode.position.y = 1.15
        haloNode.eulerAngles.x = 0.25
        island.addChildNode(haloNode)
        let bridge = SCNBox(width: 1.1, height: 0.03, length: 0.12, chamferRadius: 0.015)
        let glass = SCNMaterial()
        glass.lightingModel = .constant
        glass.diffuse.contents = UIColor(red: 0.8, green: 0.92, blue: 1, alpha: 0.55)
        glass.writesToDepthBuffer = false
        bridge.materials = [glass]
        let bridgeNode = SCNNode(geometry: bridge)
        bridgeNode.position = SCNVector3(seed % 2 == 0 ? 1.25 : -1.25, 0.05, 0.1)
        island.addChildNode(bridgeNode)

        if waterfall {
            let fall = SCNPlane(width: 0.2, height: 1.9)
            let water = SCNMaterial()
            water.lightingModel = .constant
            water.diffuse.contents = SapphireHeroArt.waterfall
            water.shaderModifiers = [.surface: """
            #pragma transparent
            #pragma body
            float2 fallUV = _surface.diffuseTexcoord;
            float stream = sin(fallUV.x * 41.0 + sin(fallUV.y * 13.0 - scn_frame.time * 2.0));
            float flow = sin(fallUV.y * 38.0 - scn_frame.time * 5.0 + stream);
            _surface.diffuse.rgb *= 0.86 + 0.11 * stream + 0.09 * flow;
            """]
            water.isDoubleSided = true
            // Alpha, not screen: screen blending vanished against the bright sky.
            water.blendMode = .alpha
            water.writesToDepthBuffer = false
            fall.materials = [water]
            let node = SCNNode(geometry: fall)
            node.position = SCNVector3(0.25, -0.95, 1.0)
            island.addChildNode(node)
        }
        return island
    }

    // Integrate the density of overlapping lobes inside a unit box. Scaling the
    // node stretches the volume, while the local ray follows the moving camera.
    static let cloudVolumeSurface = """
    #pragma arguments
    float4 bankCenterSize;
    #pragma transparent
    #pragma body
    float3 invScale = float3(1.0, 1.0 / 0.42, 1.0 / 0.55) / bankCenterSize.w;
    float3 world = (scn_frame.inverseViewTransform * float4(_surface.position.xyz, 1.0)).xyz;
    float3 entry = (world - bankCenterSize.xyz) * invScale;
    float3 ray = normalize((world - scn_frame.inverseViewTransform[3].xyz) * invScale);
    float3 span = (1.0 - sign(ray) * entry) / max(abs(ray), float3(0.0001));
    float stepSize = max(0.0, min(span.x, min(span.y, span.z))) / 8.0;
    float3 samplePoint = entry + ray * (0.5 * stepSize);
    float transmission = 1.0;
    float3 radiance = float3(0.0);
    float drift = 0.045 * sin(scn_frame.time * 0.26 + bankCenterSize.x);
    samplePoint.x += 0.03 * sin(scn_frame.time * 0.12 + bankCenterSize.z);
    for (int i = 0; i < 8; ++i) {
        float3 a = (samplePoint - float3(-0.4, -0.13, 0.12)) * float3(1.85, 1.65, 1.45);
        float3 b = (samplePoint - float3(0.03 + drift, 0.12, -0.15)) * float3(1.95, 1.26, 1.26);
        float3 c = (samplePoint - float3(0.48, -0.18, 0.08)) * float3(2.1, 1.72, 1.52);
        float density = saturate(1.0 - min(dot(a,a), min(dot(b,b), dot(c,c))));
        float light = smoothstep(-0.55, 0.69, samplePoint.y - 0.2 * samplePoint.x);
        float3 tint = mix(float3(0.48, 0.51, 0.85), float3(1.0, 0.97, 0.99), light);
        tint += float3(0.12, 0.055, 0.02) * light * (1.0 - density);
        float opacity = 1.0 - exp(-3.2 * stepSize * density * density);
        radiance += transmission * opacity * tint;
        transmission *= 1.0 - opacity;
        samplePoint += ray * stepSize;
    }
    float coverage = 1.0 - transmission;
    // SceneKit's alpha blend expects premultiplied colour; radiance is already premultiplied (QF-UI-028).
    _surface.diffuse = float4(radiance, coverage) * 0.87;
    """

    private static func addCloudVolumes(to root: SCNNode) {
        // Back to front, leaving the centre of the platform unobscured.
        let banks: [(SCNVector3, Float)] = [
            (SCNVector3(-4.4, -1.65, -10), 3.3),
            (SCNVector3(4.2, -1.85, -9), 3.05),
            (SCNVector3(-4.5, -1.55, -5), 2.35),
            (SCNVector3(4.7, -1.65, -4.6), 2.15),
            (SCNVector3(-2.9, -2.35, 1.25), 1.42),
            (SCNVector3(3.25, -2.4, 1.45), 1.32)
        ]
        for (index, bank) in banks.enumerated() {
            let (position, size) = bank
            let box = SCNBox(width: 2, height: 2, length: 2, chamferRadius: 0)
            let mist = SCNMaterial()
            mist.lightingModel = .constant
            mist.blendMode = .alpha
            mist.writesToDepthBuffer = false
            mist.shaderModifiers = [.surface: cloudVolumeSurface]
            let bounds = SCNVector4(position.x, position.y, position.z, size)
            mist.setValue(NSValue(scnVector4: bounds), forKey: "bankCenterSize")
            box.materials = [mist]
            let node = SCNNode(geometry: box)
            node.name = "cloudVolume"
            node.position = position
            node.scale = SCNVector3(size, size * 0.42, size * 0.55)
            node.castsShadow = false
            node.renderingOrder = index < 4 ? -8 + index : 21 + index
            root.addChildNode(node)
        }
    }

    // One soft fan at sky depth. The islands and whale occlude the light.
    static let sunlightSurface = """
    #pragma transparent
    #pragma body
    float2 uv = _surface.diffuseTexcoord;
    float2 deltaSun = uv - float2(0.48, -0.055);
    float angleSun = atan2(deltaSun.x, deltaSun.y);
    float sweep = sin(scn_frame.time * 0.14) * 0.025;
    float beam = pow(saturate(cos(22.0 * (angleSun + sweep))), 5.0);
    beam += 0.42 * pow(saturate(cos(47.0 * angleSun - sweep * 6.0)), 9.0);
    float edge = smoothstep(0.0, 0.12, min(uv.x, 1.0 - uv.x)) * smoothstep(0.0, 0.05, uv.y);
    float fade = 1.0 - smoothstep(0.08, 0.93, length(deltaSun));
    // Premultiplied: an unpremultiplied near-white colour drew the whole plane as a white rectangle (QF-UI-028).
    float shaftAlpha = edge * fade * (0.08 + 0.21 * beam);
    _surface.diffuse = float4(float3(1.0, 0.91, 0.82) * shaftAlpha, shaftAlpha);
    """

    private static func addSunlight(to root: SCNNode) {
        let plane = SCNPlane(width: 20, height: 14)
        let light = SCNMaterial()
        light.lightingModel = .constant
        light.blendMode = .alpha
        light.writesToDepthBuffer = false
        light.shaderModifiers = [.surface: sunlightSurface]
        plane.materials = [light]
        let shafts = SCNNode(geometry: plane)
        shafts.name = "sunShafts"
        shafts.position = SCNVector3(0, -1.15, -15.5)
        shafts.renderingOrder = -20
        shafts.castsShadow = false
        root.addChildNode(shafts)
    }

    private static func addClouds(to root: SCNNode, volumetric: Bool) {
        // Back layer near the horizon, mid layer around the platform and a foreground bank below it.
        var generator = SplitMix(seed: 7)
        let layers: [(z: ClosedRange<Float>, y: ClosedRange<Float>, x: ClosedRange<Float>, size: ClosedRange<Float>, count: Int, drift: Double)] = [
            (-16 ... -11, -2.6 ... -1.2, -13 ... 13, 2.6 ... 4.2, 14, 90),
            (-7 ... -3.5, -3.6 ... -2.6, -9 ... 9, 1.8 ... 2.8, 10, 70),
            (2.2 ... 3.4, -4.4 ... -3.5, -5 ... 5, 1.2 ... 2.0, 7, 50)
        ]
        for layer in layers {
            for _ in 0..<(volumetric ? layer.count / 2 : layer.count) {
                let size = CGFloat(generator.next(in: layer.size))
                let plane = SCNPlane(width: size * 1.7, height: size)
                let material = SCNMaterial()
                material.lightingModel = .constant
                material.diffuse.contents = SapphireHeroArt.cloud
                material.isDoubleSided = true
                material.writesToDepthBuffer = false
                plane.materials = [material]
                let cloud = SCNNode(geometry: plane)
                cloud.name = "cloudBillboard"
                cloud.position = SCNVector3(generator.next(in: layer.x), generator.next(in: layer.y), generator.next(in: layer.z))
                cloud.constraints = [SCNBillboardConstraint()]
                cloud.renderingOrder = layer.z.lowerBound > 0 ? 30 : -10
                let drift = SCNAction.moveBy(x: CGFloat(generator.next(in: 0.4 ... 1.0)), y: 0, z: 0, duration: layer.drift)
                drift.timingMode = .easeInEaseOut
                cloud.runAction(.repeatForever(.sequence([drift, drift.reversed()])))
                root.addChildNode(cloud)
            }
        }
    }

    private static func addSparkles(to root: SCNNode, particles: Float) {
        let sparkles = SCNParticleSystem()
        sparkles.particleImage = SapphireHeroArt.sparkle
        sparkles.birthRate = CGFloat(6 * particles)
        sparkles.particleLifeSpan = 5
        sparkles.emitterShape = SCNBox(width: 12, height: 6, length: 6, chamferRadius: 0)
        sparkles.particleVelocity = 0.08
        sparkles.spreadingAngle = 180
        sparkles.particleSize = 0.06
        sparkles.particleSizeVariation = 0.05
        sparkles.blendMode = .additive
        sparkles.particleColor = UIColor(red: 1, green: 0.95, blue: 1, alpha: 1)
        let animation = CAKeyframeAnimation()
        animation.values = [0, 1, 0.4, 1, 0]
        animation.keyTimes = [0, 0.2, 0.5, 0.7, 1]
        sparkles.propertyControllers = [.opacity: SCNParticlePropertyController(animation: animation)]
        let node = SCNNode()
        node.position = SCNVector3(0, 0.5, -1)
        node.addParticleSystem(sparkles)
        root.addChildNode(node)
    }
}

/// Deterministic random numbers so the cloud layout is stable between launches.
private struct SplitMix {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next(in range: ClosedRange<Float>) -> Float {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        z ^= z >> 31
        return range.lowerBound + Float(Double(z) / Double(UInt64.max)) * (range.upperBound - range.lowerBound)
    }
}

/// Small procedurally drawn sprites; nothing is cropped from the reference boards.
enum SapphireHeroArt {
    // SceneKit's image-based lighting expects a panoramic map. Mirror the
    // sky at the seam rather than stretching the square screen backdrop.
    static func panorama(_ image: UIImage) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 1024, height: 512), format: format).image { context in
            let face = CGRect(x: 0, y: 0, width: 512, height: 512)
            image.draw(in: face)
            context.cgContext.translateBy(x: 1024, y: 0)
            context.cgContext.scaleBy(x: -1, y: 1)
            image.draw(in: face)
        }
    }

    private static let skyPanorama = panorama(sky)

    static func lightSky(_ scene: SCNScene) {
        scene.background.contents = sky
        scene.lightingEnvironment.contents = skyPanorama
        scene.lightingEnvironment.intensity = 0.32
    }

    static let droplet = radial(size: 32, colors: [.white, UIColor(red: 0.7, green: 0.9, blue: 1, alpha: 0.6), .clear])
    static let sparkle = radial(size: 32, colors: [.white, UIColor(red: 1, green: 0.85, blue: 1, alpha: 0.4), .clear])

    static let bubble: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 48, height: 48)).image { context in
        let rect = CGRect(x: 4, y: 4, width: 40, height: 40)
        UIColor(red: 0.85, green: 0.95, blue: 1, alpha: 0.9).setStroke()
        let ring = UIBezierPath(ovalIn: rect)
        ring.lineWidth = 2
        ring.stroke()
        UIColor.white.setFill()
        UIBezierPath(ovalIn: CGRect(x: 13, y: 11, width: 9, height: 6)).fill()
        _ = context
    }

    static let waterfall: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 128)).image { context in
        let colors = [UIColor(white: 1, alpha: 0.9).cgColor, UIColor(red: 0.7, green: 0.9, blue: 1, alpha: 0.5).cgColor,
                      UIColor(white: 1, alpha: 0).cgColor] as CFArray
        if let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 0.5, 1]) {
            context.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 128), options: [])
        }
    }

    /// A soft cumulus sprite: overlapping white puffs with a lavender underside.
    static let cloud: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 340, height: 200)).image { context in
        let cg = context.cgContext
        var generator = SplitMix(seed: 3)
        for _ in 0..<26 {
            let x = CGFloat(generator.next(in: 60 ... 280))
            let height = 1 - abs(x - 170) / 170
            let y = CGFloat(generator.next(in: 120 ... 140)) - height * CGFloat(generator.next(in: 20 ... 55))
            let radius = CGFloat(generator.next(in: 30 ... 58)) * (0.6 + height * 0.5)
            let colors = [UIColor(white: 1, alpha: 0.95).cgColor, UIColor(red: 0.98, green: 0.95, blue: 1, alpha: 0.75).cgColor,
                          UIColor(red: 0.86, green: 0.84, blue: 1, alpha: 0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 0.55, 1]) {
                cg.drawRadialGradient(gradient, startCenter: CGPoint(x: x - radius * 0.15, y: y - radius * 0.25), startRadius: 0,
                                      endCenter: CGPoint(x: x, y: y), endRadius: radius, options: [])
            }
        }
    }

    /// Pearl-lavender sky with high sunlight, a low warm sun and a pink horizon.
    static let sky: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 512)).image { context in
        let cg = context.cgContext
        let stops: [(UIColor, CGFloat)] = [
            (UIColor(red: 0.93, green: 0.92, blue: 1.0, alpha: 1), 0),
            (UIColor(red: 0.79, green: 0.86, blue: 1.0, alpha: 1), 0.32),
            (UIColor(red: 0.86, green: 0.89, blue: 1.0, alpha: 1), 0.56),
            (UIColor(red: 1.0, green: 0.90, blue: 0.95, alpha: 1), 0.72),
            (UIColor(red: 0.95, green: 0.96, blue: 1.0, alpha: 1), 1)
        ]
        if let gradient = CGGradient(colorsSpace: nil, colors: stops.map(\.0.cgColor) as CFArray, locations: stops.map(\.1)) {
            cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 512), options: [])
        }
        func glow(_ center: CGPoint, _ radius: CGFloat, _ color: UIColor) {
            let colors = [color.cgColor, color.withAlphaComponent(0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 1]) {
                cg.drawRadialGradient(gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
            }
        }
        glow(CGPoint(x: 256, y: -20), 260, UIColor(white: 1, alpha: 0.95))
        glow(CGPoint(x: 480, y: 70), 200, UIColor(red: 0.45, green: 0.9, blue: 1, alpha: 0.3))
        glow(CGPoint(x: 70, y: 330), 120, UIColor(red: 1, green: 0.82, blue: 0.72, alpha: 0.9))
        glow(CGPoint(x: 70, y: 330), 26, UIColor(red: 1, green: 0.97, blue: 0.85, alpha: 1))
        // Soft sunbeams from above.
        cg.saveGState()
        for index in 0..<7 {
            let angle = CGFloat(index - 3) * 0.16
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 256, y: -10))
            path.addLine(to: CGPoint(x: 256 + sin(angle - 0.03) * 520, y: cos(angle - 0.03) * 520))
            path.addLine(to: CGPoint(x: 256 + sin(angle + 0.03) * 520, y: cos(angle + 0.03) * 520))
            path.close()
            UIColor(white: 1, alpha: 0.07).setFill()
            path.fill()
        }
        cg.restoreGState()
    }

    /// Humpback skin: deep sapphire back fading to a pale lavender belly crossed by long throat pleats.
    static let whaleSkin: UIImage = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 256)).image { context in
        let cg = context.cgContext
        let stops: [(UIColor, CGFloat)] = [
            (UIColor(red: 0.05, green: 0.12, blue: 0.45, alpha: 1), 0),
            (UIColor(red: 0.10, green: 0.30, blue: 0.85, alpha: 1), 0.42),
            (UIColor(red: 0.45, green: 0.58, blue: 0.98, alpha: 1), 0.6),
            (UIColor(red: 0.84, green: 0.84, blue: 1.0, alpha: 1), 0.85),
            (UIColor(red: 0.74, green: 0.76, blue: 0.98, alpha: 1), 1)
        ]
        if let gradient = CGGradient(colorsSpace: nil, colors: stops.map(\.0.cgColor) as CFArray, locations: stops.map(\.1)) {
            cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
        }
        // Pleats run from the jaw back along the lower half.
        cg.setLineWidth(1.6)
        for index in 0..<16 {
            let y = 150 + CGFloat(index) * 6.5
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 0, y: y - 10))
            path.addQuadCurve(to: CGPoint(x: 330 - CGFloat(index) * 6, y: y + 4), controlPoint: CGPoint(x: 160, y: y + 8))
            UIColor(red: 0.35, green: 0.40, blue: 0.85, alpha: 0.55).setStroke()
            path.stroke()
        }
        // Curved jaw seam and its thin reflective lip follow the side UVs.
        let jaw = UIBezierPath()
        jaw.move(to: CGPoint(x: 5, y: 55))
        jaw.addCurve(to: CGPoint(x: 108, y: 107),
                     controlPoint1: CGPoint(x: 23, y: 72), controlPoint2: CGPoint(x: 82, y: 87))
        jaw.lineCapStyle = .round
        jaw.lineWidth = 2.2
        UIColor(red: 0.02, green: 0.07, blue: 0.34, alpha: 0.75).setStroke()
        jaw.stroke()
        cg.saveGState()
        cg.translateBy(x: 0, y: 1.6)
        jaw.lineWidth = 0.85
        UIColor(white: 1, alpha: 0.7).setStroke()
        jaw.stroke()
        cg.restoreGState()
        // Small speckles along the back.
        var generator = SplitMix(seed: 11)
        UIColor(red: 0.55, green: 0.85, blue: 1, alpha: 0.5).setFill()
        for _ in 0..<70 {
            let point = CGPoint(x: CGFloat(generator.next(in: 0 ... 512)), y: CGFloat(generator.next(in: 10 ... 120)))
            UIBezierPath(ovalIn: CGRect(origin: point, size: CGSize(width: 2.5, height: 2.5))).fill()
        }
    }

    private static func radial(size: CGFloat, colors: [UIColor]) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: size, height: size)).image { context in
            let center = CGPoint(x: size / 2, y: size / 2)
            if let gradient = CGGradient(colorsSpace: nil, colors: colors.map(\.cgColor) as CFArray, locations: [0, 0.35, 1]) {
                context.cgContext.drawRadialGradient(gradient, startCenter: center, startRadius: 0,
                                                     endCenter: center, endRadius: size / 2, options: [])
            }
        }
    }
}

#Preview("Sapphire hero scene") {
    SapphireHeroScene(active: true)
        .aspectRatio(1.25, contentMode: .fit)
}
#endif
