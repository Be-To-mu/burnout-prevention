import BurnoutCore
import Foundation

// Everything here is invented: the people, the meetings and the heart rates. The numbers on screen are not:
// they are what BurnoutCore calculates from it. The steps follow App/DashboardAnalysis.swift.

var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(identifier: "Europe/London")!
cal.locale = Locale(identifier: "en_GB")
let fmt: (String) -> DateFormatter = { let f = DateFormatter(); f.calendar = cal; f.timeZone = cal.timeZone; f.locale = cal.locale; f.dateFormat = $0; return f }
let shortDay = fmt("EEE d MMM"), hm = fmt("HH:mm"), wide = fmt("EEEE"), stamp = fmt("yyyy-MM-dd HH:mm"), longDay = fmt("EEEE d MMM")
func date(_ s: String) -> Date { stamp.date(from: s)! }
extension Date { var short: String { shortDay.string(from: self) + " " + hm.string(from: self) }; var time: String { hm.string(from: self) } }
func percent(_ x: Double) -> String { let p = Int((x * 100).rounded()); return (p > 0 ? "+" : p < 0 ? "−" : "") + "\(abs(p))%" }

let now = date("2026-12-01 17:40"), from = now.addingTimeInterval(-28 * 86400)
let me = selfEmail, priya = "priya", marc = "marc", elena = "elena", tom = "tom"

// ---------- the calendar ----------
/// weekday (2 = Monday), start, minutes, title, people, mine
typealias Row = (Int, String, Int, String, [String], Bool)
let week: [Row] = [
    (2, "09:15", 30, "Standup", [priya, elena, tom], true), (2, "11:30", 60, "Roadmap planning", [priya, elena], true),
    (2, "13:30", 45, "Hiring sync", [elena], false), (2, "14:30", 60, "Budget check", [elena, tom], true), (2, "16:00", 30, "Priya 1:1", [priya], true), (2, "18:30", 60, "Gym", [], true),
    (3, "09:15", 30, "Standup", [priya, elena, tom], true), (3, "10:00", 60, "Design critique", [priya, tom], false),
    (3, "11:30", 45, "Sprint planning", [elena, tom], true), (3, "14:00", 60, "Client call", [], true), (3, "15:00", 45, "Numbers with finance", [elena], true),
    (4, "09:15", 30, "Standup", [priya, elena, tom], true), (4, "10:30", 60, "Workshop", [elena, priya], false),
    (4, "12:30", 30, "Lunch walk", [], true), (4, "14:00", 60, "Product demo", [tom, elena], false), (4, "16:30", 30, "Tom 1:1", [tom], true),
    (5, "09:15", 30, "Standup", [priya, elena, tom], true), (5, "10:00", 60, "Launch prep", [elena], true), (5, "11:15", 45, "Supplier sync", [tom], true), (5, "13:00", 60, "Client call", [], true),
    (5, "14:30", 45, "Marketing catch-up", [elena], false), (5, "16:00", 45, "All hands", [priya, elena, tom], false), (5, "18:30", 60, "Gym", [], true),
    (6, "09:15", 30, "Standup", [priya, elena, tom], true), (6, "11:00", 60, "Pricing review", [marc], false),
    (6, "13:30", 45, "Retro", [priya, elena, tom], true), (6, "16:00", 30, "Walk", [], true), (6, "20:00", 120, "Movie night", [], true),
    (1, "11:00", 45, "Walk", [], true),
]
var events: [CalEvent] = []
var day = cal.startOfDay(for: from)
while day < now.addingTimeInterval(21 * 86400) {
    let wd = cal.component(.weekday, from: day)
    for (w, at, mins, title, everyone, organised) in week where w == wd {
        // Marc joined two weeks ago, so he is on his way to three flags but not there yet.
        let early = day < date("2026-11-16 00:00"), people = early ? everyone.filter { $0 != marc } : everyone, mine = organised || people.isEmpty
        let p = at.split(separator: ":").map { Int($0)! }
        let s = cal.date(bySettingHour: p[0], minute: p[1], second: 0, of: day)!
        events.append(CalEvent(id: "\(title)-\(Int(s.timeIntervalSince1970))", title: title, notes: "", start: s, end: s + Double(mins) * 60,
                               organizerEmail: mine ? me : people[0], organizerIsSelf: mine, attendeeEmails: people, isOnline: false, calendarID: "work"))
    }
    day = cal.date(byAdding: .day, value: 1, to: day)!
}
let past = events.filter { $0.start < now }

