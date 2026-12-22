import Foundation

public struct Profile: Sendable {
    public let id: ProfileID
    public let hiddenCause: Factor
    public let recovery: [Activity: Double]

    public init(id: ProfileID, hiddenCause: Factor, recovery: [Activity: Double]) {
        self.id = id
        self.hiddenCause = hiddenCause
        self.recovery = recovery
    }
}

public func makeProfile(_ id: ProfileID, events: [CalEvent], groupOf _: (String) -> Int?) -> Profile {
    switch id {
    case .walker:
        var appearances: [String: Int] = [:]
        for event in events where event.duration > 0 && activity(for: event) == nil {
            let people = Set(event.attendeeEmails.map { $0.lowercased() })
            for person in people where !person.isEmpty && person != selfEmail {
                appearances[person, default: 0] += 1
            }
        }
        let mostFrequent = appearances.keys.sorted().max {
            appearances[$0, default: 0] < appearances[$1, default: 0]
        }
        return Profile(id: id, hiddenCause: mostFrequent.map(Factor.person) ?? .backToBack,
                       recovery: [.walk: 0.15, .gym: 0.08, .movie: 0.02])
    case .moviePerson:
        return Profile(id: id, hiddenCause: .backToBack, recovery: [.movie: 0.15, .walk: 0.03, .gym: 0.05])
    }
}

public struct SampleBundle: Sendable {
    public var heartRate: [HRPoint]
    public var hrv: [(Date, Double)]
    public var restingHR: [(Date, Double)]
    /// Percentage points (for example, 98 represents 98%).
    public var spo2: [(Date, Double)]
    public var sleep: [SleepSegment]
    public var steps: [(Date, Double)]
    public var confirmations: [Confirmation]

    public init(heartRate: [HRPoint] = [], hrv: [(Date, Double)] = [], restingHR: [(Date, Double)] = [],
                spo2: [(Date, Double)] = [], sleep: [SleepSegment] = [], steps: [(Date, Double)] = [],
                confirmations: [Confirmation] = []) {
        self.heartRate = heartRate
        self.hrv = hrv
        self.restingHR = restingHR
        self.spo2 = spo2
        self.sleep = sleep
        self.steps = steps
        self.confirmations = confirmations
    }
}

