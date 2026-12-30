#if os(iOS)
import SceneKit
import SwiftUI
import UIKit

/// Local sculptures for the provider. These never replace a title's cover
/// or initiate a network request. The same geometry fits both camera rigs.
enum SapphireExhibit: String {
    case citadel = "Citadel", skybound = "Skybound", ocean = "Ocean"
    case islands = "Islands", eclipse = "Orbit", summit = "Summit"
    case stadium = "Stadium", dunes = "Dunes"

    init?(_ provider: String) {
        switch provider {
        case "netflix": self = .citadel
        case "amazon_prime": self = .skybound
        case "disney_plus": self = .ocean
        case "hulu": self = .islands
        case "hbo_max": self = .eclipse
        case "paramount_plus": self = .summit
        case "peacock": self = .stadium
        case "tubi": self = .dunes
        default: return nil
        }
    }

    /// Generate the backdrop and a matching panoramic reflection map once per scene.
    /// The colours are authored in sRGB to keep the lighting stable across appearances.
    private var skyColors: (UInt32, UInt32, UInt32) {
        switch self {
        case .citadel: (0x787CBC, 0xFFD2A0, 0xDC899F)
        case .skybound: (0x769BEC, 0xF4DBFF, 0xA7C3FC)
        case .ocean: (0x8AE8FF, 0x167FBE, 0x09245B)
        case .islands: (0x73C2FA, 0xFFE4C4, 0x35BBC5)
        case .eclipse: (0x100F3A, 0x7050AF, 0xE3A7F7)
        case .summit: (0x6791E2, 0xFFD8EC, 0xD7E7FF)
        case .stadium: (0x18174C, 0x6975D7, 0x27296F)
        case .dunes: (0x8679CD, 0xFFCAA5, 0xBC626E)
        }
    }

    var usesClouds: Bool {
        switch self {
        case .ocean, .stadium, .eclipse, .dunes: false
        default: true
        }
    }

