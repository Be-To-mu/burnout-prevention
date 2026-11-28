import SwiftUI

/// Doula's palette, taken from the reference: cocoa shadows, warm amber light, moss green, soft sand.
/// Japanese garden palette: Platinum, Pitch Black, Rosy Granite, Olive Leaf, Olive.
enum Theme {
    // The five garden colours
    static let platinum = Color(hex: 0xEAE9ED)
    static let pitchBlack = Color(hex: 0x18140D)
    static let rosyGranite = Color(hex: 0x959191)
    /// Accent green #ABB65C: a fill only — content on it is Pitch Black (8.4:1); white would be 2.2:1.
    static let oliveLeaf = Color(hex: 0xABB65C)
    static let onAccent = pitchBlack
    static let olive = Color(hex: 0x7F8031)

    // Roles
    static let sand = platinum                    // background
    static let card = Color(hex: 0xF7F6F9)        // lifted platinum for cards
    static let ink = pitchBlack                   // text: 15.2:1 on platinum
    static let muted = Color(hex: 0x5C5858)       // darkened granite for secondary text: 5.8:1 (granite itself is 2.6:1)
    static let stone = rosyGranite                // tracks, dividers, quiet fills — never text
    static let accent = oliveLeaf                 // buttons, tiles, selected tab (Pitch Black content)
    static let calmText = Color(hex: 0x5F6430)    // darker shade of the accent for text: 5.2:1 on platinum
    static let stressText = Color(hex: 0x7A3E26)  // rust, only for stress values
    static let onDarkSecondary = platinum.opacity(0.8)
    static let line = pitchBlack.opacity(0.10)

    // Names used across screens, mapped onto the garden palette
    static let cocoa = pitchBlack
    static let bark = pitchBlack
    static let umber = oliveLeaf
    static let taupe = oliveLeaf
    static let taupeDark = oliveLeaf
    static let clay = olive
    static let moss = oliveLeaf
    static let deepMoss = pitchBlack
    static let amber = rosyGranite
    static let calm = oliveLeaf
    static let stress = stressText
    static let cream = platinum
    static let plum = oliveLeaf
    static let terracotta = olive
    static let sage = olive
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
