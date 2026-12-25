import Foundation

/// The person's own resting heart rate by hour of day (still minutes outside meetings).
public struct Baseline: Codable, Sendable, Equatable {
    public var mean: [Int: Double]
    public var sd: [Int: Double]
    var days: [Int: Int]? // Distinct local days supporting each hour. Absent in older snapshots.
    public init(mean: [Int: Double], sd: [Int: Double]) { self.mean = mean; self.sd = sd }

    public var overallMean: Double {
        mean.isEmpty ? 66 : mean.values.reduce(0, +) / Double(mean.count)
    }
    public func mean(at d: Date, calendar: Calendar = .current) -> Double {
        mean[calendar.component(.hour, from: d)] ?? overallMean
    }
    public func sd(at d: Date, calendar: Calendar = .current) -> Double {
        max(2, sd[calendar.component(.hour, from: d)] ?? (sd.isEmpty ? 4 : sd.values.reduce(0, +) / Double(sd.count)))
    }
    public func z(_ p: HRPoint, calendar: Calendar = .current) -> Double {
        let hour = calendar.component(.hour, from: p.date)
        let center = mean[hour] ?? overallMean
        let spread = sd[hour] ?? (sd.isEmpty ? 4 : sd.values.reduce(0, +) / Double(sd.count))
        return (p.bpm - center) / max(2, spread)
    }
}

public func learnBaseline(hr: [HRPoint], steps: [(Date, Double)], busy: [CalEvent], calendar: Calendar = .current) -> Baseline {
    let meetings = busy.filter { activity(for: $0) == nil }.map(\.interval)
    let active = steps.filter { $0.1 > 300 }.map { DateInterval(start: $0.0, duration: 15 * 60) }
    let excluded = (meetings + active).sorted()
    var index = 0
    var quiet: [HRPoint] = []
    for p in hr.sorted(by: { $0.date < $1.date }) where p.bpm.isFinite && p.bpm > 0 {
        while index < excluded.count && excluded[index].end < p.date { index += 1 }
        if index < excluded.count && excluded[index].contains(p.date) { continue }
        quiet.append(p)
    }
    var byHour: [Int: [[Double]]] = [:]
    var endOfDay = Date.distantPast
    var hoursToday = Set<Int>()
    for p in minuteReadings(quiet[...]) {
        if p.date >= endOfDay {
            endOfDay = calendar.dateInterval(of: .day, for: p.date)?.end ?? p.date
            hoursToday.removeAll(keepingCapacity: true)
        }
        let hour = calendar.component(.hour, from: p.date)
        if hoursToday.insert(hour).inserted { byHour[hour, default: []].append([]) }
        let day = byHour[hour]!.count - 1
        byHour[hour]![day].append(p.bpm)
    }
    var mean: [Int: Double] = [:], sd: [Int: Double] = [:]
    for (h, days) in byHour where days.reduce(0, { $0 + $1.count }) >= 3 {
        // Each day has total weight one regardless of watch sampling frequency.
        // The weighted sample variance reduces to n - 1 for equal weights.
        let weight = Double(days.count)
        let m = days.reduce(0.0) { $0 + $1.reduce(0, +) / Double($1.count) } / weight
        let squaredWeights = days.reduce(0.0) { $0 + 1 / Double($1.count) }
        let varianceSum = days.reduce(0.0) { sum, values in
            sum + values.reduce(0.0) { $0 + ($1 - m) * ($1 - m) } / Double(values.count)
        }
        mean[h] = m
        sd[h] = (varianceSum / (weight - squaredWeights / weight)).squareRoot()
    }
    var baseline = Baseline(mean: mean, sd: sd)
    baseline.days = byHour.mapValues(\.count)
    return baseline
}

/// Personal spike threshold in standard deviations above the time-of-day baseline. Adapts to answers.
public struct StressThreshold: Codable, Sendable, Equatable {
    public var z: Double
    public init(z: Double = 2.0) { self.z = z }

    public mutating func apply(_ a: Answer, observedZ: Double) {
        switch a {
        case .very where observedZ < z: z -= 0.2
        case .notReally where observedZ >= z: z += 0.2
        default: break
        }
        z = min(3.5, max(1.2, (z * 10).rounded() / 10))
    }

    /// Short sleep (< 6 h) makes the person more vulnerable, so spikes count sooner.
    public func effective(sleptHours: Double?, interrupted: Bool = false) -> Double {
        let v = (interrupted || (sleptHours.map { $0 < 6 } ?? false)) ? z - 0.3 : z
        return (max(1.2, v) * 10).rounded() / 10
    }
}

/// A live sample covers one minute. Historical samples arrive every five minutes.
/// Gaps longer than that, movement and readings below threshold break a run.
public func spikeIntervals(hr: [HRPoint], baseline: Baseline, threshold: Double,
                           steps: [(Date, Double)] = [], calendar: Calendar = .current) -> [DateInterval] {
    let moving = steps.filter { $0.1 > 300 }.map { $0.0..<($0.0 + 900) }
    var start: Date?, last: Date?
    var runs: [DateInterval] = []
    func finish() {
        if let start, let last, last.timeIntervalSince(start) >= 240 {
            runs.append(DateInterval(start: start, end: last + 60))
        }
        start = nil
        last = nil
    }
    for p in hr.sorted(by: { $0.date < $1.date }) {
        if let last, p.date.timeIntervalSince(last) > 300 { finish() }
        guard baseline.z(p, calendar: calendar) >= threshold,
              !moving.contains(where: { $0.contains(p.date) }) else { finish(); continue }
        if start == nil { start = p.date }
        last = p.date
    }
    finish()
    return runs
}

public func isSpike(hr: [HRPoint], baseline: Baseline, threshold: Double,
                    steps: [(Date, Double)] = [], calendar: Calendar = .current) -> Bool {
    !spikeIntervals(hr: hr, baseline: baseline, threshold: threshold, steps: steps, calendar: calendar).isEmpty
}