    func illuminate(_ scene: SCNScene) {
        func color(_ rgb: UInt32) -> UIColor {
            UIColor(red: CGFloat(rgb >> 16) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                    blue: CGFloat(rgb & 255) / 255, alpha: 1)
        }
        let (zenith, horizon, floor) = skyColors
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let sky = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 512), format: format).image { target in
            let cg = target.cgContext
            let stops = [color(zenith), color(horizon), color(floor)].map { $0.cgColor } as CFArray
            if let ramp = CGGradient(colorsSpace: nil, colors: stops, locations: [0, 0.61, 1]) {
                cg.drawLinearGradient(ramp, start: .zero, end: CGPoint(x: 0, y: 512), options: [])
            }
            func flare(_ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ tint: UIColor) {
                let point = CGPoint(x: x, y: y)
                let colors = [tint.cgColor, tint.withAlphaComponent(0).cgColor] as CFArray
                if let fade = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 1]) {
                    cg.drawRadialGradient(fade, startCenter: point, startRadius: 0,
                                          endCenter: point, endRadius: size, options: [])
                }
            }
            switch self {
            case .ocean:
                flare(172, 0, 215, .white)
                for i in 0..<12 {
                    let x = CGFloat(i * 38)
                    cg.beginPath()
                    cg.move(to: CGPoint(x: x, y: 0))
                    cg.addLine(to: CGPoint(x: x + 6, y: 0))
                    cg.addLine(to: CGPoint(x: 1.9*x - 130, y: 450))
                    cg.addLine(to: CGPoint(x: 1.9*x - 181, y: 450))
                    cg.closePath()
                    cg.saveGState()
                    cg.clip()
                    flare(x, 0, 430, UIColor.white.withAlphaComponent(0.22))
                    cg.restoreGState()
                }
            case .eclipse:
                flare(248, 227, 160, color(0xFFA4D5))
                for i in 0..<105 {
                    flare(CGFloat(i * 293 % 512), CGFloat((i*i * 17 + i*71) % 422), i % 9 == 0 ? 3 : 1.3, .white)
                }
            case .stadium:
                for x: CGFloat in [48, 464] {
                    flare(x, 108, 148, color(0xCBE3FF))
                    for i in 0..<7 { flare(x + CGFloat(i-3)*12, 108, 9, .white) }
                }
            default:
                flare(87, 242, 178, color(0xFFECC7))
                flare(87, 242, 32, .white)
            }
        }
        scene.background.contents = sky
        scene.lightingEnvironment.contents = SapphireHeroArt.panorama(sky)
        scene.lightingEnvironment.intensity = 0.42
        let rim = SCNNode()
        rim.name = "providerRim"
        rim.light = SCNLight()
        rim.light?.type = .omni
        rim.light?.color = color(horizon)
        rim.light?.intensity = 480
        rim.position = SCNVector3(-2.6, 2.3, -2.4)
        scene.rootNode.addChildNode(rim)
    }

    func model() -> SCNNode {
        let group = SCNNode()
        group.name = rawValue
        let ice = UIColor(red: 0.59, green: 0.86, blue: 1, alpha: 1)
        let gold = UIColor(red: 1, green: 0.64, blue: 0.28, alpha: 1)
        let coral = UIColor(red: 1, green: 0.3, blue: 0.42, alpha: 1)
        @discardableResult
        func piece(_ geometry: SCNGeometry, _ color: UIColor, _ x: Float, _ y: Float, _ z: Float) -> SCNNode {
            let material = SCNMaterial()
            material.lightingModel = .physicallyBased
            material.diffuse.contents = color
            material.roughness.contents = 0.23
            material.metalness.contents = 0.16
            material.emission.contents = color
            material.emission.intensity = 0.12
            geometry.materials = [material]
            let node = SCNNode(geometry: geometry)
            node.position = SCNVector3(x, y, z)
            group.addChildNode(node)
            return node
        }
        func oval(_ color: UIColor, at position: SCNVector3, scale: SCNVector3) -> SCNNode {
            let node = piece(SCNSphere(radius: 1), color, position.x, position.y, position.z)
            node.scale = scale
            return node
        }
        func ridge(_ x: Float, _ z: Float, _ height: CGFloat, _ radius: CGFloat, _ color: UIColor) {
            let peak = SCNCone(topRadius: 0, bottomRadius: radius, height: height)
            peak.radialSegmentCount = 7
            let base = piece(peak, color, x, Float(height) / 2 - 0.81, z)
            base.eulerAngles.y = x
            let snow = SCNCone(topRadius: 0, bottomRadius: radius * 0.34, height: height * 0.33)
            snow.radialSegmentCount = 7
            piece(snow, .white, x, Float(height) * 0.835 - 0.809, z).eulerAngles.y = x
        }
        switch self {
        case .skybound:
            let city = SapphireHeroBuilder.makeIsland(seed: 1, waterfall: true)
            city.scale = SCNVector3(0.81, 0.81, 0.81)
            group.addChildNode(city)
            for side: Float in [-1, 1] {
                let satellite = SapphireHeroBuilder.makeIsland(seed: 3, waterfall: false)
                satellite.position = SCNVector3(side * 1.18, side * 0.38, -0.35)
                satellite.scale = SCNVector3(0.23, 0.23, 0.23)
                let drift = SCNAction.moveBy(x: 0, y: CGFloat(side) * 0.11, z: 0, duration: side > 0 ? 3.4 : 4.6)
                drift.timingMode = .easeInEaseOut
                satellite.runAction(.repeatForever(.sequence([drift, drift.reversed()])))
                group.addChildNode(satellite)
            }
        case .citadel:
            piece(SCNBox(width: 2.4, height: 0.65, length: 1.1, chamferRadius: 0.08), gold, 0, -0.53, 0)
            for side: Float in [-1, 1] {
                for depth: Float in [-1, 1] {
                    piece(SCNCylinder(radius: 0.24, height: 1.35), gold, side, -0.14, depth * 0.44)
                    piece(SCNCone(topRadius: 0, bottomRadius: 0.3, height: 0.52), coral, side, 0.79, depth * 0.44)
                }
            }
            for side: Float in [-1, 1] {
                for i in -3...3 {
                    piece(SCNBox(width: 0.13, height: 0.18, length: 0.13, chamferRadius: 0.015),
                          gold, Float(i) * 0.22, -0.14, side * 0.48)
                }
                for x: Float in [-0.24, 0, 0.24] {
                    piece(SCNCapsule(capRadius: 0.055, height: 0.24), .systemIndigo, x, 0.32, side * 0.4)
                }
            }
            piece(SCNBox(width: 0.85, height: 1, length: 0.8, chamferRadius: 0.05), .white, 0, 0.19, 0)
            piece(SCNCone(topRadius: 0, bottomRadius: 0.66, height: 0.65), .systemRed, 0, 1, 0)
            piece(SCNBox(width: 0.45, height: 0.58, length: 0.06, chamferRadius: 0.03), .systemIndigo, 0, -0.56, 0.56)
        case .eclipse:
            piece(SCNSphere(radius: 0.9), UIColor(red: 0.06, green: 0.04, blue: 0.24, alpha: 1), 0, 0, 0)
            for i in 0..<4 {
                let ring = piece(SCNTorus(ringRadius: 1.13 + CGFloat(i) * 0.13, pipeRadius: i == 0 ? 0.038 : 0.013),
                                 [coral, ice, .systemPurple, gold][i], 0, 0, 0)
                ring.eulerAngles = SCNVector3(0.13, 0, -0.27)
                ring.geometry?.firstMaterial?.emission.intensity = 0.72
            }
            let orbit = SCNNode()
            let moon = piece(SCNSphere(radius: 0.18), ice, 1.04, 0.91, -0.3)
            moon.removeFromParentNode()
            orbit.addChildNode(moon)
            orbit.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 26)))
            group.addChildNode(orbit)
        case .summit:
            ridge(-0.84, -0.25, 1.42, 0.68, .systemBlue)
            ridge(0.88, -0.32, 1.66, 0.67, .systemIndigo)
            ridge(0, 0, 2.12, 1.01, ice)
            ridge(-0.55, 0.57, 1.12, 0.68, .systemIndigo)
        case .islands:
            _ = oval(.systemTeal, at: SCNVector3(0,-0.72,0), scale: SCNVector3(1.53,0.19,0.94))
            _ = oval(.systemGreen, at: SCNVector3(-0.56,-0.38,-0.25), scale: SCNVector3(0.76,0.57,0.64))
            piece(SCNCylinder(radius: 0.046, height: 1.12), gold, -0.58, 0.47, 0)
            for i in 0..<7 {
                let angle = Float(i) * 2 * .pi / 7
                let leaf = oval(.systemMint, at: SCNVector3(-0.58 + cos(angle)*0.34,0.97,sin(angle)*0.34), scale: SCNVector3(0.47,0.08,0.13))
                leaf.eulerAngles.y = -angle
            }
            _ = oval(coral, at: SCNVector3(0.62,-0.5,0.35), scale: SCNVector3(0.45,0.12,0.15))
            piece(SCNCylinder(radius: 0.016, height: 1.02), gold, 0.64, 0.02, 0.35)
            for sign: CGFloat in [-1, 1] {
                let sail = UIBezierPath()
                sail.move(to: CGPoint(x: sign * 0.025, y: -0.36))
                sail.addLine(to: CGPoint(x: sign * 0.025, y: sign < 0 ? 0.49 : 0.24))
                sail.addQuadCurve(to: CGPoint(x: sign * 0.34, y: -0.36),
                                  controlPoint: CGPoint(x: sign * 0.15, y: -0.12))
                sail.close()
                piece(SCNShape(path: sail, extrusionDepth: 0.018), sign < 0 ? .white : ice, 0.64, 0, 0.35)
            }
        case .dunes:
            piece(SCNSphere(radius: 0.57), gold, 0.52, 0.46, -0.58)
            // Cross-sections with a steep lee face and a winding crest.
            for i in 0..<4 {
                let path = UIBezierPath()
                let slope: CGFloat = i.isMultiple(of: 2) ? 1 : -1
                path.move(to: CGPoint(x: -1.44, y: -0.22))
                path.addCurve(to: CGPoint(x: slope * 0.43, y: 0.43),
                              controlPoint1: CGPoint(x: -1.1, y: 0.36),
                              controlPoint2: CGPoint(x: -0.5, y: 0.06))
                path.addQuadCurve(to: CGPoint(x: 1.44, y: -0.22), controlPoint: CGPoint(x: 1.13, y: 0.12))
                path.close()
                let ridge = SCNShape(path: path, extrusionDepth: 0.52)
                ridge.chamferRadius = 0.055
                let dune = piece(ridge, i.isMultiple(of: 2) ? gold : coral, 0, -0.24 - Float(i)*0.17, Float(i)*0.42 - 0.63)
                dune.eulerAngles.y = Float(slope) * 0.15
            }
        case .stadium:
            for i in 0..<4 {
                let rim = piece(SCNTorus(ringRadius: 1 + CGFloat(i)*0.11, pipeRadius: 0.075),
                                i.isMultiple(of: 2) ? ice : .systemIndigo, 0, -0.83 + Float(i)*0.13, 0)
                rim.scale.z = 0.72
            }
            let field = piece(SCNCylinder(radius: 0.97, height: 0.05), .systemTeal, 0, -0.82, 0)
            field.scale.z = 0.72
            for side: Float in [-1, 1] {
                piece(SCNCylinder(radius: 0.023, height: 1.34), ice, side * 1.09, 0.22, -0.48)
                let lamps = piece(SCNBox(width: 0.49, height: 0.15, length: 0.08, chamferRadius: 0.03),
                                  .white, side * 1.09, 0.94, -0.48)
                lamps.geometry?.firstMaterial?.emission.intensity = 0.8
                lamps.eulerAngles.y = -side * 0.34
            }
            let ball = oval(UIColor(red: 0.54,green: 0.19,blue: 0.09,alpha: 1), at: SCNVector3(0,0.39,0), scale: SCNVector3(0.88,0.49,0.49))
            ball.eulerAngles.z = 0.36
            for i in -3...3 {
                let lace = SCNNode(geometry: SCNCapsule(capRadius: 0.025, height: 0.34))
                lace.geometry?.firstMaterial?.diffuse.contents = UIColor.white
                let x = Float(i) * 0.1
                lace.position = SCNVector3(x, 0, sqrt(1 - x*x))
                ball.addChildNode(lace)
            }
        case .ocean:
            for (index, size) in [Float(0.68), 0.33].enumerated() {
                if let whale = SapphireHeroBuilder.makeWhale() {
                    whale.removeAllActions()
                    whale.scale = SCNVector3(size, size, size)
                    whale.position = index == 0 ? SCNVector3(0.22, -0.24, 0) : SCNVector3(0.54, -0.85, 0.46)
                    let swim = SCNAction.moveBy(x: -0.11, y: 0.085, z: 0.06, duration: index == 0 ? 3.9 : 2.8)
                    swim.timingMode = .easeInEaseOut
                    whale.runAction(.repeatForever(.sequence([swim, swim.reversed()])))
                    group.addChildNode(whale)
                }
            }
            for i in 0..<9 {
                piece(SCNSphere(radius: 0.025 + CGFloat(i%3)*0.012), ice, sin(Float(i)*2.5)*1.19, Float(i)*0.21-0.73, -0.43)
            }
        }
        return group
    }
}

