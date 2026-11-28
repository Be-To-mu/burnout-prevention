import Testing
import Foundation
import NaturalLanguage
@testable import BurnoutCore

struct FakeEmbedder: TextEmbedder {
    var table: [String: [Double]]
    func vector(_ text: String) -> [Double]? {
        table.first { text.lowercased().hasPrefix($0.key.lowercased()) }?.value
    }
}

private func unit(_ angleDeg: Double) -> [Double] { let r = angleDeg * .pi / 180; return [cos(r), sin(r)] }

@Test func differentTitlesSimilarDescriptionsGroup() {
    let a = ev("a", "Client demo – Acme", 10, 0, 11, 0), b = ev("b", "Pitch walkthrough for Globex", 10, 0, 11, 0, day: 2)
    let g = groupEvents([a, b], embedder: FakeEmbedder(table: ["Client demo": unit(0), "Pitch walkthrough": unit(20)]))
    #expect(g["a"] != nil && g["a"] == g["b"])
}

@Test func sameOrganizerAddsBonus() {
    // cos(47°) ≈ 0.68 < 0.75 alone; +0.1 for same organiser joins them
    let emb = FakeEmbedder(table: ["Alpha": unit(0), "Beta": unit(47)])
    let a = ev("a", "Alpha", 9, 0, 10, 0), b = ev("b", "Beta", 9, 0, 10, 0, day: 1)
    #expect(groupEvents([a, b], embedder: emb)["a"] != groupEvents([a, b], embedder: emb)["b"])
    let a2 = ev("a", "Alpha", 9, 0, 10, 0, organizer: "jan@acme.com", own: false)
    let b2 = ev("b", "Beta", 9, 0, 10, 0, day: 1, organizer: "jan@acme.com", own: false)
    let g = groupEvents([a2, b2], embedder: emb)
    #expect(g["a"] == g["b"])
}

@Test func unrelatedStaySeparate() {
    let emb = FakeEmbedder(table: ["Dentist": unit(90), "Client demo": unit(0)])
    let g = groupEvents([ev("a", "Dentist", 9, 0, 10, 0), ev("b", "Client demo", 11, 0, 12, 0)], embedder: emb)
    #expect(g["a"] != g["b"])
}

@Test func nilEmbeddingFallsBackToTitleWords() {
    let emb = FakeEmbedder(table: [:])
    let g = groupEvents([ev("a", "Budget review Q3", 9, 0, 10, 0), ev("b", "Budget review Q4", 9, 0, 10, 0, day: 3),
                         ev("c", "Dentist", 9, 0, 10, 0, day: 4)], embedder: emb)
    #expect(g["a"] == g["b"]); #expect(g["a"] != g["c"])
}

@Test func activitiesNotGroupedAndIdsStable() {
    let emb = FakeEmbedder(table: ["Client demo": unit(0), "Standup": unit(90)])
    let g = groupEvents([ev("s", "Standup", 9, 0, 9, 15, day: 1), ev("d", "Client demo", 10, 0, 11, 0),
                         ev("w", "Walk", 12, 0, 12, 30)], embedder: emb)
    #expect(g["w"] == nil); #expect(g["d"] == 0); #expect(g["s"] == 1)
}

@Test(.enabled(if: NLEmbedding.sentenceEmbedding(for: .english) != nil))
func realEmbedderRanksDemoCloser() {
    let e = NLTextEmbedder()
    let a = e.vector("Client demo for Acme")!, b = e.vector("Product demo for investors")!, c = e.vector("Dentist appointment")!
    #expect(cosine(a, b) > cosine(a, c))
}

/// Mirrors the real demo calendar: most events share one template description, which must not glue them together.
@Test func sharedTemplateDescriptionIgnored() {
    let tmpl = "Synthetic sample for the Margin demo."
    let demoNotes = "Synthetic Burnout Prevention demo. Walk through the product prototype, present the customer rollout.\n\nJoin with Google Meet: https://meet.google.com/abc-defg-hij\n\nLearn more about Meet at: https://support.google.com/a/users/answer/9282720"
    var evs = (0..<8).map { ev("t\($0)", ["Vendor sync", "Finance sync", "QA review", "Sprint retro", "Support triage", "Roadmap kickoff", "Design handoff", "Budget check-in"][$0], 9, 0, 10, 0, day: $0, notes: tmpl) }
    evs += [ev("d1", "Client demo – rehearsal", 14, 0, 15, 0, day: 5, notes: demoNotes),
            ev("d2", "Integration preview – pilot", 15, 0, 15, 45, day: 9, notes: demoNotes)]
    // Embedder: identical text → identical vector; otherwise orthogonal-ish by hash.
    final class OneHot: TextEmbedder, @unchecked Sendable {
        var seen: [String] = []
        func vector(_ text: String) -> [Double]? {
            let i = seen.firstIndex(of: text) ?? { seen.append(text); return seen.count - 1 }()
            return (0..<32).map { $0 == i ? 1 : 0 }
        }
    }
    struct HashEmbedder: TextEmbedder { let o = OneHot(); func vector(_ t: String) -> [Double]? { o.vector(t) } }
    let g = groupEvents(evs, embedder: HashEmbedder())
    #expect(Set((0..<8).map { g["t\($0)"]! }).count == 8)
    #expect(meaningfulNotes(demoNotes, boilerplate: []) == "synthetic burnout prevention demo. walk through the product prototype, present the customer rollout.")
}

@Test func nilEmbeddingGroupsSameDescriptionDifferentTitles() {
    let d = "Synthetic Burnout Prevention demo. Walk through the product prototype, present the customer rollout."
    var evs = (0..<6).map { ev("t\($0)", ["Vendor sync", "Finance check", "QA review", "Sprint retro", "Support triage", "Roadmap kickoff"][$0], 9, 0, 10, 0, day: $0, notes: "Synthetic sample for the Margin demo.") }
    evs += [ev("d1", "Client demo – rehearsal", 14, 0, 15, 0, day: 5, notes: d), ev("d2", "Integration preview – pilot", 15, 0, 16, 0, day: 9, notes: d)]
    let g = groupEvents(evs, embedder: FakeEmbedder(table: [:]))
    #expect(g["d1"] == g["d2"]); #expect(g["t0"] != g["d1"]); #expect(g["t0"] != g["t1"])
}
