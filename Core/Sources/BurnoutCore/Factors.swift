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

    // Classifying a title is relatively expensive. Only same-day events and
    // meetings that just ended can affect these two factors.
    let midnight = calendar.startOfDay(for: e.start)
    let earliestEnd = e.start.addingTimeInterval(-backToBackGap)
    var duration = e.duration
    for other in all where other.start <= e.start && other.end >= min(midnight, earliestEnd) {
        let sameDay = other.start >= midnight
        let adjacent = other.end >= earliestEnd && other.end <= e.start
        guard sameDay || adjacent, other.id != e.id, other.isAllDay != true,
              other.duration > 0, activity(for: other) == nil else { continue }
        if adjacent { f.insert(.backToBack) }
        if sameDay { duration += other.duration }
    }
    if duration >= 240 * 60 { f.insert(.heavyDay) }
    return f
}
