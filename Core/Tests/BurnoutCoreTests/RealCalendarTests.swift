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
    var byGroup: [Int: [String]] = [:]
    for e in evs { if let id = g[e.id] { byGroup[id, default: []].append(e.title) } }
    for (k, v) in byGroup.sorted(by: { $0.key < $1.key }) where v.count > 1 { print("GROUP", k, v) }
    print("GROUPS", byGroup.count, "of", g.count)
    let demo = evs.filter { $0.title.contains("Client demo") || $0.title.contains("Product walkthrough –") || $0.title.contains("Integration preview") }
    #expect(Set(demo.map { g[$0.id] }).count == 1)
}
