import Foundation

public enum MoveMode: String, Codable, Sendable { case own, ask }

public struct MoveProposal: Codable, Sendable, Hashable {
    public var eventID: String
    public var title: String
    public var mode: MoveMode
    public var organizerEmail: String?
    public var slot: DateInterval?
    public var sharedFactor: Factor
}

public struct FallbackProposal: Codable, Sendable, Hashable {
    public var eventID: String
    public var title: String
    public var prep: DateInterval?
    public var recover: DateInterval?
}

public struct DowntimeProposal: Codable, Sendable, Hashable {
    public var activity: Activity
    public var slot: DateInterval
}

/// The event covering `t`, else the one that ended most recently within 30 min. Activities don't count.
public func currentEvent(at t: Date, events: [CalEvent]) -> CalEvent? {
    let meetings = events.filter { activity(for: $0) == nil }
    if let e = meetings.filter({ $0.start <= t && t < $0.end }).max(by: { $0.start < $1.start }) { return e }
    return meetings.filter { $0.end <= t && t.timeIntervalSince($0.end) <= 30 * 60 }.max { $0.end < $1.end }
}

func isFree(_ iv: DateInterval, _ events: [CalEvent], buffer: TimeInterval = 0) -> Bool {
    !events.contains { $0.start < iv.end.addingTimeInterval(buffer) && iv.start.addingTimeInterval(-buffer) < $0.end }
}

func bookedMinutes(on day: Date, _ events: [CalEvent], calendar: Calendar) -> Double {
    events.filter { calendar.isDate($0.start, inSameDayAs: day) && activity(for: $0) == nil }
        .reduce(0) { $0 + $1.duration / 60 }
}

/// First free gap of `length` between `fromHour` and `toHour` on each day in `days`, stepping 15 min.
func firstFreeSlot(length: TimeInterval, days: [Date], fromHour: Int, toHour: Int, events: [CalEvent],
                   notBefore: Date? = nil, buffer: TimeInterval = 0, calendar: Calendar) -> DateInterval? {
    for day in days {
        let start = calendar.date(bySettingHour: fromHour, minute: 0, second: 0, of: day)!
        let end = calendar.date(bySettingHour: toHour, minute: 0, second: 0, of: day)!
        var t = start
        while t.addingTimeInterval(length) <= end {
            if notBefore.map({ t >= $0 }) ?? true {
                let iv = DateInterval(start: t, duration: length)
                if isFree(iv, events, buffer: buffer) { return iv }
            }
            t = t.addingTimeInterval(15 * 60)
        }
    }
    return nil
}

/// Always aim to move: the upcoming event (next 7 days) that shares the current event's strongest stress
/// factor, on the busiest day, to the first free same-length slot next week (09–17, Mon–Fri).
public func proposeMove(after current: CalEvent, at t: Date, events: [CalEvent], factorsOf: (CalEvent) -> Set<Factor>,
                        scores: [FactorScore], calendar: Calendar = .current) -> MoveProposal? {
    let mine = factorsOf(current)
    let strongest = scores.filter { $0.isStressor && mine.contains($0.factor) }.map(\.factor)
    let horizon = t.addingTimeInterval(7 * 86400)
    let upcoming = events.filter { $0.id != current.id && $0.start > t && $0.start <= horizon && activity(for: $0) == nil }

    for factor in strongest {
        let candidates = upcoming.filter { factorsOf($0).contains(factor) }
        // Busiest day first; on that day prefer the back-to-back one (moving it frees a gap); then earliest.
        func rank(_ e: CalEvent) -> (Double, Int, Double) {
            (bookedMinutes(on: e.start, events, calendar: calendar), factorsOf(e).contains(.backToBack) ? 1 : 0, -e.start.timeIntervalSince1970)
        }
        guard let pick = candidates.max(by: { rank($0) < rank($1) }) else { continue }

        return moveProposal(for: pick, sharing: factor, events: events, factorsOf: factorsOf, calendar: calendar)
    }
    return nil
}

/// Where `pick` could go: the first free same-length slot next week (Mon–Fri 09–17), avoiding days that already
/// have an event sharing `factor`.
public func moveProposal(for pick: CalEvent, sharing factor: Factor, events: [CalEvent], factorsOf: (CalEvent) -> Set<Factor>,
                         calendar: Calendar = .current) -> MoveProposal {
    // Next week = the first Monday after the event (independent of the locale's first weekday).
    let nextMonday = calendar.nextDate(after: calendar.startOfDay(for: pick.start), matching: DateComponents(weekday: 2),
                                       matchingPolicy: .nextTime)!
    let days = (0..<5).map { calendar.date(byAdding: .day, value: $0, to: nextMonday)! }
        .filter { d in !events.contains { calendar.isDate($0.start, inSameDayAs: d) && $0.id != pick.id && factorsOf($0).contains(factor) } }
    let slot = firstFreeSlot(length: pick.duration, days: days, fromHour: 9, toHour: 17,
                             events: events.filter { $0.id != pick.id && activity(for: $0) == nil }, buffer: 15 * 60, calendar: calendar)
    return MoveProposal(eventID: pick.id, title: pick.title, mode: pick.organizerIsSelf ? .own : .ask,
                        organizerEmail: pick.organizerEmail, slot: slot, sharedFactor: factor)
}

