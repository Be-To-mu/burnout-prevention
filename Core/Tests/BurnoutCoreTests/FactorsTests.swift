import Testing
import Foundation
@testable import BurnoutCore

@Test func backToBackAndHeavyDay() {
    let a = ev("a", "Standup", 9, 0, 9, 30), b = ev("b", "Client demo", 9, 35, 10, 30)
    let f = factors(for: b, in: [a, b], groupOf: { _ in 1 }, calendar: testCal)
    #expect(f.contains(.backToBack)); #expect(!f.contains(.heavyDay)); #expect(f.contains(.group(1)))
    #expect(!factors(for: a, in: [a, b], groupOf: { _ in 1 }, calendar: testCal).contains(.backToBack))
}

@Test func heavyDayAt240Minutes() {
    let evs = [ev("a", "Workshop", 9, 0, 12, 0), ev("b", "Review", 13, 0, 14, 0)]
    #expect(!factors(for: evs[0], in: evs, groupOf: { _ in nil }, calendar: testCal).contains(.heavyDay))
    #expect(factors(for: evs[1], in: evs, groupOf: { _ in nil }, calendar: testCal).contains(.heavyDay))
}

@Test func peopleDomainsTopics() {
    let e = ev("c", "Budget review", 14, 0, 15, 30, notes: "Q3 budget forecast",
               attendees: ["jan@acme.com", "burnouttest53@gmail.com"])
    let f = factors(for: e, in: [e], groupOf: { _ in nil }, calendar: testCal)
    #expect(f.isSuperset(of: [.person("jan@acme.com"), .domain("acme.com"), .topic("budget"), .longMeeting, .hourBand("afternoon")]))
    #expect(!f.contains(.person("burnouttest53@gmail.com")))
    #expect(!f.contains(.domain("gmail.com")))
}

@Test func activityKeywords() {
    #expect(activity(for: ev("w", "Lunch walk", 12, 0, 12, 30)) == .walk)
    #expect(activity(for: ev("m", "Movie night", 20, 0, 22, 0)) == .movie)
    #expect(activity(for: ev("d", "Client demo", 10, 0, 11, 0)) == nil)
    #expect(activity(for: ev("p", "Pitch walkthrough for Globex", 10, 0, 11, 0)) == nil)
    #expect(activity(for: ev("y", "Morning meditation", 7, 0, 7, 20)) == .yoga)
    #expect(activity(for: ev("l", "Lunch break", 12, 0, 12, 45)) == .lunchBreak)
}

@Test func activitiesHaveNoMeetingFactors() {
    let w = ev("w", "Walk", 12, 0, 12, 30)
    #expect(factors(for: w, in: [w], groupOf: { _ in 3 }, calendar: testCal).isEmpty)
}

@Test func factorLabels() {
    #expect(Factor.person("jan@acme.com").label == "meetings with jan@acme.com")
    #expect(Factor.backToBack.label == "back-to-back meetings")
}

@Test func adjacentMeetingAcrossMidnightDoesNotInflateDayLoad() {
    let overnight = ev("a", "Workshop", 19, 0, 23, 55)
    let first = ev("b", "Review", 0, 5, 0, 30, day: 1)
    let later = ev("c", "Planning", 9, 0, 14, 0, day: 1)
    let result = factors(for: first, in: [later, first, overnight], groupOf: { _ in nil }, calendar: testCal)
    #expect(result.contains(.backToBack))
    #expect(!result.contains(.heavyDay))
}