/// One local, non-playing artwork viewer. No provider navigation or media commands.
struct SapphirePreview: Identifiable {
    let id = UUID()
    let title: String
    let artwork: String
    var thumbnail: URL? = nil
    var whale = false
    var headphones = false
    var exhibit: SapphireExhibit? = nil

    var heroKind: SapphireHeroKind? = nil

    var modelName: String? {
        if let heroKind { return heroKind.rawValue }
        if let exhibit { return exhibit.rawValue }
        if headphones { return "Headphones" }
        return whale ? "Whale" : nil
    }
}

struct SapphirePreviewButton: View {
    let preview: SapphirePreview
    @Binding var selection: SapphirePreview?

    var body: some View {
        Button { selection = preview } label: {
            Label("3D", systemImage: "cube.transparent.fill")
                .font(.caption.bold())
                .foregroundStyle(.white)
                .padding(.horizontal, 10).padding(.vertical, 7)
                .background(LinearGradient(colors: [ObsidianGlass.cyan, ObsidianGlass.purple],
                                           startPoint: .topLeading, endPoint: .bottomTrailing), in: Capsule())
                .overlay { Capsule().strokeBorder(.white.opacity(0.9), lineWidth: 1) }
                .shadow(color: .indigo.opacity(0.3), radius: 4, y: 2)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("3D preview of " + preview.title))
    }
}

