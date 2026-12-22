import Foundation
import Testing
@testable import Burnout

struct StressWeekTests {
    @Test func clipsAndUnionsMeetingsAndFindsDistinctPeaks() throws {
        let start = Calendar.current.startOfDay(for: Date()) + 8 * 3600
        let points = [0, 1, 1, 0, 2, 1, 3].enumerated().map {
            AppModel.StressPoint(time: start + Double($0.offset) * 1800, level: Double($0.element))
        }
        let week = StressWeek(points: points.reversed(), meetings: [
            DateInterval(start: start - 3600, end: start + 1800),
            DateInterval(start: start + 5400, end: start + 8100),
            DateInterval(start: start + 7200, end: start + 12000)
        ], now: start + 9000)
        let day = try #require(week.days.last)
        #expect(week.days.count == 7)
        #expect(day.load == 5400)
        #expect(day.peaks == [points[1], points[4]])
        #expect(day.overlaps(points[1]) == false)
        #expect(day.overlaps(points[4]) == true)
        #expect(day.high == points[4])
        #expect(week.days.first?.load == 0)
    }

    @Test func unavailableDataDoesNotBecomeZero() {
        let week = StressWeek(points: [], meetings: nil, now: Date())
        #expect(week.days.allSatisfy { $0.high == nil && $0.load == nil && $0.peaks.isEmpty })
    }
}
