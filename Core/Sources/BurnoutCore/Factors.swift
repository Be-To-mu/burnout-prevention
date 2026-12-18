import Foundation

let backToBackGap: TimeInterval = 10 * 60

private let stopWords: Set<String> = [
    "with", "from", "this", "that", "your", "about", "will", "have", "please", "join", "meeting", "call",
    "zoom", "teams", "google", "meet", "link", "agenda", "invite", "invitation", "calendar", "event",
    "https", "http", "www", "com", "week", "weekly", "daily", "sync", "update", "notes", "there", "their",
    "what", "when", "where", "which", "would", "could", "should", "also", "into", "over", "more",
]

/// Up to `limit` topic words (≥ 4 letters, not stop words or activity keywords) from title, then notes.
func topics(of e: CalEvent, limit: Int = 5) -> [String] {
    var out: [String] = []
    let text = e.title + " " + meaningfulNotes(e.notes, boilerplate: [])
    for raw in text.lowercased().split(whereSeparator: { !$0.isLetter }) {
        let w = String(raw)
        guard w.count >= 4, !stopWords.contains(w), !out.contains(w) else { continue }
        guard !Activity.allCases.contains(where: { $0.matches(words: [w], text: w) }) else { continue }
        out.append(w)
        if out.count == limit { break }
    }
    return out
}

func hourBand(_ d: Date, calendar: Calendar) -> String {
    switch calendar.component(.hour, from: d) {
    case ..<11: "morning"
    case 11..<14: "midday"
    case 14..<18: "afternoon"
    default: "evening"
    }
}

/// Every stress factor that describes `e`. Downtime activities have none.
public func factors(for e: CalEvent, in all: [CalEvent], groupOf: (String) -> Int?,
                    calendar: Calendar = .current) -> Set<Factor> {
    guard e.isAllDay != true, e.duration > 0, activity(for: e) == nil else { return [] }
    var f = Set<Factor>()
    if let g = groupOf(e.id) { f.insert(.group(g)) }

    let people = ([e.organizerEmail].compactMap { $0 } + e.attendeeEmails)
        .map { $0.lowercased() }.filter { $0 != selfEmail }
    for p in Set(people) {
        f.insert(.person(p))
        if let d = p.split(separator: "@").last, d != "gmail.com", p.contains("@") { f.insert(.domain(String(d))) }
    }
    for t in topics(of: e) { f.insert(.topic(t)) }
    f.insert(.hourBand(hourBand(e.start, calendar: calendar)))
    f.insert(.weekday(calendar.component(.weekday, from: e.start)))
    if e.duration > 3600 { f.insert(.longMeeting) }
    if e.isOnline { f.insert(.online) }

    let meetings = all.filter { $0.id != e.id && $0.isAllDay != true && $0.duration > 0 && activity(for: $0) == nil }
    if meetings.contains(where: { $0.end <= e.start && e.start.timeIntervalSince($0.end) <= backToBackGap }) {
        f.insert(.backToBack)
    }
    let sameDay = (meetings + [e]).filter { $0.start <= e.start && calendar.isDate($0.start, inSameDayAs: e.start) }
    if sameDay.reduce(0, { $0 + $1.duration }) >= 240 * 60 { f.insert(.heavyDay) }
    return f
}
