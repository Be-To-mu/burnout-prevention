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
        SectionTitle(text: "Recent events")
        if stress.isEmpty && calm.isEmpty {
            Card { Label("You're all caught up.", systemImage: "checkmark.circle").foregroundStyle(Theme.calmText) }
        }
        if !stress.isEmpty {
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
            Text("Did these help you unwind?").font(.headline).foregroundStyle(Theme.ink).padding(.top, 4)
            ForEach(Array((showAllCalm ? calm : Array(calm.prefix(4))))) { m in
                CheckInCard(kicker: m.event.start.short, title: m.event.title,
                            detail: m.drop.flatMap { $0 > 0.01 ? "Heart rate settled \(Int($0 * 100))% afterwards" : nil },
                            choices: [("Yes", Theme.oliveLeaf, Theme.onAccent), ("Not really", Theme.rosyGranite.opacity(0.25), Theme.pitchBlack)]) { i in
                    withAnimation { model.rate(m, helped: i == 0) }
                }
            }
            if calm.count > 4 && !showAllCalm { ShowMore(count: calm.count - 4) { showAllCalm = true } }
        }
        NavigationLink { EventHistoryView() } label: {
            HStack {
                Image(systemName: "clock.arrow.circlepath").foregroundStyle(Theme.ink)
                Text("All past events").font(.headline).foregroundStyle(Theme.ink)
                Spacer()
                Text("\(model.pastMeetings.count)").foregroundStyle(Theme.muted)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
            }
            .padding(16)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// Every past event (4 weeks), grouped by day, with measured heart-rate change and the person's stress rating.
struct EventHistoryView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let byDay = Dictionary(grouping: model.pastMeetings) { Calendar.current.startOfDay(for: $0.event.start) }
        List {
            ForEach(byDay.keys.sorted(by: >), id: \.self) { day in
                Section(day.formatted(.dateTime.weekday(.wide).day().month(.wide))) {
                    ForEach(byDay[day]!) { m in HistoryRow(moment: m) }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.sand.ignoresSafeArea())
        .navigationTitle("Past events")
    }
}

private struct HistoryRow: View {
    @Environment(AppModel.self) private var model
    var moment: AppModel.StressMoment

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(moment.event.title).font(.headline).foregroundStyle(Theme.ink)
                HStack(spacing: 6) {
                    Text(moment.event.start.time).monospacedDigit()
                    if let l = moment.lift {
                        Text("· heart rate \(l >= 0 ? "+" : "−")\(Int(abs(l) * 100))%")
                            .foregroundStyle(l >= 0.15 ? Theme.stressText : Theme.muted)
                    }
                }
                .font(.subheadline).foregroundStyle(Theme.muted)
            }
            Spacer()
            Menu {
                Button("Very stressful") { rate(.very) }
                Button("A bit stressful") { rate(.aBit) }
                Button("Not really") { rate(.notReally) }
            } label: {
                Text(label).font(.subheadline.weight(.semibold))
                    .foregroundStyle(moment.answer == nil ? Theme.muted : (moment.answer == .very ? Theme.platinum : Theme.pitchBlack))
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(fill, in: Capsule())
            }
            .accessibilityLabel("Your rating: \(label). Change rating")
        }
        .listRowBackground(Theme.card)
    }

    private var label: String {
        switch moment.answer {
        case .very: "Very"
        case .aBit: "A bit"
        case .notReally: "Not really"
        case nil: "Rate"
        }
    }
    private var fill: Color {
        switch moment.answer {
        case .very: Theme.pitchBlack
        case .aBit: Theme.oliveLeaf
        case .notReally, nil: Theme.rosyGranite.opacity(0.25)
        }
    }
    private func rate(_ a: Answer) { Task { await model.answer(moment, a) } }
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
