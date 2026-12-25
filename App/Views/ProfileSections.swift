import BurnoutCore
import Charts
import SwiftUI

/// What Doula has learned, shown on the Profile tab.
struct ProfileSections: View {
    @Environment(AppModel.self) private var model

    var body: some View {
                VStack(alignment: .leading, spacing: 16) {
                    CheckInsSection()
                    VStack(spacing: 13) {
                        HStack(alignment: .firstTextBaseline) {
                            SectionTitle(text: "Health data")
                            Spacer()
                            Text("Last 4 weeks").font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                        }
                        HealthAverages(trend: model.trend)
                    }.padding(.top, 8)

                    SectionTitle(text: "Protecting your week").padding(.top, 9)
                    let flagged = model.flaggedUpcoming
                    if flagged.isEmpty {
                        Card {
                            if model.calendar.demoCalendarName == nil && !model.usesAppleHealth {
                                Label("Calendar unavailable", systemImage: "calendar.badge.exclamationmark")
                            } else if model.snapshot?.factorScores.isEmpty != false {
                                Text("Not enough meeting history to compare yet.")
                            } else {
                                Text("No matching stress patterns this week.")
                            }
                        }.foregroundStyle(Theme.muted)
                    }
                    ForEach(flagged) { f in FlaggedRow(flagged: f) }

                    SectionTitle(text: "What stresses you")
                    let stressors = (model.snapshot?.factorScores ?? []).filter(\.isStressor).prefix(4)
                    let flaggedTriggers = model.triggers.filter { $0.flags > 0 }.prefix(5)
                    if !flaggedTriggers.isEmpty { Card { TriggerList(triggers: Array(flaggedTriggers)) } }
                    if stressors.isEmpty && flaggedTriggers.isEmpty { Card { Text("No clear stressors yet.").foregroundStyle(Theme.muted) } }
                    ForEach(Array(stressors), id: \.self) { f in StressorCard(score: f) }

                    SectionTitle(text: "What helps you recover")
                    Card {
                        let ranking = model.snapshot?.recovery ?? []
                        if ranking.isEmpty { Text("No activity with three observations yet.").foregroundStyle(Theme.muted) }
                        ForEach(ranking, id: \.activity) { score in
                            let change = Int((-score.drop * 100).rounded())
                            let direction = change > 0 ? "+" : ""
                            VStack(alignment: .leading, spacing: 4) {
                                Text(score.activity.label).font(.headline)
                                Text("\(direction)\(change)% heart rate · \(score.samples) sessions")
                                    .font(.subheadline).foregroundStyle(Theme.muted)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
    }
}

struct Spark: View {
    let title: String
    let unit: String
    let points: [(Date, Double)]
    let color: Color
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                if let last = points.last {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text("\(last.1, specifier: unit == "h" ? "%.1f" : "%.0f")").font(.doulaTitle(.title2).weight(.medium))
                        Text(unit).font(.footnote).foregroundStyle(Theme.muted)
                    }
                } else { Text("No data").font(.footnote).foregroundStyle(Theme.muted) }
            }
            Spacer()
            if !points.isEmpty && !typeSize.isAccessibilitySize {
                Chart(points.indices, id: \.self) { i in
                    LineMark(x: .value("Day", points[i].0), y: .value(title, points[i].1))
                        .interpolationMethod(.monotone).lineStyle(StrokeStyle(lineWidth: 1.7))
                    if i == points.count - 1 {
                        PointMark(x: .value("Day", points[i].0), y: .value(title, points[i].1)).symbolSize(32)
                    }
                }
                .foregroundStyle(color).chartXAxis(.hidden).chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(width: 118, height: 36).padding(.trailing, 4).accessibilityHidden(true)
            }
        }.frame(minHeight: 76).accessibilityElement(children: .combine)
    }
}

struct FlaggedRow: View {
    @Environment(AppModel.self) private var model
    var flagged: AppModel.Flagged

    var body: some View {
        let action = model.weekAction(for: flagged)
        let p: MoveProposal? = { if case .move(let p)? = action { p } else { nil } }()
        Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(flagged.event.start.short).font(.caption.weight(.semibold)).foregroundStyle(Theme.stressText)
                    Text(flagged.event.title).font(.headline).foregroundStyle(Theme.ink)
                    Text(model.label(flagged.factor).capitalizedFirst).font(.subheadline).foregroundStyle(Theme.muted)
                }
                Spacer()
            }
            if case .staysBecauseNeighbourMoves(let next)? = action {
                Label("Stays: moving “\(next)” right after it gives you a break.", systemImage: "checkmark.circle")
                    .font(.subheadline).foregroundStyle(Theme.calmText)
            }
            if let p {
                DoulaButton(title: p.slot.map { "Review move to \($0.start.short)" } ?? "Review options") {
                    model.notificationSheet = .init(content: .proposal(.init(
                        move: p, calendarID: flagged.event.calendarID, calendarName: model.calendar.demoCalendarName,
                        target: flagged.event)))
                }
            }
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}


