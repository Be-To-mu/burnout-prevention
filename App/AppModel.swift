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
    private let defaults: UserDefaults
    private let embedder: TextEmbedder
    private let now: () -> Date
    private var pollTask: Task<Void, Never>?

    static let historyDays = 28

    init(health: any HealthSource = HealthStore(), calendar: CalendarStore = CalendarStore(),
         defaults: UserDefaults = .standard, embedder: TextEmbedder = NLTextEmbedder(), now: @escaping () -> Date = Date.init) {
        self.health = health; self.calendar = calendar; self.defaults = defaults; self.embedder = embedder; self.now = now
        profile = defaults.string(forKey: "profile").flatMap(ProfileID.init(rawValue:)) ?? .walker
        demoMode = defaults.object(forKey: "demoMode") as? Bool ?? true
        laptopURLString = defaults.string(forKey: "laptopURL") ?? "http://172.20.10.2:8787"
    }

    var laptop: LaptopClient? { URL(string: laptopURLString).map(LaptopClient.init) }

    // MARK: Stored learning state (App Group, shared with the extension)

    var confirmations: [Confirmation] {
        get { GroupFile.read([Confirmation].self, from: GroupFile.url("confirmations.json")) ?? [] }
        set { try? GroupFile.write(newValue, to: GroupFile.url("confirmations.json")) }
    }
    var threshold: StressThreshold {
        get { GroupFile.read(StressThreshold.self, from: GroupFile.url("threshold.json")) ?? StressThreshold() }
        set { try? GroupFile.write(newValue, to: GroupFile.url("threshold.json")) }
    }

    // MARK: Pipeline

    func requestPermissions() async {
        var problems: [String] = []
        do { if try await !calendar.requestAccess() { problems.append(CalendarStore.Failure.accessDenied.localizedDescription) } }
        catch { problems.append(CalendarStore.Failure.accessDenied.localizedDescription) }
        do { try await health.requestAuthorization() }
        catch { problems.append("Health access is off. Open Settings → Health → Data Access to allow Burnout.") }
        if calendar.demoCalendarID == nil, problems.isEmpty { problems.append(CalendarStore.Failure.noDemoCalendar.localizedDescription) }
        permissionProblems = problems
    }

    /// Re-reads Health and Calendar, re-learns, and rewrites the snapshot. Writes a snapshot even with missing data.
    func refresh() async {
        let t = now()
        let from = t.addingTimeInterval(-Double(Self.historyDays) * 86400)
        let events = calendar.events(from: from, to: t.addingTimeInterval(14 * 86400))
        let groups = groupEvents(events, embedder: embedder)

        let hr = (try? await health.heartRate(from: from, to: t)) ?? []
        let steps = (try? await health.steps(from: from, to: t)) ?? []
        let sleep = (try? await health.sleep(from: from, to: t)) ?? []

        let past = events.filter { $0.start < t }
        let baseline = learnBaseline(hr: hr, steps: steps, busy: past)
        let fOf: (CalEvent) -> Set<Factor> = { factors(for: $0, in: events, groupOf: { groups[$0] }) }
        let scores = learnFactors(events: past, factorsOf: fOf, hr: hr, baseline: baseline, confirmations: confirmations)
        let recovery = learnRecovery(events: past, hr: hr, sleep: sleep)

        let snap = Snapshot(written: t, events: events.filter { $0.end >= t.addingTimeInterval(-86400) }, groups: groups,
                            factorScores: scores, recovery: recovery, baseline: baseline, threshold: threshold,
                            profile: profile, demoMode: demoMode)
        do { try SnapshotStore.write(snap) } catch { lastError = "Couldn't save the snapshot: \(error.localizedDescription)" }
        snapshot = snap

        trend.restingHR = (try? await health.restingTrend(days: Self.historyDays)) ?? []
        trend.hrv = (try? await health.hrv(from: from, to: t)) ?? []
        trend.sleepHours = sleepMinutesByNight(sleep).map { ($0.key, $0.value / 60) }.sorted { $0.0 < $1.0 }
        trend.latestSpO2 = try? await health.latestSpO2()

        await absorbPendingSpikes()
    }

    /// Spikes the extension saw while the app was suspended: show them and log them in Health as live readings.
    private func absorbPendingSpikes() async {
        let pending = PendingStore.takeAll()
        guard let last = pending.max(by: { $0.at < $1.at }) else { return }
        if now().timeIntervalSince(last.at) < 30 * 60 { status = .spike(hr: last.hr) }
        for p in pending { await writeLiveSpike(at: p.at, hr: p.hr) }
    }

    /// Ten minutes of elevated heart rate ending at `at`, appended to the demo history.
    func writeLiveSpike(at: Date, hr: Double) async {
        let points = (0..<10).map { HRPoint(date: at.addingTimeInterval(Double($0 - 9) * 60), bpm: hr + Double($0 % 3)) }
        try? await health.write(SampleBundle(heartRate: points), profile: profile, replacingHistory: false)
    }

    func loadSamples() async {
        isWorking = true; defer { isWorking = false }
        let t = now()
        let from = t.addingTimeInterval(-Double(Self.historyDays) * 86400)
        let events = calendar.events(from: from, to: t)
        let groups = groupEvents(events, embedder: embedder)
        let p = makeProfile(profile, events: events, groupOf: { groups[$0] })
        let bundle = generateSamples(events: events, profile: p, from: from, to: t, seed: 42)
        do {
            try await health.write(bundle, profile: profile, replacingHistory: true)
            confirmations = bundle.confirmations
            threshold = StressThreshold()
            lastError = nil
        } catch { lastError = "Couldn't write sample health data: \(error.localizedDescription)" }
        await refresh()
    }

    func reset() async {
        isWorking = true; defer { isWorking = false }
        do { try calendar.resetDemo() } catch { lastError = error.localizedDescription }
        try? await health.deleteDemoSamples()
        confirmations = []; threshold = StressThreshold(); status = .calm
        _ = PendingStore.takeAll()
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

    func plan(afterEventID id: String?, at t: Date? = nil) -> Plan {
        guard let snap = snapshot else { return Plan() }
        let t = t ?? now()
        let current = id.flatMap { id in snap.events.first { $0.id == id } } ?? currentEvent(at: t, events: snap.events)
        guard let current else {
            return Plan(downtime: proposeDowntime(at: t, events: snap.events, recovery: snap.recovery))
        }
        let fOf: (CalEvent) -> Set<Factor> = { snap.factorsOf($0) }
        return Plan(current: current,
                    explanation: explanation(for: current, factorsOf: fOf, scores: snap.factorScores),
                    move: proposeMove(after: current, at: t, events: snap.events, factorsOf: fOf, scores: snap.factorScores),
                    downtime: proposeDowntime(at: t, events: snap.events, recovery: snap.recovery))
    }

    /// Upcoming events (next 7 days) that share a known stress factor, with that factor's label.
    var flaggedUpcoming: [(event: CalEvent, reason: String)] {
        guard let snap = snapshot else { return [] }
        let t = now()
        let stressors = snap.factorScores.filter(\.isStressor)
        return snap.events.filter { $0.start > t && $0.start < t.addingTimeInterval(7 * 86400) }.compactMap { e in
            let fs = snap.factorsOf(e)
            return stressors.first { fs.contains($0.factor) }.map { (e, $0.factor.label) }
        }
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