/// What to do with each flagged (stressful) upcoming event, planned together:
/// - of two stressful events back-to-back (≤ 10 min apart), only the later one moves; the earlier one stays
/// - every moved event gets its own slot (next week, its own day, ≥ 15 min free around it)
public enum WeekAction: Equatable, Sendable {
    case move(MoveProposal)
    case staysBecauseNeighbourMoves(String)   // title of the neighbour that moves
}

public func planWeek(flagged: [(event: CalEvent, factor: Factor)], events: [CalEvent], factorsOf: (CalEvent) -> Set<Factor>,
                     calendar: Calendar = .current) -> [String: WeekAction] {
    let sorted = flagged.sorted { $0.event.start < $1.event.start }
    var out: [String: WeekAction] = [:]
    // Adjacent stressful pairs: keep the earlier, move the later.
    var keep: [String: String] = [:]
    for (i, a) in sorted.enumerated() where i + 1 < sorted.count {
        let b = sorted[i + 1]
        if calendar.isDate(a.event.start, inSameDayAs: b.event.start),
           b.event.start.timeIntervalSince(a.event.end) <= 10 * 60, keep[b.event.id] == nil {
            keep[a.event.id] = b.event.title
        }
    }
    // Plan moves one by one against a calendar that already contains the earlier proposals.
    var planned = events
    for f in sorted {
        if let neighbour = keep[f.event.id] { out[f.event.id] = .staysBecauseNeighbourMoves(neighbour); continue }
        let p = moveProposal(for: f.event, sharing: f.factor, events: planned, factorsOf: factorsOf, calendar: calendar)
        out[f.event.id] = .move(p)
        if let slot = p.slot, let i = planned.firstIndex(where: { $0.id == f.event.id }) {
            planned[i].start = slot.start; planned[i].end = slot.end
        }
    }
    return out
}

/// Only after "Can't move this" or a timeout: 15 min prep before, 20 min recovery after, where free.
public func proposeFallback(for e: CalEvent, events: [CalEvent]) -> FallbackProposal {
    let prep = DateInterval(start: e.start.addingTimeInterval(-15 * 60), end: e.start)
    let rec = DateInterval(start: e.end, end: e.end.addingTimeInterval(20 * 60))
    let others = events.filter { $0.id != e.id }
    return FallbackProposal(eventID: e.id, title: e.title, prep: isFree(prep, others) ? prep : nil,
                            recover: isFree(rec, others) ? rec : nil)
}

/// The first free gap of `length` from `t` onwards, today and the next two days, between `fromHour` and `toHour`.
public func nextFreeSlot(length: TimeInterval, after t: Date, events: [CalEvent], fromHour: Int = 9, toHour: Int = 21,
                         calendar: Calendar = .current) -> DateInterval? {
    let today = calendar.startOfDay(for: t)
    let days = (0..<3).map { calendar.date(byAdding: .day, value: $0, to: today)! }
    // Round up to the next quarter hour so suggestions look like real calendar times.
    let q = 15.0 * 60, start = Date(timeIntervalSinceReferenceDate: (t.timeIntervalSinceReferenceDate / q).rounded(.up) * q)
    return firstFreeSlot(length: length, days: days, fromHour: fromHour, toHour: toHour, events: events, notBefore: start, calendar: calendar)
}

/// The person's best recovery activity in the first free ≥ 30 min gap, today or tomorrow, 09:00–20:00.
public func proposeDowntime(at t: Date, events: [CalEvent], recovery: [RecoveryScore],
                            calendar: Calendar = .current) -> DowntimeProposal? {
    guard let best = recovery.first else { return nil }
    let today = calendar.startOfDay(for: t)
    let days = [today, calendar.date(byAdding: .day, value: 1, to: today)!]
    let length: TimeInterval = best.activity == .movie ? 90 * 60 : 30 * 60
    let toHour = best.activity == .movie ? 23 : 20
    guard let slot = firstFreeSlot(length: length, days: days, fromHour: 9, toHour: toHour, events: events,
                                   notBefore: t, calendar: calendar) else { return nil }
    return DowntimeProposal(activity: best.activity, slot: slot)
}

/// Names the real cause, e.g. "It's not demos, it's meetings with jan@acme.com: +28% heart rate across 6 meetings.
/// You called 5 of 6 very stressful."
public func explanation(for current: CalEvent, factorsOf: (CalEvent) -> Set<Factor>, scores: [FactorScore]) -> String? {
    let mine = factorsOf(current)
    guard let top = scores.first(where: { $0.isStressor && mine.contains($0.factor) }) else { return nil }
    var parts: [String] = []
    let lift = Int((top.lift * 100).rounded())
    let what = "\(top.factor.label): \(lift >= 0 ? "+" : "")\(lift)% heart rate across \(top.samples) meetings."
    if case .group = top.factor { parts.append("It's \(current.title)-type events, \(what)") }
    else { parts.append("It's not \(current.title) itself, it's \(what)") }
    if top.answeredCount > 0 { parts.append("You called \(top.confirmedCount) of \(top.answeredCount) very stressful.") }
    return parts.joined(separator: " ")
}
