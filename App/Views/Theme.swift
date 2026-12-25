import SwiftUI

enum Theme {
    static let platinum = Color(hex: 0xF9F8F2)
    static let pitchBlack = Color(hex: 0x22251C)
    static let rosyGranite = Color(hex: 0x95978E)
    static let oliveLeaf = Color(hex: 0xC5D598)
    static let onAccent = pitchBlack
    static let onDarkSecondary = platinum.opacity(0.82)

    static let sand = Color(hex: 0xF9F8F2, dark: 0x191C16)
    static let card = Color(hex: 0xFFFEFB, dark: 0x252920)
    static let ink = Color(hex: 0x22251C, dark: 0xF9F8F2)
    static let muted = Color(hex: 0x64655B, dark: 0xC3C6B9)
    static let line = Color(hex: 0xDEDFD4, dark: 0x41483A)
    static let pale = Color(hex: 0xE7EBD9, dark: 0x303A26)
    static let moss = Color(hex: 0x374729, dark: 0xDDEDBD)
    static let calmText = Color(hex: 0x485931, dark: 0xC5D598)
    static let stressText = Color(hex: 0x90462A, dark: 0xF2B597)
    /// The deepest of the three peak reds ("Most stressful") and the lightest ("Might require attention").
    static let mostStressed = Color(hex: 0x7A2E1C, dark: 0xF4A48A)
    static let attention = Color(hex: 0xA65A3C, dark: 0xF2C7B0)
    static let sleep = Color(hex: 0x565D80, dark: 0xC0C7F0)
    static let oxygen = Color(hex: 0x35696C, dark: 0xA6DADA)
    static let accent = moss
    static let plum = moss
    static let sage = calmText
    static let umber = calmText
}

extension Color {
    init(hex: UInt32, dark: UInt32? = nil) {
        @Sendable func color(_ value: UInt32) -> UIColor {
            UIColor(
                red: CGFloat(value >> 16) / 255, green: CGFloat((value >> 8) & 255) / 255,
                blue: CGFloat(value & 255) / 255, alpha: 1)
        }
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? color(dark ?? hex) : color(hex) })
    }
}

extension Font {
    static func doulaTitle(_ style: Font.TextStyle = .largeTitle) -> Font { .system(style, design: .serif) }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(17)
            .frame(maxWidth: .infinity, alignment: .leading)
            .gardenSurface()
    }
}

struct PageTitle: View {
    let text: String
    @ScaledMetric(relativeTo: .largeTitle) private var size = 38
    var body: some View {
        Text(text).font(.system(size: size, weight: .medium, design: .serif)).tracking(-1.1)
            .foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
    }
}

struct SectionTitle: View {
    @ScaledMetric(relativeTo: .title2) private var size = 24
    var text: String
    var body: some View {
        Text(text).font(.system(size: size, weight: .medium, design: .serif)).tracking(-0.45)
            .foregroundStyle(Theme.ink).accessibilityAddTraits(.isHeader)
    }
}

struct HealthSourceBadge: View {
    @Environment(AppModel.self) private var model
    var body: some View {
        HStack(spacing: 5) {
            Circle().frame(width: 5, height: 5).accessibilityHidden(true)
            Text(model.sourceLabel).font(.caption.weight(.medium))
        }
        .foregroundStyle(Theme.calmText)
    }
}

