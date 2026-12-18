import Testing
import Foundation
@testable import BurnoutCore

private let jan = "jan@acme.com"
private func score(_ f: Factor, stressor: Bool = true, strength: Double = 1) -> FactorScore {
    FactorScore(factor: f, lift: 0.28, coefficient: 0.2, confirmedShare: 0.8, confirmedCount: 4, answeredCount: 5,
                samples: 6, isStressor: stressor, strength: strength)
}
private func fOf(_ evs: [CalEvent]) -> (CalEvent) -> Set<Factor> { { factors(for: $0, in: evs, groupOf: { _ in nil }, calendar: testCal) } }

// Monday day 0: current demo with Jan at 10:00. Wed (day 2) and Thu (day 3) have Jan meetings; Thu is busier.
private func week() -> [CalEvent] {
    [ev("now", "Client demo", 10, 0, 11, 0, attendees: [jan]),
     ev("wed", "Client demo – Acme", 14, 0, 15, 0, day: 2, attendees: [jan]),
     ev("thu", "Pitch walkthrough", 11, 0, 12, 0, day: 3, organizer: jan, own: false, attendees: [jan]),
     ev("thu2", "Standup", 9, 0, 10, 0, day: 3), ev("thu3", "Planning", 13, 0, 15, 0, day: 3),
     ev("other", "Dentist", 9, 0, 10, 0, day: 2)]
}

@Test func picksBusiestDayAmongSharedStrongestFactor() {
    let evs = week()
    let p = proposeMove(after: evs[0], at: at(0, 11, 2), events: evs, factorsOf: fOf(evs), scores: [score(.person(jan))], calendar: testCal)
    #expect(p?.eventID == "thu"); #expect(p?.sharedFactor == .person(jan))
}

@Test func ownVsAsk() {
    let evs = week()
    let p = proposeMove(after: evs[0], at: at(0, 11, 2), events: evs, factorsOf: fOf(evs), scores: [score(.person(jan))], calendar: testCal)!
    #expect(p.mode == .ask); #expect(p.organizerEmail == jan)
    let evs2 = evs.filter { $0.id != "thu2" && $0.id != "thu3" }
    let p2 = proposeMove(after: evs2[0], at: at(0, 11, 2), events: evs2, factorsOf: fOf(evs2), scores: [score(.person(jan))], calendar: testCal)!
    #expect(p2.eventID == "wed"); #expect(p2.mode == .own)
}

@Test func slotNextWeekWorkingHoursSameLength() {
    var evs = week()
    evs.append(ev("nm", "Busy", 9, 0, 11, 0, day: 7))           // next Monday 09–11 busy
    let p = proposeMove(after: evs[0], at: at(0, 11, 2), events: evs, factorsOf: fOf(evs), scores: [score(.person(jan))], calendar: testCal)!
    #expect(p.slot == DateInterval(start: at(7, 11, 15), end: at(7, 12, 15)))   // 15 min clear after the 09–11 meeting
}

@Test func skipsNextWeekDaysWithSameFactor() {
    var evs = week()
    evs.append(ev("nmj", "Jan 1:1", 16, 0, 16, 30, day: 7, attendees: [jan]))  // next Monday already has Jan
    let p = proposeMove(after: evs[0], at: at(0, 11, 2), events: evs, factorsOf: fOf(evs), scores: [score(.person(jan))], calendar: testCal)!
    #expect(p.slot?.start == at(8, 9, 0))
}

@Test func noFreeSlotGivesNilSlot() {
    var evs = week()
    for d in 7..<12 { evs.append(ev("full\(d)", "Offsite", 9, 0, 17, 0, day: d)) }
    let p = proposeMove(after: evs[0], at: at(0, 11, 2), events: evs, factorsOf: fOf(evs), scores: [score(.person(jan))], calendar: testCal)
    #expect(p != nil); #expect(p?.slot == nil)
}

@Test func noStressorNoProposal() {
    let evs = week()
    #expect(proposeMove(after: evs[0], at: at(0, 11, 2), events: evs, factorsOf: fOf(evs),
                        scores: [score(.person(jan), stressor: false)], calendar: testCal) == nil)
}

@Test func currentEventRules() {
    let evs = week()
    #expect(currentEvent(at: at(0, 10, 30), events: evs)?.id == "now")
    #expect(currentEvent(at: at(0, 11, 25), events: evs)?.id == "now")
    #expect(currentEvent(at: at(0, 11, 45), events: evs) == nil)
    #expect(currentEvent(at: at(0, 12, 10), events: [ev("w", "Walk", 12, 0, 12, 30)]) == nil)
}

