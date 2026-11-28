import BurnoutCore
import Charts
import SwiftUI

struct InsightsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Insights").font(.doulaTitle()).foregroundStyle(Theme.plum)
                        Spacer(); SampleDataBadge()
                    }
                    Text("Patterns from your last 4 weeks. These are associations, not diagnoses.")
                        .font(.subheadline).foregroundStyle(Theme.muted)

                    SectionTitle(text: "Protecting your week")
                    let flagged = model.flaggedUpcoming
                    if flagged.isEmpty {
                        Card { Text("Nothing this week looks like a known stressor.").foregroundStyle(Theme.muted) }
                    }
                    ForEach(flagged) { f in FlaggedRow(flagged: f) }

                    SectionTitle(text: "What stresses you")
                    Card {
                        let s = (model.snapshot?.factorScores ?? []).filter(\.isStressor)
                        if s.isEmpty { Text("No clear stressors yet.").foregroundStyle(Theme.muted) }
                        ForEach(s.prefix(5), id: \.self) { f in
                            Bar(label: model.label(f.factor).capitalizedFirst, value: f.lift, color: Theme.terracotta,
                                trailing: "+\(Int(f.lift * 100))%",
                                note: "\(f.samples) events" + (f.answeredCount > 0 ? " · you said \(f.confirmedCount)/\(f.answeredCount) very stressful" : ""))
                        }
                    }

                    SectionTitle(text: "What helps you recover")
                    Card {
                        let r = model.snapshot?.recovery ?? []
                        if r.isEmpty { Text("Not enough downtime yet to compare.").foregroundStyle(Theme.muted) }
                        ForEach(r, id: \.self) { x in
                            Bar(label: x.activity.label, value: max(0, x.drop), color: Theme.sage,
                                trailing: x.drop > 0 ? "−\(Int(x.drop * 100))%" : "no change",
                                note: "\(x.samples) times" + (x.sleepBonusMinutes > 5 ? " · \(Int(x.sleepBonusMinutes)) min more sleep that night" : ""))
                        }
                    }

                    SectionTitle(text: "Burnout trend")
                    Card {
                        Spark(title: "Resting heart rate", unit: "bpm", points: model.trend.restingHR, color: Theme.terracotta)
                        Divider().overlay(Theme.line)
                        Spark(title: "Heart rate variability", unit: "ms", points: model.trend.hrv, color: Theme.plum)
                        Divider().overlay(Theme.line)
                        Spark(title: "Sleep", unit: "h", points: model.trend.sleepHours, color: Theme.sage)
                        if let o = model.trend.latestSpO2 {
                            Divider().overlay(Theme.line)
                            HStack { Text("Blood oxygen").foregroundStyle(Theme.ink); Spacer()
                                Text("\(Int((o > 1 ? o : o * 100).rounded()))%").foregroundStyle(Theme.muted) }
                                .font(.subheadline)
                        }
                    }
                }
                .padding(20)
            }
            .doulaBackground()
        }
    }
}

private struct Bar: View {
    var label: String; var value: Double; var color: Color; var trailing: String; var note: String
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack { Text(label).font(.headline).foregroundStyle(Theme.ink); Spacer()
                Text(trailing).font(.subheadline.monospacedDigit().weight(.semibold)).foregroundStyle(color == Theme.sage ? Theme.calmText : Theme.stressText) }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(color.opacity(0.12))
                    Capsule().fill(color).frame(width: max(6, g.size.width * min(1, value / 0.35)))
                }
            }
            .frame(height: 8).accessibilityHidden(true)
            Text(note).font(.caption).foregroundStyle(Theme.muted)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct Spark: View {
    var title: String; var unit: String; var points: [(Date, Double)]; var color: Color
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.medium)).foregroundStyle(Theme.ink)
                if let last = points.last {
                    Text("\(last.1, specifier: unit == "h" ? "%.1f" : "%.0f") \(unit)").font(.caption).foregroundStyle(Theme.muted)
                } else { Text("No data").font(.caption).foregroundStyle(Theme.muted) }
            }
            Spacer()
            Chart(points.indices, id: \.self) { i in
                LineMark(x: .value("Day", points[i].0), y: .value(title, points[i].1))
                    .interpolationMethod(.catmullRom).foregroundStyle(color)
            }
            .chartXAxis(.hidden).chartYAxis(.hidden)
            .chartYScale(domain: .automatic(includesZero: false))
            .frame(width: 140, height: 36)
            .accessibilityHidden(true)
        }
    }
}

struct FlaggedRow: View {
    @Environment(AppModel.self) private var model
    var flagged: AppModel.Flagged

    var body: some View {
        let p = model.moveProposal(for: flagged)
        Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(flagged.event.start.short).font(.caption.weight(.semibold)).foregroundStyle(Theme.stressText)
                    Text(flagged.event.title).font(.headline).foregroundStyle(Theme.ink)
                    Text(model.label(flagged.factor).capitalizedFirst).font(.subheadline).foregroundStyle(Theme.muted)
                }
                Spacer()
            }
            if let p {
                HStack {
                    Text(p.slot.map { "→ \($0.start.short)" } ?? "→ next week").font(.subheadline).foregroundStyle(Theme.umber)
                    Spacer()
                    DoulaButton(title: p.mode == .own ? "Move" : "Ask to move") {
                        var info = ["eventID": p.eventID, "title": p.title]
                        if let s = p.slot { info["start"] = s.start.iso; info["end"] = s.end.iso }
                        if let o = p.organizerEmail { info["organizer"] = o }
                        Task { await NotificationActions.shared.handle(action: p.mode == .own ? "move" : "ask", info: info) }
                    }
                }
            }
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
