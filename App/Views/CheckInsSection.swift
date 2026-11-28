import BurnoutCore
import SwiftUI

/// Open questions from the last 5 days, shown in Insights. Four at a time; answered ones disappear.
struct CheckInsSection: View {
    @Environment(AppModel.self) private var model
    @State private var showAllStress = false
    @State private var showAllCalm = false

    var body: some View {
        let open = model.openCheckIns
        let stress = open.compactMap { if case .stress(let m) = $0 { m } else { nil } }
        let calm = open.compactMap { if case .calm(let m) = $0 { m } else { nil } }
        if !stress.isEmpty {
            SectionTitle(text: "How stressful was it?")
            Text("We noticed these moments stressed you. How stressful were they for you?")
                .font(.subheadline).foregroundStyle(Theme.muted)
            ForEach(Array((showAllStress ? stress : Array(stress.prefix(4))))) { m in
                CheckInCard(kicker: m.event.start.short, title: m.event.title,
                            detail: m.lift.map { "Heart rate +\(Int($0 * 100))% above your normal" },
                            choices: [("Very", Theme.pitchBlack, Theme.platinum), ("A bit", Theme.oliveLeaf, Theme.onAccent),
                                      ("Not really", Theme.rosyGranite.opacity(0.25), Theme.pitchBlack)]) { i in
                    Task { await model.answer(m, [Answer.very, .aBit, .notReally][i]) }
                }
            }
            if stress.count > 4 && !showAllStress { ShowMore(count: stress.count - 4) { showAllStress = true } }
        }
        if !calm.isEmpty {
            SectionTitle(text: "Did these help you unwind?")
            ForEach(Array((showAllCalm ? calm : Array(calm.prefix(4))))) { m in
                CheckInCard(kicker: m.event.start.short, title: m.event.title,
                            detail: m.drop.flatMap { $0 > 0.01 ? "Heart rate settled \(Int($0 * 100))% afterwards" : nil },
                            choices: [("Yes", Theme.oliveLeaf, Theme.onAccent), ("Not really", Theme.rosyGranite.opacity(0.25), Theme.pitchBlack)]) { i in
                    withAnimation { model.rate(m, helped: i == 0) }
                }
            }
            if calm.count > 4 && !showAllCalm { ShowMore(count: calm.count - 4) { showAllCalm = true } }
        }
    }
}

private struct ShowMore: View {
    var count: Int; var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text("Show \(count) more").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.pitchBlack)
                .frame(maxWidth: .infinity).padding(.vertical, 12)
                .background(Theme.rosyGranite.opacity(0.25), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// One open question, answered in one tap.
struct CheckInCard: View {
    var kicker: String; var title: String; var detail: String?
    var choices: [(String, Color, Color)]   // label, fill, text
    var choose: (Int) -> Void
    var body: some View {
        Card {
            Text(kicker).font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
            Text(title).font(.headline).foregroundStyle(Theme.ink)
            if let detail { Text(detail).font(.subheadline).foregroundStyle(Theme.muted) }
            HStack(spacing: 8) {
                ForEach(Array(choices.enumerated()), id: \.offset) { i, c in
                    Button { withAnimation { choose(i) } } label: {
                        Text(c.0).font(.subheadline.weight(.semibold)).foregroundStyle(c.2)
                            .frame(maxWidth: .infinity).padding(.vertical, 10)
                            .background(c.1, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
