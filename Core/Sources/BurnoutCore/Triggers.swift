import Foundation

/// One completed meeting, as the trigger flags see it.
public struct MeetingOccurrence: Sendable, Equatable {
    /// The same for every occurrence of a recurring or similar meeting.
    public let key: String
    public let title: String
    public let start: Date
    /// Organizer and attendees, lower-cased; never the person themself or a room.
    public let people: Set<String>
    /// A timeline peak fell inside it, and the person didn't answer "Not really".
    public let peaked: Bool

    public init(key: String, title: String, start: Date, people: Set<String>, peaked: Bool) {
        self.key = key; self.title = title; self.start = start; self.people = people; self.peaked = peaked
    }
}

public enum TriggerSubject: Hashable, Sendable {
    case person(String)
    case meeting(String)   // a MeetingOccurrence key
}

public struct TriggerFlags: Sendable, Equatable {
    public let subject: TriggerSubject
    /// The email, or the meeting's latest title.
    public let name: String
    public let flags: Int
    /// Different meetings behind the current flags.
    public let meetings: Int
    /// How strongly it lines up with peaks: stressful sightings out of all sightings.
    public let peaked: Int
    public let seen: Int
    public let isTrigger: Bool

    /// Short badge text. At 3 flags without being the trigger, the count stands alone: "4 of 3" makes no sense.
    public var badge: String {
        if isTrigger { return "Trigger" }
        return flags < 3 ? "\(flags) of 3 flags" : "\(flags) flags"
    }
}

/// Who or what triggers stress. Every stressful meeting flags the meeting and each person in it; every
/// 3 calm sightings of a flagged one take a flag off again. A person is the trigger at 3 flags from at
/// least 2 different meetings; a meeting is, at 3 flags, when none of its people is. `occurrences` in
/// time order. Triggers first, then by flags.
public func learnTriggers(_ occurrences: [MeetingOccurrence]) -> [TriggerFlags] {
    struct Tally { var name = ""; var flags = 0; var calm = 0; var meetings: [String: Int] = [:]; var peaked = 0; var seen = 0 }
    var tallies: [TriggerSubject: Tally] = [:]
    var peopleOf: [String: Set<String>] = [:]
    for o in occurrences {
        peopleOf[o.key, default: []].formUnion(o.people)
        let subjects = [(TriggerSubject.meeting(o.key), o.title)] + o.people.sorted().map { (TriggerSubject.person($0), $0) }
        for (s, name) in subjects {
            var t = tallies[s] ?? Tally()
            t.name = name; t.seen += 1
            if o.peaked {
                t.flags += 1; t.calm = 0; t.peaked += 1
                t.meetings[o.key, default: 0] += 1
            } else if t.flags > 0 {
                t.calm += 1
                if t.calm == 3 {
                    t.flags -= 1; t.calm = 0
                    // The oldest flag goes first: drop one from the meeting with the most.
                    if let k = t.meetings.max(by: { $0.value != $1.value ? $0.value < $1.value : $0.key > $1.key })?.key {
                        t.meetings[k]! -= 1
                        if t.meetings[k] == 0 { t.meetings[k] = nil }
                    }
                }
            }
            tallies[s] = t
        }
    }
    let personTriggers = Set(tallies.compactMap { s, t -> String? in
        if case .person(let p) = s, t.flags >= 3, t.meetings.count >= 2 { return p }
        return nil
    })
    return tallies.map { s, t in
        let trigger: Bool
        switch s {
        case .person(let p): trigger = personTriggers.contains(p)
        case .meeting(let k): trigger = t.flags >= 3 && peopleOf[k, default: []].isDisjoint(with: personTriggers)
        }
        return TriggerFlags(subject: s, name: t.name, flags: t.flags, meetings: t.meetings.count,
                            peaked: t.peaked, seen: t.seen, isTrigger: trigger)
    }.sorted {
        if $0.isTrigger != $1.isTrigger { return $0.isTrigger }
        if $0.flags != $1.flags { return $0.flags > $1.flags }
        return $0.name < $1.name
    }
}

/// Completed meetings in time order, with their people and whether a peak fell inside them.
/// Similar meetings (`groups`, by event id) share a key; others are keyed by title.
public func meetingOccurrences(_ events: [CalEvent], peaks: [TimelinePeak], groups: [String: Int],
                               answers: [String: Answer]) -> [MeetingOccurrence] {
    events.filter { $0.isAllDay != true && $0.duration > 0 && activity(for: $0) == nil }
        .sorted { $0.start < $1.start }
        .map { e in
            let peak = peaks.contains { e.start <= $0.time && $0.time < e.end }
            return MeetingOccurrence(key: meetingKey(e, groups: groups), title: e.title, start: e.start,
                                     people: meetingPeople(e), peaked: peak && answers[e.id] != .notReally)
        }
}

/// Which meeting an event is an occurrence of: its similarity group, else its title.
public func meetingKey(_ e: CalEvent, groups: [String: Int]) -> String {
    groups[e.id].map { "group \($0)" } ?? e.title.lowercased()
}

/// Organizer and attendees, lower-cased, without the person themself or rooms.
public func meetingPeople(_ e: CalEvent) -> Set<String> {
    Set(([e.organizerEmail].compactMap { $0 } + e.attendeeEmails).map { $0.lowercased() }
        .filter { !$0.isEmpty && $0 != selfEmail && !$0.contains("resource.calendar") })
}