@Test func fallbackPrep15Recover20WhereFree() {
    let evs = [ev("a", "Review", 10, 0, 11, 0), ev("b", "Standup", 9, 30, 9, 50)]
    let f = proposeFallback(for: evs[0], events: evs)
    #expect(f.prep == nil)
    #expect(f.recover == DateInterval(start: at(0, 11, 0), end: at(0, 11, 20)))
}

@Test func downtimeUsesTopActivityInFirst30MinGap() {
    let evs = [ev("a", "Review", 11, 0, 12, 0), ev("b", "Sync", 12, 15, 13, 0)]
    let rec = [RecoveryScore(activity: .walk, drop: 0.15, samples: 5, sleepBonusMinutes: 10)]
    let d = proposeDowntime(at: at(0, 10, 50), events: evs, recovery: rec, calendar: testCal)
    #expect(d == DowntimeProposal(activity: .walk, slot: DateInterval(start: at(0, 13, 0), duration: 1800)))
    #expect(proposeDowntime(at: at(0, 10, 0), events: evs, recovery: [], calendar: testCal) == nil)
}

@Test func explanationNamesFactorNotTitle() {
    let evs = week()
    let s = explanation(for: evs[0], factorsOf: fOf(evs), scores: [score(.person(jan))])!
    #expect(s == "A pattern in meetings with jan@acme.com: +28% heart rate across 6 meetings. You called 4 of 5 very stressful.")
}

@Test func sameDayPrefersTheBackToBackOne() {
    let evs = [week()[0], ev("fri1", "Client demo – rehearsal", 13, 0, 14, 0, day: 4, attendees: [jan]),
            ev("fri2", "Client demo – rehearsal", 14, 0, 15, 0, day: 4, attendees: [jan])]
    let p = proposeMove(after: evs[0], at: at(0, 11, 2), events: evs, factorsOf: fOf(evs), scores: [score(.person(jan))], calendar: testCal)
    #expect(p?.eventID == "fri2")
}

// Friday (day 4) 13:00 and 14:00 back-to-back stressful demos, plus a Wednesday one.
private func adjacentWeek() -> [CalEvent] {
    [ev("wed", "Client demo – pilot", 15, 0, 15, 45, day: 2, attendees: [jan]),
     ev("fri1", "Client demo – rehearsal", 13, 0, 14, 0, day: 4, attendees: [jan]),
     ev("fri2", "Client demo – rehearsal", 14, 0, 15, 0, day: 4, attendees: [jan])]
}

@Test func adjacentPairMovesOnlyTheLaterOne() {
    let evs = adjacentWeek()
    let plan = planWeek(flagged: evs.map { ($0, .person(jan)) }, events: evs, factorsOf: fOf(evs), calendar: testCal)
    #expect(plan["fri1"] == .staysBecauseNeighbourMoves("Client demo – rehearsal"))
    guard case .move(let p2)? = plan["fri2"], case .move(let pw)? = plan["wed"] else { Issue.record("expected moves"); return }
    #expect(p2.slot != nil && pw.slot != nil)
    #expect(p2.slot != pw.slot)                                                  // never the same slot
    #expect(!testCal.isDate(p2.slot!.start, inSameDayAs: pw.slot!.start))       // nor the same day (shared factor)
}

@Test func movedSlotKeepsFifteenMinutesClear() {
    var evs = adjacentWeek()
    evs.append(ev("nm", "Standup", 9, 0, 9, 30, day: 7))   // next Monday 09:00–09:30
    let p = moveProposal(for: evs[2], sharing: .person(jan), events: evs, factorsOf: fOf(evs), calendar: testCal)
    #expect(p.slot?.start == at(7, 9, 45))                  // not 09:30, which would be back-to-back again
}

@Test func moveProtectsExistingDowntime() {
    let events = week() + [ev("walk", "Walk", 9, 0, 9, 30, day: 7)]
    let p = moveProposal(for: events[1], sharing: .person(jan), events: events, factorsOf: fOf(events), calendar: testCal)
    #expect(p.slot?.start == at(7, 9, 45))
}

@Test func neighboursOnlyStayForAnActualMove() {
    let flagged = Array(adjacentWeek().suffix(2)) + [ev("fri3", "Third", 15, 0, 16, 0, day: 4, attendees: [jan])]
    let plan = planWeek(flagged: flagged.map { ($0, .person(jan)) }, events: flagged, factorsOf: fOf(flagged), calendar: testCal)
    guard case .move(let p)? = plan["fri2"] else { Issue.record("middle meeting must move"); return }
    #expect(p.slot != nil)
    let full = flagged + (7...11).map { ev("full\($0)", "Offsite", 9, 0, 17, 0, day: $0) }
    let noRoom = planWeek(flagged: flagged.map { ($0, .person(jan)) }, events: full, factorsOf: fOf(full), calendar: testCal)
    for f in flagged {
        if case .staysBecauseNeighbourMoves = noRoom[f.id] { Issue.record("no meetings can move") }
    }
}
