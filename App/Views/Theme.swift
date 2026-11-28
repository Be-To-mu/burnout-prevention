import SwiftUI

/// Doula's palette, taken from the reference: cocoa shadows, warm amber light, moss green, soft sand.
enum Theme {
    static let sand = Color(red: 0.953, green: 0.925, blue: 0.890)       // #F3ECE3 background
    static let card = Color(red: 0.984, green: 0.973, blue: 0.953)       // #FBF8F3
    static let cocoa = Color(red: 0.180, green: 0.118, blue: 0.098)      // #2E1E19
    static let umber = Color(red: 0.353, green: 0.227, blue: 0.173)      // #5A3A2C
    static let clay = Color(red: 0.541, green: 0.353, blue: 0.267)       // #8A5A44
    static let amber = Color(red: 0.910, green: 0.769, blue: 0.604)      // #E8C49A
    static let moss = Color(red: 0.306, green: 0.420, blue: 0.235)       // #4E6B3C
    static let deepMoss = Color(red: 0.176, green: 0.247, blue: 0.141)   // #2D3F24
    static let ink = cocoa
    /// Secondary text: 7.5:1 on sand, 6.1:1 on the grey rows (WCAG AA needs 4.5:1).
    static let muted = Color(red: 0.353, green: 0.275, blue: 0.239)   // #5A463D
    /// Text in green / clay: darker than the fills so it stays ≥ 5.7:1.
    static let calmText = deepMoss
    static let stressText = Color(red: 0.478, green: 0.243, blue: 0.149) // #7A3E26
    /// Light text on dark cards.
    static let onDarkSecondary = Color(red: 0.984, green: 0.973, blue: 0.953).opacity(0.78)
    static let line = cocoa.opacity(0.10)

    // Roles
    static let accent = umber
    static let calm = moss
    static let stress = clay
    // Back-compat names used by other screens
    static let cream = sand
    static let plum = umber
    static let terracotta = clay
    static let sage = moss
}

extension Font {
    static func doulaTitle(_ style: Font.TextStyle = .largeTitle) -> Font { .system(style, design: .serif).weight(.regular) }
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
