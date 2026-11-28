import Foundation
import NaturalLanguage

public protocol TextEmbedder: Sendable {
    func vector(_ text: String) -> [Double]?
}

/// On-device sentence embeddings. Runs in the app only (too heavy for the extension).
public struct NLTextEmbedder: TextEmbedder {
    public init() {}
    public func vector(_ text: String) -> [Double]? {
        NLEmbedding.sentenceEmbedding(for: .english)?.vector(for: text)
    }
}

/// Description lines shared by many events (templates, "Synthetic sample…") carry no meaning for similarity.
func commonLines(_ notes: [String]) -> Set<String> {
    guard notes.count >= 5 else { return [] }
    var count: [String: Int] = [:]
    for n in notes { for l in Set(lines(n)) { count[l, default: 0] += 1 } }
    return Set(count.filter { $0.value >= 5 && Double($0.value) >= 0.25 * Double(notes.count) }.keys)
}

func lines(_ s: String) -> [String] {
    s.lowercased().split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
}

private let meetingBoilerplate = ["meet.google.com", "learn more about meet", "zoom.us", "teams.microsoft", "join with google meet",
                                  "join zoom meeting", "-::~:~::"]

/// Notes without video-call boilerplate and lines common to many events.
public func meaningfulNotes(_ notes: String, boilerplate: Set<String>) -> String {
    lines(notes).filter { l in !boilerplate.contains(l) && !meetingBoilerplate.contains(where: l.contains) }.joined(separator: " ")
}

func cosine(_ a: [Double], _ b: [Double]) -> Double {
    guard a.count == b.count, !a.isEmpty else { return 0 }
    var dot = 0.0, na = 0.0, nb = 0.0
    for i in a.indices { dot += a[i] * b[i]; na += a[i] * a[i]; nb += b[i] * b[i] }
    return na == 0 || nb == 0 ? 0 : dot / (na.squareRoot() * nb.squareRoot())
}

private func words(_ s: String) -> Set<String> {
    Set(s.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 4 })
}

private func titleWords(_ e: CalEvent) -> Set<String> {
    Set(e.title.lowercased().split(whereSeparator: { !$0.isLetter }).map(String.init).filter { $0.count >= 4 })
}

private func people(_ e: CalEvent) -> Set<String> {
    Set(e.attendeeEmails.map { $0.lowercased() }.filter { $0 != selfEmail })
}

/// Groups similar (non-activity) events. Returns event id → group id; group ids ordered by first event start.
public func groupEvents(_ events: [CalEvent], embedder: TextEmbedder, threshold: Double = 0.75) -> [String: Int] {
    let items = events.filter { activity(for: $0) == nil }.sorted { $0.start < $1.start }
    let boilerplate = commonLines(items.map(\.notes))
    var cache: [String: [Double]?] = [:]
    func vec(_ e: CalEvent) -> [Double]? {
        let text = (e.title + " " + meaningfulNotes(e.notes, boilerplate: boilerplate)).trimmingCharacters(in: .whitespacesAndNewlines)
        if let v = cache[text] { return v }
        let v = embedder.vector(text); cache[text] = v; return v
    }

    func score(_ a: CalEvent, _ b: CalEvent) -> Double {
        var s: Double
        if let va = vec(a), let vb = vec(b) { s = cosine(va, vb) }
        else {
            // No embeddings (model not downloaded): shared title word, or mostly the same meaningful description.
            let da = words(meaningfulNotes(a.notes, boilerplate: boilerplate)), db = words(meaningfulNotes(b.notes, boilerplate: boilerplate))
            let sameDescription = da.count >= 4 && db.count >= 4 && Double(da.intersection(db).count) / Double(da.union(db).count) >= 0.6
            s = (sameDescription || !titleWords(a).isDisjoint(with: titleWords(b))) ? threshold : 0
        }
        if let oa = a.organizerEmail?.lowercased(), oa == b.organizerEmail?.lowercased(), oa != selfEmail { s += 0.1 }
        let pa = people(a), pb = people(b)
        if !pa.isEmpty, !pb.isEmpty, Double(pa.intersection(pb).count) / Double(min(pa.count, pb.count)) >= 0.5 { s += 0.05 }
        return s
    }

    // Single-link clustering with union-find. Identical titles are compared once.
    var parent = Array(items.indices)
    func find(_ i: Int) -> Int { var i = i; while parent[i] != i { parent[i] = parent[parent[i]]; i = parent[i] }; return i }
    for i in items.indices {
        for j in items.indices where j > i && find(i) != find(j) {
            if score(items[i], items[j]) >= threshold { parent[find(j)] = find(i) }
        }
    }
    var ids: [Int: Int] = [:], out: [String: Int] = [:]
    for i in items.indices {
        let root = find(i)
        let g = ids[root] ?? { let n = ids.count; ids[root] = n; return n }()
        out[items[i].id] = g
    }
    return out
}
