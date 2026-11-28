import Foundation
@testable import BurnoutCore

let testCal: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!; return c }()
/// Monday 23 Nov 2026
let day0 = testCal.date(from: DateComponents(year: 2026, month: 11, day: 23))!

func at(_ dayOffset: Int, _ h: Int, _ m: Int) -> Date {
    testCal.date(byAdding: DateComponents(day: dayOffset, hour: h, minute: m), to: day0)!
}

func ev(_ id: String, _ title: String, _ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int, day: Int = 0,
        notes: String = "", organizer: String? = nil, own: Bool = true, attendees: [String] = []) -> CalEvent {
    CalEvent(id: id, title: title, notes: notes, start: at(day, h1, m1), end: at(day, h2, m2),
             organizerEmail: organizer, organizerIsSelf: own, attendeeEmails: attendees,
             isOnline: false, calendarID: "demo")
}
