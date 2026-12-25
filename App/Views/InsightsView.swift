import BurnoutCore
import Charts
import SwiftUI

struct InsightsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        PageTitle(text: "Insights")
                        Spacer()
                        HealthSourceBadge()
                    }
                    CheckInsSection()
                    VStack(spacing: 13) {
                        HStack(alignment: .firstTextBaseline) {
                            SectionTitle(text: "Health data")
                            Spacer()
                            Text("Last 4 weeks").font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                        }
                        HealthAverages(trend: model.trend)
                    }.padding(.top, 8)
                    StressLineChart(points: model.stressSeries).padding(.top, 9)

                    SectionTitle(text: "Protecting your week").padding(.top, 9)
                    let flagged = model.flaggedUpcoming
                    if flagged.isEmpty {
                        Card {
                            if model.meetingIntervals == nil {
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
                    if stressors.isEmpty { Card { Text("No clear stressors yet.").foregroundStyle(Theme.muted) } }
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
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 20).padding(.top, 11).padding(.bottom, 20)
            }
            .toolbar(.hidden, for: .navigationBar)
            .tabScrollBackground()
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

/// Stress level over time in 30-minute steps. Scrolls back through the history, never past now.
struct StressLineChart: View {
    let points: [AppModel.StressPoint]
    @State private var scrollX: Date = .now
    @Environment(\.dynamicTypeSize) private var typeSize
    private let window: TimeInterval = 12 * 3600
    private let stress = Color(hex: 0xA45C3C, dark: 0xF2B597)
    private let calm = Color(hex: 0x657B3B, dark: 0xBED293)

    var body: some View {
        VStack(spacing: 13) {
            let layout = typeSize >= .xLarge ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
            layout {
                SectionTitle(text: "Heart rate vs usual")
                Spacer()
                if !points.isEmpty {
                    Text(dateLabel).font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                }
            }
            Card {
                if let first = points.first, let last = points.last {
                    HStack(spacing: 16) {
                        key("Above", color: stress)
                        key("Below", color: calm)
                        Spacer(minLength: 0)
                        Text("12 hours").foregroundStyle(Theme.muted)
                    }.font(.footnote.weight(.medium))
                    chart(from: first.time, to: max(Date(), last.time))
                    HStack {
                        Text(scrollX.time)
                        Spacer()
                        if !typeSize.isAccessibilitySize {
                            Text((scrollX + window / 2).time)
                            Spacer()
                        }
                        Text((scrollX + window).time)
                    }
                    .font(.caption.monospacedDigit()).foregroundStyle(Theme.muted)
                    .accessibilityElement(children: .combine)
                    Divider()
                    if let percent = calmPercent {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("\(percent)%").fontWeight(.semibold).foregroundStyle(Theme.calmText)
                            Text("of readings were below your usual heart rate.")
                        }.font(.subheadline).accessibilityElement(children: .combine)
                    } else {
                        Text("No readings in this period.").font(.subheadline).foregroundStyle(Theme.muted)
                    }
                } else {
                    Text("Not enough heart rate readings to estimate a trend.").foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private func key(_ label: String, color: Color) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label)
        }
    }

    // Both gradients share the same fixed y domain, so the colours meet at the person's baseline.
    private var line: LinearGradient {
        LinearGradient(stops: [.init(color: stress, location: 0.499), .init(color: calm, location: 0.501)],
                       startPoint: .top, endPoint: .bottom)
    }
    private var fill: LinearGradient {
        LinearGradient(colors: [stress.opacity(0.31), .clear, calm.opacity(0.31)], startPoint: .top, endPoint: .bottom)
    }

    private func chart(from start: Date, to end: Date) -> some View {
        let segments = StressWindow(points: points, start: scrollX, duration: window)
        return Chart {
            RuleMark(y: .value("Usual", 0)).foregroundStyle(Theme.muted.opacity(0.55))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 4]))
            ForEach(segments.runs, id: \.startIndex) { run in
                ForEach(run) { p in
                    AreaMark(x: .value("Time", p.time), y: .value("Level", p.level),
                             series: .value("Run", run.startIndex))
                        .interpolationMethod(.monotone).foregroundStyle(fill).alignsMarkStylesWithPlotArea()
                    LineMark(x: .value("Time", p.time), y: .value("Level", p.level),
                             series: .value("Run", run.startIndex))
                        .interpolationMethod(.monotone).foregroundStyle(line).alignsMarkStylesWithPlotArea()
                        .lineStyle(StrokeStyle(lineWidth: 2.2))
                    if run.count == 1 || p.time == points.last?.time {
                        PointMark(x: .value("Time", p.time), y: .value("Level", p.level))
                            .foregroundStyle(p.level < 0 ? calm : stress).symbolSize(36)
                    }
                }
            }
        }
        .chartYScale(domain: -3...3)
        .chartYAxis(.hidden)
        .chartXScale(domain: min(start, end - window)...end)
        .chartXAxis {
            AxisMarks(values: .stride(by: .hour, count: 3)) { _ in
                AxisGridLine().foregroundStyle(Theme.line)
            }
        }
        .chartScrollableAxes(.horizontal)
        .chartXVisibleDomain(length: window)
        .chartScrollPosition(x: $scrollX)
        .frame(height: 145)
        .onAppear { scrollX = end.addingTimeInterval(-window) }
        .accessibilityLabel("Heart rate relative to your usual level. Scroll back to see earlier readings.")
    }

    private var dateLabel: String {
        let end = scrollX + window
        if Calendar.current.isDate(scrollX, inSameDayAs: end) {
            return end.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        }
        return (scrollX..<end).formatted(.interval.day().month(.abbreviated))
    }

    private var calmPercent: Int? {
        let shown = StressWindow(points: points, start: scrollX, duration: window).visible
        guard !shown.isEmpty else { return nil }
        return Int((Double(shown.filter { $0.level < 0 }.count) / Double(shown.count) * 100).rounded())
    }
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
