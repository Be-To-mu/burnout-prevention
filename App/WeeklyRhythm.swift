import Foundation

/// Each available half-hour bucket contributes once to its local calendar day.
struct WeeklyRhythm {
    struct Day: Identifiable, Equatable {
        let date: Date
        let level: Double?
        let lowerQuartile: Double?
        let upperQuartile: Double?
        let belowUsualCount: Int
        let count: Int

        var id: Date { date }
    }

    let days: [Day]

    init(points: [AppModel.StressPoint], now: Date, calendar: Calendar = .current) {
        let dates = (-6...0).map { offset in
            calendar.startOfDay(for: calendar.date(byAdding: .day, value: offset, to: now)!)
        }
        let firstDay = dates[0]
        let observed = points.filter { $0.time >= firstDay && $0.time <= now && $0.level.isFinite }
        let byDay = Dictionary(grouping: observed) { calendar.startOfDay(for: $0.time) }
        days = dates.map { date in
            guard let readings = byDay[date] else {
                return Day(date: date, level: nil, lowerQuartile: nil, upperQuartile: nil,
                           belowUsualCount: 0, count: 0)
            }
            let levels = readings.map(\.level).sorted()
            func percentile(_ fraction: Double) -> Double {
                let index = Double(levels.count - 1) * fraction
                let lower = Int(index)
                let upper = Int(index.rounded(.up))
                return levels[lower] + (levels[upper] - levels[lower]) * (index - Double(lower))
            }
            return Day(date: date, level: levels.reduce(0, +) / Double(levels.count),
                       lowerQuartile: percentile(0.25), upperQuartile: percentile(0.75),
                       belowUsualCount: levels.count { $0 < 0 }, count: levels.count)
        }
    }
}
