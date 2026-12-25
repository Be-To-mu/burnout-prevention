import BurnoutCore
import Foundation
import Observation
import UserNotifications

/// The app's pipeline: Health + Calendar → learners → snapshot for the notification extension.
@MainActor @Observable
final class AppModel {
    enum Status: Equatable { case calm, spike(hr: Double) }

    struct Trend: Equatable {
        var restingHR: [(Date, Double)] = []
        var hrv: [(Date, Double)] = []
        var sleepHours: [(Date, Double)] = []
        var latestSpO2: Double?
        static func == (a: Trend, b: Trend) -> Bool {
            a.restingHR.map(\.1) == b.restingHR.map(\.1) && a.hrv.map(\.1) == b.hrv.map(\.1)
                && a.sleepHours.map(\.1) == b.sleepHours.map(\.1) && a.latestSpO2 == b.latestSpO2
        }
    }

    // State for the screens
    private(set) var snapshot: Snapshot?
    private(set) var status: Status = .calm
    private(set) var trend = Trend()
    private(set) var permissionProblems: [String] = []
    private(set) var isWorking = false
    private(set) var lastError: String?
    private(set) var laptopConnected = false

    /// Past meetings with a sustained spike or a positive check-in.
    struct StressMoment: Identifiable, Equatable {
        var event: CalEvent
        var lift: Double?
        var answer: Answer?
        var id: String { event.id }
    }
    private(set) var stressMoments: [StressMoment] = []
    /// Every past meeting (last 4 weeks) with its measured heart-rate lift and the person's own rating.
    private(set) var pastMeetings: [StressMoment] = []

    /// Past downtime that measurably settled heart rate, newest first.
    struct CalmMoment: Identifiable, Equatable {
        var event: CalEvent
        var activity: Activity
        var drop: Double?
        var id: String { event.id }
    }
    private(set) var calmHistory: [CalmMoment] = []

    /// Minutes per day with heart rate clearly above (stress) or below (calm) the person's own normal.
    struct DayBalance: Identifiable, Equatable {
        var day: Date
        var stressMinutes: Double
        var calmMinutes: Double
        var id: Date { day }
    }
    private(set) var dailyBalance: [DayBalance] = []

    /// Stress level per 30 minutes: mean heart-rate deviation from the person's own normal (z-score, clamped ±3).
    /// Above 0 = more stressed than usual, below 0 = calmer.
    struct StressPoint: Identifiable, Equatable {
        var time: Date
        var level: Double
        var id: Date { time }
    }
    private(set) var stressSeries: [StressPoint] = []
    private(set) var meetingIntervals: [DateInterval]?

    /// Downtime activities in the calendar that brought heart rate down at least once (demo: no minimum count).
    var calendarCalmers: [Activity] {
        var seen: [Activity] = []
        for m in calmHistory where (m.drop ?? 0) > 0 && !seen.contains(m.activity) { seen.append(m.activity) }
        return seen
    }

    /// "Did this help you unwind?" answers for past downtime, by event id.
    var activityRatings: [String: Bool] {
        get { GroupFile.read([String: Bool].self, from: learningURL("activityRatings.json")) ?? [:] }
        set { try? GroupFile.write(newValue, to: learningURL("activityRatings.json")) }
    }

    enum CheckIn: Identifiable, Equatable {
        case stress(StressMoment)
        case calm(CalmMoment)
        var id: String { switch self { case .stress(let m): "s-" + m.id; case .calm(let m): "c-" + m.id } }
        var date: Date { switch self { case .stress(let m): m.event.start; case .calm(let m): m.event.start } }
    }

    /// Questions still open from the last 5 days: stressful moments without an answer, downtime without a rating.
    var openCheckIns: [CheckIn] {
        let since = now().addingTimeInterval(-5 * 86400)
        let ratings = activityRatings
        let s = stressMoments.filter { $0.answer == nil && $0.event.start >= since }.map(CheckIn.stress)
        let c = calmHistory.filter { $0.drop != nil && ratings[$0.id] == nil && $0.event.start >= since }.map(CheckIn.calm)
        return (s + c).sorted { $0.date > $1.date }
    }

    func rate(_ m: CalmMoment, helped: Bool) {
        var r = activityRatings; r[m.id] = helped; activityRatings = r
    }

