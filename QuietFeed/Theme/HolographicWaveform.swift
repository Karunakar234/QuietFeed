import SwiftUI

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

    /// Cyan, sapphire, lavender, pink and white strands with their own amplitude, frequency and speed.
    private static let strands: [(color: Color, amplitude: Double, frequency: Double, speed: Double, width: Double, opacity: Double)] = [
        (Color(red: 0.44, green: 0.91, blue: 1.0), 1.0, 1.6, 1.1, 2.2, 0.85),
        (Color(red: 0.40, green: 0.55, blue: 1.0), 0.8, 2.1, -0.8, 1.8, 0.8),
        (Color(red: 0.67, green: 0.50, blue: 1.0), 0.65, 2.7, 1.5, 1.6, 0.75),
        (Color(red: 1.0, green: 0.67, blue: 0.90), 0.55, 1.2, -1.3, 1.4, 0.7),
        (Color.white, 0.4, 3.2, 0.9, 1.0, 0.9)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || (settled && !playing))) { timeline in
            Canvas { context, size in
                draw(in: &context, size: size, time: reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate,
                     energy: energy(at: timeline.date))
            }
        }
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .white, location: 0.18),
                                     .init(color: .white, location: 0.82), .init(color: .clear, location: 1)],
                             startPoint: .leading, endPoint: .trailing))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: playing, initial: false) { _, _ in
            changedAt = .now
            settled = false
        }
        .task(id: changedAt) {
            // Let the curve ease to rest, then stop redrawing while paused.
            try? await Task.sleep(for: .seconds(1.4))
            if !Task.isCancelled { settled = true }
        }
    }

    /// 0…1 motion energy: rises over 0.8 s on play and settles to a gentle resting curve over 1.2 s on pause.
    private func energy(at date: Date) -> Double {
        if reduceMotion { return 0.35 }
        let elapsed = max(0, date.timeIntervalSince(changedAt))
        let rest = 0.18
        if playing { return rest + (1 - rest) * smooth(min(1, elapsed / 0.8)) }
        return rest + (1 - rest) * (1 - smooth(min(1, elapsed / 1.2)))
    }

    private func smooth(_ x: Double) -> Double { x * x * (3 - 2 * x) }

    private func draw(in context: inout GraphicsContext, size: CGSize, time: Double, energy: Double) {
        let mid = size.height / 2
        let height = size.height * 0.42
        let steps = max(24, Int(size.width / 3))
        for (index, strand) in Self.strands.enumerated() {
            var path = Path()
            for step in 0...steps {
                let x = Double(step) / Double(steps)
                // Envelope keeps the ribbons fullest in the middle.
                let envelope = sin(.pi * x)
                let phase = time * strand.speed + Double(index) * 0.9
                let wave = sin(x * .pi * 2 * strand.frequency + phase) * 0.7
                    + sin(x * .pi * 2 * strand.frequency * 1.9 - phase * 0.6) * 0.3
                let y = mid + height * strand.amplitude * envelope * energy * wave
                let point = CGPoint(x: x * size.width, y: y)
                if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
            }
            // A soft glow under a thin bright core.
            context.stroke(path, with: .color(strand.color.opacity(strand.opacity * 0.3)),
                           style: StrokeStyle(lineWidth: strand.width * 3, lineCap: .round, lineJoin: .round))
            context.stroke(path, with: .color(strand.color.opacity(strand.opacity)),
                           style: StrokeStyle(lineWidth: strand.width, lineCap: .round, lineJoin: .round))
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