// ---------- the body ----------
struct Rng: RandomNumberGenerator {
    var s: UInt64
    mutating func next() -> UInt64 { s &+= 0x9E3779B97F4A7C15; var v = s; v = (v ^ (v >> 30)) &* 0xBF58476D1CE4E5B9; v = (v ^ (v >> 27)) &* 0x94D049BB133111EB; return v ^ (v >> 31) }
    mutating func normal() -> Double { sqrt(-2 * log(Double.random(in: 1e-12..<1, using: &self))) * cos(2 * .pi * Double.random(in: 0..<1, using: &self)) }
}
/// How hard each meeting hits this person, at its height (share of their resting heart rate).
let load: [String: Double] = ["Client call": 0.19, "Pricing review": 0.155, "Product demo": 0.075, "Numbers with finance": 0.08, "Workshop": 0.03]
/// Moments outside meetings that also count: a rushed morning, a late email.
let other: [(Int, String, Double, Double)] = [(2, "08:10", 45, 0.085), (5, "17:05", 40, 0.07)]
func body(recovery: [Activity: Double], seed: UInt64) -> SampleBundle {
    var r = Rng(s: seed), out = generateSamples(events: past, profile: Profile(id: .walker, hiddenCause: .topic("client"), recovery: recovery), from: from, to: now, seed: seed, calendar: cal)
    // Keep the app's own sleep, steps and oxygen samples. Heart rate and HRV get the slow drift of a real day instead of white noise.
    var slow = 0.0; out.heartRate = []; out.hrv = []
    var t = from
    while t < now {
        let h = Double(cal.component(.hour, from: t)) + Double(cal.component(.minute, from: t)) / 60
        slow = 0.95 * slow + 0.36 * r.normal()
        let drift = slow
        var bpm = 65 + 4 * max(0, 1 - abs(h - 13) / 7) + drift, stress = 0.0, ease = 0.0
        for e in past where e.start - 1200 < t && t < e.end + 3600 {
            if let a = activity(for: e) {
                guard t >= e.start, let d = recovery[a] else { continue }
                let k = t < e.end ? 1 : 1 - t.timeIntervalSince(e.end) / 3600 * 0.4
                bpm *= 1 - d * k; ease = max(ease, d * k)
            } else {
                // Builds up until two thirds of the way through, then settles within the hour.
                let k = t.timeIntervalSince(e.start) / e.duration
                let hard = e.title == "Client call" && cal.isDate(e.start, inSameDayAs: date("2026-11-26 12:00"))   // one call that went badly
                let shape = k < 0 ? 0.3 * (1 + k * e.duration / 1200) : hard ? (k < 0.95 ? 0.3 + 0.7 * sin(k / 0.95 * .pi / 2) : exp(-(k - 0.95) * e.duration / 1700)) : k < 0.55 ? 0.3 + 0.7 * sin(k / 0.55 * .pi / 2) : k < 1 ? 1 - 0.4 * (k - 0.55) / 0.45 : 0.6 * exp(-(k - 1) * e.duration / 800)
                let mine = (load[e.title] ?? 0.012) * (hard ? 1.22 : 1) * (0.8 + 0.4 * Double(abs(e.id.utf8.reduce(7) { $0 &* 31 &+ Int($1) }) % 100) / 100)
                stress = max(stress, mine * max(0, shape))
            }
        }
        for (wd, at, mins, size) in other where cal.component(.weekday, from: t) == wd {
            let p = at.split(separator: ":").map { Double($0)! }, k = (h - p[0] - p[1] / 60) * 60 / mins
            if k > 0, k < 1 { stress = max(stress, size * sin(k * .pi)) }
        }
        if h < 7 || h >= 23 {
            // Sleep comes in cycles of about an hour and a half. The last eight nights are calmer than the ones before.
            let into = h < 7 ? h + 1 : h - 23, night = Double(cal.component(.day, from: t - 12 * 3600)), calmer = t > now - 8 * 86400
            bpm = 56 + drift * 0.3 - 2 * sin(into / 8 * .pi) + (calmer ? -4.6 - 1.3 * sin(into / 1.6 * 2 * .pi + night) - 0.45 * sin(into / 0.7 * 2 * .pi + night * 2) : 1.7)
        }
        for i in 0..<5 { out.heartRate.append(HRPoint(date: t + Double(i) * 60, bpm: bpm * (1 + stress) + (h < 7 || h >= 23 ? 1.5 : 4.2) * r.normal())) }   // a reading a minute
        // Variability falls under stress and rises when someone unwinds. Everyday drift alone never looks like stress.
        out.hrv.append((t, 52 + 8 * min(1, max(0, (slow - 0.3) * 1.6, (-slow - 1.6) * 1.5)) - 420 * max(0, stress - 0.022) + 12 * ease + 0.7 * r.normal()))
        t += 300
    }
    return out
}