/// Generates synthetic data in the half-open interval [from, to), using local calendar days.
public func generateSamples(events: [CalEvent], profile: Profile, from: Date, to: Date, seed: UInt64,
                            calendar: Calendar = .current) -> SampleBundle {
    var bundle = SampleBundle()
    guard from < to else { return bundle }

    let ordered = events.filter { $0.duration > 0 }.sorted {
        $0.start == $1.start ? $0.id < $1.id : $0.start < $1.start
    }
    let meetings = ordered.filter { activity(for: $0) == nil }
    let walks = ordered.filter { activity(for: $0) == .walk }
    let causeIDs = Set(meetings.filter {
        factors(for: $0, in: meetings, groupOf: { _ in nil }, calendar: calendar).contains(profile.hiddenCause)
    }.map(\.id))
    var random = SampleRandom(state: seed)
    // HRV has its own stream so adding it leaves the heart rate, sleep and steps exactly as before.
    var hrvRandom = SampleRandom(state: seed ^ 0x4852_5600)

    let firstDay = calendar.startOfDay(for: from)
    if let yesterday = calendar.date(byAdding: .day, value: -1, to: firstDay) {
        bundle.sleep += night(after: yesterday, meetings: meetings, from: from, to: to,
                              calendar: calendar, random: &random)
    }
    var day = firstDay
    while let tomorrow = calendar.date(byAdding: .day, value: 1, to: day), day < to {
        let awakeFrom = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: day)!
        let awakeUntil = calendar.date(bySettingHour: 23, minute: 0, second: 0, of: day)!
        let dailyMeetings = meetings.filter { $0.end > day && $0.start < tomorrow }
        let dailyWalks = walks.filter { $0.end > day && $0.start < tomorrow }
        let hasCause = dailyMeetings.contains { causeIDs.contains($0.id) }
        let window = from..<to

        for date in stride(from: awakeFrom, to: min(awakeUntil, to), by: 300) where window.contains(date) {
            let ongoing = dailyMeetings.filter { covers($0, date) }
            let lift = ongoing.contains { causeIDs.contains($0.id) } ? 1.28 : (ongoing.isEmpty ? 1 : 1.06)
            let bpm = restingCurve(at: date, calendar: calendar) * lift + 3 * random.normal()
            bundle.heartRate.append(HRPoint(date: date, bpm: bpm))
            // HRV every five minutes, like a Series 12 or Ultra 4: lower in stressful meetings, higher after a walk.
            let meetingEffect = ongoing.contains { causeIDs.contains($0.id) } ? 0.7 : (ongoing.isEmpty ? 1 : 0.9)
            let afterWalk = dailyWalks.contains { $0.end <= date && date < $0.end + 3600 } ? 1.2 : 1
            bundle.hrv.append((date, (55 + 3 * hrvRandom.normal()) * (hasCause ? 0.85 : 1) * meetingEffect * afterWalk))
        }
        // The three daily HRV readings used to draw from the main stream here. Keep those draws so
        // resting heart rate, oxygen, steps and the following days stay exactly as they were.
        for hour in [8, 13, 20] where window.contains(calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)!) {
            _ = random.normal()
        }
        if window.contains(awakeFrom) {
            bundle.restingHR.append((awakeFrom, 66 + (hasCause ? 1.5 : 0) + random.normal()))
        }
        for date in stride(from: day, to: min(tomorrow, to), by: 7200) where window.contains(date) {
            bundle.spo2.append((date, min(99, max(94, 97 + random.normal()))))
        }
        for date in stride(from: day, to: min(tomorrow, to), by: 900) where window.contains(date) {
            var count: Double = 0
            if !dailyMeetings.contains(where: { covers($0, date) }) {
                if dailyWalks.contains(where: { covers($0, date) }) {
                    count = (1500 + 50 * random.normal()).rounded()
                } else if date >= awakeFrom && date < awakeUntil {
                    count = max(0, (35 + 15 * random.normal()).rounded())
                }
            }
            bundle.steps.append((date, count))
        }
        bundle.sleep += night(after: day, meetings: dailyMeetings, from: from, to: to,
                              calendar: calendar, random: &random)
        day = tomorrow
    }

    for event in ordered {
        guard let activity = activity(for: event), let effect = profile.recovery[activity], effect > 0 else { continue }
        let before = bundle.heartRate.filter { $0.date >= event.start - 3600 && $0.date < event.start }
        let baseline = before.isEmpty
            ? restingCurve(at: event.start, calendar: calendar)
            : before.reduce(0) { $0 + $1.bpm } / Double(before.count)
        let recovery = event.start..<(event.end + 3600)
        for index in bundle.heartRate.indices where recovery.contains(bundle.heartRate[index].date) {
            let date = bundle.heartRate[index].date
            guard !meetings.contains(where: { covers($0, date) }) else { continue }
            bundle.heartRate[index].bpm = baseline * (1 - effect) + random.normal()
        }
    }

    let past = meetings.filter { $0.start >= from && $0.end <= to && causeIDs.contains($0.id) }
    let answered = past.shuffled(using: &random).prefix((past.count + 1) / 2)
    bundle.confirmations = answered.enumerated().map { index, event in
        Confirmation(eventID: event.id, answer: (index + 1).isMultiple(of: 5) ? .aBit : .very)
    }
    return bundle
}

private func covers(_ event: CalEvent, _ date: Date) -> Bool {
    event.start <= date && date < event.end
}

private func restingCurve(at date: Date, calendar: Calendar) -> Double {
    let hour = Double(calendar.component(.hour, from: date)) + Double(calendar.component(.minute, from: date)) / 60
    return 66 + 4 * max(0, 1 - abs(hour - 13) / 7)
}

private func night(after day: Date, meetings: [CalEvent], from: Date, to: Date,
                   calendar: Calendar, random: inout SampleRandom) -> [SleepSegment] {
    let start = calendar.date(bySettingHour: 23, minute: 0, second: 0, of: day)!
    guard start < to, start + 8 * 3600 > from else { return [] }
    let meetingSeconds = meetings.filter { calendar.isDate($0.start, inSameDayAs: day) }.reduce(0) { $0 + $1.duration }
    let stages: [(SleepStage, Double)]
    let variation = min(10, max(-10, 5 * random.normal()))
    if meetingSeconds >= 240 * 60 {
        stages = [(.core, 90), (.deep, 45), (.awake, 15), (.core, 75), (.awake, 20), (.rem, 65), (.core, 75 + variation)]
    } else {
        stages = [(.core, 100), (.deep, 60), (.awake, 5), (.core, 120), (.rem, 75), (.core, 100 + variation)]
    }
    var cursor = start
    return stages.compactMap { stage, minutes in
        let lower = max(from, cursor)
        cursor += minutes * 60
        let upper = min(to, cursor)
        guard lower < upper else { return nil }
        return SleepSegment(start: lower, end: upper, stage: stage)
    }
}

private struct SampleRandom: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }

    mutating func normal() -> Double {
        let unit = max(Double.leastNonzeroMagnitude, Double.random(in: 0..<1, using: &self))
        let angle = Double.random(in: 0..<1, using: &self) * 2 * .pi
        return sqrt(-2 * log(unit)) * cos(angle)
    }
}
