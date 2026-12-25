import Foundation
import Testing
@testable import BurnoutCore

@Suite struct MeetingAnalysisTests {
    let start = at(0, 10, 0)
    let baseline = Baseline(mean: [10: 60], sd: [10: 5])

    func analyze(_ minutes: [Double], duration: Double = 30, extra: [HRPoint] = [],
                 steps: [(Date, Double)] = []) -> MeetingEvidence {
        let hr = minutes.map { HRPoint(date: start + $0 * 60, bpm: 75) } + extra
        let analyzer = MeetingAnalyzer(readings: HeartRateIndex(hr), baseline: baseline, steps: steps, calendar: testCal)
        return analyzer.analyze(DateInterval(start: start, duration: duration * 60))
    }

    @Test func regularAndJitteredReadingsAgreeOnLift() throws {
        let cases: [([Double], MeetingEvidence.Elevation)] = [
            ((0..<30).map(Double.init), .sustained), ([0, 5, 10, 15, 20, 25], .sustained),
            ([27, 2, 8, 12, 17, 23.5], .sustained), ([0, 5.1, 10.2, 16, 22, 28], .repeated)
        ]
        for (minutes, elevation) in cases {
            let result = analyze(minutes)
            let lift = try #require(result.lift)
            let z = try #require(result.observedZ)
            #expect(abs(lift - 0.25) < 1e-10)
            #expect(abs(z - 3) < 1e-10)
            #expect(result.elevation == elevation)
        }
    }

    @Test func sparseElevationsCanOnlyPromptACheckIn() {
        for minutes: [Double] in [[19, 1, 9], [0, 10, 20], [0, 15, 30]] {
            let result = analyze(minutes, duration: minutes.last == 30 ? 45 : 30)
            #expect(result.elevation == .repeated)
            #expect(result.lift == nil && result.observedZ == nil)
        }
        #expect(analyze([0, 15.01, 30], duration: 45) == .insufficient)
    }

    @Test func unsupportedWindowsAndOutOfMeetingReadingsAreIgnored() {
        for minutes: [Double] in [[], [4], [0, 5], [0, 0, 0, 12, 12, 12], [0, 0.5, 15],
                                  [0, 1, 2, 3, 4, 5], [0, 5, 25, 29], [0, 4, 9], [16, 20, 25],
                                  [-2, -1, 0, 30, 31], [0, 15, 30]] {
            #expect(analyze(minutes) == .insufficient)
        }
        #expect(analyze([-3, -2, -1, 0, 1, 2, 3, 4], duration: 3) == .insufficient)
        let invalid = [Double.nan, .infinity, 0, -1].map { HRPoint(date: start + 600, bpm: $0) }
        #expect(analyze([0, 20], extra: invalid) == .insufficient)
    }

    @Test func movementAndLowerReadingsBreakRuns() {
        let low = HRPoint(date: start + 12 * 60, bpm: 60)
        #expect(analyze([0, 10, 20], extra: [low]).elevation == .none)
        #expect(analyze([0, 10, 20], steps: [(start + 300, 301)]) == .insufficient)
        #expect(analyze([0, 10, 20], steps: [(start - 900, 450)]).elevation == .repeated)
        #expect(analyze([0, 10, 20], steps: [(start + 300, 300)]).elevation == .repeated)
    }

    @Test func coverageExcludesMovingTimeAtBothEdges() {
        // The first six minutes and the last four are active. Even a reading
        // immediately after the walk cannot represent those minutes.
        let points: [Double] = [6, 11, 16, 21, 25]
        let result = analyze(points, steps: [(start - 9 * 60, 400), (start + 26 * 60, 400)])
        #expect(result.elevation == .repeated)
        #expect(result.lift == nil && result.observedZ == nil)
        let supported = analyze(points, steps: [(start - 9 * 60, 400)])
        #expect(supported.elevation == .sustained && supported.lift != nil)
    }

    @Test func aDenseDayCannotOutvoteSparseDays() throws {
        let sparse = [1, 2].map { HRPoint(date: at(-$0, 10, 0), bpm: 60) }
        let dense = (0..<60).map { HRPoint(date: at(0, 10, $0), bpm: 90) }
        let learned = learnBaseline(hr: sparse + dense, steps: [], busy: [], calendar: testCal)
        #expect(learned.mean[10] == 70)
        let spread = try #require(learned.sd[10])
        #expect(spread > 0 && spread.isFinite)
    }

    @Test func burstsAndDuplicateSourcesDoNotDominateTheEstimate() throws {
        let burst = (0..<60).map { HRPoint(date: start + 600 + Double($0), bpm: 120) }
        let rest = (0..<30).filter { $0 != 10 }.map { HRPoint(date: start + Double($0 * 60), bpm: 60) }
        let evidence = analyze([], extra: rest + burst + burst)
        #expect(evidence.elevation == .none)
        #expect(abs(try #require(evidence.lift) - 1.0 / 30) < 1e-10)
        #expect(evidence == analyze([], extra: (rest + burst).reversed()))
        #expect(learnBaseline(hr: burst, steps: [], busy: [], calendar: testCal).mean.isEmpty)
        let learned = learnBaseline(hr: rest + burst, steps: [], busy: [], calendar: testCal)
        #expect(learned.mean[10] == 62)
    }

