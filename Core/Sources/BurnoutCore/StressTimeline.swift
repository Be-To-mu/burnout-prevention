import Foundation

/// What the body was doing in one five-minute window, checked in Firstbeat's order.
public enum TimelineState: String, Sendable { case active, recovery, stress, steady, unknown }

public struct TimelineWindow: Sendable, Equatable {
    public let start: Date
    public let state: TimelineState
    /// Heart rate against the person's usual for the hour (z, ±3). Nil while active or without data.
    public let level: Double?
}

public struct TimelinePeak: Sendable, Equatable {
    public let time: Date
    public let level: Double
}

/// How far above usual a peak went, read off the normal curve: the top 5% (1.645 standard
/// deviations) is "most stressful", the top 16% (1.0) "stressful", any other peak "might require attention".
public enum PeakTier: Int, Sendable, CaseIterable, Comparable {
    case most, more, stressful

    public init(level: Double) {
        self = level >= 1.645 ? .most : (level >= 1.0 ? .more : .stressful)
    }

    public var label: String {
        switch self {
        case .most: "Most stressful"
        case .more: "Stressful"
        case .stressful: "Might require attention"
        }
    }

    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }
}

public struct PeakTierSummary: Sendable, Equatable {
    public let tier: PeakTier
    public let count: Int
    /// The highest peak of this tier in the range.
    public let top: TimelinePeak?
    /// Every peak of this tier in the range, highest first.
    public let peaks: [TimelinePeak]
}

public struct TimelinePoint: Sendable, Equatable {
    public let time: Date
    public let level: Double?
}

public struct TimelineMeeting: Sendable, Equatable {
    public let interval: DateInterval
    public let title: String
}

public struct TimelineSummary: Sendable, Equatable {
    public let meetings: TimeInterval
    public let active: TimeInterval
    public let recovery: TimeInterval
    public let peaks: Int
    public let topPeak: TimelinePeak?
    public let topMeeting: String?
    /// When the level first settled back near usual after the top peak.
    public let calmBy: Date?
}

/// Stress, recovery, activity and meetings over the history, one window per five minutes.
public struct StressTimeline: Sendable {
    public static let step: TimeInterval = 300
    static let peakLevel = 0.7
    static let peakGap: TimeInterval = 3600
    static let maxGap: TimeInterval = 900
    /// More than 15 minutes of stress in a row: smoothing alone spreads a single bump over 15.
    static let sustainedWindows = 4

    public let windows: [TimelineWindow]
    public let peaks: [TimelinePeak]
    public let meetings: [TimelineMeeting]
    /// Merged active stretches (workouts, step bursts, walks and runs in the calendar), for grey bands.
    public let active: [DateInterval]
    /// Merged sleep (every stage but awake), for the sleep band with a moon.
    public let asleep: [DateInterval]

