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

                    CheckInsSection()

                    SectionTitle(text: "Health data")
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

                    SectionTitle(text: "Stress vs calm")
                    Card { BalanceChart(days: model.dailyBalance) }

                    SectionTitle(text: "Protecting your week")
                    let flagged = model.flaggedUpcoming
                    if flagged.isEmpty {
                        Card { Text("Nothing this week looks like a known stressor.").foregroundStyle(Theme.muted) }
                    }
                    ForEach(flagged) { f in FlaggedRow(flagged: f) }

                    SectionTitle(text: "What stresses you")
                    let stressors = (model.snapshot?.factorScores ?? []).filter(\.isStressor).prefix(4)
                    if stressors.isEmpty { Card { Text("No clear stressors yet.").foregroundStyle(Theme.muted) } }
                    ForEach(Array(stressors), id: \.self) { f in StressorCard(score: f) }

                    SectionTitle(text: "What helps you recover")
                    Card {
                        let recent = model.calmHistory.filter { ($0.drop ?? 0) > 0.02 }.prefix(6)
                        if recent.isEmpty { Text("No calming activities found in your calendar yet.").foregroundStyle(Theme.muted) }
                        ForEach(Array(recent.enumerated()), id: \.element.id) { i, m in
                            if i > 0 { Divider().overlay(Theme.line) }
                            EventLine(title: m.event.title, date: m.event.start,
                                      value: "−\(Int((m.drop ?? 0) * 100))%", color: Theme.calmText,
                                      symbol: CalmingActivity.catalog.first { $0.detects == m.activity }?.symbol ?? "leaf")
                        }
                        if let best = model.snapshot?.recovery.first {
                            Text("Overall, \(best.activity.label.lowercased()) settles your heart rate most (\(best.samples) times).")
                                .font(.footnote).foregroundStyle(Theme.muted).padding(.top, 4)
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

/// Daily minutes clearly above (stress) vs below (calm) the person's own normal heart rate.
struct BalanceChart: View {
    var days: [AppModel.DayBalance]
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 16) {
                HStack(spacing: 4) { Image(systemName: "circle.fill").foregroundStyle(Theme.oliveLeaf); Text("Calm").foregroundStyle(Theme.ink) }
                HStack(spacing: 4) { Image(systemName: "circle.fill").foregroundStyle(Theme.rosyGranite); Text("Stress").foregroundStyle(Theme.ink) }
                Spacer()
                Text("minutes per day").foregroundStyle(Theme.muted)
            }
            .font(.caption.weight(.semibold))
            if days.isEmpty {
                Text("Load sample data to see your days.").foregroundStyle(Theme.muted)
            } else {
                Chart {
                    ForEach(days) { d in
                        BarMark(x: .value("Day", d.day, unit: .day), y: .value("Calm", d.calmMinutes))
                            .foregroundStyle(Theme.oliveLeaf)
                        BarMark(x: .value("Day", d.day, unit: .day), y: .value("Stress", -d.stressMinutes))
                            .foregroundStyle(Theme.rosyGranite)
                    }
                    RuleMark(y: .value("Zero", 0)).foregroundStyle(Theme.line)
                }
                .chartYAxis {
                    AxisMarks { v in
                        AxisGridLine().foregroundStyle(Theme.line)
                        AxisValueLabel { if let n = v.as(Double.self) { Text("\(Int(abs(n)))") } }
                    }
                }
                .chartXAxis { AxisMarks(values: .stride(by: .day, count: 7)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated)) } }
                .frame(height: 190)
                .accessibilityLabel("Calm and stress minutes per day for the last \(days.count) days")
                let calmDays = days.filter { $0.calmMinutes > $0.stressMinutes }.count
                Text("\(calmDays) of your last \(days.count) days had more calm than stress.")
                    .font(.footnote).foregroundStyle(Theme.muted)
            }
        }
    }
}

/// A stress factor with the calendar events behind it: recent ones and what's coming up.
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
                Text("+\(Int(score.lift * 100))%").font(.subheadline.monospacedDigit().weight(.semibold)).foregroundStyle(Theme.stressText)
            }
            Text("\(score.samples) events" + (score.answeredCount > 0 ? " · you said \(score.confirmedCount) of \(score.answeredCount) very stressful" : ""))
                .font(.caption).foregroundStyle(Theme.muted)
            ForEach(Array(past)) { m in
                EventLine(title: m.event.title, date: m.event.start,
                          value: m.lift.map { "+\(Int($0 * 100))%" } ?? "", color: Theme.stressText, symbol: "waveform.path.ecg")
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