    func answer(_ m: StressMoment, _ a: Answer) async {
        record(answer: a, eventID: m.id, observedHR: nil)
        await refresh()
    }
    var personName: String {
        didSet { defaults.set(personName, forKey: "personName") }
    }
    struct NotificationSheet: Identifiable {
        enum Content {
            case checkIn(eventID: String?, title: String?, observedHR: Double?, at: Date?)
            case proposal(Plan)
        }

        let id = UUID()
        var content: Content
    }

    var notificationSheet: NotificationSheet?

    var profile: ProfileID {
        didSet { defaults.set(profile.rawValue, forKey: "profile") }
    }
    var demoMode: Bool {
        didSet { defaults.set(demoMode, forKey: "demoMode") }
    }
    var laptopURLString: String {
        didSet {
            guard laptopURLString != oldValue else { return }
            defaults.set(laptopURLString, forKey: "laptopURL")
            laptopConnected = false
            pendingCalendarMove = nil
            lastCalendarReply = nil
            unacknowledged = nil
        }
    }

    private let health: any HealthSource
    private let appleHealth: any HealthReader
    private(set) var usesAppleHealth: Bool
    var sourceLabel: String { usesAppleHealth ? "Apple Health" : "Sample data" }
    private(set) var todaySteps: Int?
    var canSwitchHealthSource: Bool { !isWorking && !savingReading }
    let calendar: CalendarStore
    private var healthPermissionProblem: String?
    private let defaults: UserDefaults
    private let groupFileURL: (String) -> URL
    private let embedder: TextEmbedder
    private let now: () -> Date
    private var pollTask: Task<Void, Never>?
    private var pendingCalendarMove: (id: String, move: BackToBackMove, expires: Date)?
    private var lastCalendarReply: (command: LaptopCommand, reply: LaptopCalendarReply)?
    private var refreshVersion = 0
    private var savingReading = false
    private var unacknowledged: (command: LaptopCommand, reply: LaptopCalendarReply?, failed: Bool)?
    private var liveHR: Double?
    private var lastLiveAt: Date?
    private var latestHR: Double?
    private(set) var latestSampleTime: Date?
    var currentTime: Date { now() }

    static let historyDays = 28

    init(health: any HealthSource = HealthStore(), appleHealth: any HealthReader = HealthStore(source: .appleHealth),
         calendar: CalendarStore = CalendarStore(),
         defaults: UserDefaults = .standard, groupFileURL: @escaping (String) -> URL = GroupFile.url,
         embedder: TextEmbedder = NLTextEmbedder(), now: @escaping () -> Date = Date.init) {
        self.health = health; self.calendar = calendar; self.defaults = defaults; self.embedder = embedder; self.now = now
        self.groupFileURL = groupFileURL
        self.appleHealth = appleHealth
        usesAppleHealth = defaults.bool(forKey: "usesAppleHealth")
        profile = defaults.string(forKey: "profile").flatMap(ProfileID.init(rawValue:)) ?? .walker
        demoMode = defaults.object(forKey: "demoMode") as? Bool ?? true
        let buildAddress = Bundle.main.object(forInfoDictionaryKey: "DoulaLaptopURL") as? String ?? ""
        laptopURLString = defaults.string(forKey: "laptopURL") ?? (buildAddress.isEmpty ? "http://172.20.10.2:8787" : buildAddress)
        personName = defaults.string(forKey: "personName") ?? "Sam Rivera"
    }

    var laptop: LaptopClient? { usesAppleHealth ? nil : URL(string: laptopURLString).map(LaptopClient.init) }

    // Keep answers and learned thresholds independent of the sample profiles.
    private func learningURL(_ name: String) -> URL {
        groupFileURL(usesAppleHealth ? "personal-" + name : name)
    }

    var confirmations: [Confirmation] {
        get { GroupFile.read([Confirmation].self, from: learningURL("confirmations.json")) ?? [] }
        set { try? GroupFile.write(newValue, to: learningURL("confirmations.json")) }
    }
    var threshold: StressThreshold {
        get { GroupFile.read(StressThreshold.self, from: learningURL("threshold.json")) ?? StressThreshold() }
        set { try? GroupFile.write(newValue, to: learningURL("threshold.json")) }
    }