    public init(hr: [HRPoint], hrv: [(Date, Double)], steps: [(Date, Double)], sleep: [SleepSegment],
                workouts: [DateInterval], events: [CalEvent], baseline: Baseline, hrvBaseline: Baseline,
                from: Date, to: Date, calendar: Calendar = .current) {
        let step = Self.step
        let count = from < to ? Int((to.timeIntervalSince(from) / step).rounded(.up)) : 0
        let starts = (0..<count).map { from + Double($0) * step }

        let moving: Set<Activity> = [.walk, .run, .gym, .yoga]
        let bursts = steps.filter { $0.1 > 300 }.map { DateInterval(start: $0.0, duration: 900) }
        let planned = events.filter { $0.duration > 0 && activity(for: $0).map(moving.contains) == true }.map(\.interval)
        let stretches = Self.merge(workouts + bursts + planned, within: DateInterval(start: from, end: max(from, to)))
        active = stretches
        meetings = events
            .filter { activity(for: $0) == nil && $0.isAllDay != true && $0.duration > 0 && $0.start < to && $0.end > from }
            .sorted { $0.start < $1.start }
            .map { TimelineMeeting(interval: $0.interval, title: $0.title) }

        var sums = [Double](repeating: 0, count: count), counts = [Int](repeating: 0, count: count)
        for p in hr where p.date >= from && p.date < to {
            let i = Int(p.date.timeIntervalSince(from) / step)
            sums[i] += baseline.z(p, calendar: calendar); counts[i] += 1
        }
        let isActive = starts.map { s in stretches.contains { $0.start < s + step && $0.end > s } }
        var raw: [Double?] = (0..<count).map { counts[$0] > 0 && !isActive[$0] ? sums[$0] / Double(counts[$0]) : nil }
        // A watch at rest records every few minutes. Bridge gaps of up to 15 minutes; longer ones stay unknown.
        var previous: Int?
        for i in 0..<count where raw[i] != nil {
            if let p = previous, i - p > 1, Double(i - p) * step <= Self.maxGap, let a = raw[p], let b = raw[i] {
                for j in (p + 1)..<i where !isActive[j] { raw[j] = a + (b - a) * Double(j - p) / Double(i - p) }
            }
            previous = i
        }
        let smooth: [Double?] = (0..<count).map { i in
            guard raw[i] != nil else { return nil }
            let near = (max(0, i - 1)...min(count - 1, i + 1)).compactMap { raw[$0] }
            return max(-3, min(3, near.reduce(0, +) / Double(near.count)))
        }
        let rest = sleep.filter { $0.stage != .awake }
        asleep = Self.merge(rest.map { DateInterval(start: $0.start, end: $0.end) }, within: DateInterval(start: from, end: max(from, to)))
        let sortedHRV = hrv.sorted { $0.0 < $1.0 }

        let built = (0..<count).map { i -> TimelineWindow in
            let s = starts[i]
            if isActive[i] { return TimelineWindow(start: s, state: .active, level: nil) }
            if rest.contains(where: { $0.start <= s && s < $0.end }) {
                return TimelineWindow(start: s, state: .recovery, level: smooth[i].map { min($0, -1) } ?? -1.2)
            }
            guard let z = smooth[i] else { return TimelineWindow(start: s, state: .unknown, level: nil) }
            let hz = Self.nearest(sortedHRV, to: s, within: 600).map {
                hrvBaseline.z(HRPoint(date: $0.0, bpm: $0.1), calendar: calendar)
            }
            if z > 0.5, hz.map({ $0 < 0 }) ?? true { return TimelineWindow(start: s, state: .stress, level: z) }
            if z < -0.5, hz.map({ $0 > 0 }) ?? true { return TimelineWindow(start: s, state: .recovery, level: z) }
            return TimelineWindow(start: s, state: .steady, level: max(-0.5, min(0.5, z)))
        }
        windows = built
        peaks = Self.peaks(in: built)
    }

    public func summary(in range: DateInterval) -> TimelineSummary {
        let clipped = { (intervals: [DateInterval]) in
            Self.merge(intervals, within: range).reduce(0) { $0 + $1.duration }
        }
        let inRange = windows.filter { range.start <= $0.start && $0.start < range.end }
        let shown = peaks.filter { range.start <= $0.time && $0.time < range.end }
        let top = shown.max { $0.level < $1.level }
        let calmBy = top.flatMap { top in
            windows.first { $0.start > top.time && ($0.level ?? .infinity) <= 0.3 }?.start
        }
        return TimelineSummary(
            meetings: clipped(meetings.map(\.interval)),
            active: clipped(active),
            recovery: Double(inRange.filter { $0.state == .recovery }.count) * Self.step,
            peaks: shown.count,
            topPeak: top,
            topMeeting: top.flatMap { t in meetings.first { $0.interval.start <= t.time && t.time < $0.interval.end }?.title },
            calmBy: calmBy)
    }

