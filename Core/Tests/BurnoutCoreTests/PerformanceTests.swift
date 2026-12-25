import Foundation
import Testing
@testable import BurnoutCore

/// Reproducible synthetic workload. No live calendar, health store or model downloads.
@Test func fourWeekAnalysis() {
    let titles = ["Standup", "Planning", "Budget", "Design", "Support", "Walk"]
    let events = (0..<28).flatMap { day in
        titles.enumerated().map { index, title in
            ev("\(day)-\(index)", title, 9 + index, 0, 9 + index, 45, day: day,
               notes: "Weekly \(title) with the team", attendees: ["person\(index)@example.test"])
        }
    }
    var points: [HRPoint] = []
    for i in 0..<8064 {
        points.append(HRPoint(date: day0.addingTimeInterval(Double(i * 300)), bpm: Double(60 + i % 11)))
    }
    var steps: [(Date, Double)] = []
    for i in 0..<2688 {
        steps.append((day0.addingTimeInterval(Double(i * 900)), i % 9 == 0 ? 450.0 : 30.0))
    }
    let clock = ContinuousClock()
    let benchmark = ProcessInfo.processInfo.environment["DOULA_BENCHMARK"] == "1"
    for _ in 0..<(benchmark ? 6 : 1) {
        let start = clock.now
        let groups = groupEvents(events, embedder: FakeEmbedder(table: [:]))
        let grouped = clock.now
        let baseline = learnBaseline(hr: points, steps: steps, busy: events, calendar: testCal)
        let learned = clock.now
        let scores = learnFactors(events: events, factorsOf: { event in
            factors(for: event, in: events, groupOf: { groups[$0] }, calendar: testCal)
        }, hr: points, baseline: baseline, confirmations: [], calendar: testCal)
        let recovery = learnRecovery(events: events, hr: points, sleep: [], calendar: testCal)
        let end = clock.now
        #expect(groups.count == 140)
        #expect(baseline.mean.count == 24)
        #expect(!scores.isEmpty)
        #expect(recovery.map(\.activity) == [.walk])
        if benchmark {
            print("Synthetic analysis: total \(end - start), groups \(grouped - start), baseline \(learned - grouped), learning \(end - learned)")
        }
    }
}