    // MARK: Pipeline

    func useAppleHealth(_ enabled: Bool) async {
        guard canSwitchHealthSource, enabled != usesAppleHealth else { return }
        isWorking = true
        defer { isWorking = false }
        lastError = nil
        if enabled {
            do { try await appleHealth.requestAuthorization() }
            catch {
                lastError = "Couldn’t request Apple Health access. Try again on an unlocked iPhone."
                return
            }
        }
        refreshVersion += 1
        usesAppleHealth = enabled
        defaults.set(enabled, forKey: "usesAppleHealth")
        healthPermissionProblem = nil
        permissionProblems = []
        stopPolling()
        laptopConnected = false
        pendingCalendarMove = nil
        lastCalendarReply = nil
        unacknowledged = nil
        notificationSheet = nil
        liveHR = nil
        lastLiveAt = nil
        latestHR = nil
        latestSampleTime = nil
        todaySteps = nil
        snapshot = nil
        status = .calm
        trend = Trend()
        stressSeries = []
        dailyBalance = []
        stressMoments = []
        pastMeetings = []
        calmHistory = []
        await refresh()
        if !enabled { startPolling() }
    }

    private func requestHealthAccess() async {
        do {
            try await health.requestAuthorization()
            healthPermissionProblem = nil
        } catch {
            healthPermissionProblem = "Health access is off. Open Settings → Health → Data Access to allow Doula."
        }
    }