/// Keep manual rotation available independently of automatic motion.
struct SapphirePreviewActivity {
    let quality: SapphireHeroQuality
    let active: Bool
    let visible: Bool
    let voiceOver: Bool
    let paused: Bool

    var presented: Bool { active && visible }
    var offersMotion: Bool { quality.animates && !voiceOver }
    var spins: Bool { presented && offersMotion && !paused }

    func needsCover(showingArtwork: Bool, kind: SapphireHeroKind?, lowPower: Bool,
                    thermal: ProcessInfo.ThermalState) -> Bool {
        guard presented, thermal != .critical else { return false }
        if showingArtwork { return true }
        return kind == .cinema && quality != .still && !lowPower && thermal != .serious
    }
}

struct SapphirePreviewPose: Equatable {
    var yaw = 0.0
    var pitch = -0.35

    /// Report the manual orientation in a single turn, even after repeated rotations.
    var rotationDegrees: Int {
        guard yaw.isFinite else { return 0 }
        let degrees = yaw.truncatingRemainder(dividingBy: 2 * .pi) * 180 / .pi
        return (Int(degrees.rounded()) + 360) % 360
    }

    var tiltDegrees: Int { Int((-pitch * 180 / .pi).rounded()) }
    var canTiltUp: Bool { pitch > -0.9 }
    var canTiltDown: Bool { pitch < 0.9 }