    /// The three peak categories for a range, most stressful first; a category with no peaks has count 0.
    public func tiers(in range: DateInterval) -> [PeakTierSummary] {
        let shown = peaks.filter { range.start <= $0.time && $0.time < range.end }
        return PeakTier.allCases.map { tier in
            let mine = shown.filter { PeakTier(level: $0.level) == tier }
            return PeakTierSummary(tier: tier, count: mine.count, top: mine.max { $0.level < $1.level },
                                   peaks: mine.sorted { $0.level > $1.level })
        }
    }

    /// When the level first settled back near usual after a peak.
    public func calm(after peak: TimelinePeak) -> Date? {
        windows.first { $0.start > peak.time && ($0.level ?? .infinity) <= 0.3 }?.start
    }

    /// The graph's fixed vertical scale: up to the highest point in the whole history, so no peak is cut,
    /// and down to where recovery stays 99% of the time (lower dips sit on the bottom edge). In quarters,
    /// never tighter than -1.2…1.8, so a quiet stretch doesn't make small bumps look dramatic.
    public var scale: ClosedRange<Double> {
        let levels = windows.compactMap(\.level).sorted()
        guard !levels.isEmpty else { return -1.2...1.8 }
        let top = min(3, max(1.8, (levels.last! * 4).rounded(.up) / 4))
        let low = levels[Int(Double(levels.count) * 0.01)]
        let bottom = max(-3, min(-1.2, (low * 4).rounded(.down) / 4))
        return bottom...top
    }

    /// One stretch per night: sleep pieces less than an hour apart belong together, so a night
    /// broken by waking still gets a single moon.
    public var nights: [DateInterval] {
        var out: [DateInterval] = []
        for z in asleep {
            if let last = out.last, z.start.timeIntervalSince(last.end) < 3600 {
                out[out.count - 1] = DateInterval(start: last.start, end: max(last.end, z.end))
            } else { out.append(z) }
        }
        return out
    }

    /// The level averaged per `bucket` (a multiple of five minutes), so a week stays readable.
    /// Buckets line up with the clock, so they don't shift while the graph scrolls. Nil = no reading.
    public func smoothed(in range: DateInterval, bucket: TimeInterval) -> [TimelinePoint] {
        let size = max(Self.step, (bucket / Self.step).rounded() * Self.step)
        let first = (range.start.timeIntervalSinceReferenceDate / size).rounded(.down) * size
        var sums: [Double: (Double, Int)] = [:]
        for w in windows where w.start >= Date(timeIntervalSinceReferenceDate: first) && w.start < range.end {
            let key = (w.start.timeIntervalSinceReferenceDate / size).rounded(.down) * size
            guard let level = w.level else { sums[key] = sums[key] ?? (0, 0); continue }
            let v = sums[key] ?? (0, 0)
            sums[key] = (v.0 + level, v.1 + 1)
        }
        return stride(from: first, to: range.end.timeIntervalSinceReferenceDate, by: size).map { key in
            let v = sums[key] ?? (0, 0)
            return TimelinePoint(time: Date(timeIntervalSinceReferenceDate: key), level: v.1 > 0 ? v.0 / Double(v.1) : nil)
        }
    }

    /// The meeting going on at `time`, for tapping the graph.
    public func meeting(at time: Date) -> TimelineMeeting? {
        meetings.first { $0.interval.start <= time && time < $0.interval.end }
    }

    /// How a completed meeting looked on the timeline, for the "Was it stressful?" check-in.
    /// The heart-rate lift used for learning is measured elsewhere and passed through.
    public func evidence(for interval: DateInterval, lift: Double?) -> MeetingEvidence {
        let inside = windows.filter { interval.start <= $0.start && $0.start + Self.step <= interval.end }
        var run = 0, longest = 0
        for w in inside {
            run = w.state == .stress ? run + 1 : 0
            longest = max(longest, run)
        }
        let peaked = peaks.contains { interval.start <= $0.time && $0.time < interval.end }
        let high = inside.contains { $0.state == .stress && ($0.level ?? 0) > Self.peakLevel }
        let elevation: MeetingEvidence.Elevation = peaked && longest >= Self.sustainedWindows ? .sustained : (high ? .repeated : .none)
        return MeetingEvidence(elevation: elevation, lift: lift, observedZ: inside.compactMap(\.level).max())
    }