// ---------- the app's own pipeline ----------
struct NoEmbedder: TextEmbedder { func vector(_ text: String) -> [Double]? { nil } }   // falls back to matching titles, like the app does without the language model
struct Result { let timeline: StressTimeline; let scores: [FactorScore]; let recovery: [RecoveryScore]; let triggers: [TriggerFlags]; let snap: Snapshot; let answers: [String: Answer]; let hr: HeartRateIndex; let b: SampleBundle; let lift: [String: Double]; let groups: [String: Int]; let evidence: [String: MeetingEvidence] }
func run(_ b: SampleBundle, answered: [Confirmation]) -> Result {
    let groups = groupEvents(events, embedder: NoEmbedder())
    let base = learnBaseline(hr: b.heartRate, steps: b.steps, busy: past, calendar: cal)
    let tl = StressTimeline(hr: b.heartRate, hrv: b.hrv, steps: b.steps, sleep: b.sleep, workouts: [], events: past, baseline: base,
                            hrvBaseline: learnBaseline(hr: b.hrv.map { HRPoint(date: $0.0, bpm: $0.1) }, steps: b.steps, busy: past, calendar: cal), from: from, to: now, calendar: cal)
    let done = past.filter { $0.end <= now }, answers = Dictionary(answered.map { ($0.eventID, $0.answer) }, uniquingKeysWith: { $1 })
    let index = HeartRateIndex(b.heartRate), an = MeetingAnalyzer(readings: index, baseline: base, steps: b.steps, minimumBaselineDays: 1, calendar: cal)
    var lift: [String: Double] = [:], evidence: [String: MeetingEvidence] = [:]
    for e in done where activity(for: e) == nil { let l = an.analyze(e.interval).lift; if let l { lift[e.id] = l }; evidence[e.id] = tl.evidence(for: e.interval, lift: l) }
    let scores = learnFactors(events: done, factorsOf: { factors(for: $0, in: events, groupOf: { groups[$0] }, calendar: cal).filter { if case .person = $0 { false } else { true } } },
                              confirmations: answered, hrv: b.hrv, calendar: cal, liftFor: { lift[$0.id] })
    let trig = learnTriggers(meetingOccurrences(done, peaks: tl.peaks, groups: groups, answers: answers))
    let rec = learnRecovery(events: done, hr: b.heartRate, sleep: b.sleep, calendar: cal)
    let snap = Snapshot(written: now, events: events.filter { $0.end >= now - 86400 }, groups: groups, factorScores: scores, recovery: rec, baseline: base, threshold: StressThreshold(), profile: .walker, demoMode: false)
    return Result(timeline: tl, scores: scores, recovery: rec, triggers: trig, snap: snap, answers: answers, hr: index, b: b, lift: lift, groups: groups, evidence: evidence)
}
func person(_ email: String) -> String { let l = email.split(separator: "@")[0]; return l.prefix(1).uppercased() + l.dropFirst() }

let client = past.filter { $0.title == "Client call" }.dropLast()
let answered = client.enumerated().filter { $0.offset != 1 }.map { Confirmation(eventID: $0.element.id, answer: $0.offset == 4 ? .aBit : .very) }
let routine = past.filter { load[$0.title, default: 0] < 0.05 && activity(for: $0) == nil && $0.start < now - 6 * 86400 }.enumerated().filter { $0.offset % 3 != 0 }.map { Confirmation(eventID: $0.element.id, answer: .notReally) }
let r = run(body(recovery: [.walk: 0.13, .gym: 0.05, .movie: 0.02], seed: 11), answered: answered + routine)
let second = run(body(recovery: [.walk: 0.02, .gym: 0.05, .movie: 0.14], seed: 12), answered: answered + routine)
let tl = r.timeline, ep: (Date) -> Int = { Int($0.timeIntervalSince1970) }

