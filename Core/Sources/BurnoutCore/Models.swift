import Foundation

/// The demo account. Never treated as a "person" stress factor.
public let selfEmail = "burnouttest53@gmail.com"

public struct CalEvent: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var notes: String
    public var start: Date
    public var end: Date
    public var organizerEmail: String?
    public var organizerIsSelf: Bool
    public var attendeeEmails: [String]
    public var isOnline: Bool
    public var calendarID: String

    public init(id: String, title: String, notes: String, start: Date, end: Date, organizerEmail: String?,
                organizerIsSelf: Bool, attendeeEmails: [String], isOnline: Bool, calendarID: String) {
        self.id = id; self.title = title; self.notes = notes; self.start = start; self.end = end
        self.organizerEmail = organizerEmail; self.organizerIsSelf = organizerIsSelf
        self.attendeeEmails = attendeeEmails; self.isOnline = isOnline; self.calendarID = calendarID
    }

    public var duration: TimeInterval { end.timeIntervalSince(start) }
    public var interval: DateInterval { DateInterval(start: start, end: max(start, end)) }
}

public enum Activity: String, Codable, Hashable, Sendable, CaseIterable {
    case walk, gym, yoga, run, movie, reading, lunchBreak

    public var label: String {
        switch self {
        case .lunchBreak: "Lunch break"
        default: rawValue.capitalized
        }
    }
    var keywords: [String] {
        switch self {
        case .walk: ["walk", "wandel", "stroll", "hike"]
        case .gym: ["gym", "workout", "sport"]
        case .yoga: ["yoga", "pilates", "meditat"]
        case .run: ["run ", "running", "jog", "hardlop"]
        case .movie: ["movie", "film", "cinema", "netflix", "bios"]
        case .reading: ["reading", "book", "lezen"]
        case .lunchBreak: ["lunch break", "lunchbreak", "lunch pauze"]
        }
    }
}

/// Downtime activity for an event, by keyword in the title. Nil for ordinary events.
public func activity(for e: CalEvent) -> Activity? {
    let t = " " + e.title.lowercased() + " "
    // Order matters: "Lunch walk" is a walk, not a lunch break.
    for a in [Activity.walk, .run, .gym, .yoga, .movie, .reading, .lunchBreak] where a.keywords.contains(where: t.contains) {
        return a
    }
    return nil
}

public enum Factor: Hashable, Codable, Sendable {
    case group(Int)
    case person(String)
    case domain(String)
    case topic(String)
    case hourBand(String)   // morning | midday | afternoon | evening
    case weekday(Int)       // 1 = Sunday … 7 = Saturday
    case longMeeting        // > 60 min
    case backToBack         // ≤ 10 min gap before
    case heavyDay           // ≥ 240 meeting minutes that day
    case online

    public var label: String {
        switch self {
        case .group(let g): "event type #\(g)"
        case .person(let p): "meetings with \(p)"
        case .domain(let d): "meetings with people from \(d)"
        case .topic(let t): "meetings about \(t)"
        case .hourBand(let b): "\(b) meetings"
        case .weekday(let d): "\(Calendar(identifier: .gregorian).weekdaySymbols[(d - 1) % 7]) meetings"
        case .longMeeting: "meetings over an hour"
        case .backToBack: "back-to-back meetings"
        case .heavyDay: "days with 4+ hours of meetings"
        case .online: "online meetings"
        }
    }
}

public struct HRPoint: Codable, Hashable, Sendable {
    public var date: Date
    public var bpm: Double
    public init(date: Date, bpm: Double) { self.date = date; self.bpm = bpm }
}

public enum Answer: String, Codable, Sendable { case very, aBit, notReally }

public struct Confirmation: Codable, Hashable, Sendable {
    public var eventID: String
    public var answer: Answer
    public init(eventID: String, answer: Answer) { self.eventID = eventID; self.answer = answer }
}

public enum ProfileID: String, Codable, Sendable, CaseIterable { case walker, moviePerson }
