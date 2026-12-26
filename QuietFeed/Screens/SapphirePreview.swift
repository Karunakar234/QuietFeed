#if os(iOS)
import SceneKit
import SwiftUI
import UIKit

/// One local, non-playing artwork viewer. No provider navigation or media commands.
struct SapphirePreview: Identifiable {
    let id = UUID()
    let title: String
    let artwork: String
    var thumbnail: URL? = nil
    var whale = false
    var headphones = false
}

struct SapphirePreviewButton: View {
    let preview: SapphirePreview
    @Binding var selection: SapphirePreview?

    var body: some View {
        Button { selection = preview } label: {
            Label(preview.whale ? "3D Preview" : "3D", systemImage: "cube.transparent.fill")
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

struct SapphirePreviewSheet: View {
    let preview: SapphirePreview
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @State private var angle = 0.0
    @State private var pitch = -0.35
    @State private var start: CGPoint?
    @State private var paused = false
    @State private var cover: UIImage?
    @State private var showingModel = true

    private var allowSpin: Bool { !reduceMotion && !voiceOver && !reducedEffects }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text(preview.title).font(.title2.bold()).multilineTextAlignment(.center)
                    if (preview.whale || preview.headphones) && preview.thumbnail != nil {
                        Picker("Preview mode", selection: $showingModel) {
                            Text("Artwork").tag(false)
                            Text(preview.headphones ? "Headphones" : "Whale").tag(true)
                        }.pickerStyle(.segmented)
                    }
                    let whale = (preview.whale || preview.headphones) && (preview.thumbnail == nil || showingModel)
                    Color.clear
                        .aspectRatio(1.18, contentMode: .fit)
                        .overlay {
                            SapphireStage(whale: whale, headphones: preview.headphones, artwork: cover ?? UIImage(named: preview.artwork),
                                          yaw: angle, pitch: pitch, spin: allowSpin && !paused && phase == .active)
                                .id(whale)
                        }
                        .background(RadialGradient(colors: [Color.indigo, Color(red: 0.04, green: 0.06, blue: 0.22)],
                                                   center: .center, startRadius: 4, endRadius: 280))
                        .clipShape(RoundedRectangle(cornerRadius: 28))
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 3)
                            .onChanged { value in
                                paused = true
                                let base = start ?? CGPoint(x: CGFloat(angle), y: CGFloat(pitch))
                                start = base
                                angle = Double(base.x + value.translation.width / 95)
                                pitch = max(-0.9, min(0.9, Double(base.y + value.translation.height / 120)))
                            }
                            .onEnded { _ in start = nil })
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(whale ? (preview.headphones ? "Three dimensional crystal headphones" : "Three dimensional sapphire whale") : "Three dimensional artwork display")
                    Text("Drag to rotate").font(.subheadline)
                    HStack(spacing: 20) {
                        Button("Rotate left", systemImage: "rotate.left") { paused = true; angle -= .pi / 6 }
                        if allowSpin {
                            Button(paused ? "Animate" : "Pause motion", systemImage: paused ? "play.fill" : "pause.fill") {
                                paused.toggle()
                            }
                        }
                        Button("Rotate right", systemImage: "rotate.right") { paused = true; angle += .pi / 6 }
                    }
                    .labelStyle(.iconOnly).buttonStyle(.bordered).controlSize(.large)
                    Button("Reset view") { angle = 0; pitch = -0.35; paused = true }
                    if !whale && cover == nil {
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
                if let url = preview.thumbnail, url.scheme?.lowercased() == "https", cover == nil {
                    AsyncImage(url: url) { phase in
                        if let image = phase.image {
                            Color.clear.task { @MainActor in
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
    }
}

private struct SapphireStage: UIViewRepresentable {
    let whale: Bool
    let headphones: Bool
    let artwork: UIImage?
    let yaw: Double
    let pitch: Double
    let spin: Bool

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView(frame: .zero)
        view.backgroundColor = .clear
        view.isOpaque = false
        view.isUserInteractionEnabled = false
        view.preferredFramesPerSecond = 30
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
        if whale && headphones {
            exhibit.addChildNode(SapphireHeroBuilder.makeHeadphones())
        } else if !whale || !addWhale(to: exhibit) {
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
        for (color, x, y, z) in [(UIColor.cyan, -3, 3, 3), (UIColor.systemPink, 3, 2, -2), (UIColor.white, 1, -2, 3)] {
            let lamp = SCNNode()
            lamp.light = SCNLight()
            lamp.light?.type = .omni
            lamp.light?.color = color
            lamp.light?.intensity = 720
            lamp.position = SCNVector3(Float(x), Float(y), Float(z))
            scene.rootNode.addChildNode(lamp)
        }
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        guard let mount = view.scene?.rootNode.childNode(withName: "mount", recursively: false),
              let exhibit = mount.childNode(withName: "exhibit", recursively: false) else { return }
        mount.eulerAngles = SCNVector3(Float(pitch), Float(yaw), 0)
        if let material = exhibit.childNode(withName: "media", recursively: false)?.geometry?.firstMaterial,
           (material.diffuse.contents as? UIImage) !== artwork {
            material.diffuse.contents = artwork
        }
        if spin && exhibit.action(forKey: "float") == nil {
            let turn = SCNAction.rotateBy(x: 0, y: whale ? 0.58 : 0.38, z: 0, duration: 2.4)
            turn.timingMode = .easeInEaseOut
            let arc = SCNAction.sequence([turn, turn.reversed(), turn.reversed(), turn])
            let lift = SCNAction.moveBy(x: 0, y: 0.13, z: 0, duration: 1.6)
            lift.timingMode = .easeInEaseOut
            let bob = SCNAction.sequence([lift, lift.reversed()])
            exhibit.runAction(.repeatForever(.group([arc, .repeat(bob, count: 3)])), forKey: "float")
        } else if !spin {
            exhibit.removeAction(forKey: "float")
            exhibit.position = SCNVector3Zero
            exhibit.eulerAngles = SCNVector3Zero
        }
        view.isPlaying = spin
        view.setNeedsDisplay()
    }

    static func dismantleUIView(_ view: SCNView, coordinator: ()) {
        view.isPlaying = false
        view.scene = nil
    }

    private struct Part: Decodable {
        let name: String
        let vertices: [Float]
        let normals: [Float]
        let indices: [Int32]
    }

    private func addWhale(to parent: SCNNode) -> Bool {
        guard let data = NSDataAsset(name: "SapphireWhale")?.data,
              let parts = try? JSONDecoder().decode([Part].self, from: data), !parts.isEmpty else { return false }
        func vectors(_ a: [Float]) -> [SCNVector3] {
            stride(from: 0, to: a.count, by: 3).map { SCNVector3(a[$0], a[$0+1], a[$0+2]) }
        }
        for part in parts {
            let sources = [SCNGeometrySource(vertices: vectors(part.vertices)),
                           SCNGeometrySource(normals: vectors(part.normals))]
            let triangles = SCNGeometryElement(indices: part.indices, primitiveType: .triangles)
            let mesh = SCNGeometry(sources: sources, elements: [triangles])
            let finish = SCNMaterial()
            finish.lightingModel = .blinn
            finish.isDoubleSided = true
            finish.diffuse.contents = part.name == "eye" ? UIColor.black : UIColor.systemBlue
            finish.specular.contents = UIColor.white
            finish.emission.contents = part.name == "eye" ? UIColor.black : UIColor(red: 0.03, green: 0.13, blue: 0.38, alpha: 1)
            mesh.materials = [finish]
            let body = SCNNode(geometry: mesh)
            parent.addChildNode(body)
            if part.name != "eye", let lattice = mesh.copy() as? SCNGeometry {
                let lines = SCNMaterial()
                lines.fillMode = .lines
                lines.isDoubleSided = true
                lines.lightingModel = .constant
                lines.diffuse.contents = UIColor.cyan
                lines.transparency = 0.28
                lines.writesToDepthBuffer = false
                lattice.materials = [lines]
                let wire = SCNNode(geometry: lattice)
                wire.position.z = 0.004
                wire.renderingOrder = 1
                parent.addChildNode(wire)
            }
        }
        return true
    }
}
#endif