func label(_ f: Factor) -> String {
    if case .person(let p) = f { return "meetings with \(person(p))" }
    guard case .group(let g) = f else { return f.label }
    let titles = r.snap.events.filter { r.groups[$0.id] == g }.map(\.title)
    return Dictionary(grouping: titles, by: { $0 }).max { $0.value.count < $1.value.count }.map { "events like “\($0.key)”" } ?? "similar events"
}
func peopleNote(_ t: Date) -> String? {
    let by = Dictionary(r.triggers.compactMap { t -> (String, TriggerFlags)? in if case .person(let p) = t.subject, t.flags > 0 { (p, t) } else { nil } }, uniquingKeysWith: { a, _ in a })
    guard let e = r.snap.events.first(where: { $0.start <= t && t < $0.end && activity(for: $0) == nil }) else { return nil }
    let f = meetingPeople(e).compactMap { by[$0] }.sorted { $0.flags > $1.flags }.prefix(2)
    return f.isEmpty ? nil : "with " + f.map { "\(person($0.name)) · \($0.flags) flag\($0.flags == 1 ? "" : "s")" }.joined(separator: ", ")
}
func dur(_ s: TimeInterval) -> String { let m = Int((s / 60).rounded()); return m >= 60 ? "\(m / 60)h \(m % 60)m" : "\(m)m" }
func line(_ p: TimelinePeak) -> String {
    [wide.string(from: p.time) + " " + p.time.time, tl.meeting(at: p.time).map { "during \($0.title)" }, peopleNote(p.time), tl.calm(after: p).map { "back to calm by \($0.time)" }].compactMap { $0 }.joined(separator: " · ")
}
func view(_ start: Date, _ end: Date) -> [String: Any] {
    let iv = DateInterval(start: start, end: end), s = tl.summary(in: iv)
    return ["from": ep(start), "to": ep(end), "tiles": [dur(s.meetings), dur(s.active), "\(s.peaks)", dur(s.recovery)],
            "tiers": tl.tiers(in: iv).map { t in ["label": t.tier.label, "count": t.count, "peaks": t.peaks.map { ["t": ep($0.time), "text": line($0)] }] }]
}
func score(_ s: RecoveryScore) -> [String: Any] { ["label": s.activity.label, "id": s.activity.rawValue, "drop": Int((s.drop * 100).rounded()), "samples": s.samples] }

