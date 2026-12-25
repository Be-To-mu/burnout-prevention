import Testing
import Foundation
@testable import BurnoutCore

/// Three weeks: demos (half with Jan), reviews with Jan, standups without. Jan is the real cause.
func janFixture() -> (events: [CalEvent], hr: [HRPoint]) {
    var evs: [CalEvent] = []
    for d in 0..<21 where testCal.component(.weekday, from: at(d, 0, 0)) != 1 {
        evs.append(ev("st\(d)", "Standup", 9, 0, 9, 30, day: d))
        if d % 2 == 0 { evs.append(ev("dm\(d)", "Client demo", 11, 0, 12, 0, day: d, attendees: d % 4 == 0 ? ["jan@acme.com"] : ["kim@other.com"])) }
        if d % 3 == 0 { evs.append(ev("rv\(d)", "Budget review", 15, 0, 16, 0, day: d, attendees: ["jan@acme.com"])) }
    }
    var hr: [HRPoint] = []
    for d in 0..<21 {
        for m in stride(from: 7 * 60, to: 22 * 60, by: 5) {
            let t = at(d, m / 60, m % 60)
            var bpm = 66.0 + Double((d * 7 + m) % 5) - 2
            if let e = evs.first(where: { $0.interval.contains(t) }), e.attendeeEmails.contains("jan@acme.com") { bpm *= 1.28 }
            hr.append(HRPoint(date: t, bpm: bpm))
        }
    }
    return (evs, hr)
}

@Test func regressionFindsHiddenPerson() {
    let (evs, hr) = janFixture()
    let groups = ["Standup": 0, "Client demo": 1, "Budget review": 2]
    let fOf: (CalEvent) -> Set<Factor> = { factors(for: $0, in: evs, groupOf: { id in groups[evs.first { $0.id == id }!.title] }, calendar: testCal) }
    let b = learnBaseline(hr: hr, steps: [], busy: evs, calendar: testCal)
    let scores = learnFactors(events: evs, factorsOf: fOf, hr: hr, baseline: b, confirmations: [], calendar: testCal)
    let jan = scores.first { $0.factor == .person("jan@acme.com") }!
    let demo = scores.first { $0.factor == .group(1) }!
    #expect(jan.isStressor)
    #expect(jan.coefficient > demo.coefficient)
    #expect(scores.first?.factor == .person("jan@acme.com"))
}

@Test func confirmationsAloneMakeStressor() {
    let evs = (0..<3).map { ev("o\($0)", "Ops sync", 10, 0, 10, 30, day: $0) }
    let hr = (0..<3).flatMap { d in (0..<30).map { HRPoint(date: at(d, 10, $0), bpm: 66) } }
    let s = learnFactors(events: evs, factorsOf: { factors(for: $0, in: evs, groupOf: { _ in 4 }, calendar: testCal) }, hr: hr,
                         baseline: Baseline(mean: [10: 66], sd: [10: 4]),
                         confirmations: evs.map { Confirmation(eventID: $0.id, answer: .very) }, calendar: testCal)
    let g = s.first { $0.factor == .group(4) }!
    #expect(g.isStressor); #expect(g.confirmedShare == 1); #expect(g.samples == 3)
}

@Test func noHistoryNoStressors() {
    #expect(learnFactors(events: [], factorsOf: { _ in [] }, hr: [], baseline: Baseline(mean: [:], sd: [:]), confirmations: []).isEmpty)
    #expect(learnRecovery(events: [], hr: [], sleep: []).isEmpty)
}

@Test func recoveryRanksWalkOverMovie() {
    var evs: [CalEvent] = [], hr: [HRPoint] = []
    for d in 0..<4 {
        evs.append(ev("w\(d)", "Walk", 12, 0, 12, 30, day: d)); evs.append(ev("m\(d)", "Movie", 20, 0, 21, 0, day: d))
        for m in stride(from: 11 * 60, to: 14 * 60, by: 5) { hr.append(HRPoint(date: at(d, m / 60, m % 60), bpm: m < 12 * 60 ? 80 : 66)) }
        for m in stride(from: 19 * 60, to: 23 * 60, by: 5) { hr.append(HRPoint(date: at(d, m / 60, m % 60), bpm: m < 20 * 60 ? 80 : 78)) }
    }
    let r = learnRecovery(events: evs, hr: hr, sleep: [], calendar: testCal)
    #expect(r.map(\.activity) == [.walk, .movie]); #expect(r[0].samples == 4)
}

@Test func ridgeSolvesSimpleSystem() {
    let beta = ridge([[1, 0], [0, 1], [1, 1]], [2, 1, 3], lambda: 0.0001)
    #expect(abs(beta[0] - 2) < 0.01 && abs(beta[1] - 1) < 0.01)
}


@Test func longerSleepBreaksRecoveryTie() {
    let events = (0..<6).map { ev("a\($0)", $0 < 3 ? "Walk" : "Movie", 15, 0, 16, 0, day: $0) }
    let hr = events.flatMap { [HRPoint(date: $0.start - 60, bpm: 80), HRPoint(date: $0.start, bpm: 72)] }
    let sleep = (0..<6).map { SleepSegment(start: at($0, 23, 0), end: at($0 + 1, $0 < 3 ? 5 : 7, 0), stage: .core) }
    let scores = learnRecovery(events: events, hr: hr, sleep: sleep, calendar: testCal)
    #expect(scores.map(\.activity) == [.movie, .walk])
    #expect(abs((scores.first?.drop ?? 0) - 0.1) < 1e-9)
}

@Test func indexedHeartRateHandlesUnsortedSparseAndInvalidSamples() {
    let start = at(0, 9, 0)
    let readings = [HRPoint(date: start + 60, bpm: 92), HRPoint(date: start, bpm: 71),
                    HRPoint(date: start, bpm: 75), HRPoint(date: start, bpm: .nan),
                    HRPoint(date: start + 30, bpm: 0), HRPoint(date: start - 1, bpm: 111)]
    let index = HeartRateIndex(readings)
    #expect(index.mean(in: DateInterval(start: start, duration: 60)) == 73)
    #expect(index.mean(in: DateInterval(start: start + 1, duration: 59)) == nil)
    #expect(index.mean(in: DateInterval(start: start + 61, duration: 60)) == nil)
}
