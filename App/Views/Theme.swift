import SwiftUI

/// Doula's palette, taken from the reference: cocoa shadows, warm amber light, moss green, soft sand.
/// Palette from a Japanese zen garden: raked sand, linen, stone, moss, bark, and a warm taupe accent.
enum Theme {
    static let sand = Color(hex: 0xE7E2D9)       // raked sand — background
    static let card = Color(hex: 0xF5F2EC)       // linen — cards
    static let stone = Color(hex: 0x8A867E)      // garden stone — quiet fills
    static let moss = Color(hex: 0x56622F)       // moss — calm
    static let deepMoss = Color(hex: 0x3F4A22)
    static let bark = Color(hex: 0x4E4136)       // tree bark — strong accent, text-safe
    static let taupe = Color(hex: 0xA37D66)      // warm taupe — round buttons, tiles (white icons only)
    static let taupeDark = Color(hex: 0x7A5A47)  // taupe for text on sand (4.8:1)
    static let amber = Color(hex: 0xD9CBB4)      // soft light on sand
    static let cocoa = Color(hex: 0x2B2824)      // ink (11.4:1 on sand)
    static let ink = cocoa
    /// Secondary text: 5.8:1 on sand, 6.7:1 on linen.
    static let muted = Color(hex: 0x5B544C)
    static let line = cocoa.opacity(0.10)
    static let calmText = moss                   // 5.1:1 on sand
    static let stressText = Color(hex: 0x7A3E26) // rust, used sparingly
    static let onDarkSecondary = Color.white.opacity(0.8)

    // Roles / older names used across screens
    static let umber = bark
    static let clay = taupe
    static let accent = bark
    static let calm = moss
    static let stress = stressText
    static let cream = sand
    static let plum = bark
    static let terracotta = taupe
    static let sage = moss
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension Font {
    static func doulaTitle(_ style: Font.TextStyle = .largeTitle) -> Font { .system(style, design: .serif).weight(.regular) }
    static var brand: Font { .system(.title, design: .serif).weight(.light) }
    static var cardTitle: Font { .system(.headline, design: .default).weight(.medium) }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct SectionTitle: View {
    var text: String
    var body: some View {
        Text(text).font(.doulaTitle(.title2)).foregroundStyle(Theme.ink)
            .padding(.top, 8).accessibilityAddTraits(.isHeader)
    }
}

struct SampleDataBadge: View {
    var body: some View {
        Text("Sample data").font(.caption2.weight(.medium)).foregroundStyle(Theme.umber)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Theme.umber.opacity(0.08), in: Capsule())
    }
}

struct DoulaButton: View {
    var title: String
    var prominent = true
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold))
                .padding(.horizontal, 16).padding(.vertical, 9)
                .foregroundStyle(prominent ? Theme.card : Theme.umber)
                .background(prominent ? Theme.cocoa : Theme.umber.opacity(0.08), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

extension View {
    func doulaBackground() -> some View {
        scrollContentBackground(.hidden).background(Theme.sand.ignoresSafeArea())
    }
}
