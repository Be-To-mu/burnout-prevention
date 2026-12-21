import Foundation
import Testing
@testable import Burnout

struct WeeklyRhythmTests {
    @Test func groupsObservedBucketsAcrossDaylightSavingTime() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        func local(_ day: Int, _ hour: Int = 0) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour))!
        }
        let now = local(10, 9)
        let points: [AppModel.StressPoint] = [
            .init(time: now, level: 0),
            .init(time: local(9), level: 2),
            .init(time: local(8, 23), level: -2),
            .init(time: local(8, 1), level: 1),
            .init(time: local(4), level: -1),
            .init(time: local(3, 23), level: 2),
            .init(time: local(10, 10), level: -2),
            .init(time: local(7), level: .nan),
            .init(time: local(8, 8), level: .infinity),
        ]
        let days = WeeklyRhythm(points: points, now: now, calendar: calendar).days
        #expect(days.map(\.date) == (4...10).map { local($0) })
        #expect(days.map(\.count) == [1, 0, 0, 0, 2, 1, 1])
        #expect(days.map(\.level) == [-1, nil, nil, nil, -0.5, 2, 0])
        #expect(days.map(\.lowerQuartile) == [-1, nil, nil, nil, -1.25, 2, 0])
        #expect(days.map(\.upperQuartile) == [-1, nil, nil, nil, 0.25, 2, 0])
        #expect(days.map(\.belowUsualCount) == [1, 0, 0, 0, 1, 0, 0])
    }
}
