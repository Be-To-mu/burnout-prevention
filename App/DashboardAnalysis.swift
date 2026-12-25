import BurnoutCore
import Foundation

/// A single refresh computed outside the main actor. No HealthKit or EventKit objects cross over.
struct DashboardAnalysis: Sendable {
    let snapshot: Snapshot
    let latest: HRPoint?
    let steps: Int?
    let meetings: [DateInterval]
    let status: AppModel.Status
    let series: [AppModel.StressPoint]
    let calm: [AppModel.CalmMoment]
    let past: [AppModel.StressMoment]
    let stress: [AppModel.StressMoment]
    let trend: AppModel.Trend
    let flagged: [AppModel.Flagged]
    let plan: [String: WeekAction]

    @concurrent static func compute(history: HealthHistory, events: [CalEvent], now t: Date,
                                    embedder: any TextEmbedder, confirmations: [Confirmation],
                                    threshold: StressThreshold, profile: ProfileID, demoMode: Bool,
                                    personal: Bool) async -> Self {
        let cal = Calendar.current
        let hr = history.hr.filter { $0.bpm.isFinite && $0.bpm > 0 && $0.date <= t }
        let latest = hr.max { $0.date < $1.date }
        let steps = history.steps, sleep = history.sleep, hrv = history.hrv
        let resting = history.resting, oxygen = history.oxygen
        let today = cal.startOfDay(for: t)
        let counts = steps.filter { $0.0 >= today && $0.0 <= t && $0.1.isFinite && $0.1 >= 0 }
        let stepTotal = counts.isEmpty ? nil : Int(exactly: counts.reduce(0) { $0 + $1.1 }.rounded())
        let groups = groupEvents(events, embedder: embedder)
        let past = events.filter { $0.start < t && $0.isAllDay != true && $0.duration > 0 }
        let meetings = past.filter { activity(for: $0) == nil }.map(\.interval)
        let baseline = learnBaseline(hr: hr, steps: steps, busy: past)
        let fOf: (CalEvent) -> Set<Factor> = { factors(for: $0, in: events, groupOf: { groups[$0] }) }
        let nights = sleepMinutesByNight(sleep)
        let awakeByNight = Dictionary(grouping: sleep.filter { $0.stage == .awake }) {
            cal.startOfDay(for: $0.start - 12 * 3600)
        }.mapValues { $0.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } }
        var thresholds: [Date: Double] = [:]
        func cutoff(at date: Date) -> Double {
            let day = cal.startOfDay(for: date)
            if let value = thresholds[day] { return value }
            let previous = cal.date(byAdding: .day, value: -1, to: day)!
            let value = threshold.effective(sleptHours: nights[previous].map { $0 / 60 },
                                            interrupted: awakeByNight[previous, default: 0] >= 30 * 60)
            thresholds[day] = value
            return value
        }

        let completed = past.filter { $0.end <= t }
        let allReadings = HeartRateIndex(hr)
        let analyzer = MeetingAnalyzer(readings: allReadings, baseline: baseline, steps: steps,
                                       minimumBaselineDays: personal ? 3 : 1, calendar: cal)
        let answers = Dictionary(confirmations.map { ($0.eventID, $0.answer) }, uniquingKeysWith: { _, b in b })
        let pastMeetings = completed.filter { activity(for: $0) == nil }.map { event in
            let evidence = analyzer.analyze(event.interval, thresholdAt: cutoff)
            return AppModel.StressMoment(event: event, evidence: evidence, answer: answers[event.id])
        }.sorted { $0.event.start > $1.event.start }
        let measurements = Dictionary(pastMeetings.map { ($0.event.interval, $0.evidence) },
                                      uniquingKeysWith: { first, _ in first })
        let scores = learnFactors(events: completed, factorsOf: fOf, confirmations: confirmations, hrv: hrv,
                                  liftFor: { measurements[$0.interval]?.lift })
        let recovery = learnRecovery(events: completed, hr: hr, sleep: sleep)
        let snap = Snapshot(written: t, events: events.filter { $0.end >= t.addingTimeInterval(-86400) }, groups: groups,
                            factorScores: scores, recovery: recovery, baseline: baseline, threshold: threshold,
                            profile: profile, demoMode: demoMode)

        // Apple Health can sync late. Only the live demo presents a current state.
        let status: AppModel.Status
        if !personal, let latest, t.timeIntervalSince(latest.date) <= 300, !baseline.mean.isEmpty {
            let recent = hr.filter { $0.date >= latest.date - 600 }
            let runs = spikeIntervals(hr: recent, baseline: baseline, threshold: cutoff(at: latest.date), steps: steps)
            status = runs.contains { $0.end == latest.date + 60 } ? .spike(hr: latest.bpm) : .calm
        } else { status = .unknown }
        var buckets: [Date: (Double, Int)] = [:]
        for p in allReadings.perMinute {
            if personal && baseline.mean[cal.component(.hour, from: p.date)] == nil { continue }
            let b = Date(timeIntervalSinceReferenceDate: (p.date.timeIntervalSinceReferenceDate / 1800).rounded(.down) * 1800)
            let v = buckets[b] ?? (0, 0)
            buckets[b] = (v.0 + baseline.z(p), v.1 + 1)
        }
        let series = buckets.map { AppModel.StressPoint(time: $0.key, level: max(-3, min(3, $0.value.0 / Double($0.value.1)))) }
            .sorted { $0.time < $1.time }
        let calmHistory = completed.compactMap { e -> AppModel.CalmMoment? in
            guard let a = activity(for: e) else { return nil }
            let before = allReadings.mean(in: DateInterval(start: e.start.addingTimeInterval(-3600), end: e.start))
            let after = allReadings.mean(in: DateInterval(start: e.start, end: e.end.addingTimeInterval(3600)))
            let drop = before.flatMap { b in after.map { (b - $0) / b } }
            return AppModel.CalmMoment(event: e, activity: a, drop: drop)
        }.sorted { $0.event.start > $1.event.start }
        let stressMoments = pastMeetings.filter(\.isStressMoment)
        let trend = AppModel.Trend(restingHR: resting, hrv: hrv,
                      sleepHours: nights.map { ($0.key, $0.value / 60) }.sorted { $0.0 < $1.0 }, latestSpO2: oxygen)

        let stressors = scores.filter(\.isStressor)
        let flagged = snap.events.compactMap { event -> AppModel.Flagged? in
            guard !stressors.isEmpty, event.start > t, event.start <= t + 7 * 86400 else { return nil }
            let factors = snap.factorsOf(event)
            return stressors.first { factors.contains($0.factor) }.map { AppModel.Flagged(event: event, factor: $0.factor) }
        }
        let plan = planWeek(flagged: flagged.map { ($0.event, $0.factor) }, events: snap.events,
                            factorsOf: { snap.factorsOf($0) })
        return Self(snapshot: snap, latest: latest, steps: stepTotal, meetings: meetings, status: status,
                    series: series, calm: calmHistory, past: pastMeetings, stress: stressMoments,
                    trend: trend, flagged: flagged, plan: plan)
    }
}
