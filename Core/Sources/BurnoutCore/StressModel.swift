import Foundation

/// The person's own resting heart rate by hour of day (still minutes outside meetings).
public struct Baseline: Codable, Sendable, Equatable {
    public var mean: [Int: Double]
    public var sd: [Int: Double]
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
        (p.bpm - mean(at: p.date, calendar: calendar)) / sd(at: p.date, calendar: calendar)
    }
}

public func learnBaseline(hr: [HRPoint], steps: [(Date, Double)], busy: [CalEvent], calendar: Calendar = .current) -> Baseline {
    let meetings = busy.filter { activity(for: $0) == nil }.map(\.interval)
    let active = steps.filter { $0.1 > 300 }.map { DateInterval(start: $0.0, duration: 15 * 60) }
    var byHour: [Int: [Double]] = [:]
    for p in hr where !meetings.contains(where: { $0.contains(p.date) }) && !active.contains(where: { $0.contains(p.date) }) {
        byHour[calendar.component(.hour, from: p.date), default: []].append(p.bpm)
    }
    var mean: [Int: Double] = [:], sd: [Int: Double] = [:]
    for (h, xs) in byHour where xs.count >= 3 {
        let m = xs.reduce(0, +) / Double(xs.count)
        mean[h] = m
        sd[h] = (xs.map { ($0 - m) * ($0 - m) }.reduce(0, +) / Double(xs.count - 1)).squareRoot()
    }
    return Baseline(mean: mean, sd: sd)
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
    public func effective(sleptHours: Double?) -> Double {
        let v = (sleptHours.map { $0 < 6 } ?? false) ? z - 0.3 : z
        return (max(1.2, v) * 10).rounded() / 10
    }
}

/// True when heart rate stays at or above the threshold for ≥ 5 consecutive minutes.
public func isSpike(hr: [HRPoint], baseline: Baseline, threshold: Double, calendar: Calendar = .current) -> Bool {
    var runStart: Date?
    for p in hr.sorted(by: { $0.date < $1.date }) {
        if baseline.z(p, calendar: calendar) >= threshold {
            if runStart == nil { runStart = p.date }
            if p.date.timeIntervalSince(runStart!) >= 4 * 60 { return true } // 5 one-minute samples
        } else { runStart = nil }
    }
    return false
}