    mutating func tilt(by delta: Double) {
        pitch = min(0.9, max(-0.9, pitch + delta))
    }
}

/// Choose once per touch so a scroll that curves sideways cannot start rotating the model.
enum SapphirePreviewDrag {
    case scroll
    case rotate(SapphirePreviewPose)

    init(translation: CGSize, origin: SapphirePreviewPose) {
        self = abs(translation.width) > abs(translation.height) * 1.25 ? .rotate(origin) : .scroll
    }

    func pose(for translation: CGSize) -> SapphirePreviewPose? {
        guard case .rotate(var origin) = self else { return nil }
        origin.yaw += Double(translation.width) / 95
        return origin
    }
}

struct SapphirePreviewSheet: View {
    let preview: SapphirePreview
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var modelPose = SapphirePreviewPose()
    @State private var artworkPose = SapphirePreviewPose(pitch: 0)
    @State private var drag: SapphirePreviewDrag?
    @GestureState private var dragging = false

    private var useModel: Bool {
        preview.modelName != nil && (preview.thumbnail == nil || showingModel)
    }

    private var displayedArtwork: UIImage? {
        if let cover { return cover }
        if preview.heroKind == .cinema { return SapphireHeroBuilder.sunset }
        return UIImage(named: preview.artwork)
    }

    private var pose: SapphirePreviewPose {
        get { useModel ? modelPose : artworkPose }
        nonmutating set {
            if useModel { modelPose = newValue } else { artworkPose = newValue }
        }
    }

    private func adjust(yaw: Double = 0, tilt: Double = 0) {
        paused = true
        var updated = pose
        updated.yaw += yaw
        updated.tilt(by: tilt)
        pose = updated
    }
    @State private var paused = false
    @State private var resetRevision = 0
    @State private var cover: UIImage?
    @State private var showingModel = true

    @State private var visible = false
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var thermal = ProcessInfo.processInfo.thermalState
    @State private var cinemaCover: UIImage?

    private var activity: SapphirePreviewActivity {
        let quality = SapphireHeroQuality.current(reducedEffects: reducedEffects, reduceMotion: reduceMotion,
                                                 lowPower: lowPower, thermal: thermal)
        return SapphirePreviewActivity(quality: quality, active: phase == .active, visible: visible,
                                       voiceOver: voiceOver, paused: paused)
    }