// What the week ahead looks like, and what Doula proposes.
let snap = r.snap, fOf: (CalEvent) -> Set<Factor> = { snap.factorsOf($0, calendar: cal) }
let stressors = r.scores.filter(\.isStressor)
let trigPeople = r.triggers.filter(\.isTrigger).compactMap { if case .person(let p) = $0.subject { p } else { nil } }
let trigMeet = Set(r.triggers.filter(\.isTrigger).compactMap { if case .meeting(let k) = $0.subject { k } else { nil } })
let flagged: [(event: CalEvent, factor: Factor)] = snap.events.compactMap { e in
    guard e.start > now, e.start <= now + 7 * 86400, activity(for: e) == nil else { return nil }
    if let p = trigPeople.first(where: meetingPeople(e).contains) { return (e, .person(p)) }
    if trigMeet.contains(meetingKey(e, groups: r.groups)), let g = r.groups[e.id] { return (e, .group(g)) }
    let f = fOf(e); return stressors.first { f.contains($0.factor) }.map { (e, $0.factor) }
}
let plan = planWeek(flagged: flagged, events: snap.events, factorsOf: fOf, calendar: cal)
let current = past.last { $0.title == "Client call" }!
let move = proposeMove(after: current, at: current.end + 120, events: snap.events, factorsOf: fOf, scores: r.scores, calendar: cal)
let target = move.flatMap { m in snap.events.first { $0.id == m.eventID } }
let ask = flagged.first { !$0.event.organizerIsSelf }.map { moveProposal(for: $0.event, sharing: $0.factor, events: snap.events, factorsOf: fOf, calendar: cal) }
let fb = target.map { proposeFallback(for: $0, events: snap.events) }
let down = proposeDowntime(at: now, events: snap.events, recovery: r.recovery, calendar: cal)
func block(_ i: DateInterval?) -> Any { i.map { ["a": $0.start.short, "b": $0.end.time] as Any } ?? NSNull() }
func rowsOf(_ d: Date, extra: (String, DateInterval)? = nil, without: String? = nil) -> [[String: Any]] {
    var rows = events.filter { cal.isDate($0.start, inSameDayAs: d) && $0.id != without }.map { ($0.title, $0.interval, false) }
    if let extra { rows.append((extra.0, extra.1, true)) }
    return rows.sorted { $0.1.start < $1.1.start }.map { ["title": $0.0, "a": $0.1.start.time, "b": $0.1.end.time, "new": $0.2] }
}
let done = past.filter { $0.end <= now }
let nights = sleepMinutesByNight(r.b.sleep, calendar: cal)
func avg(_ x: [Double]) -> Double { x.reduce(0, +) / Double(max(1, x.count)) }
var out: [String: Any] = [:]
out["now"] = ep(now); out["start"] = ep(from); out["step"] = 300
let codes: [TimelineState: String] = [.active: "a", .recovery: "r", .stress: "s", .steady: "o", .unknown: "u"]
out["states"] = tl.windows.map { codes[$0.state]! }.joined()
out["levels"] = tl.windows.map { w -> Any in w.level.map { ($0 * 100).rounded() / 100 } ?? NSNull() }
out["scale"] = [tl.scale.lowerBound, tl.scale.upperBound]
out["peaks"] = tl.peaks.map { p -> [String: Any] in ["t": ep(p.time), "level": (p.level * 100).rounded() / 100, "tier": PeakTier(level: p.level).rawValue, "text": line(p)] }
out["meetings"] = tl.meetings.map { m -> [String: Any] in ["a": ep(m.interval.start), "b": ep(m.interval.end), "title": m.title] }
out["active"] = tl.active.map { [ep($0.start), ep($0.end)] }
out["asleep"] = tl.asleep.map { [ep($0.start), ep($0.end)] }
out["nights"] = tl.nights.map { [ep($0.start), ep($0.end)] }
out["day"] = view(now - 86400, now); out["week"] = view(now - 7 * 86400, now)

out["triggers"] = r.triggers.filter { $0.flags > 0 }.prefix(5).map { t -> [String: Any] in
    var isPerson = false
    if case .person = t.subject { isPerson = true }
    let lined = "peaked in \(t.peaked) of \(t.seen) meeting" + (t.seen == 1 ? "" : "s") + (isPerson ? " with them" : "")
    var detail = lined
    if t.isTrigger { detail = (t.flags > 3 ? "\(t.flags) flags · " : "") + lined }
    else if isPerson && t.flags >= 3 { detail = lined + " · all in one meeting, so far" }
    return ["person": isPerson, "name": isPerson ? person(t.name) : t.name, "trigger": t.isTrigger, "flags": t.flags, "detail": detail]
}
func capital(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }
func isMoment(_ e: CalEvent) -> Bool { r.answers[e.id].map { $0 != .notReally } ?? (r.evidence[e.id]?.elevation == .sustained) }
let at: (Date) -> String = { shortDay.string(from: $0) + " at " + $0.time }
let moments = done.filter(isMoment).sorted { $0.start > $1.start }
out["stressors"] = stressors.prefix(4).map { s -> [String: Any] in
    let mine = moments.filter { factors(for: $0, in: events, groupOf: { r.groups[$0] }, calendar: cal).contains(s.factor) }.prefix(3)
    let next = flagged.filter { $0.factor == s.factor }.prefix(2)
    var d: [String: Any] = ["label": capital(label(s.factor)), "lift": s.lift.map(percent) ?? ""]
    d["caption"] = "\(s.samples) events" + (s.answeredCount > 0 ? " · you said \(s.confirmedCount) of \(s.answeredCount) very stressful" : "")
    d["past"] = mine.map { e -> [String: String] in ["title": e.title, "when": at(e.start), "value": r.lift[e.id].map(percent) ?? ""] }
    d["next"] = next.map { f -> [String: String] in ["title": f.event.title, "when": at(f.event.start)] }
    return d
}
out["recovery"] = r.recovery.map(score); out["recoveryOther"] = second.recovery.map(score)
out["flagged"] = flagged.map { f -> [String: Any] in
    var d: [String: Any] = ["when": f.event.start.short, "title": f.event.title, "why": capital(label(f.factor))]
    switch plan[f.event.id] {
    case .move(let p)?: d["review"] = p.slot.map { "Review move to \($0.start.short)" } ?? "Review options"
    case .staysBecauseNeighbourMoves(let n)?: d["stays"] = n
    case nil: break
    }
    return d
}
func span(_ i: DateInterval) -> String { "\(i.start.short)–\(i.end.time)" }
var prop: [String: Any] = ["after": current.title, "why": explanation(for: current, factorsOf: fOf, scores: r.scores) ?? "", "title": move?.title ?? ""]
prop["from"] = target.map { span($0.interval) } ?? ""
if let m = move, let slot = m.slot { prop["to"] = span(slot); prop["day"] = longDay.string(from: slot.start); prop["rows"] = rowsOf(slot.start, extra: (m.title, slot), without: m.eventID) }
prop["prep"] = block(fb?.prep); prop["recover"] = block(fb?.recover)
out["proposal"] = prop
out["days"] = ["tue": rowsOf(date("2026-12-01 12:00")), "thu": rowsOf(date("2026-12-03 12:00"))]
let asked = flagged.first { !$0.event.organizerIsSelf }
out["ask"] = ["title": ask?.title ?? "", "from": asked.map { span($0.event.interval) } ?? "", "to": ask?.slot.map(span) ?? "", "toShort": ask?.slot?.start.short ?? "", "organizer": ask?.organizerEmail ?? "",
              "day": ask?.slot.map { longDay.string(from: $0.start) } ?? "", "rows": ask?.slot.map { rowsOf($0.start, extra: (ask!.title, $0), without: ask!.eventID) } ?? []] as [String: Any]
