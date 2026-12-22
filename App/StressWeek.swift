import Foundation

/// The same local workday window for both plots. Missing observations stay missing.
struct StressWeek {
    typealias Point = AppModel.StressPoint
    struct Day: Identifiable {
        let id: Date
        let start: Date
        let points: [Point]
        let meetings: [DateInterval]?
        var load: TimeInterval? { meetings?.reduce(0) { $0 + $1.duration } }
        var high: Point? { points.max { $0.level < $1.level } }

        // Keep the strongest three local highs above usual, collapsing flat tops.
        var peaks: [Point] {
            points.indices.compactMap { i -> Point? in
                let point = points[i]
                guard point.level > 0 else { return nil }
                if i > 0, point.time.timeIntervalSince(points[i-1].time) == 1800,
                   points[i-1].level >= point.level { return nil }
                var j = i + 1
                while j < points.count, points[j].time.timeIntervalSince(points[j-1].time) == 1800 {
                    if points[j].level > point.level { return nil }
                    if points[j].level < point.level { break }
                    j += 1
                }
                return point
            }.sorted { $0.level > $1.level }.prefix(3).sorted { $0.time < $1.time }
        }

        func overlaps(_ point: Point) -> Bool? {
            meetings?.contains { $0.start < point.time + 1800 && $0.end > point.time }
        }
    }

    let days: [Day]
    init(points: [Point], meetings: [DateInterval]?, now: Date, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let sortedMeetings = (meetings ?? []).sorted()
        let readings = Dictionary(grouping: points.filter { $0.time <= now && $0.level.isFinite }) {
            calendar.startOfDay(for: $0.time)
        }
        days = (-6...0).map { offset in
            let date = calendar.date(byAdding: .day, value: offset, to: today)!
            let start = calendar.date(bySettingHour: 8, minute: 0, second: 0, of: date)!
            let end = start + 36000
            let samples = (readings[date] ?? []).filter { $0.time >= start && $0.time < end }
            var merged = [DateInterval]()
            for event in sortedMeetings {
                let a = max(start, event.start), b = min(now, end, event.end)
                guard a < b else { continue }
                if let last = merged.last, last.end > a {
                    merged[merged.count-1].end = max(last.end, b)
                } else {
                    merged.append(DateInterval(start: a, end: b))
                }
            }
            return Day(id: date, start: start, points: samples.sorted { $0.time < $1.time },
                       meetings: meetings == nil ? nil : merged)
        }
    }
}
