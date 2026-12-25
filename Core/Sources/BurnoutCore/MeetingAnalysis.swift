import Foundation

/// Only a sustained run qualifies as an automatic stress moment. Intermittent highs
/// can prompt a question, even when there isn't enough coverage to estimate a lift.
public struct MeetingEvidence: Equatable, Sendable {
    public enum Elevation: Sendable { case none, repeated, sustained }
    public let elevation: Elevation
    public let lift: Double?
    public let observedZ: Double?

    public static let insufficient = Self(elevation: .none, lift: nil, observedZ: nil)
}

/// Analyze each completed meeting in isolation. Never extend a run across its edges.
public struct MeetingAnalyzer: Sendable {
    private static let spacing: TimeInterval = 2 * 60
    private static let denseGap: TimeInterval = 5 * 60
    private static let maximumGap: TimeInterval = 15 * 60
    private static let requiredCoverage = 0.70

    private let readings: HeartRateIndex
    private let baseline: Baseline
    private let active: [Range<Date>]
    private let calendar: Calendar
    private let minimumBaselineDays: Int

    public init(readings: HeartRateIndex, baseline: Baseline, steps: [(Date, Double)] = [],
                minimumBaselineDays: Int = 1, calendar: Calendar = .current) {
        self.readings = readings
        self.baseline = baseline
        self.calendar = calendar
        self.minimumBaselineDays = minimumBaselineDays
        self.active = steps.filter { $0.1 > 300 }.map { $0.0..<($0.0 + 900) }
    }

    private func hasBaseline(at date: Date) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return (baseline.mean[hour] ?? 0) > 0 && (baseline.days?[hour] ?? 1) >= minimumBaselineDays
    }

    public func analyze(_ interval: DateInterval, thresholdAt: (Date) -> Double = { _ in 2 }) -> MeetingEvidence {
        let minutes = minuteReadings(readings.readings(in: interval))
        guard minutes.count >= 3 else { return .insufficient }
        let moving = active.filter { $0.overlaps(interval.start..<interval.end) }
        var points: [HRPoint] = []
        var dense = Run(), intermittent = Run()
        for point in minutes {
            guard hasBaseline(at: point.date), !moving.contains(where: { $0.contains(point.date) }) else {
                dense.reset()
                intermittent.reset()
                continue
            }
            points.append(point)
            if baseline.z(point, calendar: calendar) >= thresholdAt(point.date) {
                dense.add(point.date, maximumGap: Self.denseGap)
                intermittent.add(point.date, maximumGap: Self.maximumGap)
            } else {
                dense.reset()
                intermittent.reset()
            }
        }

        // At least three independent observations, spanning half the meeting.
        // Include uncovered time at the start and end in the 15-minute gap limit.
        guard let first = points.first?.date, let last = points.last?.date,
              last.timeIntervalSince(first) >= interval.duration / 2,
              points.contains(where: { $0.date >= first + Self.spacing && $0.date <= last - Self.spacing }),
              first.timeIntervalSince(interval.start) <= Self.maximumGap,
              interval.end.timeIntervalSince(last) <= Self.maximumGap else { return .insufficient }

        // A full movement block or missing hour inside the series exceeds the
        // gap limit. At the edges, clip the supported time to eligible minutes.
        var start = interval.start, end = interval.end
        for block in moving {
            if block.upperBound <= first { start = max(start, block.upperBound) }
            if block.lowerBound > last { end = min(end, block.lowerBound) }
        }
        if !hasBaseline(at: start), let hour = calendar.dateInterval(of: .hour, for: first) {
            start = max(start, hour.start)
        }
        if !hasBaseline(at: end), let hour = calendar.dateInterval(of: .hour, for: last) {
            end = min(end, hour.end)
        }
        var support = 0.0, lift = 0.0, z = 0.0
        var left = first.timeIntervalSince(start)
        let radius = Self.denseGap / 2
        for (i, point) in points.enumerated() {
            // Split the time between neighbours. A reading supports at most
            // 2.5 minutes on either side, leaving the rest of a gap unknown.
            var right = end.timeIntervalSince(point.date)
            if i + 1 < points.count {
                let gap = points[i + 1].date.timeIntervalSince(point.date)
                guard gap <= Self.maximumGap else { return .insufficient }
                right = gap / 2
            }
            let weight = min(radius, left) + min(radius, right)
            left = right
            support += weight
            lift += weight * (point.bpm / baseline.mean(at: point.date, calendar: calendar) - 1)
            z += weight * baseline.z(point, calendar: calendar)
        }

        let measured = support >= Self.requiredCoverage * interval.duration
        let elevation: MeetingEvidence.Elevation = dense.found && measured ? .sustained
            : (intermittent.found ? .repeated : .none)
        return MeetingEvidence(elevation: elevation, lift: measured ? lift / support : nil,
                               observedZ: measured ? z / support : nil)
    }

    /// Three highs at least two minutes apart. Intervening samples still break
    /// the run if they fall below threshold, and a gap restarts the clock.
    private struct Run {
        var found = false
        private var last: Date?
        private var counted: Date?
        private var count = 0

        mutating func reset() { last = nil; counted = nil; count = 0 }

        mutating func add(_ date: Date, maximumGap: TimeInterval) {
            if let last, date.timeIntervalSince(last) > maximumGap { reset() }
            last = date
            if let counted, date.timeIntervalSince(counted) < MeetingAnalyzer.spacing { return }
            counted = date
            count += 1
            if count >= 3 { found = true }
        }
    }
}

/// One median per sampled minute, preserving an actual observation time. Slice
/// before combining so readings outside the requested window cannot leak in.
func minuteReadings(_ sorted: ArraySlice<HRPoint>) -> [HRPoint] {
    var result: [HRPoint] = []
    result.reserveCapacity(sorted.count)
    var i = sorted.startIndex
    while i < sorted.endIndex {
        let start = sorted[i].date.timeIntervalSinceReferenceDate
        let end = (start / 60).rounded(.down) * 60 + 60
        var j = i + 1
        while j < sorted.endIndex && sorted[j].date.timeIntervalSinceReferenceDate < end { j += 1 }
        if j == i + 1 {
            result.append(sorted[i])
        } else {
            let unique = Set(sorted[i..<j])
            let values = unique.map(\.bpm).sorted()
            let dates = unique.map(\.date).sorted()
            let mid = values.count / 2
            let bpm = (values[(values.count - 1) / 2] + values[mid]) / 2
            result.append(HRPoint(date: dates[mid], bpm: bpm))
        }
        i = j
    }
    return result
}