    /// Recompute the in-memory snapshot even with partial health data.
    func refresh() async {
        refreshVersion += 1
        let version = refreshVersion
        if !isWorking && !usesAppleHealth { await absorbPendingSpikes() }
        guard version == refreshVersion else { return }
        let reader: any HealthReader = usesAppleHealth ? appleHealth : health
        permissionProblems = [calendar.permissionProblem?.localizedDescription, healthPermissionProblem].compactMap { $0 }
        let calendarID = calendar.demoCalendarID
        let t = now()
        let from = t.addingTimeInterval(-Double(Self.historyDays) * 86400)
        // A meeting seven days away may move to Friday of the following week.
        let events = calendar.events(from: from, to: Calendar.current.date(byAdding: .day, value: 21, to: t)!)
        let groups = groupEvents(events, embedder: embedder)
        var failed = false
        func read<T: Sendable>(_ fallback: T, _ query: () async throws -> T) async -> T {
            do { return try await query() }
            catch { failed = true; return fallback }
        }
        let hr = await read([HRPoint]()) { try await reader.heartRate(from: from, to: t) }
        let steps = await read([(Date, Double)]()) { try await reader.steps(from: from, to: t) }
        let sleep = await read([SleepSegment]()) { try await reader.sleep(from: from, to: t) }
        let resting = await read([(Date, Double)]()) { try await reader.restingTrend(days: Self.historyDays) }
        let hrv = await read([(Date, Double)]()) { try await reader.hrv(from: from, to: t) }
        let oxygen = await read(Double?.none) { try await reader.latestSpO2() }
        guard version == refreshVersion, calendarID == calendar.demoCalendarID, !Task.isCancelled else { return }
        if failed && usesAppleHealth {
            permissionProblems.append("Some Apple Health readings couldn’t be loaded. Pull down to retry.")
        }
        let today = Calendar.current.startOfDay(for: t)
        let counts = steps.filter { $0.0 >= today && $0.0 <= t }
        todaySteps = counts.isEmpty ? nil : Int(counts.reduce(0) { $0 + $1.1 }.rounded())
        let latest = hr.max(by: { $0.date < $1.date })
        latestHR = latest?.bpm
        latestSampleTime = latest?.date
        if let lastLiveAt, t.timeIntervalSince(lastLiveAt) >= 1800 {
            liveHR = nil
            status = .calm
        }
        let past = events.filter { $0.start < t && $0.isAllDay != true && $0.duration > 0 }
        meetingIntervals = calendar.demoCalendarName == nil ? nil : past.filter { activity(for: $0) == nil }.map(\.interval)
        let baseline = learnBaseline(hr: hr, steps: steps, busy: past)
        let fOf: (CalEvent) -> Set<Factor> = { factors(for: $0, in: events, groupOf: { groups[$0] }) }
        let analysisHR = usesAppleHealth && baseline.mean.isEmpty ? [] : hr
        let scores = learnFactors(events: past, factorsOf: fOf, hr: analysisHR, baseline: baseline, confirmations: confirmations, hrv: hrv)
        let recovery = learnRecovery(events: past.filter { $0.end <= t }, hr: hr, sleep: sleep)

        let snap = Snapshot(written: t, events: events.filter { $0.end >= t.addingTimeInterval(-86400) }, groups: groups,
                            factorScores: scores, recovery: recovery, baseline: baseline, threshold: threshold,
                            profile: profile, demoMode: demoMode)
        // Only the demo notification extension consumes the shared snapshot.
        if !usesAppleHealth {
            do { try SnapshotStore.write(snap, to: groupFileURL("snapshot.json")) }
            catch { lastError = "Couldn't save the snapshot: \(error.localizedDescription)" }
        }
        snapshot = snap
        let cal = Calendar.current
        let nights = sleepMinutesByNight(sleep)
        let awakeByNight = Dictionary(grouping: sleep.filter { $0.stage == .awake }) {
            cal.startOfDay(for: $0.start - 12 * 3600)
        }.mapValues { $0.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) } }
        let readingsByDay = Dictionary(grouping: analysisHR) { cal.startOfDay(for: $0.date) }
        var spikes: [DateInterval] = []
        dailyBalance = readingsByDay.map { day, readings in
            let previous = cal.date(byAdding: .day, value: -1, to: day)!
            let cutoff = snap.threshold.effective(sleptHours: nights[previous].map { $0 / 60 },
                                                  interrupted: awakeByNight[previous, default: 0] >= 30 * 60)
            let runs = spikeIntervals(hr: readings, baseline: baseline, threshold: cutoff, steps: steps)
            spikes += runs
            return DayBalance(day: day, stressMinutes: runs.reduce(0) { $0 + $1.duration / 60 },
                              calmMinutes: Double(readings.filter { baseline.z($0) <= -0.5 }.count) * 5)
        }.sorted { $0.day < $1.day }
        // Explicit controller readings drive the demo. Otherwise only infer a current spike from recent samples.
        if liveHR == nil {
            if let latest, t.timeIntervalSince(latest.date) <= 300,
               !baseline.mean.isEmpty, spikes.contains(where: { $0.contains(latest.date) }) {
                status = .spike(hr: latest.bpm)
            } else {
                status = .calm
            }
        }
        var buckets: [Date: (Double, Int)] = [:]
        for p in analysisHR where p.date <= t {
            let b = Date(timeIntervalSinceReferenceDate: (p.date.timeIntervalSinceReferenceDate / 1800).rounded(.down) * 1800)
            let v = buckets[b] ?? (0, 0)
            buckets[b] = (v.0 + baseline.z(p), v.1 + 1)
        }
        stressSeries = buckets.map { StressPoint(time: $0.key, level: max(-3, min(3, $0.value.0 / Double($0.value.1)))) }
            .sorted { $0.time < $1.time }
        let completed = past.filter { $0.end <= t }
        calmHistory = completed.compactMap { e -> CalmMoment? in
            guard let a = activity(for: e) else { return nil }
            let before = meanHeartRate(hr, in: DateInterval(start: e.start.addingTimeInterval(-3600), end: e.start))
            let after = meanHeartRate(hr, in: DateInterval(start: e.start, end: e.end.addingTimeInterval(3600)))
            let drop = before.flatMap { b in after.map { (b - $0) / b } }
            return CalmMoment(event: e, activity: a, drop: drop)
        }.sorted { $0.event.start > $1.event.start }
        let answers = Dictionary(confirmations.map { ($0.eventID, $0.answer) }, uniquingKeysWith: { _, b in b })
        pastMeetings = completed.filter { activity(for: $0) == nil }.map { e in
            StressMoment(event: e, lift: meanHeartRate(analysisHR, in: e.interval).map { $0 / baseline.mean(at: e.start) - 1 }, answer: answers[e.id])
        }.sorted { $0.event.start > $1.event.start }
        stressMoments = pastMeetings.filter { m in
            m.answer == .very || m.answer == .aBit ||
                (m.answer == nil && spikes.contains { $0.start < m.event.end && m.event.start < $0.end })
        }
        trend = Trend(restingHR: resting, hrv: hrv,
                      sleepHours: nights.map { ($0.key, $0.value / 60) }.sorted { $0.0 < $1.0 }, latestSpO2: oxygen)
    }

    /// Keep failed writes queued until HealthKit is available. APNs and polling can deliver the same reading.
    private func absorbPendingSpikes() async {
        guard !savingReading else { return }
        savingReading = true
        defer { savingReading = false }
        let url = groupFileURL("pending.json")
        for p in PendingStore.read(url: url).sorted(by: { $0.at < $1.at }) {
            if let resetAt = defaults.object(forKey: "resetAt") as? Date, p.at <= resetAt {
                PendingStore.remove(p, url: url)
                continue
            }
            guard p.profile == nil || p.profile == profile else { continue }
            let key = "lastReading.\(profile.rawValue).\(p.kind?.rawValue ?? "spike")"
            if let last = defaults.object(forKey: key) as? Date, p.at <= last {
                PendingStore.remove(p, url: url)
                continue
            }
            let points = p.kind == .calm ? [HRPoint(date: p.at, bpm: p.hr)] :
                (0..<10).map { HRPoint(date: p.at + Double($0 - 9) * 60, bpm: p.hr + Double($0 % 3)) }
            if now().timeIntervalSince(p.at) < 1800, p.at >= (lastLiveAt ?? .distantPast) {
                lastLiveAt = p.at
                liveHR = p.hr
                status = p.kind == .calm ? .calm : .spike(hr: p.hr)
            }
            do {
                try await health.write(SampleBundle(heartRate: points), profile: profile, replacingHistory: false)
                defaults.set(p.at, forKey: key)
                PendingStore.remove(p, url: url)
            } catch {
                lastError = "Couldn't save the live reading. \(error.localizedDescription)"
                break
            }
        }
    }

    func loadSamples(preservingResponses: Bool = false, for newProfile: ProfileID? = nil) async {
        guard !usesAppleHealth, !isWorking else { return }
        lastError = nil
        isWorking = true; defer { isWorking = false }
        refreshVersion += 1
        await requestHealthAccess()
        guard healthPermissionProblem == nil else { await refresh(); return }
        let target = newProfile ?? profile
        let t = now()
        let from = t.addingTimeInterval(-Double(Self.historyDays) * 86400)
        let events = calendar.events(from: from, to: t).filter { $0.isAllDay != true }
        let groups = groupEvents(events, embedder: embedder)
        let p = makeProfile(target, events: events, groupOf: { groups[$0] })
        let bundle = generateSamples(events: events, profile: p, from: from, to: t, seed: 42)
        do {
            try await health.write(bundle, profile: target, replacingHistory: true)
            if target != profile {
                profile = target
                lastLiveAt = nil
                liveHR = nil
                status = .calm
                activityRatings = [:]
                notificationSheet = nil
            }
            if preservingResponses {
                let existing = confirmations
                let answeredIDs = Set(existing.map(\.eventID))
                confirmations = bundle.confirmations.filter { !answeredIDs.contains($0.eventID) } + existing
            } else {
                confirmations = bundle.confirmations
                threshold = StressThreshold()
            }
            lastError = nil
        } catch {
            lastError = "Couldn't write sample health data: \(error.localizedDescription)"
        }
        await absorbPendingSpikes()
        await refresh()
    }

    func reset() async {
        guard !usesAppleHealth, !isWorking else { return }
        pendingCalendarMove = nil
        lastCalendarReply = nil
        isWorking = true; defer { isWorking = false }
        refreshVersion += 1
        var failures: [String] = []
        if calendar.demoCalendarID != nil {
            do { try calendar.resetDemo() } catch { failures.append(error.localizedDescription) }
        }
        do { try await health.deleteDemoSamples() }
        catch { failures.append("Couldn’t clear sample health data. \(error.localizedDescription)") }
        lastError = failures.isEmpty ? nil : failures.joined(separator: " ")
        confirmations = []
        activityRatings = [:]
        threshold = StressThreshold()
        status = .calm
        notificationSheet = nil
        liveHR = nil
        lastLiveAt = nil
        defaults.set(now(), forKey: "resetAt")
        _ = PendingStore.takeAll(url: groupFileURL("pending.json"))
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        await refresh()
    }

    @discardableResult
    func handle(_ c: LaptopCommand) async -> LaptopCalendarReply? {
        guard !usesAppleHealth else { return nil }
        switch c.name {
        case .loadSamples: await loadSamples()
        case .reset: await reset()
        case .setProfile:
            if let p = c.arg.flatMap(ProfileID.init(rawValue:)), p != profile { await loadSamples(for: p) }
        case .reviewCalendarMove, .confirmCalendarMove:
            if let lastCalendarReply, lastCalendarReply.command == c { return lastCalendarReply.reply }
            let reply = c.name == .reviewCalendarMove ? await reviewCalendarMove(c) : confirmCalendarMove(id: c.arg)
            lastCalendarReply = (c, reply)
            return reply
        }
        return nil
    }

    private func reviewCalendarMove(_ command: LaptopCommand) async -> LaptopCalendarReply {
        pendingCalendarMove = nil
        guard calendar.authorizationStatus == .fullAccess, calendar.demoCalendarID != nil else {
            return LaptopCalendarReply(message: "Choose a demo calendar in Doula on your iPhone.")
        }
        if command.target == nil { await refresh() }
        guard !Task.isCancelled, let id = command.arg else {
            return LaptopCalendarReply(message: "Review the calendar move again.")
        }

        let t = now()
        let scheduleEnd = t + 14 * 86400
        let schedule = calendar.events(from: t, to: scheduleEnd)
        let candidates: [CalEvent]
        let targetID: String?
        if let target = command.target {
            let title = target.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let matches = schedule.filter { $0.start == target.start && $0.title.trimmingCharacters(in: .whitespacesAndNewlines) == title }
            guard matches.count == 1, let match = matches.first else {
                return LaptopCalendarReply(message: "Doula couldn't identify that event on the selected demo calendar.")
            }
            targetID = match.id
            candidates = schedule
        } else {
            targetID = nil
            let flaggedIDs = Set(flaggedUpcoming.map(\.id))
            candidates = schedule.filter { flaggedIDs.contains($0.id) }
        }

        guard let move = proposeBackToBackMove(for: candidates, in: schedule, at: t,
                                               through: scheduleEnd, targetEventID: targetID) else {
            return LaptopCalendarReply(message: command.target == nil
                ? "No calendar move is available for upcoming flagged meetings."
                : "No move with a 20-minute break is available for that event.")
        }
        do { try calendar.validate(move, at: t) }
        catch { return LaptopCalendarReply(message: error.localizedDescription) }

        pendingCalendarMove = (id, move, t + 5 * 60)
        return LaptopCalendarReply(proposal: .init(
            id: id, title: move.event.title, neighbour: move.neighbour.title,
            calendarName: calendar.demoCalendarName ?? "",
            start: move.event.start, end: move.event.end,
            proposedStart: move.slot.start, proposedEnd: move.slot.end, timeZone: TimeZone.current.identifier,
            organiserEmail: move.event.organizerIsSelf ? nil : move.event.organizerEmail
        ))
    }

    private func confirmCalendarMove(id: String?) -> LaptopCalendarReply {
        let t = now()
        guard let pendingCalendarMove, pendingCalendarMove.id == id, pendingCalendarMove.expires > t else {
            return LaptopCalendarReply(message: "Review the calendar move again.")
        }
        self.pendingCalendarMove = nil
        do {
            try calendar.move(pendingCalendarMove.move, at: t)
            Task { await refresh() }
            return LaptopCalendarReply(moved: true)
        } catch {
            return LaptopCalendarReply(message: error.localizedDescription)
        }
    }

    // MARK: Answers and proposals (used by notification actions and the proposal screen)

    func record(answer: Answer, eventID: String?, observedHR: Double?, at observedAt: Date? = nil) {
        if let id = eventID { confirmations = confirmations.filter { $0.eventID != id } + [Confirmation(eventID: id, answer: answer)] }
        let moment = pastMeetings.first { $0.id == eventID }
        let at = observedAt ?? moment?.event.start ?? now()
        let measured = moment?.lift.map { (1 + $0) * (snapshot?.baseline.mean(at: at) ?? 0) }
        if let hr = observedHR ?? measured, let snap = snapshot, !snap.baseline.mean.isEmpty {
            var t = threshold
            t.apply(answer, observedZ: snap.baseline.z(HRPoint(date: at, bpm: hr)))
            threshold = t
        }
    }

    struct Plan: Equatable {
        var current: CalEvent?
        var explanation: String?
        var move: MoveProposal?
        var downtime: DowntimeProposal?
        var fallback: FallbackProposal?
        var calendarID: String?
        var calendarName: String?
        var target: CalEvent?
    }

    var proposedDowntime: DowntimeProposal? {
        guard let snap = snapshot else { return nil }
        return proposeDowntime(at: now(), events: snap.events, recovery: snap.recovery)
    }

    func plan(afterEventID id: String?, at t: Date? = nil) -> Plan {
        guard let snap = snapshot else { return Plan() }
        let recovery = snap.recovery
        let t = t ?? now()
        // The event may be older than the snapshot window (or a demo event): look in the history too.
        let current = id.map { sourceID in
            snap.events.first { $0.id == sourceID } ?? pastMeetings.first { $0.id == sourceID }?.event
        } ?? currentEvent(at: t, events: snap.events)
        var plan = Plan(current: current, downtime: proposeDowntime(at: t, events: snap.events, recovery: recovery),
                        calendarID: calendar.demoCalendarID, calendarName: calendar.demoCalendarName)
        if let current {
            let fOf: (CalEvent) -> Set<Factor> = { snap.factorsOf($0) }
            plan.explanation = explanation(for: current, factorsOf: fOf, scores: snap.factorScores)
            plan.move = proposeMove(after: current, at: t, events: snap.events, factorsOf: fOf, scores: snap.factorScores)
            plan.target = snap.events.first { $0.id == plan.move?.eventID }
        }
        return plan
    }

    struct Flagged: Identifiable, Equatable {
        var event: CalEvent
        var factor: Factor
        var reason: String { factor.label }
        var id: String { event.id }
    }

    /// Upcoming events (next 7 days) that share a known stress factor, strongest factor first.
    var flaggedUpcoming: [Flagged] {
        guard let snap = snapshot else { return [] }
        let t = now()
        let stressors = snap.factorScores.filter(\.isStressor)
        return snap.events.filter { $0.isAllDay != true && $0.duration > 0 && $0.start > t && $0.start <= t.addingTimeInterval(7 * 86400) && activity(for: $0) == nil }.compactMap { e in
            let fs = snap.factorsOf(e)
            return stressors.first { fs.contains($0.factor) }.map { Flagged(event: e, factor: $0.factor) }
        }
    }

    /// All flagged events planned together: adjacent stressful pairs move only the later one, and every move
    /// gets its own slot and day.
    var weekPlan: [String: WeekAction] {
        guard let snap = snapshot else { return [:] }
        return planWeek(flagged: flaggedUpcoming.map { ($0.event, $0.factor) }, events: snap.events, factorsOf: { snap.factorsOf($0) })
    }

    func weekAction(for f: Flagged) -> WeekAction? { weekPlan[f.event.id] }

    /// Where a flagged event could move, if the week plan moves it.
    func moveProposal(for f: Flagged) -> MoveProposal? {
        if case .move(let p)? = weekAction(for: f) { return p }
        return nil
    }

    /// Human label for a factor; event groups are named after their most common title.
    func label(_ f: Factor) -> String {
        guard case .group(let g) = f, let snap = snapshot else { return f.label }
        let titles = snap.events.filter { snap.groups[$0.id] == g }.map(\.title)
        let common = Dictionary(grouping: titles, by: { $0 }).max { $0.value.count < $1.value.count }?.key
        return common.map { "events like “\($0)”" } ?? "similar events"
    }

    /// The next few free slots of `minutes` (today and the next two days), spaced at least two hours apart.
    func freeSlots(minutes: Int, count: Int = 3) -> [DateInterval] {
        guard let snap = snapshot else { return [] }
        var out: [DateInterval] = [], t = now()
        while out.count < count, let s = nextFreeSlot(length: Double(minutes) * 60, after: t, events: snap.events) {
            out.append(s); t = s.end.addingTimeInterval(2 * 3600)
        }
        return out
    }

    func book(_ title: String, at slot: DateInterval, calendarID: String) async -> Bool {
        do {
            try calendar.bookConfirmed([(title, slot)], calendarID: calendarID, at: now())
            lastError = nil
        } catch {
            lastError = error.localizedDescription
            await refresh()
            return false
        }
        await refresh()
        return true
    }

    var currentHR: Double? { liveHR ?? latestHR }
    var hasRecentReading: Bool {
        liveHR != nil || latestSampleTime.map { now().timeIntervalSince($0) < 1800 } == true
    }

    // MARK: Laptop

    func registerPushToken(_ token: String) {
        defaults.set(token, forKey: "pushToken")
        Task { await laptop?.register(token: token) }
    }

    /// Polls the laptop every second while the app is in the foreground.
    func startPolling() {
        guard !usesAppleHealth else { return }
        pollTask?.cancel()
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.pollOnce()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        if let token = defaults.string(forKey: "pushToken") { Task { await laptop?.register(token: token) } }
    }

    func stopPolling() { pollTask?.cancel(); pollTask = nil }

    private func pollOnce() async {
        let peer = laptop
        let state = await peer?.pollState()
        guard !Task.isCancelled, peer?.baseURL == laptop?.baseURL else { return }
        guard let peer, let s = state else { laptopConnected = false; return }
        laptopConnected = true
        guard !isWorking, !savingReading else { return }
        for c in s.commands {
            guard !Task.isCancelled, peer.baseURL == laptop?.baseURL else { return }
            if unacknowledged?.command != c {
                let reply = await handle(c)
                let failed = !c.name.isCalendarMove && (lastError != nil || (c.name != .reset && healthPermissionProblem != nil))
                unacknowledged = (c, reply, failed)
            }
            guard let result = unacknowledged, peer.baseURL == laptop?.baseURL,
                  await peer.ack(c.id, calendar: result.reply, failed: result.failed) else { return }
            unacknowledged = nil
        }
        await receive(s)
        await showMissedCheckIn(s.checkIn)
    }

    /// The controller only includes this when APNs could not deliver End event.
    func showMissedCheckIn(_ question: LaptopState.CheckIn?) async {
        guard !usesAppleHealth, let question, question.profile == profile, (1...300).contains(question.hr),
              now().timeIntervalSince(question.at) < 86400, notificationSheet == nil,
              question.at > (defaults.object(forKey: "resetAt") as? Date ?? .distantPast),
              defaults.string(forKey: "lastCheckIn") != question.id.uuidString else { return }
        if snapshot == nil { await refresh() }
        guard !usesAppleHealth else { return }
        let event = currentEvent(at: question.at, events: snapshot?.events ?? [])
        if let event {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["checkin-\(event.id)"])
        }
        notificationSheet = .init(content: .checkIn(eventID: event?.id, title: event?.title,
                                                   observedHR: question.hr, at: question.at))
        defaults.set(question.id.uuidString, forKey: "lastCheckIn")
    }

    func receive(_ state: LaptopState) async {
        guard !usesAppleHealth, state.profile == profile, state.hr.isFinite, (1...300).contains(state.hr),
              state.stress == "spike" || state.stress == "calm" else { return }
        let kind: PushPayload.Kind = state.stress == "spike" ? .spike : .calm
        guard state.reading == true || kind == .spike else { return }
        let key = "lastReading.\(profile.rawValue).\(kind.rawValue)"
        guard state.at > (defaults.object(forKey: "resetAt") as? Date ?? .distantPast),
              state.at > (defaults.object(forKey: key) as? Date ?? .distantPast) else { return }
        PendingStore.appendSpike(eventID: nil, at: state.at, hr: state.hr, profile: profile, kind: kind,
                                 url: groupFileURL("pending.json"))
        await refresh()
        if !usesAppleHealth, let snapshot, kind == .spike {
            updateCheckIn(for: PushPayload(kind: kind, hr: state.hr, at: state.at, profile: profile),
                          snapshot: snapshot, now: now())
        }
    }
}