    /// Local highs among stress windows, the higher one kept when two fall within an hour.
    static func peaks(in windows: [TimelineWindow]) -> [TimelinePeak] {
        let candidates = windows.indices.compactMap { i -> TimelinePeak? in
            guard windows[i].state == .stress, let level = windows[i].level, level > peakLevel else { return nil }
            let before = i > 0 ? windows[i - 1].level ?? -.infinity : -.infinity
            let after = i + 1 < windows.count ? windows[i + 1].level ?? -.infinity : -.infinity
            return level > before && level >= after ? TimelinePeak(time: windows[i].start, level: level) : nil
        }
        var kept: [TimelinePeak] = []
        for c in candidates.sorted(by: { $0.level > $1.level })
        where kept.allSatisfy({ abs($0.time.timeIntervalSince(c.time)) >= peakGap }) {
            kept.append(c)
        }
        return kept.sorted { $0.time < $1.time }
    }

    static func merge(_ intervals: [DateInterval], within range: DateInterval) -> [DateInterval] {
        var out: [DateInterval] = []
        for i in intervals.sorted(by: { $0.start < $1.start }) {
            let a = max(i.start, range.start), b = min(i.end, range.end)
            guard a < b else { continue }
            if let last = out.last, last.end >= a {
                out[out.count - 1] = DateInterval(start: last.start, end: max(last.end, b))
            } else {
                out.append(DateInterval(start: a, end: b))
            }
        }
        return out
    }

    static func nearest(_ sorted: [(Date, Double)], to t: Date, within limit: TimeInterval) -> (Date, Double)? {
        var lo = 0, hi = sorted.count
        while lo < hi { let mid = (lo + hi) / 2; if sorted[mid].0 < t { lo = mid + 1 } else { hi = mid } }
        let options = [lo - 1, lo].filter { sorted.indices.contains($0) }.map { sorted[$0] }
        return options.min { abs($0.0.timeIntervalSince(t)) < abs($1.0.timeIntervalSince(t)) }
            .flatMap { abs($0.0.timeIntervalSince(t)) <= limit ? $0 : nil }
    }
}

/// The stretch of time the home graph shows: 1 to 7 days wide, never past now or before the history.
public struct TimelineViewport: Sendable, Equatable {
    public static let minSpan: TimeInterval = 86_400
    public static let maxSpan: TimeInterval = 604_800
    public var end: Date
    public var span: TimeInterval

    public init(end: Date, span: TimeInterval) { self.end = end; self.span = span }

    public var range: DateInterval { DateInterval(start: end - span, duration: span) }

    /// Positive seconds move later in time.
    public func panned(by seconds: TimeInterval, earliest: Date, now: Date) -> TimelineViewport {
        Self.clamped(end: end + seconds, span: span, earliest: earliest, now: now)
    }

    /// Scale above 1 zooms in. The time under `anchor` (0 = left edge, 1 = right edge) stays put.
    public func zoomed(by scale: Double, anchor: Double, earliest: Date, now: Date) -> TimelineViewport {
        guard scale > 0, scale.isFinite else { return self }
        let newSpan = min(Self.maxSpan, max(Self.minSpan, span / scale))
        let a = min(1, max(0, anchor))
        let pinned = range.start + a * span
        return Self.clamped(end: pinned - a * newSpan + newSpan, span: newSpan, earliest: earliest, now: now)
    }

    static func clamped(end: Date, span: TimeInterval, earliest: Date, now: Date) -> TimelineViewport {
        let s = min(maxSpan, max(minSpan, span))
        return TimelineViewport(end: min(now, max(end, earliest + s)), span: s)
    }
}