    private func modePicker(_ name: String) -> some View {
        Picker("Preview mode", selection: $showingModel) {
            Text("Artwork").tag(false)
            Text(name).tag(true)
        }
    }

    private func resetView() {
        drag = nil
        pose = useModel ? SapphirePreviewPose() : SapphirePreviewPose(pitch: 0)
        paused = true
        resetRevision += 1
    }

    @ViewBuilder private var rotationButtons: some View {
        Button("Rotate left", systemImage: "rotate.left") { adjust(yaw: -.pi / 6) }
        if activity.offersMotion {
            Button(paused ? "Animate" : "Pause motion", systemImage: paused ? "play.fill" : "pause.fill") {
                paused.toggle()
            }
        }
        Button("Rotate right", systemImage: "rotate.right") { adjust(yaw: .pi / 6) }
    }

    @ViewBuilder private var tiltButtons: some View {
        Button("Tilt up", systemImage: "chevron.up") { adjust(tilt: -.pi / 12) }
            .disabled(!pose.canTiltUp)
        Button("Reset view") { resetView() }
        Button("Tilt down", systemImage: "chevron.down") { adjust(tilt: .pi / 12) }
            .disabled(!pose.canTiltDown)
    }

    private var previewControls: some View {
        ViewThatFits(in: .horizontal) {
            if !textSize.isAccessibilitySize {
                VStack(spacing: 16) {
                    HStack(spacing: 20) { rotationButtons }
                    HStack(spacing: 16) { tiltButtons }
                }
                .labelStyle(.iconOnly)
                .fixedSize(horizontal: true, vertical: false)
            }
            VStack(spacing: 12) {
                rotationButtons
                tiltButtons
            }
            .labelStyle(.titleOnly)
            .fixedSize(horizontal: false, vertical: true)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text(preview.title).font(.title2.bold()).multilineTextAlignment(.center)
                    if let name = preview.modelName, preview.thumbnail != nil {
                        if textSize.isAccessibilitySize {
                            modePicker(name).pickerStyle(.menu)
                        } else {
                            ViewThatFits(in: .horizontal) {
                                modePicker(name).pickerStyle(.segmented).fixedSize(horizontal: true, vertical: false)
                                modePicker(name).pickerStyle(.menu)
                            }
                        }
                    }
                    Color.clear
                        .aspectRatio(1.18, contentMode: .fit)
                        .overlay {
                            SapphireStage(whale: useModel && preview.whale, headphones: useModel && preview.headphones,
                                          sceneModel: useModel ? preview.exhibit : nil,
                                          heroKind: useModel ? preview.heroKind : nil, artwork: displayedArtwork,
                                          cinemaCover: cinemaCover, yaw: pose.yaw, pitch: pose.pitch, activity: activity)
                                .id(useModel)
                                .id(resetRevision)
                        }
                        .background(RadialGradient(colors: [Color.indigo, Color(red: 0.04, green: 0.06, blue: 0.22)],
                                                   center: .center, startRadius: 4, endRadius: 280))
                        .clipShape(RoundedRectangle(cornerRadius: 28))
                        .onScrollVisibilityChange(threshold: 0.05) { visible = $0 }
                        .onChange(of: activity.presented) { _, presented in
                            if !presented { drag = nil }
                        }
                        .onChange(of: useModel) { _, _ in drag = nil }
                        .contentShape(Rectangle())
                        .onChange(of: dragging) { _, inProgress in
                            if !inProgress { drag = nil }
                        }
                        .simultaneousGesture(DragGesture(minimumDistance: 10, coordinateSpace: .global)
                            .updating($dragging) { _, state, _ in state = true }
                            .onChanged { value in
                                guard activity.presented else { return }
                                let intent = drag ?? SapphirePreviewDrag(translation: value.translation, origin: pose)
                                drag = intent
                                guard let result = intent.pose(for: value.translation) else { return }
                                paused = true
                                pose = result
                            }
                            .onEnded { _ in drag = nil })
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text(useModel ? "3D " + (preview.modelName ?? "") : "Three dimensional artwork display"))
                        .accessibilityValue(Text("Rotation \(pose.rotationDegrees) degrees, tilt \(pose.tiltDegrees) degrees"))
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: adjust(yaw: .pi / 6)
                            case .decrement: adjust(yaw: -.pi / 6)
                            @unknown default: break
                            }
                        }
                        .accessibilityActions {
                            if pose.canTiltUp { Button("Tilt up") { adjust(tilt: -.pi / 12) } }
                            if pose.canTiltDown { Button("Tilt down") { adjust(tilt: .pi / 12) } }
                            Button("Reset view") { resetView() }
                        }
                    if !voiceOver {
                        Text("Swipe sideways to rotate").font(.subheadline)
                    }
                    previewControls
                    if !useModel && cover == nil {
                        Text("Showing QuietFeed artwork").font(.caption)
                    }
                }
                .padding()
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background { ObsidianGlassBackground() }
            .navigationTitle("3D Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .overlay {
                // Reuse the thumbnail URL already used by the history card. Only rasterize the image.
                if activity.needsCover(showingArtwork: !useModel, kind: preview.heroKind,
                                       lowPower: lowPower, thermal: thermal),
                   let url = preview.thumbnail, url.scheme?.lowercased() == "https", cover == nil {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            Color.clear.task { @MainActor in
                                guard !Task.isCancelled else { return }
                                if preview.heroKind == .cinema {
                                    cinemaCover = SapphireCinemaCover.render(image)
                                }
                                let art = image.resizable().scaledToFit().frame(width: 960, height: 600)
                                    .background(Color.indigo)
                                cover = ImageRenderer(content: art).uiImage
                            }
                        }
                    }
                    .frame(width: 1, height: 1).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onReceive(NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)) { _ in
            thermal = ProcessInfo.processInfo.thermalState
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            if !activity.presented {
                cover = nil
                cinemaCover = nil
            }
        }
        .onDisappear {
            visible = false
            drag = nil
        }
    }
}

