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

    // Local start and end times in HHmm, indexed by Calendar weekday (Sunday = 1).
    static func sampleMeetings(now: Date, calendar: Calendar = .current) -> [DateInterval] {
        let schedule: [Int: [(Int, Int)]] = [
            2: [(900, 930), (1000, 1100), (1300, 1400), (1530, 1600)],
            3: [(830, 900), (900, 1000), (1030, 1130), (1200, 1230),
                (1300, 1400), (1430, 1600), (1630, 1700)],
            4: [(800, 830), (830, 930), (930, 1030), (1030, 1130), (1130, 1200),
                (1300, 1400), (1400, 1530), (1530, 1630), (1700, 1730)],
            5: [(900, 930), (1000, 1100), (1130, 1200), (1300, 1400), (1500, 1600)],
            6: [(930, 1000), (1100, 1200), (1430, 1500)]
        ]
        let today = calendar.startOfDay(for: now)
        return (-6...0).flatMap { offset -> [DateInterval] in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today),
                  let slots = schedule[calendar.component(.weekday, from: date)] else { return [] }
            func time(_ value: Int) -> Date? {
                calendar.date(bySettingHour: value / 100, minute: value % 100, second: 0, of: date)
            }
            return slots.compactMap { a, b in
                guard let start = time(a), let end = time(b), start < end else { return nil }
                return DateInterval(start: start, end: end)
            }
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

/// Binary search the sorted half-hour series. Buffer one screen on each side
/// for scrolling, keeping chart marks bounded and gaps between runs visible.
struct StressWindow {
    typealias Point = AppModel.StressPoint
    let visible: ArraySlice<Point>
    let runs: [ArraySlice<Point>]

    init(points: [Point], start: Date, duration: TimeInterval) {
        func lowerBound(_ time: Date) -> Int {
            var lo = 0, hi = points.count
            while lo < hi {
                let mid = lo + (hi - lo) / 2
                if points[mid].time < time { lo = mid + 1 } else { hi = mid }
            }
            return lo
        }
        visible = points[lowerBound(start)..<lowerBound(start + duration)]
        let buffered = points[lowerBound(start - duration)..<lowerBound(start + 2 * duration)]
        var result: [ArraySlice<Point>] = []
        var first = buffered.startIndex
        for i in buffered.indices.dropFirst() where buffered[i].time.timeIntervalSince(buffered[i-1].time) > 1800 {
            result.append(points[first..<i])
            first = i
        }
        if first < buffered.endIndex { result.append(points[first..<buffered.endIndex]) }
        runs = result
    }
}