struct RoundIcon: View {
    var symbol: String
    var label: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.title3.weight(.medium)).dynamicTypeSize(...DynamicTypeSize.xxxLarge).foregroundStyle(Theme.ink)
                .frame(width: 44, height: 44).background(Theme.card, in: Circle())
                .overlay(Circle().strokeBorder(Theme.line, lineWidth: 0.8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct DoulaButton: View {
    var title: String
    var prominent = true
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16).padding(.vertical, 9).frame(minHeight: 44)
                .foregroundStyle(prominent ? Theme.sand : Theme.moss)
                .background(prominent ? Theme.moss : Theme.pale, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

extension View {
    func doulaBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.sand.ignoresSafeArea())
    }

    /// Fade content at the safe area so the floating tabs stay legible while scrolling.
    func tabScrollBackground() -> some View {
        self.overlay(alignment: .bottom) {
            VStack(spacing: 0) {
                LinearGradient(colors: [Theme.sand.opacity(0), Theme.sand], startPoint: .top, endPoint: .bottom)
                    .frame(height: 22)
                Theme.sand.frame(height: 1).background(Theme.sand.ignoresSafeArea(edges: .bottom))
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
        .doulaBackground()
    }

    func gardenSurface(radius: CGFloat = 22) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(Theme.card, in: shape).overlay(shape.strokeBorder(Theme.line, lineWidth: 0.7))
    }
}

// A balancing-stone motif based on the translucent olive forms in Doula's icon.
struct BalanceStones: View {
    var ripples = true
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x: size.width / 200, y: size.height / 150)
            if ripples {
                for (i, r) in [33.0, 49, 71, 98, 129, 165].enumerated() {
                    let v = r * 0.205
                    let ring = Path(ellipseIn: CGRect(x: 100 - r, y: 121 - v, width: r * 2, height: v * 2))
                    ctx.stroke(
                        ring, with: .color(Color(hex: 0xFDFBEF).opacity(0.92 - Double(i) * 0.095)), lineWidth: 0.85)
                }
                ctx.drawLayer { l in
                    l.addFilter(.blur(radius: 3))
                    l.fill(
                        Path(ellipseIn: CGRect(x: 48, y: 114, width: 108, height: 12)),
                        with: .color(Color(hex: 0x485335).opacity(0.21)))
                }
            }
            func pebble(_ p: [(Double, Double)], _ a: UInt32, _ b: UInt32, _ origin: CGPoint, _ end: CGPoint) {
                var path = Path()
                path.move(to: CGPoint(x: p[0].0, y: p[0].1))
                for i in stride(from: 1, to: p.count, by: 3) {
                    path.addCurve(
                        to: CGPoint(x: p[i + 2].0, y: p[i + 2].1), control1: CGPoint(x: p[i].0, y: p[i].1),
                        control2: CGPoint(x: p[i + 1].0, y: p[i + 1].1))
                }
                path.closeSubpath()
                ctx.fill(
                    path,
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: a), Color(hex: b)]), startPoint: origin, endPoint: end))
            }
            ctx.opacity = 0.91
            pebble(
                [
                    (39, 100), (42, 88), (65, 85), (91, 85), (112, 85), (150, 80), (157, 95), (164, 110), (133, 122),
                    (111, 123), (82, 125), (35, 118), (39, 100),
                ], 0x778963, 0x394B32, CGPoint(x: 44, y: 89), CGPoint(x: 133, y: 126))
            ctx.opacity = 0.91
            pebble(
                [
                    (57, 80), (59, 69), (76, 65), (106, 60), (129, 56), (154, 54), (158, 66), (163, 80), (135, 93),
                    (112, 96), (87, 99), (54, 96), (57, 80),
                ], 0xB3BE8D, 0x687C46, CGPoint(x: 70, y: 64), CGPoint(x: 132, y: 96))
            ctx.opacity = 0.9
            pebble(
                [
                    (46, 44), (49, 35), (70, 35), (89, 39), (110, 42), (135, 53), (133, 64), (130, 74), (104, 76),
                    (81, 70), (61, 65), (42, 56), (46, 44),
                ], 0xA0AD7F, 0x63764A, CGPoint(x: 61, y: 36), CGPoint(x: 110, y: 73))
            ctx.opacity = 0.94
            pebble(
                [
                    (81, 34), (83, 26), (101, 17), (116, 17), (132, 16), (145, 23), (141, 32), (137, 42), (117, 48),
                    (100, 47), (89, 47), (78, 42), (81, 34),
                ], 0xCCD695, 0x98AB5C, CGPoint(x: 97, y: 17), CGPoint(x: 127, y: 51))
        }.accessibilityHidden(true)
    }
}
