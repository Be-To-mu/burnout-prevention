import Testing
import Foundation
@testable import BurnoutCore

private func snap(_ evs: [CalEvent], written: Date = at(0, 9, 0)) -> Snapshot {
    Snapshot(written: written, events: evs, groups: [:], factorScores: [], recovery: [],
             baseline: Baseline(mean: [:], sd: [:]), threshold: StressThreshold(), profile: .walker, demoMode: true)
}
private let demo = ev("d", "Client demo", 10, 0, 11, 0)

@Test func spikeDuringEventIsPassive() {
    let c = compose(PushPayload(kind: .spike, hr: 104, at: at(0, 10, 20), profile: .walker), snapshot: snap([demo]))!
    #expect(c.title == "Noted"); #expect(c.body == "I'll check in after Client demo."); #expect(c.passive)
}

@Test func endEventAsksCheckIn() {
    let c = compose(PushPayload(kind: .endEvent, hr: 104, at: at(0, 11, 2), profile: .walker), snapshot: snap([demo]))!
    #expect(c.category == "CHECKIN"); #expect(c.title == "Client demo looked stressful. Was it?")
    #expect(c.userInfo["eventID"] == "d"); #expect(!c.passive)
}

@Test func spikeWithNoEventIsCheckIn() {
    let c = compose(PushPayload(kind: .spike, hr: 104, at: at(0, 15, 0), profile: .walker), snapshot: snap([demo]))!
    #expect(c.category == "CHECKIN"); #expect(c.title == "That looked stressful. Was it?"); #expect(c.userInfo["eventID"] == nil)
}

@Test func missingOrStaleSnapshotReturnsNil() throws {
    #expect(compose(PushPayload(kind: .spike, hr: 104, at: at(0, 10, 20), profile: .walker), snapshot: nil) == nil)
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
    try SnapshotStore.write(snap([demo], written: at(0, 9, 0)), to: url)
    #expect(SnapshotStore.read(from: url, now: at(1, 9, 0)) != nil)
    #expect(SnapshotStore.read(from: url, now: at(1, 10, 0)) == nil)
    try "garbage".write(to: url, atomically: true, encoding: .utf8)
    #expect(SnapshotStore.read(from: url, now: at(0, 10, 0)) == nil)
}

@Test func snapshotRoundTrip() throws {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
    var s = snap([demo]); s.factorScores = [FactorScore(factor: .person("jan@acme.com"), lift: 0.2, coefficient: 0.1,
        confirmedShare: nil, confirmedCount: 0, answeredCount: 0, samples: 3, isStressor: true, strength: 1)]
    try SnapshotStore.write(s, to: url)
    let r = try #require(SnapshotStore.read(from: url, now: at(0, 10, 0)))
    #expect(r.events == s.events); #expect(r.factorScores == s.factorScores)
}

@Test func pendingSpikesTakeOnce() {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
    PendingStore.appendSpike(eventID: "d", at: at(0, 10, 20), hr: 104, url: url)
    PendingStore.appendSpike(eventID: nil, at: at(0, 15, 0), hr: 98, url: url)
    #expect(PendingStore.takeAll(url: url).count == 2); #expect(PendingStore.takeAll(url: url).isEmpty)
}

@Test func payloadParsesLaptopKeys() {
    let p = PushPayload(userInfo: ["kind": "endEvent", "hr": 104, "at": "2026-11-23T10:02:00Z", "profile": "moviePerson"])
    #expect(p?.kind == .endEvent); #expect(p?.hr == 104); #expect(p?.profile == .moviePerson)
    #expect(PushPayload(userInfo: ["aps": [:]]) == nil)
}
