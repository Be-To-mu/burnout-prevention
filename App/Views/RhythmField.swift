import SwiftUI

/// A week of readings wrapped around a glass lens. Each hue stays at its day's bearing
/// while the folds and reflected light move through the surface.
struct RhythmField: View {
    let days: [WeeklyRhythm.Day]
    let selectedIndex: Int
    let animates: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private static let palette: [(level: Double, color: Color)] = [
        (-1.5, Color(hex: 0x58CAFF)),
        (-0.45, Color(hex: 0x778FFF)),
        (0, Color(hex: 0xBE9DF5)),
        (0.55, Color(hex: 0xFF8B94)),
        (1.5, Color(hex: 0xFFBC69)),
    ]

    static var legend: LinearGradient {
        LinearGradient(stops: palette.map { .init(color: $0.color, location: ($0.level + 1.5) / 3) },
                       startPoint: .leading, endPoint: .trailing)
    }

    static func color(for level: Double?) -> Color {
        guard let level, level.isFinite else { return Color(hex: 0x525262) }
        var lower = palette[0]
        for upper in palette.dropFirst() {
            if level <= upper.level {
                let fraction = max(0, (level - lower.level) / (upper.level - lower.level))
                return lower.color.mix(with: upper.color, by: fraction)
            }
            lower = upper
        }
        return lower.color
    }

    var body: some View {
        let running = animates && !reduceMotion && scenePhase == .active && days.contains { $0.count > 0 }
        let tint = Self.color(for: days[selectedIndex].level)
        let layers = (0...36).map { layer in
            let depth = Double(layer) / 36
            return GraphicsContext.Shading.conicGradient(dayGradient(at: depth), center: .zero, angle: .degrees(-90))
        }
        TimelineView(.animation(minimumInterval: 1 / 24, paused: !running)) { frame in
            Canvas { context, size in
                let scale = min(size.width, size.height) / 300
                guard scale > 0 else { return }
                context.translateBy(x: size.width / 2, y: size.height / 2)
                context.scaleBy(x: scale, y: scale)
                let seconds = frame.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 24)
                let phase = running ? seconds / 24 * 2 * .pi : 0
                field(in: context, layers: layers, phase: phase)
                lens(in: context, tint: tint)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func dayGradient(at depth: Double) -> Gradient {
        // Start at today's bearing and close the loop with the same color.
        let stops = (0...7).map { step in
            let index = (step + 6) % 7
            let day = days[index]
            let level = day.lowerQuartile.flatMap { low in
                day.upperQuartile.map { high in low + (high - low) * depth }
            }
            return Gradient.Stop(color: Self.color(for: level), location: Double(step) / 7)
        }
        return Gradient(stops: stops)
    }

    private func field(in context: GraphicsContext, layers: [GraphicsContext.Shading], phase: Double) {
        let edge = contour(depth: 1, phase: phase)
        let last = layers.count - 1
        context.drawLayer { glow in
            glow.addFilter(.blur(radius: 6))
            glow.opacity = 0.38
            glow.stroke(edge, with: layers[last], lineWidth: 9)
        }
        var silk = context
        silk.opacity = 0.48
        silk.fill(edge, with: layers[last / 2])

        // A radial pool of shadow gives the ribbon thickness toward the lens.
        context.fill(edge, with: .radialGradient(Gradient(stops: [
            .init(color: Color(hex: 0x131023).opacity(0.9), location: 0),
            .init(color: Color(hex: 0x181427).opacity(0.65), location: 0.4),
            .init(color: .clear, location: 1),
        ]), center: .zero, startRadius: 48, endRadius: 108))

        // Closely spaced contour lines gather into bright folds as they overlap.
        for layer in layers.indices {
            let depth = Double(layer) / Double(last)
            let line = contour(depth: depth, phase: phase)
            var thread = context
            thread.opacity = 0.76 + 0.20 * depth
            thread.stroke(line, with: layers[layer], lineWidth: 0.75 + 0.25 * depth)
        }
        context.stroke(edge, with: layers[last], lineWidth: 1.25)

        // Light crosses only parts of the rim, like a grazing reflection on glass.
        let gleam = Gradient(colors: [
            .white.opacity(0.8), .clear, .white.opacity(0.16), .clear,
            .white.opacity(0.65), .clear, .white.opacity(0.8),
        ])
        context.stroke(edge, with: .conicGradient(gleam, center: .zero, angle: .degrees(-120)), lineWidth: 0.8)

        // A slow outward ripple starts and ends transparent, making its loop seamless.
        let travel = (phase / .pi).truncatingRemainder(dividingBy: 1)
        let wave = contour(depth: travel, phase: phase)
        context.stroke(wave, with: .color(.white.opacity(0.48 * sin(travel * .pi))), lineWidth: 1.35)
    }

    private func contour(depth: Double, phase: Double) -> Path {
        var path = Path()
        let radius = 54 + 43 * depth
        for step in 0..<112 {
            let angle = 2 * Double.pi * Double(step) / 112
            let firstFold = 6.8 * sin(3 * angle - phase + depth * 3.9)
            let secondFold = 5.5 * cos(2 * angle + phase + depth * 4.8)
            let fineFold = 2.1 * sin(5 * angle + phase - depth * 3)
            let r = radius + (0.45 + depth * 0.55) * (firstFold + secondFold + fineFold)
            let point = CGPoint(x: r * cos(angle), y: r * sin(angle))
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }

    private func lens(in context: GraphicsContext, tint: Color) {
        let glass = Path(ellipseIn: CGRect(x: -54, y: -54, width: 108, height: 108))
        context.fill(glass, with: .radialGradient(Gradient(stops: [
            .init(color: Color(hex: 0x201D30), location: 0),
            .init(color: Color(hex: 0x242033), location: 0.68),
            .init(color: Color(hex: 0x322C46), location: 0.85),
            .init(color: Color(hex: 0x443B57).mix(with: tint, by: 0.24), location: 0.96),
            .init(color: Color(hex: 0x4C445F), location: 1),
        ]), center: CGPoint(x: -3, y: -3), startRadius: 0, endRadius: 58))
        context.fill(glass, with: .radialGradient(Gradient(colors: [.white.opacity(0.2), .clear]),
            center: CGPoint(x: -21, y: -61), startRadius: 0, endRadius: 51))
        let rim = Gradient(colors: [.white.opacity(0.94), tint.opacity(0.36), .white.opacity(0.12),
                                    tint, .white.opacity(0.56), .white.opacity(0.94)])
        context.stroke(glass, with: .conicGradient(rim, center: .zero, angle: .degrees(-125)), lineWidth: 1.7)
        context.stroke(Path(ellipseIn: CGRect(x: -57, y: -57, width: 114, height: 114)),
                       with: .color(tint.opacity(0.36)), lineWidth: 0.65)
    }
}
