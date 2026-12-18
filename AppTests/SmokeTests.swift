import XCTest
@testable import Burnout

final class AppSmokeTests: XCTestCase { func testLaunches() {} }

final class PresentationTests: XCTestCase {
    @MainActor
    func testOnboardingPicksReplaceDemoFavouritesAndPersist() throws {
        let suite = UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = ActivityLibrary(defaults: defaults)
        let yoga = try XCTUnwrap(CalmingActivity.catalog.first { $0.id == "yoga" })

        library.finishOnboarding(with: [])
        XCTAssertEqual(library.liked, ["walk", "movie"])
        library.finishOnboarding(with: [yoga])
        let reopened = ActivityLibrary(defaults: defaults)
        XCTAssertEqual(reopened.added, [yoga])
        XCTAssertEqual(reopened.liked, [yoga.id])
    }

    func testCalendarHoursDistinguishMorningFromAfternoon() throws {
        let morning = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 2)))
        let afternoon = try XCTUnwrap(Calendar.current.date(byAdding: .hour, value: 12, to: morning))
        XCTAssertNotEqual(morning.time, afternoon.time)
        XCTAssertNotEqual(morning.short, afternoon.short)
    }
}
