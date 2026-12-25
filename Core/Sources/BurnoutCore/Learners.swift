import Foundation

public struct FactorScore: Codable, Sendable, Hashable {
    public var factor: Factor
    public var lift: Double?           // nil for a pattern learned from answers alone
    public var coefficient: Double     // ridge coefficient: lift attributable to this factor alone
    public var confirmedShare: Double? // share of answered events called "very stressful"
    public var confirmedCount: Int
    public var answeredCount: Int
    public var samples: Int
    public var isStressor: Bool
    public var strength: Double
    public var measuredCount: Int? = nil // older snapshots only stored the total
}

public func meanHeartRate(_ hr: [HRPoint], in iv: DateInterval) -> Double? { meanHR(hr, in: iv) }

func meanHR(_ hr: [HRPoint], in iv: DateInterval) -> Double? {
    let xs = hr.filter { iv.start <= $0.date && $0.date < iv.end && $0.bpm.isFinite && $0.bpm > 0 }.map(\.bpm)
    return xs.isEmpty ? nil : xs.reduce(0, +) / Double(xs.count)
}

/// Reuse a sorted series for all meeting and recovery windows in a refresh.
/// Preserve half-open intervals and count distinct readings with equal timestamps.
public struct HeartRateIndex: Sendable {
    private let samples: [HRPoint]

    public init(_ readings: [HRPoint]) {
        samples = readings.filter { $0.bpm.isFinite && $0.bpm > 0 }.sorted { $0.date < $1.date }
    }

    private func lowerBound(_ date: Date) -> Int {
        var lower = 0, upper = samples.count
        while lower < upper {
            let mid = lower + (upper - lower) / 2
            if samples[mid].date < date { lower = mid + 1 } else { upper = mid }
        }
        return lower
    }

    func readings(in interval: DateInterval) -> ArraySlice<HRPoint> {
        samples[lowerBound(interval.start)..<lowerBound(interval.end)]
    }

    public var perMinute: [HRPoint] { minuteReadings(samples[...]) }

    public func mean(in interval: DateInterval) -> Double? {
        let points = readings(in: interval)
        return points.isEmpty ? nil : points.reduce(0) { $0 + $1.bpm } / Double(points.count)
    }
}

/// Solves (XᵀX + λI)β = Xᵀy by Gaussian elimination.
func ridge(_ X: [[Double]], _ y: [Double], lambda: Double) -> [Double] {
    guard let k = X.first?.count, k > 0 else { return [] }
    var A = Array(repeating: Array(repeating: 0.0, count: k + 1), count: k)
    for (row, yi) in zip(X, y) {
        for i in 0..<k where row[i] != 0 {
            for j in 0..<k where row[j] != 0 { A[i][j] += row[i] * row[j] }
            A[i][k] += row[i] * yi
        }
    }
    for i in 0..<k { A[i][i] += lambda }
    for c in 0..<k {
        let p = (c..<k).max { abs(A[$0][c]) < abs(A[$1][c]) }!
        A.swapAt(c, p)
        let d = A[c][c]; if abs(d) < 1e-12 { continue }
        for j in c...k { A[c][j] /= d }
        for r in 0..<k where r != c && A[r][c] != 0 {
            let f = A[r][c]; for j in c...k { A[r][j] -= f * A[c][j] }
        }
    }
    return A.map { $0[k] }
}

/// Which factors go with stress: heart rate (ridge regression over all factors) plus the person's answers.
public func learnFactors(events: [CalEvent], factorsOf: (CalEvent) -> Set<Factor>, hr: [HRPoint],
                         baseline: Baseline, confirmations: [Confirmation], hrv: [(Date, Double)] = [],
                         calendar: Calendar = .current) -> [FactorScore] {
    let analyzer = MeetingAnalyzer(readings: HeartRateIndex(hr), baseline: baseline, calendar: calendar)
    return learnFactors(events: events, factorsOf: factorsOf, confirmations: confirmations, hrv: hrv,
                        calendar: calendar, liftFor: { analyzer.analyze($0.interval).lift })
}