struct HealthAverages: View {
    let trend: AppModel.Trend
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            pair {
                tile("Resting heart rate", avg(trend.restingHR), "bpm", "heart.fill", Theme.stressText)
                tile("Heart rate variability", avg(trend.hrv), "ms", "waveform.path.ecg", Theme.calmText)
            }
            Divider().padding(.horizontal, 17)
            pair {
                tile("Sleep", avg(trend.sleepHours, digits: 1), "h a night", "moon.stars.fill", Theme.sleep)
                tile("Latest blood oxygen", trend.latestSpO2.map { "\(Int($0.rounded()))" },
                     "%", "drop.fill", Theme.oxygen)
            }
        }.gardenSurface()
    }

    private func pair(@ViewBuilder content: () -> some View) -> some View {
        let stack = typeSize >= .xLarge
        let layout = stack ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout { content() }
            .overlay {
                if stack { Divider().padding(.horizontal, 17) }
                else { Theme.line.frame(width: 0.7, height: 61) }
            }
    }

    private func avg(_ points: [(Date, Double)], digits: Int = 0) -> String? {
        guard !points.isEmpty else { return nil }
        let average = points.map(\.1).reduce(0, +) / Double(points.count)
        return average.formatted(.number.precision(.fractionLength(digits)))
    }

    private func tile(_ title: String, _ value: String?, _ unit: String, _ symbol: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.footnote.weight(.medium)).foregroundStyle(Theme.muted)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if let value {
                    Text(value).font(.doulaTitle(.title).weight(.medium))
                    Text(unit).font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                } else {
                    Text("No data").font(.callout).foregroundStyle(Theme.muted)
                }
                Spacer(minLength: 3)
                Image(systemName: symbol).font(.body.weight(.medium)).foregroundStyle(color).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 17).padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A stress factor with the calendar events behind it: recent ones and what's coming up.
/// People and meetings with trigger flags. Three flags (a person: from two different meetings) make a trigger.
struct TriggerList: View {
    var triggers: [TriggerFlags]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(triggers, id: \.subject) { t in
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: isPerson(t) ? "person.fill" : "calendar").font(.caption).foregroundStyle(Theme.muted)
                            .accessibilityHidden(true)
                        Text(isPerson(t) ? AppModel.personName(t.name) : t.name).font(.headline).foregroundStyle(Theme.ink)
                        Spacer()
                        Text(t.isTrigger ? "Trigger" : "\(t.flags) of 3 flags").font(.caption.weight(.semibold))
                            .foregroundStyle(t.isTrigger ? Theme.card : Theme.stressText)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(t.isTrigger ? Theme.stressText : Theme.stressText.opacity(0.1), in: Capsule())
                    }
                    Text(detail(t)).font(.caption).foregroundStyle(Theme.muted)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func isPerson(_ t: TriggerFlags) -> Bool { if case .person = t.subject { true } else { false } }

    private func detail(_ t: TriggerFlags) -> String {
        let lined = "peaked in \(t.peaked) of \(t.seen) meeting\(t.seen == 1 ? "" : "s")" + (isPerson(t) ? " with them" : "")
        guard !t.isTrigger else { return (t.flags > 3 ? "\(t.flags) flags · " : "") + lined }
        if isPerson(t), t.flags >= 3 { return lined + " · all in one meeting, so far" }
        return lined
    }
}

struct StressorCard: View {
    @Environment(AppModel.self) private var model
    var score: FactorScore
    var body: some View {
        let past = model.stressMoments.filter { model.snapshot?.factorsOf($0.event).contains(score.factor) ?? false }.prefix(3)
        let next = model.flaggedUpcoming.filter { $0.factor == score.factor }.prefix(2)
        Card {
            HStack(alignment: .firstTextBaseline) {
                Text(model.label(score.factor).capitalizedFirst).font(.headline).foregroundStyle(Theme.ink)
                Spacer()
                if let lift = score.lift {
                    Text(lift.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always())))
                        .font(.subheadline.monospacedDigit().weight(.semibold)).foregroundStyle(Theme.stressText)
                        .accessibilityLabel("Heart rate change, \(lift.formatted(.percent)) across \(score.measuredCount ?? score.samples) events")
                }
            }
            Text("\(score.samples) events" + (score.answeredCount > 0 ? " · you said \(score.confirmedCount) of \(score.answeredCount) very stressful" : ""))
                .font(.caption).foregroundStyle(Theme.muted)
            ForEach(Array(past)) { m in
                EventLine(title: m.event.title, date: m.event.start,
                          value: m.lift.map { $0.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always())) } ?? "", color: Theme.stressText, symbol: "waveform.path.ecg")
            }
            ForEach(Array(next)) { f in
                EventLine(title: f.event.title, date: f.event.start, value: "coming up", color: Theme.umber, symbol: "calendar")
            }
        }
    }
}

struct EventLine: View {
    var title: String; var date: Date; var value: String; var color: Color; var symbol: String
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).frame(width: 22).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.subheadline.weight(.medium)).foregroundStyle(Theme.ink).lineLimit(1)
                Text(date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                    .font(.caption).foregroundStyle(Theme.muted)
            }
            Spacer()
            Text(value).font(.subheadline.monospacedDigit().weight(.semibold)).foregroundStyle(color)
        }
        .accessibilityElement(children: .combine)
    }
}