if let d = down { out["downtime"] = ["label": d.activity.label, "a": d.slot.start.short, "b": d.slot.end.time, "day": longDay.string(from: d.slot.start), "rows": rowsOf(d.slot.start, extra: (d.activity.label, d.slot))] as [String: Any] }
var slots: [[String: String]] = [], cursor = now
while slots.count < 3, let s = nextFreeSlot(length: 1800, after: cursor, events: snap.events, calendar: cal) { slots.append(["day": longDay.string(from: s.start), "a": s.start.time, "b": s.end.time]); cursor = s.end + 7200 }
out["slots"] = slots
let resting = avg(r.b.restingHR.map(\.1)), variability = avg(r.b.hrv.map(\.1)), asleepHours = avg(nights.values.map { $0 / 60 })
out["health"] = ["resting": "\(Int(resting.rounded()))", "hrv": "\(Int(variability.rounded()))", "sleep": String(format: "%.1f", asleepHours), "spo2": "\(Int(r.b.spo2.last!.1.rounded()))"]
out["calm"] = done.filter { activity(for: $0) != nil }.sorted { $0.start > $1.start }.prefix(6).map { e -> [String: Any] in
    let before = r.hr.mean(in: DateInterval(start: e.start - 3600, end: e.start)), after = r.hr.mean(in: DateInterval(start: e.start, end: e.end + 3600))
    var drop = 0
    if let b = before, let a = after { drop = Int((b - a) / b * 100) }
    return ["title": e.title, "id": activity(for: e)!.rawValue, "when": longDay.string(from: e.start), "drop": drop]
}
out["moments"] = moments.map { e -> [String: String] in
    ["when": e.start.short, "title": e.title, "lift": r.lift[e.id].map(percent) ?? "", "answer": r.answers[e.id].map { $0 == .very ? "Very stressful" : "A bit stressful" } ?? ""]
}
let unanswered = done.filter { r.answers[$0.id] == nil && $0.start >= now - 5 * 86400 && (r.evidence[$0.id]?.elevation ?? .none) != MeetingEvidence.Elevation.none }
out["open"] = unanswered.sorted { $0.start > $1.start }.map { e -> [String: Any] in ["title": e.title, "when": e.start.short, "lift": Int(((r.lift[e.id] ?? 0) * 100).rounded())] }
out["ahead"] = events.filter { $0.start > now && $0.start < now + 14 * 86400 }.map { e -> [String: Any] in ["title": e.title, "a": ep(e.start), "b": ep(e.end), "calm": activity(for: e) != nil] }
FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject: out, options: [.sortedKeys]))
