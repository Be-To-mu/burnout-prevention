import Testing
import Foundation
@testable import BurnoutCore

@Test func thresholdAdapts() {
    var t = StressThreshold(); t.apply(.very, observedZ: 1.6); #expect(t.z == 1.8)
    t.apply(.notReally, observedZ: 2.5); #expect(t.z == 2.0)
    #expect(t.effective(sleptHours: 7.0, interrupted: true) == 1.7)
    #expect(t.effective(sleptHours: 5.5) == 1.7); #expect(t.effective(sleptHours: 7.5) == 2.0); #expect(t.effective(sleptHours: nil) == 2.0)
}

@Test func thresholdBounds() {
    var t = StressThreshold(); for _ in 0..<20 { t.apply(.very, observedZ: 0) }; #expect(t.z == 1.2)
    for _ in 0..<20 { t.apply(.notReally, observedZ: 9) }; #expect(t.z == 3.5)
}

@Test func spikeNeedsFiveMinutes() {
    let b = Baseline(mean: [10: 66], sd: [10: 4])
    let four = (0..<4).map { HRPoint(date: at(0, 10, $0), bpm: 80) }  // z = 3.5
    let five = (0..<5).map { HRPoint(date: at(0, 10, $0), bpm: 80) }
    #expect(!isSpike(hr: four, baseline: b, threshold: 2, calendar: testCal))
    #expect(isSpike(hr: five, baseline: b, threshold: 2, calendar: testCal))
}

@Test func baselineIgnoresMeetingsAndActivity() {
    let hr = (0..<60).map { HRPoint(date: at(0, 10, $0), bpm: $0 < 30 ? 64 : 100) }
    let b = learnBaseline(hr: hr, steps: [], busy: [ev("m", "Review", 10, 30, 11, 0)], calendar: testCal)
    #expect(b.mean[10] == 64)
}

@Test func missingReadingsBreakASpike() {
    let hr = [HRPoint(date: at(0, 10, 0), bpm: 90), HRPoint(date: at(0, 11, 0), bpm: 90)]
    #expect(!isSpike(hr: hr, baseline: Baseline(mean: [10: 66], sd: [10: 4]), threshold: 2, calendar: testCal))
}

@Test func shortSleepLowersThresholdButMovementStillBreaksASpike() {
    let b = Baseline(mean: [10: 66], sd: [10: 4])
    let hr = [0, 5].map { HRPoint(date: at(0, 10, $0), bpm: 73) }
    let threshold = StressThreshold()
    #expect(!isSpike(hr: hr, baseline: b, threshold: threshold.z, calendar: testCal))
    let low = threshold.effective(sleptHours: 5)
    #expect(isSpike(hr: hr, baseline: b, threshold: low, calendar: testCal))
    #expect(!isSpike(hr: hr, baseline: b, threshold: low, steps: [(at(0, 10, 0), 1500)], calendar: testCal))
}

@Test func unsortedBaselineSkipsOverlappingIntervalsAndInvalidReadings() {
    let events = [ev("a", "Planning", 10, 0, 10, 30), ev("b", "Review", 10, 20, 10, 40)]
    let points = [0, 20, 40, 42, 46, 48].map { HRPoint(date: at(0, 10, $0), bpm: $0 > 40 ? 65 : 95) }
    let invalid = HRPoint(date: at(0, 10, 50), bpm: .nan)
    let baseline = learnBaseline(hr: [invalid] + points.reversed(), steps: [], busy: events, calendar: testCal)
    #expect(baseline.mean[10] == 65)
}
