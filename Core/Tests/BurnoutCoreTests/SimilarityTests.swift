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
