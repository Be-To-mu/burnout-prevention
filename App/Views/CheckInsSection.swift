import BurnoutCore
import SwiftUI

/// Open questions from the last 5 days, shown in Insights. Four at a time; answered ones disappear.
struct CheckInsSection: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var showAllStress = false
    @State private var showAllCalm = false

    var body: some View {
        let open = model.openCheckIns
        let stress = open.compactMap { if case .stress(let m) = $0 { m } else { nil } }
        let calm = open.compactMap { if case .calm(let m) = $0 { m } else { nil } }
        if open.isEmpty && !model.pastMeetings.isEmpty {
            NavigationLink { EventHistoryView() } label: {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8)) : AnyLayout(HStackLayout())
                layout {
                    if !model.stressSeries.isEmpty {
                        Label("All caught up", systemImage: "checkmark.circle")
                    }
                    HStack {
                        Spacer(minLength: 0)
                        Text("All past events")
                        Image(systemName: "chevron.right").font(.caption.weight(.semibold))
                    }
                }
                .font(.subheadline.weight(.medium)).foregroundStyle(Theme.moss)
                .padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 49)
                .background(Theme.pale, in: RoundedRectangle(cornerRadius: 17))
            }
        } else if !open.isEmpty {
            VStack(spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    SectionTitle(text: "Recent events")
                    Spacer()
                    NavigationLink { EventHistoryView() } label: {
                        Label("All past events", systemImage: "clock.arrow.circlepath")
                            .font(.subheadline.weight(.medium)).foregroundStyle(Theme.calmText)
                            .frame(minHeight: 44)
                    }
                }
                ForEach(stress.prefix(showAllStress ? stress.count : 4)) { m in
                    CheckInCard(event: m.event, activity: nil, change: m.lift,
                                question: m.evidence.elevation == .repeated ? "Did you feel stressed?" : "How stressful was it?",
                                choices: ["Very", "A bit", "Not really"]) { i in
                        let source: HealthStore.Source = model.usesAppleHealth ? .appleHealth : .demo
                        Task {
                            await NotificationActions.shared.handle(action: ["very", "abit", "notreally"][i],
                                                                    info: ["eventID": m.id], source: source)
                        }
                    }
                }
                if stress.count > 4 && !showAllStress { ShowMore(count: stress.count - 4) { showAllStress = true } }
                ForEach(calm.prefix(showAllCalm ? calm.count : 4)) { m in
                    CheckInCard(event: m.event, activity: m.activity, change: m.drop.flatMap { $0 > 0.01 ? -$0 : nil },
                                question: "Did it help you unwind?", choices: ["Yes", "Not really"]) { i in
                        model.rate(m, helped: i == 0)
                    }
                }
                if calm.count > 4 && !showAllCalm { ShowMore(count: calm.count - 4) { showAllCalm = true } }
            }
        }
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
                        Text("· heart rate \(l.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always())))")
                            .foregroundStyle(l >= 0.15 ? Theme.stressText : Theme.muted)
                    } else if moment.evidence.elevation == .repeated {
                        Text("· Limited readings")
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
                    .foregroundStyle(moment.answer == nil ? Theme.muted : (moment.answer == .very ? Theme.platinum : (moment.answer == .aBit ? Theme.pitchBlack : Theme.ink)))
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
            Text("Show \(count) more").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity).padding(.vertical, 12)
                .background(Theme.rosyGranite.opacity(0.25), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// One open question, answered in one tap.
private struct CheckInCard: View {
    let event: CalEvent
    let activity: Activity?
    let change: Double?
    let question: String
    let choices: [String]
    let choose: (Int) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                if !typeSize.isAccessibilitySize {
                    thumbnail.frame(width: 44, height: 44).clipShape(RoundedRectangle(cornerRadius: 14))
                }
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                layout {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(event.title).font(.headline)
                        Text(event.start.short).font(.footnote).foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                    if let change {
                        let percent = Int((abs(change) * 100).rounded())
                        HStack(spacing: 3) {
                            Image(systemName: "heart.fill").font(.footnote)
                            Text("\(change < 0 ? "↓" : "↑") \(percent)%").font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(change < 0 ? Theme.calmText : Theme.stressText)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Heart rate \(percent) percent \(change < 0 ? "lower" : "higher")")
                    }
                }
            }
            .accessibilityElement(children: .combine)
            Text(question).font(.doulaTitle(.title2).weight(.medium))
            let layout = typeSize >= .xxLarge ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            layout {
                ForEach(choices.indices, id: \.self) { i in
                    Button { withAnimation { choose(i) } } label: {
                        Text(choices[i]).font(.subheadline.weight(.medium)).foregroundStyle(Theme.moss)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Theme.pale.opacity(0.75), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(choices[i]), \(event.title)")
                }
            }
        }.foregroundStyle(Theme.ink).padding(.horizontal, 17).padding(.vertical, 14).gardenSurface()
    }

    @ViewBuilder private var thumbnail: some View {
        if let activity, let match = CalmingActivity.matching(activity) {
            ActivityPhoto(activity: match)
        } else {
            Image(systemName: "person.2").font(.title3.weight(.medium))
                .foregroundStyle(Theme.stressText).frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Theme.stressText.opacity(0.1)).accessibilityHidden(true)
        }
    }
}