private struct SapphireStage: UIViewRepresentable {
    let whale: Bool
    let headphones: Bool
    let sceneModel: SapphireExhibit?
    let heroKind: SapphireHeroKind?
    let artwork: UIImage?
    let cinemaCover: UIImage?
    let yaw: Double
    let pitch: Double
    let activity: SapphirePreviewActivity

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.isUserInteractionEnabled = false
        view.preferredFramesPerSecond = 30
        view.rendersContinuously = false
        view.antialiasingMode = .multisampling2X
        let scene = SCNScene()
        view.scene = scene
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 38
        camera.position = SCNVector3(0, 0.15, 6.15)
        scene.rootNode.addChildNode(camera)
        view.pointOfView = camera
        let mount = SCNNode()
        mount.name = "mount"
        scene.rootNode.addChildNode(mount)
        let exhibit = SCNNode()
        exhibit.name = "exhibit"
        mount.addChildNode(exhibit)
        // The hero's whale and headphones use the hero's lights; the close slab lamps blew them out (QF-UI-028).
        var heroModel = false
        if let sceneModel {
            sceneModel.illuminate(scene)
            exhibit.addChildNode(sceneModel.model())
        } else if heroKind == .cinema || heroKind == .conversation {
            SapphireHeroArt.lightSky(scene)
            heroModel = true
            let model = heroKind == .cinema ? SapphireHeroBuilder.cinema() : SapphireHeroBuilder.conversation()
            model.scale = SCNVector3(0.49, 0.49, 0.49)
            exhibit.addChildNode(model)
        } else if headphones {
            SapphireHeroArt.lightSky(scene)
            heroModel = true
            exhibit.addChildNode(SapphireHeroBuilder.makeHeadphones())
        } else if whale, let crystal = SapphireHeroBuilder.makeWhale() {
            SapphireHeroArt.lightSky(scene)
            heroModel = true
            crystal.removeAllActions()
            crystal.scale = SCNVector3(0.93, 0.93, 0.93)
            crystal.position = SCNVector3(0.18, -0.69, 0)
            exhibit.addChildNode(crystal)
        } else {
            let slab = SCNBox(width: 3.36, height: 2.1, length: 0.18, chamferRadius: 0.08)
            let surface = SCNMaterial()
            surface.name = "cover"
            surface.lightingModel = .constant
            surface.diffuse.contents = artwork
            let edge = SCNMaterial()
            edge.lightingModel = .physicallyBased
            edge.diffuse.contents = UIColor.systemIndigo
            edge.roughness.contents = 0.15
            edge.metalness.contents = 0.22
            edge.shaderModifiers = [.surface: SapphireHeroBuilder.crystalSurface]
            edge.setValue(NSNumber(value: 0.9), forKey: "glint")
            // A separate beveled substrate catches light beyond the artwork
            // without layering a transparent face over the cover.
            let backing = SCNBox(width: 3.45, height: 2.19, length: 0.10, chamferRadius: 0.045)
            backing.materials = [edge]
            let rim = SCNNode(geometry: backing)
            rim.position.z = -0.145
            exhibit.addChildNode(rim)
            slab.materials = [surface, edge, edge, edge, edge, edge]
            let node = SCNNode(geometry: slab)
            node.name = "media"
            exhibit.addChildNode(node)
        }
        for index in 0..<3 {
            let ring = SCNTorus(ringRadius: 1.76 + CGFloat(index) * 0.18, pipeRadius: index == 0 ? 0.018 : 0.009)
            ring.firstMaterial?.lightingModel = .constant
            ring.firstMaterial?.diffuse.contents = [UIColor.cyan, .systemPurple, .white][index]
            let node = SCNNode(geometry: ring)
            node.position.y = -1.30 + Float(index) * 0.05
            node.eulerAngles.x = 0.13
            scene.rootNode.addChildNode(node)
        }
        if heroModel { SapphireHeroBuilder.addLights(to: scene.rootNode) }
        for (color, x, y, z) in [(UIColor.white, -3, 3, 3), (UIColor.systemPink, 3, 2, -2), (UIColor.cyan, 1, -2, 3)] where !heroModel {
            let lamp = SCNNode()
            lamp.light = SCNLight()
            lamp.light?.type = .omni
            lamp.light?.color = color
            lamp.light?.intensity = y == 3 ? 920 : 380
            lamp.position = SCNVector3(Float(x), Float(y), Float(z))
            scene.rootNode.addChildNode(lamp)
        }
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        guard let mount = view.scene?.rootNode.childNode(withName: "mount", recursively: false),
              let exhibit = mount.childNode(withName: "exhibit", recursively: false) else { return }
        let spin = activity.spins
        view.scene?.isPaused = !spin
        view.isPlaying = spin
        // Release old material images when a memory warning clears a hidden preview.
        if heroKind == .cinema,
           let face = exhibit.childNode(withName: "cinemaScreen", recursively: true)?.geometry?.firstMaterial {
            let art = cinemaCover ?? SapphireHeroBuilder.sunset
            if (face.diffuse.contents as? UIImage) !== art { face.diffuse.contents = art }
        }
        if let material = exhibit.childNode(withName: "media", recursively: false)?.geometry?.firstMaterial,
           (material.diffuse.contents as? UIImage) !== artwork {
            material.diffuse.contents = artwork
        }
        guard activity.presented else { return }
        mount.eulerAngles = SCNVector3(Float(pitch), Float(yaw), 0)
        if spin && exhibit.action(forKey: "float") == nil {
            let turn = SCNAction.rotateBy(x: 0, y: whale ? 0.58 : 0.38, z: 0, duration: 2.4)
            turn.timingMode = .easeInEaseOut
            let arc = SCNAction.sequence([turn, turn.reversed(), turn.reversed(), turn])
            let lift = SCNAction.moveBy(x: 0, y: 0.13, z: 0, duration: 1.6)
            lift.timingMode = .easeInEaseOut
            let bob = SCNAction.sequence([lift, lift.reversed()])
            exhibit.runAction(.repeatForever(.group([arc, .repeat(bob, count: 3)])), forKey: "float")

        }
        // Pausing preserves the exhibit's presentation transform. Dragging
        // rotates the independent mount. Only Reset rebuilds the stage.
        view.setNeedsDisplay()
    }

    static func dismantleUIView(_ view: SCNView, coordinator: ()) {
        view.isPlaying = false
        view.scene = nil
    }
}
#endif
