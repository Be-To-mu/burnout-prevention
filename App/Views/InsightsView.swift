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
                    HealthAverages(trend: model.trend)

                    SectionTitle(text: "Stress vs calm")
                    Card { StressLineChart(points: model.stressSeries) }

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

/// Stress level over time in 30-minute steps. Scrolls back through the history, never past now.
struct StressLineChart: View {
    var points: [AppModel.StressPoint]
    @State private var scrollX: Date = Date()
    private let window: TimeInterval = 12 * 3600

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Heart rate vs your normal, every 30 min").font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                Spacer()
                Label("Scroll back", systemImage: "arrow.left").font(.caption).foregroundStyle(Theme.muted)
            }
            if points.isEmpty {
                Text("Load sample data to see your days.").foregroundStyle(Theme.muted)
            } else {
                let now = Date()
                let start = points.first!.time
                HStack(alignment: .top, spacing: 6) {
                    // Fixed labels: high is stressful, low is calm.
                    VStack(alignment: .leading) {
                        Label("Stressed", systemImage: "arrow.up").foregroundStyle(Theme.stressText)
                        Spacer()
                        Text("Normal").foregroundStyle(Theme.muted)
                        Spacer()
                        Label("Calm", systemImage: "arrow.down").foregroundStyle(Theme.calmText)
                    }
                    .font(.caption2.weight(.semibold))
                    .labelStyle(.titleAndIcon)
                    .frame(width: 70, height: 200)

                    Chart {
                        RectangleMark(xStart: .value("From", start), xEnd: .value("To", now), yStart: .value("", 0), yEnd: .value("", 3))
                            .foregroundStyle(Theme.rosyGranite.opacity(0.18))
                        RectangleMark(xStart: .value("From", start), xEnd: .value("To", now), yStart: .value("", -3), yEnd: .value("", 0))
                            .foregroundStyle(Theme.oliveLeaf.opacity(0.22))
                        RuleMark(y: .value("Your normal", 0)).foregroundStyle(Theme.muted.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        ForEach(points) { p in
                            LineMark(x: .value("Time", p.time), y: .value("Stress", p.level))
                                .interpolationMethod(.monotone)
                                .foregroundStyle(Theme.pitchBlack)
                                .lineStyle(StrokeStyle(lineWidth: 2))
                        }
                    }
                    .chartYScale(domain: -3...3)
                    .chartYAxis(.hidden)
                    .chartXScale(domain: start...now)
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .hour, count: 3)) { v in
                            AxisGridLine().foregroundStyle(Theme.line)
                            AxisValueLabel {
                                if let d = v.as(Date.self) {
                                    Text(Calendar.current.component(.hour, from: d) == 0
                                         ? d.formatted(.dateTime.weekday(.abbreviated).day())
                                         : d.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)))
                                }
                            }
                        }
                    }
                    .chartScrollableAxes(.horizontal)
                    .chartXVisibleDomain(length: window)
                    .chartScrollPosition(x: $scrollX)
                    .frame(height: 200)
                    .onAppear { scrollX = now.addingTimeInterval(-window) }
                    .accessibilityLabel("Stress level every 30 minutes; high is stressed, low is calm. Scroll back to see earlier.")
                }
                Text(visibleSummary).font(.footnote).foregroundStyle(Theme.muted)
            }
        }
    }

    private var visibleSummary: String {
        let shown = points.filter { $0.time >= scrollX && $0.time <= scrollX.addingTimeInterval(window) }
        guard !shown.isEmpty else { return " " }
        let calm = shown.filter { $0.level < 0 }.count
        return "\(Int(Double(calm) / Double(shown.count) * 100))% of this stretch was calmer than your normal."
    }
}

/// Health data as plain averages over the last 4 weeks.
struct HealthAverages: View {
    var trend: AppModel.Trend
    var body: some View {
        let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        LazyVGrid(columns: cols, spacing: 12) {
            Tile(title: "Resting heart rate", value: avg(trend.restingHR).map { "\(Int($0.rounded()))" }, unit: "bpm")
            Tile(title: "Heart rate variability", value: avg(trend.hrv).map { "\(Int($0.rounded()))" }, unit: "ms")
            Tile(title: "Sleep", value: avg(trend.sleepHours).map { String(format: "%.1f", $0) }, unit: "h a night")
            Tile(title: "Blood oxygen", value: trend.latestSpO2.map { "\(Int(($0 > 1 ? $0 : $0 * 100).rounded()))" }, unit: "%")
        }
    }
    private func avg(_ xs: [(Date, Double)]) -> Double? { xs.isEmpty ? nil : xs.map(\.1).reduce(0, +) / Double(xs.count) }

    private struct Tile: View {
        var title: String; var value: String?; var unit: String
        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.muted)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(value ?? "–").font(.system(.title, design: .serif)).foregroundStyle(Theme.ink)
                    Text(unit).font(.caption).foregroundStyle(Theme.muted)
                }
                Text("4-week average").font(.caption2).foregroundStyle(Theme.muted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement(children: .combine)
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
