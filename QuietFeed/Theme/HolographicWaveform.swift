import SwiftUI

/// Cross-sections of a twisted strip. Perspective changes its apparent width as the
/// edges trade places. The envelope pins both ends to the horizontal centerline.
enum SapphireRibbon {
    static func sample(x: Double, across: Double, phase: Double, energy: Double) -> CGPoint {
        let envelope = sin(.pi * x)
        let angle = x * 4.6 * .pi - phase
        let twist = x * 3.2 * .pi + phase * 0.65
        let center = 0.58 * sin(angle) + 0.12 * sin(angle * 1.6 + phase)
        let depth = 0.52 * cos(angle) + 0.45 * across * sin(twist)
        let perspective = 1 / (1 - 0.2 * depth)
        let width = (0.17 + 0.12 * energy) * across * cos(twist)
        let y = (energy * center + width) * envelope * perspective
        return CGPoint(x: x, y: 0.5 + 0.39 * y)
    }

    static func amplitude(from start: Double, playing: Bool, elapsed: Double) -> Double {
        let t = min(1, max(0, elapsed / (playing ? 0.8 : 1.2)))
        return start + ((playing ? 1 : 0.18) - start) * t * t * (3 - 2 * t)
    }
}

/// Flowing translucent ribbons of light for music surfaces.
///
/// This is a procedural, playback-responsive motif. It is not audio analysis: provider audio plays
/// inside WebKit, which exposes no samples, so the shape reflects only whether playback is running.
/// It is decorative and hidden from VoiceOver; play state is conveyed by the adjacent controls.
struct HolographicWaveform: View {
    var playing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var changedAt = Date.distantPast
    @State private var settled = true

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @AppStorage(HomeAppearance.reducedEffectsKey) private var reducedEffects = false
    @State private var startEnergy = 0.18
    @State private var phaseOrigin = 0.0

    private func phase(at date: Date, running: Bool) -> Double {
        let elapsed = max(0, date.timeIntervalSince(changedAt))
        if changedAt == .distantPast { return running ? date.timeIntervalSinceReferenceDate : 0 }
        // Decelerate to zero velocity during the same 1.2 seconds as the amplitude.
        let t = min(1.2, elapsed)
        return phaseOrigin + (running ? elapsed : t * (1 - t / 2.4))
    }

    var body: some View {
        let plain = reducedEffects || reduceTransparency
        let frozen = reduceMotion || plain || scenePhase != .active
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: frozen || (settled && !playing))) { timeline in
            Canvas { context, size in
                let energy = SapphireRibbon.amplitude(from: startEnergy, playing: playing,
                                                     elapsed: timeline.date.timeIntervalSince(changedAt))
                draw(in: &context, size: size, time: frozen ? 0 : phase(at: timeline.date, running: playing),
                     energy: frozen ? 0.6 : energy, plain: plain)
            }
        }
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .white, location: 0.18),
                                     .init(color: .white, location: 0.82), .init(color: .clear, location: 1)],
                             startPoint: .leading, endPoint: .trailing))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: playing, initial: false) { old, _ in
            let now = Date.now
            phaseOrigin = phase(at: now, running: old)
            startEnergy = SapphireRibbon.amplitude(from: startEnergy, playing: old, elapsed: now.timeIntervalSince(changedAt))
            changedAt = now
            settled = false
        }
        .task(id: changedAt) {
            guard !playing, !settled else { return }
            // Let the curve ease to rest, then stop redrawing while paused.
            try? await Task.sleep(for: .seconds(1.4))
            if !Task.isCancelled { settled = true }
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, time: Double, energy: Double, plain: Bool) {
        guard size.width > 0, size.height > 0 else { return }
        let steps = min(96, max(32, Int(size.width / 2)))
        let bands = plain ? 0 : 8
        let spectrum = Gradient(colors: [.pink, .purple, .cyan, .blue, .purple, .pink, .cyan])
        let ink = GraphicsContext.Shading.linearGradient(spectrum, startPoint: .zero,
                                                        endPoint: CGPoint(x: size.width, y: 0))
        var previous = [CGPoint]()
        for row in 0...bands {
            let across = plain ? 0.0 : Double(row) * 2 / Double(bands) - 1
            var points = [CGPoint]()
            points.reserveCapacity(steps + 1)
            for step in 0...steps {
                let p = SapphireRibbon.sample(x: Double(step) / Double(steps), across: across,
                                              phase: time, energy: energy)
                points.append(CGPoint(x: p.x * size.width, y: p.y * size.height))
            }
            var line = Path()
            line.addLines(points)
            if plain {
                context.stroke(line, with: .color(.blue), lineWidth: 1.6)
                return
            }
            if row > 0 {
                var strip = line
                for point in previous.reversed() { strip.addLine(to: point) }
                strip.closeSubpath()
                var face = context
                face.opacity = 0.22 + abs(across) * 0.18
                face.fill(strip, with: ink, style: FillStyle(eoFill: true))
            }
            let edge = row == 0 || row == bands
            var fiber = context
            fiber.opacity = edge ? 0.85 : 0.36
            fiber.stroke(line, with: ink, lineWidth: edge ? 1.2 : 0.6)
            if edge || row == bands / 2 {
                let glint = 0.5 + 0.36 * sin(time * 0.9 + across * 2)
                let highlight = CGPoint(x: glint * size.width, y: size.height / 2)
                context.stroke(line, with: .radialGradient(Gradient(colors: [.white, .clear]),
                    center: highlight, startRadius: 1, endRadius: max(2, size.width * 0.24)), lineWidth: 1.4)
            }
            previous = points
        }
    }
}

#Preview("Holographic waveform") {
    @Previewable @State var playing = true
    VStack(spacing: 24) {
        HolographicWaveform(playing: playing).frame(width: 160, height: 44)
        Toggle("Playing", isOn: $playing).padding(.horizontal, 40)
    }
    .padding()
    .background(ObsidianGlassBackground())
}
