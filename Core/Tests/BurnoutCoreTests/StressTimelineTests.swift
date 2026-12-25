import Foundation
import Testing
@testable import BurnoutCore

private let hrBase = Baseline(mean: Dictionary(uniqueKeysWithValues: (0..<24).map { ($0, 60.0) }),
                              sd: Dictionary(uniqueKeysWithValues: (0..<24).map { ($0, 5.0) }))
private let hrvBase = Baseline(mean: Dictionary(uniqueKeysWithValues: (0..<24).map { ($0, 50.0) }),
                               sd: Dictionary(uniqueKeysWithValues: (0..<24).map { ($0, 10.0) }))

/// One reading a minute from h1:m1 up to (not including) h2:m2.
private func beats(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int, bpm: Double) -> [HRPoint] {
    stride(from: at(0, h1, m1), to: at(0, h2, m2), by: 60).map { HRPoint(date: $0, bpm: bpm) }
}
private func every5(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int, ms: Double) -> [(Date, Double)] {
    stride(from: at(0, h1, m1), to: at(0, h2, m2), by: 300).map { ($0, ms) }
}
private func timeline(hr: [HRPoint] = [], hrv: [(Date, Double)] = [], steps: [(Date, Double)] = [],
                      sleep: [SleepSegment] = [], events: [CalEvent] = [],
                      from: (Int, Int), to: (Int, Int)) -> StressTimeline {
    StressTimeline(hr: hr, hrv: hrv, steps: steps, sleep: sleep, workouts: [], events: events,
                   baseline: hrBase, hrvBaseline: hrvBase,
                   from: at(0, from.0, from.1), to: at(0, to.0, to.1), calendar: testCal)
}
private func states(_ t: StressTimeline, _ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> [TimelineState] {
    t.windows.filter { $0.start >= at(0, h1, m1) && $0.start < at(0, h2, m2) }.map(\.state)
}

@Test func labelsStressOnlyWhenHrvAgrees() throws {
    let t = timeline(hr: beats(10, 0, 10, 30, bpm: 70), hrv: every5(10, 0, 10, 30, ms: 40), from: (9, 0), to: (11, 0))
    #expect(t.windows.count == 24)
    #expect(states(t, 10, 0, 10, 30) == Array(repeating: .stress, count: 6))
    #expect(t.windows.first { $0.state == .stress }?.level == 2)
    let peak = try #require(t.peaks.first)
    #expect(t.peaks.count == 1)
    #expect(peak.time >= at(0, 10, 0) && peak.time < at(0, 10, 30))
}

@Test func fallsBackToHeartRateWithoutHrv() {
    let t = timeline(hr: beats(10, 0, 10, 30, bpm: 70), from: (9, 0), to: (11, 0))
    #expect(states(t, 10, 0, 10, 30) == Array(repeating: .stress, count: 6))
}

@Test func hrvDisagreementStaysSteady() {
    let t = timeline(hr: beats(10, 0, 10, 30, bpm: 70), hrv: every5(10, 0, 10, 30, ms: 60), from: (10, 0), to: (10, 30))
    #expect(t.windows.allSatisfy { $0.state == .steady })
    #expect(t.windows.allSatisfy { ($0.level ?? 9) >= -0.5 && ($0.level ?? 9) <= 0.5 })
    #expect(t.peaks.isEmpty)
}

@Test func stepsAndWalksAreActiveNotStress() {
    let t = timeline(hr: beats(10, 0, 10, 30, bpm: 70), steps: [(at(0, 10, 0), 400)],
                     events: [ev("w", "Lunch walk", 10, 15, 10, 30)], from: (10, 0), to: (10, 30))
    #expect(t.windows.allSatisfy { $0.state == .active && $0.level == nil })
    #expect(t.peaks.isEmpty)
    #expect(t.active == [DateInterval(start: at(0, 10, 0), end: at(0, 10, 30))])
    #expect(t.meetings.isEmpty)
}

@Test func sleepIsRecoveryWithoutHeartRate() {
    let t = timeline(sleep: [SleepSegment(start: at(0, 1, 0), end: at(0, 3, 0), stage: .core)], from: (1, 0), to: (3, 0))
    #expect(t.windows.count == 24)
    #expect(t.windows.allSatisfy { $0.state == .recovery && $0.level == -1.2 })
}

@Test func gapIsUnknown() {
    let t = timeline(from: (10, 0), to: (11, 0))
    #expect(t.windows.count == 12)
    #expect(t.windows.allSatisfy { $0.state == .unknown && $0.level == nil })
}

@Test func peaksAreAnHourApart() throws {
    let close = timeline(hr: beats(10, 0, 13, 0, bpm: 60) .filter { !(at(0, 10, 30)..<at(0, 10, 35)).contains($0.date) && !(at(0, 11, 10)..<at(0, 11, 15)).contains($0.date) }
                            + beats(10, 30, 10, 35, bpm: 75) + beats(11, 10, 11, 15, bpm: 80), from: (10, 0), to: (13, 0))
    let only = try #require(close.peaks.first)
    #expect(close.peaks.count == 1)
    #expect(only.time >= at(0, 11, 5) && only.time <= at(0, 11, 15))

    let apart = timeline(hr: beats(10, 0, 13, 0, bpm: 60).filter { !(at(0, 10, 30)..<at(0, 10, 35)).contains($0.date) && !(at(0, 12, 0)..<at(0, 12, 5)).contains($0.date) }
                            + beats(10, 30, 10, 35, bpm: 75) + beats(12, 0, 12, 5, bpm: 80), from: (10, 0), to: (13, 0))
    #expect(apart.peaks.count == 2)
    #expect(apart.peaks == apart.peaks.sorted { $0.time < $1.time })
}

@Test func summaryOfQuietRangeIsEmpty() {
    let t = timeline(from: (10, 0), to: (11, 0))
    let s = t.summary(in: DateInterval(start: at(0, 10, 0), end: at(0, 11, 0)))
    #expect(s == TimelineSummary(meetings: 0, active: 0, recovery: 0, peaks: 0, topPeak: nil, topMeeting: nil, calmBy: nil))
}

@Test func summaryNamesMeetingAndCalmBy() throws {
    let hr = beats(14, 0, 17, 0, bpm: 60).filter { !(at(0, 15, 20)..<at(0, 15, 25)).contains($0.date) } + beats(15, 20, 15, 25, bpm: 80)
    let t = timeline(hr: hr, events: [ev("a", "All-hands", 15, 0, 16, 0)], from: (14, 0), to: (17, 0))
    let s = t.summary(in: DateInterval(start: at(0, 14, 0), end: at(0, 17, 0)))
    let top = try #require(s.topPeak)
    #expect(s.peaks == 1)
    #expect(top.time == at(0, 15, 15))
    #expect(s.topMeeting == "All-hands")
    #expect(s.meetings == 3600)
    #expect(s.calmBy == at(0, 15, 30))
    // A range that ends before the meeting starts sees none of it.
    #expect(t.summary(in: DateInterval(start: at(0, 14, 0), end: at(0, 15, 0))).meetings == 0)
}

@Test func viewportClampsPanAndZoom() {
    let now = at(0, 12, 0), earliest = at(-28, 0, 0), day: TimeInterval = 86_400
    let vp = TimelineViewport(end: now, span: day)
    #expect(vp.range == DateInterval(start: now - day, end: now))
    #expect(vp.panned(by: 2 * day, earliest: earliest, now: now).end == now)
    #expect(vp.panned(by: -40 * day, earliest: earliest, now: now).range.start == earliest)
    #expect(vp.zoomed(by: 10, anchor: 0.5, earliest: earliest, now: now).span == TimelineViewport.minSpan)
    #expect(TimelineViewport(end: now, span: 3 * day).zoomed(by: 0.01, anchor: 0.5, earliest: earliest, now: now).span == TimelineViewport.maxSpan)

    let wide = TimelineViewport(end: now - 2 * day, span: 4 * day)
    let anchorTime = wide.range.start + day   // a quarter of the way across
    let zoomed = wide.zoomed(by: 2, anchor: 0.25, earliest: earliest, now: now)
    #expect(zoomed.span == 2 * day)
    #expect(abs(zoomed.range.start.timeIntervalSince(anchorTime) + 0.25 * zoomed.span) < 1)
}

@Test func fillsGapsUpToFifteenMinutes() {
    let hr = [HRPoint(date: at(0, 10, 0), bpm: 60), HRPoint(date: at(0, 10, 10), bpm: 60)]
    let t = timeline(hr: hr, from: (10, 0), to: (10, 15))
    #expect(states(t, 10, 0, 10, 15) == [.steady, .steady, .steady])
}

@Test func leavesLongerGapsUnknown() {
    let hr = [HRPoint(date: at(0, 10, 0), bpm: 60), HRPoint(date: at(0, 10, 20), bpm: 60)]
    let t = timeline(hr: hr, from: (10, 0), to: (10, 25))
    #expect(states(t, 10, 5, 10, 20) == [.unknown, .unknown, .unknown])
    #expect(states(t, 10, 0, 10, 5) == [.steady])
}

@Test func evidenceFromTimeline() throws {
    let allHands = ev("a", "All-hands", 15, 0, 16, 0)
    // Twenty minutes clearly raised inside the meeting: a peak and four stress windows in a row.
    let sustainedHR = beats(14, 0, 17, 0, bpm: 60).filter { !(at(0, 15, 20)..<at(0, 15, 40)).contains($0.date) } + beats(15, 20, 15, 40, bpm: 75)
    let sustained = timeline(hr: sustainedHR, events: [allHands], from: (14, 0), to: (17, 0))
    let e = sustained.evidence(for: allHands.interval, lift: 0.12)
    #expect(e.elevation == .sustained)
    #expect(e.lift == 0.12)
    #expect(e.observedZ == sustained.windows.filter { allHands.interval.contains($0.start) }.compactMap(\.level).max())

    let bumpHR = beats(14, 0, 17, 0, bpm: 60).filter { !(at(0, 15, 20)..<at(0, 15, 25)).contains($0.date) } + beats(15, 20, 15, 25, bpm: 80)
    let bump = timeline(hr: bumpHR, events: [allHands], from: (14, 0), to: (17, 0))
    #expect(bump.evidence(for: allHands.interval, lift: nil).elevation == .repeated)

    let empty = timeline(events: [allHands], from: (14, 0), to: (17, 0))
    let none = empty.evidence(for: allHands.interval, lift: 0.05)
    #expect(none.elevation == .none)
    #expect(none.lift == 0.05)
}

@Test func sleepStretchesMergeStagesAndSkipAwake() {
    let night = [SleepSegment(start: at(0, 1, 0), end: at(0, 2, 0), stage: .core),
                 SleepSegment(start: at(0, 2, 0), end: at(0, 3, 0), stage: .deep),
                 SleepSegment(start: at(0, 3, 0), end: at(0, 3, 10), stage: .awake),
                 SleepSegment(start: at(0, 3, 10), end: at(0, 5, 0), stage: .rem)]
    let t = timeline(sleep: night, from: (0, 0), to: (6, 0))
    #expect(t.asleep == [DateInterval(start: at(0, 1, 0), end: at(0, 3, 0)), DateInterval(start: at(0, 3, 10), end: at(0, 5, 0))])
}

@Test func oneNightAcrossShortAwakeBreaks() {
    let night = [SleepSegment(start: at(0, 1, 0), end: at(0, 3, 0), stage: .core),
                 SleepSegment(start: at(0, 3, 0), end: at(0, 3, 40), stage: .awake),
                 SleepSegment(start: at(0, 3, 40), end: at(0, 6, 0), stage: .rem),
                 SleepSegment(start: at(0, 14, 0), end: at(0, 14, 30), stage: .core)]   // a nap is its own
    let t = timeline(sleep: night, from: (0, 0), to: (18, 0))
    #expect(t.nights == [DateInterval(start: at(0, 1, 0), end: at(0, 6, 0)), DateInterval(start: at(0, 14, 0), end: at(0, 14, 30))])
}

@Test func smoothedAveragesBucketsAndKeepsGaps() {
    // 10:00–10:30 at z +2, 10:30–11:00 nothing, 11:00–11:30 at z 0.
    let t = timeline(hr: beats(10, 0, 10, 30, bpm: 70) + beats(11, 0, 11, 30, bpm: 60), from: (10, 0), to: (11, 30))
    let points = t.smoothed(in: DateInterval(start: at(0, 10, 0), end: at(0, 11, 30)), bucket: 1800)
    #expect(points.map(\.time) == [at(0, 10, 0), at(0, 10, 30), at(0, 11, 0)])
    #expect(points[0].level == 2)
    #expect(points[1].level == nil)
    #expect(points[2].level == 0)
    // A five-minute bucket is the timeline itself.
    #expect(t.smoothed(in: DateInterval(start: at(0, 10, 0), end: at(0, 10, 30)), bucket: 300).compactMap(\.level).count == 6)
}

@Test func meetingAtMoment() {
    let t = timeline(events: [ev("a", "Design review", 14, 0, 15, 0)], from: (13, 0), to: (16, 0))
    #expect(t.meeting(at: at(0, 14, 20))?.title == "Design review")
    #expect(t.meeting(at: at(0, 15, 0)) == nil)
    #expect(t.meeting(at: at(0, 13, 59)) == nil)
}

@Test func peakTiersByDeviation() {
    #expect(PeakTier(level: 2.0) == .most)
    #expect(PeakTier(level: 1.645) == .most)
    #expect(PeakTier(level: 1.2) == .more)
    #expect(PeakTier(level: 1.0) == .more)
    #expect(PeakTier(level: 0.8) == .stressful)
    // Bumps at z 4 (smoothed 1.33: more) and z 9 (smoothed 3: most), two hours apart; none merely "stressful".
    let hr = beats(9, 0, 14, 0, bpm: 60).filter { !(at(0, 10, 0)..<at(0, 10, 5)).contains($0.date) && !(at(0, 12, 0)..<at(0, 12, 15)).contains($0.date) }
        + beats(10, 0, 10, 5, bpm: 80) + beats(12, 0, 12, 15, bpm: 105)
    let t = timeline(hr: hr, events: [ev("r", "Review", 12, 0, 13, 0)], from: (9, 0), to: (14, 0))
    let tiers = t.tiers(in: DateInterval(start: at(0, 9, 0), end: at(0, 14, 0)))
    #expect(tiers.map(\.tier) == [.most, .more, .stressful])
    #expect(tiers[0].count == 1 && tiers[0].top?.level == 3)
    #expect(tiers[1].count == 1)
    #expect(tiers[2].count == 0 && tiers[2].top == nil)
    #expect(t.calm(after: tiers[0].top!) != nil)
}

@Test func scaleCoversHighestPointAndNinetyNinePercentOfLows() {
    // One bump to z 9 (smoothed 3) on an otherwise usual morning: top is 3, bottom stays at the floor.
    let hr = beats(9, 0, 14, 0, bpm: 60).filter { !(at(0, 12, 0)..<at(0, 12, 15)).contains($0.date) } + beats(12, 0, 12, 15, bpm: 105)
    let t = timeline(hr: hr, from: (9, 0), to: (14, 0))
    #expect(t.scale == -1.2...3)
    // A quiet day keeps the minimum room, so small bumps don't look dramatic.
    let flat = timeline(hr: beats(9, 0, 14, 0, bpm: 60), from: (9, 0), to: (14, 0))
    #expect(flat.scale == -1.2...1.8)
}

@Test func scaleBottomIgnoresTheRarestOnePercent() {
    // 200 windows at z -2 then one at -3: the bottom follows the -2 bulk (rounded down to a quarter).
    let low = beats(0, 0, 16, 40, bpm: 50) + beats(16, 40, 16, 45, bpm: 45)
    let t = timeline(hr: low, from: (0, 0), to: (16, 45))
    #expect(t.scale.lowerBound == -2)
}