    @Test func switchingCadenceMidMeetingPreservesTheTimeWeightedChange() throws {
        // Ten minutes at 75 bpm and ten at 60 bpm, with observations centred
        // in each time span. The first half is sampled five times as often.
        let rest = [12.5, 17.5].map { HRPoint(date: start + $0 * 60, bpm: 60) }
        let uniform = analyze([2.5, 7.5], duration: 20, extra: rest)
        let mixed = analyze([0.5, 1.5, 2.5, 3.5, 4.5, 5.5, 6.5, 7.5, 8.5, 9.5],
                            duration: 20, extra: rest)
        let first = try #require(uniform.lift)
        let second = try #require(mixed.lift)
        #expect(first == 0.125)
        #expect(abs(first - second) < 0.015)
    }

    @Test func hourlyBaselinesAndThresholdsFollowObservationTimeAcrossMidnight() throws {
        let evening = at(0, 23, 50)
        let interval = DateInterval(start: evening, duration: 20 * 60)
        let points = [0, 5, 10, 15].map { HRPoint(date: evening + Double($0 * 60), bpm: $0 < 10 ? 66 : 88) }
        let b = Baseline(mean: [23: 60, 0: 80], sd: [23: 3, 0: 4])
        let index = HeartRateIndex(points)
        let analyzer = MeetingAnalyzer(readings: index, baseline: b, calendar: testCal)
        let result = analyzer.analyze(interval)
        #expect(abs(try #require(result.lift) - 0.10) < 1e-10)
        #expect(result.observedZ == 2)
        #expect(result.elevation == .sustained)
        #expect(analyzer.analyze(interval) { $0 >= at(1, 0, 0) ? 2.5 : 2 }.elevation == .none)
        let missing = Baseline(mean: [23: 60], sd: [23: 3])
        #expect(MeetingAnalyzer(readings: index, baseline: missing, calendar: testCal).analyze(interval) == .insufficient)
    }

    @Test func personalBaselineNeedsDistinctDays() {
        let readings = HeartRateIndex([0, 10, 20].map { HRPoint(date: start + Double($0 * 60), bpm: 75) })
        let interval = DateInterval(start: start, duration: 1800)
        for days in 1...3 {
            let hr = (1...days).flatMap { d in [0, 5, 10].map { HRPoint(date: at(-d, 10, $0), bpm: 60) } }
            let learned = learnBaseline(hr: hr, steps: [], busy: [], calendar: testCal)
            let analyzer = MeetingAnalyzer(readings: readings, baseline: learned, minimumBaselineDays: 3, calendar: testCal)
            #expect(analyzer.analyze(interval).elevation == (days == 3 ? .repeated : .none))
        }
    }

    @Test func missingDataDoesNotBecomeZeroLiftOrDisableManualFeedback() throws {
        let events = (0..<3).map { ev("m\($0)", "Planning", 10, 0, 10, 30, day: $0) }
        let hr = events.map { HRPoint(date: $0.start, bpm: 125) }
        let answers = events.map { Confirmation(eventID: $0.id, answer: .very) }
        func scores(_ answers: [BurnoutCore.Confirmation]) -> [FactorScore] {
            learnFactors(events: events, factorsOf: { _ in [.online] }, hr: hr, baseline: baseline,
                         confirmations: answers, calendar: testCal)
        }
        #expect(scores([]).isEmpty)
        let confirmed = try #require(scores(answers).first)
        #expect(confirmed.lift == nil && confirmed.measuredCount == 0)
        #expect(confirmed.isStressor)
        let text = try #require(explanation(for: events[0], factorsOf: { _ in [.online] }, scores: [confirmed]))
        #expect(!text.contains("%") && text.contains("3 of 3"))
    }

    @Test func mixedAnswersAndMeasurementsKeepSeparateDenominators() throws {
        let events = (0..<5).map { ev("m\($0)", "Planning", 10, 0, 10, 30, day: $0) }
        let yes = events.map { BurnoutCore.Confirmation(eventID: $0.id, answer: .very) }
        func scores(_ answers: [BurnoutCore.Confirmation]) -> [FactorScore] {
            learnFactors(events: events, factorsOf: { _ in [.online] }, confirmations: answers,
                         liftFor: { $0.start < events[3].start ? 0.12 : nil })
        }
        let single = try #require(scores([yes[4]]).first)
        #expect(!single.isStressor)
        let combined = try #require(scores(yes).first)
        #expect(combined.isStressor && combined.measuredCount == 3 && combined.answeredCount == 5)
        let text = try #require(explanation(for: events[0], factorsOf: { _ in [.online] }, scores: [combined]))
        #expect(text.contains("12% heart rate across 3 meetings") && text.contains("5 of 5"))
    }
}
