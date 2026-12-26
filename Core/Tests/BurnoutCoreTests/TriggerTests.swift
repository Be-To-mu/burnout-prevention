import Foundation
import Testing
@testable import BurnoutCore

/// Occurrences are given to learnTriggers in time order, so the date doesn't matter here.
private func occ(_ key: String, _ people: Set<String>, peaked: Bool) -> MeetingOccurrence {
    MeetingOccurrence(key: key, title: key.capitalized, start: .distantPast, people: people, peaked: peaked)
}
private func flags(_ r: [TriggerFlags], _ s: TriggerSubject) -> TriggerFlags? { r.first { $0.subject == s } }

@Test func firstStressfulMeetingFlagsMeetingAndEveryone() {
    let r = learnTriggers([occ("review", ["jan@x.com", "kim@x.com"], peaked: true)])
    #expect(flags(r, .meeting("review"))?.flags == 1)
    #expect(flags(r, .person("jan@x.com"))?.flags == 1)
    #expect(flags(r, .person("kim@x.com"))?.flags == 1)
    #expect(r.allSatisfy { !$0.isTrigger })
}

@Test func personFollowedAcrossTwoMeetingsIsTheTrigger() {
    let r = learnTriggers([occ("review", ["jan@x.com", "kim@x.com"], peaked: true),
                           occ("planning", ["jan@x.com"], peaked: true),
                           occ("review", ["jan@x.com", "kim@x.com"], peaked: true)])
    let jan = flags(r, .person("jan@x.com"))!
    #expect(jan.flags == 3 && jan.meetings == 2 && jan.isTrigger)
    #expect(jan.peaked == 3 && jan.seen == 3)
    #expect(flags(r, .person("kim@x.com"))?.flags == 2)
    // Review reached only 2 flags; and Jan is the trigger anyway.
    #expect(flags(r, .meeting("review"))?.isTrigger == false)
    #expect(r.first?.subject == .person("jan@x.com"))   // triggers first
}

@Test func oneRecurringMeetingMakesTheMeetingTheTriggerNotItsPeople() {
    let r = learnTriggers((0..<3).map { _ in occ("standup", ["jan@x.com", "kim@x.com"], peaked: true) })
    #expect(flags(r, .meeting("standup"))?.isTrigger == true)
    let jan = flags(r, .person("jan@x.com"))!
    #expect(jan.flags == 3 && jan.meetings == 1 && !jan.isTrigger)
}

@Test func badgeNeverShowsMoreFlagsThanTheTarget() {
    func standups(_ n: Int) -> [TriggerFlags] {
        learnTriggers((0..<n).map { _ in occ("standup", ["jan@x.com"], peaked: true) })
    }
    let badges = (1...4).map { flags(standups($0), .person("jan@x.com"))?.badge }
    #expect(badges == ["1 of 3 flags", "2 of 3 flags", "3 flags", "4 flags"])
    #expect(flags(standups(4), .meeting("standup"))?.badge == "Trigger")
}

@Test func meetingIsNotTheTriggerWhenOneOfItsPeopleIs() {
    let r = learnTriggers([occ("standup", ["jan@x.com"], peaked: true),
                           occ("standup", ["jan@x.com"], peaked: true),
                           occ("lunch", ["jan@x.com"], peaked: true),
                           occ("standup", ["jan@x.com"], peaked: true)])
    #expect(flags(r, .person("jan@x.com"))?.isTrigger == true)
    #expect(flags(r, .meeting("standup"))?.flags == 3)
    #expect(flags(r, .meeting("standup"))?.isTrigger == false)
}

@Test func threeCalmSightingsRemoveOneFlagDownToZero() {
    var o = [occ("review", ["jan@x.com"], peaked: true), occ("planning", ["jan@x.com"], peaked: true)]
    o += (0..<2).map { _ in occ("coffee", ["jan@x.com"], peaked: false) }
    #expect(flags(learnTriggers(o), .person("jan@x.com"))?.flags == 2)   // 2 calm: not yet
    o.append(occ("coffee", ["jan@x.com"], peaked: false))
    #expect(flags(learnTriggers(o), .person("jan@x.com"))?.flags == 1)   // 3 calm: one off
    o += (0..<6).map { _ in occ("coffee", ["jan@x.com"], peaked: false) }
    let jan = flags(learnTriggers(o), .person("jan@x.com"))!
    #expect(jan.flags == 0 && jan.meetings == 0)                         // never below 0
    #expect(jan.peaked == 2 && jan.seen == 11)
}

@Test func stressfulSightingRestartsTheCalmCount() {
    let o = [occ("review", ["jan@x.com"], peaked: true),
             occ("coffee", ["jan@x.com"], peaked: false), occ("coffee", ["jan@x.com"], peaked: false),
             occ("review", ["jan@x.com"], peaked: true),
             occ("coffee", ["jan@x.com"], peaked: false)]
    #expect(flags(learnTriggers(o), .person("jan@x.com"))?.flags == 2)
}

@Test func occurrencesFromTheTimeline() {
    let day = testCal.date(from: DateComponents(year: 2026, month: 12, day: 7))!
    func t(_ h: Int, _ m: Int) -> Date { day.addingTimeInterval(Double(h * 3600 + m * 60)) }
    let peak = TimelinePeak(time: t(10, 20), level: 1.2)
    let events = [
        CalEvent(id: "a", title: "Review", notes: "", start: t(10, 0), end: t(11, 0), organizerEmail: "Jan@x.com",
                 organizerIsSelf: false, attendeeEmails: [selfEmail, "kim@x.com", "room-2@resource.calendar.google.com"],
                 isOnline: false, calendarID: "c"),
        CalEvent(id: "b", title: "Review", notes: "", start: t(14, 0), end: t(15, 0), organizerEmail: nil,
                 organizerIsSelf: true, attendeeEmails: ["kim@x.com"], isOnline: false, calendarID: "c"),
        CalEvent(id: "c", title: "Walk", notes: "", start: t(16, 0), end: t(16, 30), organizerEmail: nil,
                 organizerIsSelf: true, attendeeEmails: [], isOnline: false, calendarID: "c"),
    ]
    let o = meetingOccurrences(events, peaks: [peak], groups: ["a": 4, "b": 4], answers: [:])
    #expect(o.count == 2)                                   // the walk is downtime
    #expect(o[0].key == "group 4" && o[1].key == "group 4") // similar meetings are one meeting
    #expect(o[0].people == ["jan@x.com", "kim@x.com"])      // not me, not the room
    #expect(o[0].peaked && !o[1].peaked)
    // "Not really" overrides the peak.
    #expect(meetingOccurrences(events, peaks: [peak], groups: [:], answers: ["a": .notReally])[0].peaked == false)
    #expect(meetingOccurrences(events, peaks: [peak], groups: [:], answers: [:])[0].key == "review")
}
