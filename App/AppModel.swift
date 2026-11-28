import BurnoutCore
import Foundation
import Observation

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

    /// Past events that were measurably stressful (heart rate ≥ 15% above normal) or that the person called stressful.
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

    /// Downtime activities in the calendar that brought heart rate down at least once (demo: no minimum count).
    var calendarCalmers: [Activity] {
        var seen: [Activity] = []
        for m in calmHistory where (m.drop ?? 0) > 0 && !seen.contains(m.activity) { seen.append(m.activity) }
        return seen
    }

    /// "Did this help you unwind?" answers for past downtime, by event id.
    var activityRatings: [String: Bool] {
        get { GroupFile.read([String: Bool].self, from: groupFileURL("activityRatings.json")) ?? [:] }
        set { try? GroupFile.write(newValue, to: groupFileURL("activityRatings.json")) }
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
        let c = calmHistory.filter { ratings[$0.id] == nil && $0.event.start >= since }.map(CheckIn.calm)
        return (s + c).sorted { $0.date > $1.date }
    }

    /// Demo only: two recent stressful events that always appear in Recent events and All past events.
    private func demoMoments(answers: [String: Answer]) -> [StressMoment] {
        let c = Calendar.current, today = c.startOfDay(for: now())
        func at(_ days: Int, _ h: Int, minutes: Int) -> (Date, Date) {
            let s = c.date(byAdding: DateComponents(day: -days, hour: h), to: today)!
            return (s, s.addingTimeInterval(Double(minutes) * 60))
        }
        let samples: [(String, String, (Date, Date), Double)] = [
            ("demo-quarterly-review", "Quarterly review with Jordan", at(1, 10, minutes: 60), 0.32),
            ("demo-escalation-call", "Client escalation call", at(2, 16, minutes: 45), 0.27),
        ]
        return samples.map { id, title, time, lift in
            StressMoment(event: CalEvent(id: id, title: title, notes: "Sample event for the demo.", start: time.0, end: time.1,
                                         organizerEmail: "jordan@example.test", organizerIsSelf: false,
                                         attendeeEmails: ["jordan@example.test"], isOnline: true, calendarID: "demo"),
                         lift: lift, answer: answers[id])
        }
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
            case checkIn(eventID: String?, title: String?, observedHR: Double?)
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
        didSet { defaults.set(laptopURLString, forKey: "laptopURL") }
    }

    let health: any HealthSource
    let calendar: CalendarStore
    private var healthPermissionProblem: String?
    private let defaults: UserDefaults
    private let groupFileURL: (String) -> URL
    private let embedder: TextEmbedder
    private let now: () -> Date
    private var pollTask: Task<Void, Never>?
    /// The last generated sample bundle, used for demo graphs if Apple Health returns nothing.
    private var lastSamples: SampleBundle?

    static let historyDays = 28

    init(health: any HealthSource = HealthStore(), calendar: CalendarStore = CalendarStore(),
         defaults: UserDefaults = .standard, groupFileURL: @escaping (String) -> URL = GroupFile.url,
         embedder: TextEmbedder = NLTextEmbedder(), now: @escaping () -> Date = Date.init) {
        self.health = health; self.calendar = calendar; self.defaults = defaults; self.embedder = embedder; self.now = now
        self.groupFileURL = groupFileURL
        profile = defaults.string(forKey: "profile").flatMap(ProfileID.init(rawValue:)) ?? .walker
        demoMode = defaults.object(forKey: "demoMode") as? Bool ?? true
        let buildAddress = Bundle.main.object(forInfoDictionaryKey: "DoulaLaptopURL") as? String ?? ""
        laptopURLString = defaults.string(forKey: "laptopURL") ?? (buildAddress.isEmpty ? "http://172.20.10.2:8787" : buildAddress)
        personName = defaults.string(forKey: "personName") ?? "Sam Rivera"
    }

    var laptop: LaptopClient? { URL(string: laptopURLString).map(LaptopClient.init) }

    // MARK: Stored learning state (App Group, shared with the extension)

    var confirmations: [Confirmation] {
        get { GroupFile.read([Confirmation].self, from: groupFileURL("confirmations.json")) ?? [] }
        set { try? GroupFile.write(newValue, to: groupFileURL("confirmations.json")) }
    }
    var threshold: StressThreshold {
        get { GroupFile.read(StressThreshold.self, from: groupFileURL("threshold.json")) ?? StressThreshold() }
        set { try? GroupFile.write(newValue, to: groupFileURL("threshold.json")) }
    }

    // MARK: Pipeline

    /// Asked on first launch: calendar first (nothing works without it), then Health.
    func requestPermissions() async {
        _ = try? await calendar.requestAccess()
        await requestHealthAccess()
    }

    func requestHealthAccess() async {
        do {
            try await health.requestAuthorization()
            healthPermissionProblem = nil
        } catch {
            healthPermissionProblem = "Health access is off. Open Settings → Health → Data Access to allow Doula."
        }
    }

    /// Re-reads Health and Calendar, re-learns, and rewrites the snapshot. Writes a snapshot even with missing data.
    func refresh() async {
        permissionProblems = [calendar.permissionProblem?.localizedDescription, healthPermissionProblem].compactMap { $0 }
        let calendarID = calendar.demoCalendarID
        let t = now()
        let from = t.addingTimeInterval(-Double(Self.historyDays) * 86400)
        let events = calendar.events(from: from, to: t.addingTimeInterval(14 * 86400))
        let groups = groupEvents(events, embedder: embedder)

        var hr = (try? await health.heartRate(from: from, to: t)) ?? []
        var steps = (try? await health.steps(from: from, to: t)) ?? []
        var sleep = (try? await health.sleep(from: from, to: t)) ?? []
        // Demo: if Health returned nothing (access off or not yet written), use the generated sample data directly.
        let usingSampleFallback = demoMode && hr.isEmpty && lastSamples != nil
        if usingSampleFallback, let b = lastSamples { hr = b.heartRate; steps = b.steps; sleep = b.sleep }

        guard calendarID == calendar.demoCalendarID else { return }
        let past = events.filter { $0.start < t }
        let baseline = learnBaseline(hr: hr, steps: steps, busy: past)
        let fOf: (CalEvent) -> Set<Factor> = { factors(for: $0, in: events, groupOf: { groups[$0] }) }
        let scores = learnFactors(events: past, factorsOf: fOf, hr: hr, baseline: baseline, confirmations: confirmations)
        let recovery = learnRecovery(events: past, hr: hr, sleep: sleep)

        let snap = Snapshot(written: t, events: events.filter { $0.end >= t.addingTimeInterval(-86400) }, groups: groups,
                            factorScores: scores, recovery: recovery, baseline: baseline, threshold: threshold,
                            profile: profile, demoMode: demoMode)
        do { try SnapshotStore.write(snap, to: groupFileURL("snapshot.json")) }
        catch { lastError = "Couldn't save the snapshot: \(error.localizedDescription)" }
        snapshot = snap
        let cal = Calendar.current
        var byDay: [Date: (Double, Double)] = [:]
        for p in hr {
            let z = baseline.z(p)
            let d = cal.startOfDay(for: p.date)
            var v = byDay[d] ?? (0, 0)
            if z >= 1.5 { v.0 += 5 } else if z <= -0.5 { v.1 += 5 }   // samples are ~5 min apart
            byDay[d] = v
        }
        var buckets: [Date: (Double, Int)] = [:]
        for p in hr where p.date <= t {
            let b = Date(timeIntervalSinceReferenceDate: (p.date.timeIntervalSinceReferenceDate / 1800).rounded(.down) * 1800)
            let v = buckets[b] ?? (0, 0)
            buckets[b] = (v.0 + baseline.z(p), v.1 + 1)
        }
        stressSeries = buckets.map { StressPoint(time: $0.key, level: max(-3, min(3, $0.value.0 / Double($0.value.1)))) }
            .sorted { $0.time < $1.time }
        dailyBalance = byDay.map { DayBalance(day: $0.key, stressMinutes: $0.value.0, calmMinutes: $0.value.1) }.sorted { $0.day < $1.day }
        calmHistory = past.compactMap { e -> CalmMoment? in
            guard let a = activity(for: e) else { return nil }
            let before = meanHeartRate(hr, in: DateInterval(start: e.start.addingTimeInterval(-3600), end: e.start))
            let after = meanHeartRate(hr, in: DateInterval(start: e.start, end: e.end.addingTimeInterval(3600)))
            let drop = before.flatMap { b in after.map { (b - $0) / b } }
            return CalmMoment(event: e, activity: a, drop: drop)
        }.sorted { $0.event.start > $1.event.start }
        let answers = Dictionary(confirmations.map { ($0.eventID, $0.answer) }, uniquingKeysWith: { _, b in b })
        pastMeetings = past.filter { activity(for: $0) == nil }.map { e in
            StressMoment(event: e, lift: meanHeartRate(hr, in: e.interval).map { $0 / baseline.mean(at: e.start) - 1 }, answer: answers[e.id])
        }.sorted { $0.event.start > $1.event.start }
        if demoMode { pastMeetings = (pastMeetings + demoMoments(answers: answers)).sorted { $0.event.start > $1.event.start } }
        stressMoments = pastMeetings.filter { ($0.lift ?? 0) >= 0.15 || $0.answer == .very || $0.answer == .aBit }

        trend.restingHR = (try? await health.restingTrend(days: Self.historyDays)) ?? []
        trend.hrv = (try? await health.hrv(from: from, to: t)) ?? []
        if usingSampleFallback, let b = lastSamples { trend.restingHR = b.restingHR; trend.hrv = b.hrv }
        trend.sleepHours = sleepMinutesByNight(sleep).map { ($0.key, $0.value / 60) }.sorted { $0.0 < $1.0 }
        trend.latestSpO2 = try? await health.latestSpO2()
        if usingSampleFallback, let b = lastSamples { trend.latestSpO2 = b.spo2.last?.1 }

        await absorbPendingSpikes()
    }

    /// Spikes the extension saw while the app was suspended: show them and log them in Health as live readings.
    private func absorbPendingSpikes() async {
        let pending = PendingStore.takeAll(url: groupFileURL("pending.json"))
        guard let last = pending.max(by: { $0.at < $1.at }) else { return }
        if now().timeIntervalSince(last.at) < 30 * 60 { status = .spike(hr: last.hr) }
        for p in pending { await writeLiveSpike(at: p.at, hr: p.hr) }
    }

    /// Ten minutes of elevated heart rate ending at `at`, appended to the demo history.
    func writeLiveSpike(at: Date, hr: Double) async {
        let points = (0..<10).map { HRPoint(date: at.addingTimeInterval(Double($0 - 9) * 60), bpm: hr + Double($0 % 3)) }
        try? await health.write(SampleBundle(heartRate: points), profile: profile, replacingHistory: false)
    }

    func loadSamples(preservingResponses: Bool = false) async {
        isWorking = true; defer { isWorking = false }
        let t = now()
        let from = t.addingTimeInterval(-Double(Self.historyDays) * 86400)
        let events = calendar.events(from: from, to: t)
        let groups = groupEvents(events, embedder: embedder)
        let p = makeProfile(profile, events: events, groupOf: { groups[$0] })
        let bundle = generateSamples(events: events, profile: p, from: from, to: t, seed: 42)
        lastSamples = bundle
        do {
            try await health.write(bundle, profile: profile, replacingHistory: true)
            if preservingResponses {
                let existing = confirmations
                let answeredIDs = Set(existing.map(\.eventID))
                confirmations = bundle.confirmations.filter { !answeredIDs.contains($0.eventID) } + existing
            } else {
                confirmations = bundle.confirmations
                threshold = StressThreshold()
            }
            lastError = nil
        } catch { lastError = "Couldn't write sample health data: \(error.localizedDescription)" }
        await refresh()
    }

    func reset() async {
        isWorking = true; defer { isWorking = false }
        do { try calendar.resetDemo() } catch { lastError = error.localizedDescription }
        try? await health.deleteDemoSamples()
        confirmations = []; threshold = StressThreshold(); status = .calm
        _ = PendingStore.takeAll(url: groupFileURL("pending.json"))
        await refresh()
    }

    func handle(_ c: LaptopCommand) async {
        switch c.name {
        case .loadSamples: await loadSamples()
        case .reset: await reset()
        case .setProfile:
            if let p = c.arg.flatMap(ProfileID.init(rawValue:)), p != profile { profile = p; await loadSamples() }
        }
    }

    // MARK: Answers and proposals (used by notification actions and the proposal screen)

    func record(answer: Answer, eventID: String?, observedHR: Double?) {
        if let id = eventID { confirmations = confirmations.filter { $0.eventID != id } + [Confirmation(eventID: id, answer: answer)] }
        if let hr = observedHR, let snap = snapshot {
            var t = threshold
            t.apply(answer, observedZ: snap.baseline.z(HRPoint(date: now(), bpm: hr)))
            threshold = t
        }
    }

    struct Plan: Equatable {
        var current: CalEvent?
        var explanation: String?
        var move: MoveProposal?
        var downtime: DowntimeProposal?
    }

    /// Recovery ranking with a boost for activities the person likes, so those get proposed more often.
    var recoveryForProposals: [RecoveryScore] {
        let likedIDs = Set(defaults.stringArray(forKey: "likedActivities") ?? ["walk", "movie"])
        let catalogIDs: [Activity: String] = [.walk: "walk", .yoga: "yoga", .movie: "movie", .gym: "gym", .run: "run",
                                              .reading: "reading", .lunchBreak: "lunch"]
        let likedActivities = Set(catalogIDs.filter { likedIDs.contains($0.value) }.map(\.key))
        return (snapshot?.recovery ?? []).sorted {
            ($0.drop + (likedActivities.contains($0.activity) ? Self.likeBoost : 0)) >
            ($1.drop + (likedActivities.contains($1.activity) ? Self.likeBoost : 0))
        }
    }
    /// How much "liked" counts, in heart-rate-drop terms (8 percentage points).
    static let likeBoost = 0.08

    func plan(afterEventID id: String?, at t: Date? = nil) -> Plan {
        guard let snap = snapshot else { return Plan() }
        let recovery = recoveryForProposals
        let t = t ?? now()
        // The event may be older than the snapshot window (or a demo event): look in the history too.
        let current = id.flatMap { id in snap.events.first { $0.id == id } ?? pastMeetings.first { $0.id == id }?.event }
            ?? currentEvent(at: t, events: snap.events)
        guard let current else {
            return Plan(downtime: proposeDowntime(at: t, events: snap.events, recovery: recovery))
        }
        let fOf: (CalEvent) -> Set<Factor> = { snap.factorsOf($0) }
        return Plan(current: current,
                    explanation: explanation(for: current, factorsOf: fOf, scores: snap.factorScores),
                    move: proposeMove(after: current, at: t, events: snap.events, factorsOf: fOf, scores: snap.factorScores),
                    downtime: proposeDowntime(at: t, events: snap.events, recovery: recovery))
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
        return snap.events.filter { $0.start > t && $0.start < t.addingTimeInterval(7 * 86400) && activity(for: $0) == nil }.compactMap { e in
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

    /// Books `title` in the next free slot of `minutes`; returns the slot.
    @discardableResult
    func bookNext(_ title: String, minutes: Int) async -> DateInterval? {
        guard let snap = snapshot, let slot = nextFreeSlot(length: Double(minutes) * 60, after: now(), events: snap.events) else { return nil }
        do { _ = try calendar.create(title: title, slot: slot) } catch { lastError = error.localizedDescription; return nil }
        await refresh()
        return slot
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

    func book(_ title: String, at slot: DateInterval) async -> Bool {
        do { _ = try calendar.create(title: title, slot: slot) } catch { lastError = error.localizedDescription; return false }
        await refresh()
        return true
    }

    func nextFree(minutes: Int) -> DateInterval? {
        snapshot.flatMap { nextFreeSlot(length: Double(minutes) * 60, after: now(), events: $0.events) }
    }

    var currentHR: Double? {
        if case .spike(let hr) = status { return hr }
        return snapshot.map { $0.baseline.mean(at: now()) }
    }

    // MARK: Laptop

    func registerPushToken(_ token: String) {
        defaults.set(token, forKey: "pushToken")
        Task { await laptop?.register(token: token) }
    }

    /// Polls the laptop every second while the app is in the foreground.
    func startPolling() {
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
        guard let laptop, let s = await laptop.pollState() else { laptopConnected = false; return }
        laptopConnected = true
        let newStatus: Status = s.stress == "spike" ? .spike(hr: s.hr) : .calm
        if newStatus != status {
            if case .spike(let hr) = newStatus { await writeLiveSpike(at: now(), hr: hr) }
            status = newStatus
        }
        for c in s.commands {
            await laptop.ack(c.id)
            await handle(c)
        }
    }
}
