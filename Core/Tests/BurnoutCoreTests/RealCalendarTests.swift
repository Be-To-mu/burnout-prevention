import Testing
import Foundation
@testable import BurnoutCore

/// Runs only when DEMO_TSV points at an export of the demo calendar (never committed).
@Test(.enabled(if: ProcessInfo.processInfo.environment["DEMO_TSV"] != nil))
func realDemoCalendarGroups() throws {
    let f = DateFormatter(); f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"; f.timeZone = .gmt
    let rows = try String(contentsOfFile: ProcessInfo.processInfo.environment["DEMO_TSV"]!, encoding: .utf8).split(separator: "\n")
    let evs: [CalEvent] = rows.map { r in
        let c = r.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        return CalEvent(id: c[0], title: c[1], notes: c[6].replacingOccurrences(of: "\\n", with: "\n"), start: f.date(from: c[2])!, end: f.date(from: c[3])!,
                        organizerEmail: c[4].isEmpty ? nil : c[4], organizerIsSelf: true,
                        attendeeEmails: c[5].split(separator: ",").map(String.init), isOnline: false, calendarID: "demo")
    }
    let g = groupEvents(evs, embedder: NLTextEmbedder())
    let demo = evs.filter { $0.title.contains("Client demo") || $0.title.contains("Product walkthrough –") || $0.title.contains("Integration preview") }
    #expect(Set(demo.map { g[$0.id] }).count == 1)
}

/// Full chain on the real demo calendar: sample data → learn → spike during today's demo → proposal.
@Test(.enabled(if: ProcessInfo.processInfo.environment["DEMO_TSV"] != nil))
func realDemoCalendarProposal() throws {
    let f = DateFormatter(); f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"; f.timeZone = .gmt
    let rows = try String(contentsOfFile: ProcessInfo.processInfo.environment["DEMO_TSV"]!, encoding: .utf8).split(separator: "\n")
    let evs: [CalEvent] = rows.map { r in
        let c = r.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        return CalEvent(id: c[0], title: c[1], notes: c[6].replacingOccurrences(of: "\\n", with: "\n"), start: f.date(from: c[2])!, end: f.date(from: c[3])!,
                        organizerEmail: c[4].isEmpty ? nil : c[4], organizerIsSelf: true,
                        attendeeEmails: c[5].split(separator: ",").map(String.init).filter { $0 != selfEmail }, isOnline: false, calendarID: "demo")
    }
    var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "Europe/London")!
    let now = f.date(from: "20261128T142000Z")!
    let past = evs.filter { $0.start < now }
    let groups = groupEvents(evs, embedder: NLTextEmbedder())
    let fOf: (CalEvent) -> Set<Factor> = { factors(for: $0, in: evs, groupOf: { groups[$0] }, calendar: cal) }
    for pid in ProfileID.allCases {
        let profile = makeProfile(pid, events: past, groupOf: { groups[$0] })
        let b = generateSamples(events: past, profile: profile, from: now.addingTimeInterval(-28 * 86400), to: now, seed: 42, calendar: cal)
        let base = learnBaseline(hr: b.heartRate, steps: b.steps, busy: past, calendar: cal)
        let scores = learnFactors(events: past, factorsOf: fOf, hr: b.heartRate, baseline: base, confirmations: b.confirmations, calendar: cal)
        let rec = learnRecovery(events: past, hr: b.heartRate, sleep: b.sleep, calendar: cal)
        let cur = try #require(currentEvent(at: now, events: evs))
        #expect(!scores.isEmpty)
        let move = try #require(proposeMove(after: cur, at: now, events: evs, factorsOf: fOf, scores: scores, calendar: cal))
        #expect(move.eventID != cur.id)
        #expect(move.slot != nil)
        let downtime = try #require(proposeDowntime(at: now + 45 * 60, events: evs, recovery: rec, calendar: cal))
        #expect(downtime.activity == (pid == .walker ? .walk : .movie))
    }
}