/// Use the same supported, time-weighted measurements as meeting history.
public func learnFactors(events: [CalEvent], factorsOf: (CalEvent) -> Set<Factor>,
                         confirmations: [Confirmation], hrv: [(Date, Double)] = [],
                         calendar: Calendar = .current, liftFor: (CalEvent) -> Double?) -> [FactorScore] {
    // Lower-than-usual daily HRV can support an elevated reading, never create one on its own.
    let days = Dictionary(grouping: hrv.filter { $0.1 > 0 && $0.1.isFinite }) { calendar.startOfDay(for: $0.0) }
        .mapValues { $0.map(\.1).reduce(0, +) / Double($0.count) }
    let typical = days.count >= 3 ? days.values.sorted()[days.count / 2] : 0
    var supported: [Factor: Int] = [:]
    let answers = Dictionary(confirmations.map { ($0.eventID, $0.answer) }, uniquingKeysWith: { _, b in b })
    var rows: [(Set<Factor>, Double?, Answer?)] = []
    for e in events where activity(for: e) == nil {
        let fs = factorsOf(e); guard !fs.isEmpty else { continue }
        let lift = liftFor(e)
        if lift == nil && answers[e.id] == nil { continue }
        if let value = days[calendar.startOfDay(for: e.start)], value < typical * 0.9, (lift ?? 0) > 0 {
            for f in fs { supported[f, default: 0] += 1 }
        }
        rows.append((fs, lift, answers[e.id]))
    }
    var counts: [Factor: Int] = [:]
    for r in rows { for f in r.0 { counts[f, default: 0] += 1 } }
    let vocab = counts.filter { $0.value >= 3 }.keys.sorted { "\($0)" < "\($1)" }

    let withLift = rows.filter { $0.1 != nil }
    let meanLift = withLift.isEmpty ? 0 : withLift.map { $0.1! }.reduce(0, +) / Double(withLift.count)
    // Factors that always occur together (e.g. a person and their domain) are one column, so they share
    // the credit instead of splitting it.
    var columnOf: [Factor: Int] = [:], columns: [[Bool]] = []
    for f in vocab {
        let occ = withLift.map { $0.0.contains(f) }
        if let c = columns.firstIndex(of: occ) { columnOf[f] = c } else { columnOf[f] = columns.count; columns.append(occ) }
    }
    let X = withLift.indices.map { r in columns.map { $0[r] ? 1.0 : 0.0 } }
    let beta = ridge(X, withLift.map { $0.1! - meanLift }, lambda: 1.0)
    let maxBeta = max(0.05, beta.max() ?? 0)

    return vocab.map { f in
        let rs = rows.filter { $0.0.contains(f) }
        let lifts = rs.compactMap(\.1)
        let answered = rs.compactMap(\.2)
        let very = answered.filter { $0 == .very }.count
        let share = answered.isEmpty ? nil : Double(very) / Double(answered.count)
        let coef = beta.isEmpty ? 0 : beta[columnOf[f]!]
        let samples = rs.count
        let isStressor = (lifts.count >= 3 && coef >= 0.10) || (answered.count >= 3 && (share ?? 0) >= 0.6)
        let support = Double(supported[f, default: 0]) / Double(samples)
        let strength = 0.6 * max(0, coef) / maxBeta * (1 + 0.1 * support) + 0.4 * (share ?? 0)
        return FactorScore(factor: f, lift: lifts.isEmpty ? nil : lifts.reduce(0, +) / Double(lifts.count),
                           coefficient: coef, confirmedShare: share, confirmedCount: very,
                           answeredCount: answered.count, samples: samples, isStressor: isStressor,
                           strength: strength, measuredCount: lifts.count)
    }.sorted { $0.strength != $1.strength ? $0.strength > $1.strength : specificity($0.factor) > specificity($1.factor) }
}

/// For equally strong factors, name the most actionable one first.
func specificity(_ f: Factor) -> Int {
    switch f {
    case .person: 9
    case .group: 8
    case .backToBack, .heavyDay: 7
    case .topic: 6
    case .domain: 5
    case .longMeeting, .online: 4
    case .hourBand: 2
    case .weekday: 1
    }
}

public struct RecoveryScore: Codable, Sendable, Hashable {
    public var activity: Activity
    public var drop: Double              // relative HR drop vs the hour before
    public var samples: Int
    public var sleepBonusMinutes: Double // that night's sleep vs average

    /// One extra hour of sleep adds one percentage point, bounded to keep HR the primary signal.
    public var rank: Double { drop + min(120, max(-120, sleepBonusMinutes)) / 6000 }
}

/// Ranks downtime activities by how much they bring heart rate down, best first; needs ≥ 3 samples.
public func learnRecovery(events: [CalEvent], hr: [HRPoint], sleep: [SleepSegment], calendar: Calendar = .current) -> [RecoveryScore] {
    let heartRate = HeartRateIndex(hr)
    let nightly = sleepMinutesByNight(sleep, calendar: calendar)
    let avgSleep = nightly.isEmpty ? 0 : nightly.values.reduce(0, +) / Double(nightly.count)
    var drops: [Activity: [Double]] = [:], bonus: [Activity: [Double]] = [:]
    for e in events {
        guard let a = activity(for: e) else { continue }
        guard let before = heartRate.mean(in: DateInterval(start: e.start.addingTimeInterval(-3600), end: e.start)),
              let after = heartRate.mean(in: DateInterval(start: e.start, end: e.end.addingTimeInterval(3600))) else { continue }
        drops[a, default: []].append((before - after) / before)
        if let n = nightly[calendar.startOfDay(for: e.start)] { bonus[a, default: []].append(n - avgSleep) }
    }
    return drops.compactMap { a, xs in
        guard xs.count >= 3 else { return nil }
        let b = bonus[a] ?? []
        return RecoveryScore(activity: a, drop: xs.reduce(0, +) / Double(xs.count), samples: xs.count,
                             sleepBonusMinutes: b.isEmpty ? 0 : b.reduce(0, +) / Double(b.count))
    }.sorted { $0.rank != $1.rank ? $0.rank > $1.rank : $0.activity.rawValue < $1.activity.rawValue }
}

public enum SleepStage: String, Codable, Sendable { case core, deep, rem, awake, unspecified }

public struct SleepSegment: Codable, Sendable, Hashable {
    public var start: Date
    public var end: Date
    public var stage: SleepStage
    public init(start: Date, end: Date, stage: SleepStage) { self.start = start; self.end = end; self.stage = stage }
}

/// Minutes asleep per night, keyed by the start of the day the night *follows* (sleep starting after 18:00 or before 12:00 next day).
public func sleepMinutesByNight(_ segs: [SleepSegment], calendar: Calendar = .current) -> [Date: Double] {
    var out: [Date: Double] = [:]
    for s in segs where s.stage != .awake {
        let shifted = s.start.addingTimeInterval(-12 * 3600) // 02:00 → previous day
        out[calendar.startOfDay(for: shifted), default: 0] += s.end.timeIntervalSince(s.start) / 60
    }
    return out
}

/// Hours slept the night before `day`.
public func hoursSlept(before day: Date, sleep: [SleepSegment], calendar: Calendar = .current) -> Double? {
    let prev = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: day))!
    return sleepMinutesByNight(sleep, calendar: calendar)[prev].map { $0 / 60 }
}
