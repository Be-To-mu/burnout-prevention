#if targetEnvironment(simulator)
import BurnoutCore
import EventKit
import Foundation
import Testing
@testable import Burnout

/// In-memory Apple Health stand-in.
actor FakeHealth: HealthSource {
    var bundle = SampleBundle()
    private let failSleep: Bool
    init(failSleep: Bool = false) { self.failSleep = failSleep }
    func requestAuthorization() async throws {}
    func write(_ b: SampleBundle, profile: ProfileID, replacingHistory: Bool) async throws {
        if replacingHistory { bundle = b } else { bundle.heartRate += b.heartRate }
    }
    func deleteDemoSamples() async throws { bundle = SampleBundle() }
    func heartRate(from: Date, to: Date) async throws -> [HRPoint] { bundle.heartRate.filter { $0.date >= from && $0.date < to } }
    func steps(from: Date, to: Date) async throws -> [(Date, Double)] { bundle.steps }
    func sleep(from: Date, to: Date) async throws -> [SleepSegment] {
        if failSleep { throw HealthStore.Failure.unavailable }
        return bundle.sleep
    }
    func hrv(from: Date, to: Date) async throws -> [(Date, Double)] { bundle.hrv }
    func workouts(from: Date, to: Date) async throws -> [DateInterval] { [] }
    func restingTrend(from: Date, to: Date) async throws -> [(Date, Double)] { bundle.restingHR.filter { $0.0 >= from && $0.0 < to } }
    func latestSpO2(from: Date, to: Date) async throws -> Double? { bundle.spo2.last { $0.0 >= from && $0.0 < to }?.1 }
}

@MainActor
@Suite(.serialized)
struct AppModelTests {
    /// Check-ins follow the stress timeline's spike rules; Alexei's analyzer still measures the lift.
    @Test func meetingCheckInsFollowTheStressTimeline() async throws {
        let cal = Calendar.current
        let start = cal.date(bySettingHour: 10, minute: 0, second: 0, of: .now)!
        let meeting = CalEvent(id: "sync", title: "Team sync", notes: "", start: start, end: start + 1800,
                               organizerEmail: nil, organizerIsSelf: true, attendeeEmails: [],
                               isOnline: true, calendarID: "test")
        let rest = (1...3).map { HRPoint(date: cal.date(byAdding: .day, value: -$0, to: start)!, bpm: 60) }
        func analyze(_ minutes: [Int], answer: Answer? = nil) async -> DashboardAnalysis {
            let hr = rest + minutes.map { HRPoint(date: start + Double($0 * 60), bpm: 78) }
            let history = HealthHistory(hr: hr, steps: [], sleep: [], resting: [], hrv: [], oxygen: nil, failed: false)
            let ratings = answer.map { [BurnoutCore.Confirmation(eventID: meeting.id, answer: $0)] } ?? []
            return await DashboardAnalysis.compute(history: history, events: [meeting], now: start + 1800,
                embedder: NLTextEmbedder(), confirmations: ratings, threshold: StressThreshold(),
                profile: .walker, demoMode: false, personal: true)
        }
        // Readings 8–11 minutes apart, like a watch at rest: the gaps are bridged, so it is a sustained stretch.
        let sparse = await analyze([2, 10, 21])
        let question = try #require(sparse.past.first)
        #expect(question.needsCheckIn && question.evidence.elevation == .sustained)
        #expect(question.lift == nil && question.evidence.observedZ == 3)
        #expect(sparse.status == .unknown)
        let declined = await analyze([2, 10, 21], answer: .notReally)
        #expect(declined.stress.isEmpty && declined.past.first?.needsCheckIn == false)
        let confirmed = await analyze([2, 10, 21], answer: .aBit)
        #expect(confirmed.stress.first?.answer == .aBit && confirmed.past.first?.needsCheckIn == false)
        // One high reading at the start, then 30 minutes without readings: asked, not assumed.
        let isolated = await analyze([0, 30])
        #expect(isolated.past.first?.evidence.elevation == .repeated && isolated.stress.isEmpty)
        let quiet = await analyze([])
        #expect(quiet.past.first?.evidence.elevation == MeetingEvidence.Elevation.none && quiet.past.first?.needsCheckIn == false)
        let manual = await analyze([], answer: .very)
        #expect(manual.stress.first?.answer == .very && manual.stress.first?.lift == nil)
        let regular = await analyze([0, 5, 10, 15, 20, 25])
        #expect(regular.stress.first?.evidence.elevation == .sustained)
        #expect(regular.stress.first?.lift != nil && regular.status == .unknown)
    }

    @Test func failedSleepQueryKeepsOtherHealthReadings() async throws {
        let reader = FakeHealth(failSleep: true)
        let now = Date()
        let point = HRPoint(date: now - 60, bpm: 75)
        try await reader.write(SampleBundle(heartRate: [point], spo2: [(now - 7200, 98)]),
                               profile: .walker, replacingHistory: true)
        let history = await HealthHistory.load(from: reader, start: now - 3600, end: now)
        #expect(history.failed && history.sleep.isEmpty)
        #expect(history.oxygen == nil)
        #expect(history.hr == [point])
    }

    @Test func trendDatesAndSparseHoursArePreserved() async throws {
        let now = Calendar.current.startOfDay(for: .now) + 12 * 3600
        #expect(AppModel.Trend(hrv: [(now, 32)]) != AppModel.Trend(hrv: [(now - 86400, 32)]))
        let history = HealthHistory(hr: [1, 2, 3, 61].map {
            HRPoint(date: now - Double($0 * 60), bpm: 70)
        }, steps: [], sleep: [], resting: [], hrv: [], oxygen: nil, failed: false)
        let result = await DashboardAnalysis.compute(history: history, events: [], now: now,
            embedder: NLTextEmbedder(), confirmations: [], threshold: StressThreshold(),
            profile: .walker, demoMode: false, personal: true)
        // Hours without a personal baseline are not plotted.
        let timeline = try #require(result.timeline)
        #expect(timeline.windows.contains { $0.level != nil && $0.start >= now - 300 })
        #expect(timeline.windows.allSatisfy { !($0.start <= now - 3660 && now - 3660 < $0.start + 300) || $0.level == nil })
        #expect(result.latest?.date == now - 60)
    }

    @Test func appleHealthIsIndependentOfDemoAndSupportsPartialResults() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let now = Calendar.current.startOfDay(for: Date()) + 43200
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let demo = FakeHealth()
        let personal = FakeHealth()
        let model = AppModel(health: demo, appleHealth: personal, defaults: defaults,
                             groupFileURL: { directory.appendingPathComponent($0) }, now: { now })
        try await demo.write(SampleBundle(heartRate: [HRPoint(date: now - 60, bpm: 104)]), profile: .walker, replacingHistory: true)
        model.activityRatings = ["demo": true]
        await model.refresh()
        #expect(model.currentHR == 104)
        let file = directory.appendingPathComponent("snapshot.json")
        let snapshot = try Data(contentsOf: file)
        await model.useAppleHealth(true)
        #expect(model.usesAppleHealth && model.laptop == nil)
        #expect(model.currentHR == nil && model.activityRatings.isEmpty && model.lastError == nil)
        #expect(model.timeline == nil)
        #expect(model.permissionProblems.allSatisfy { !$0.contains("Health") })
        try await personal.write(SampleBundle(hrv: [(now - 60, 35)], steps: [(now - 900, 240)]),
                             profile: .walker, replacingHistory: true)
        await model.refresh()
        #expect(model.currentHR == nil && model.todaySteps == 240)
        #expect(model.trend.hrv.last?.1 == 35)
        try await personal.write(SampleBundle(heartRate: [HRPoint(date: now - 120, bpm: 76)]), profile: .walker, replacingHistory: false)
        await model.refresh()
        #expect(model.currentHR == 76)
        await model.receive(LaptopState(stress: "spike", hr: 110, profile: .walker, at: now - 10, reading: true, commands: []))
        await model.loadSamples()
        await model.reset()
        #expect(model.currentHR == 76)
        #expect(try Data(contentsOf: file) == snapshot)
        #expect(AppModel(health: demo, appleHealth: personal, defaults: defaults).usesAppleHealth)
        await model.useAppleHealth(false)
        model.stopPolling()
        #expect(model.currentHR == 104 && model.activityRatings == ["demo": true])
        #expect(model.todaySteps == nil && model.trend.hrv.isEmpty)
    }

    @Test func liveReadingsDeduplicatePushAndPollingAndPreserveCalm() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let health = FakeHealth()
        let model = AppModel(health: health, defaults: UserDefaults(suiteName: UUID().uuidString)!,
                             groupFileURL: { directory.appendingPathComponent($0) }, now: { now })
        let pending = directory.appendingPathComponent("pending.json")
        let spike = LaptopState(stress: "spike", hr: 104, profile: .walker, at: now - 1200, reading: true, commands: [])
        PendingStore.appendSpike(eventID: "a", at: spike.at, hr: 104, profile: .walker, url: pending)
        await model.receive(spike)
        await model.receive(spike)
        let initial = await health.bundle.heartRate
        #expect(initial.count == 10)
        #expect(initial.last?.date == spike.at)
        var next = spike
        next.at = now - 300
        await model.receive(next)
        #expect(await health.bundle.heartRate.count == 20)
        let calm = LaptopState(stress: "calm", hr: 68, profile: .walker, at: now - 60, reading: true, commands: [])
        await model.receive(calm)
        #expect(model.status == .calm)
        #expect(model.currentHR == 68)
        #expect(await health.bundle.heartRate.last == HRPoint(date: calm.at, bpm: 68))
        #expect(PendingStore.read(url: pending).isEmpty)
        await model.reset()
        await model.receive(calm)
        #expect(await health.bundle.heartRate.isEmpty)
    }

    /// Four weeks shaped like the demo calendar: back-to-back prep → demo pairs, other meetings, movies and walks.
    /// Attendees can't be set through EventKit, so this uses the movie-person profile (hidden cause: back-to-back).
    @Test func loadSamplesLearnsAndPlansMove() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = EKEventStore()
        let calendarStore = CalendarStore(store: store, defaults: UserDefaults(suiteName: UUID().uuidString)!,
                                          moveLogURL: directory.appendingPathComponent("movelog.json"))
        try #require(try await calendarStore.requestAccess())
        let cal = EKCalendar(for: .event, eventStore: store)
        cal.title = "Burnout pipeline test"
        let source = try #require(store.sources.first { $0.sourceType == .local })
        cal.source = source
        try store.saveCalendar(cal, commit: true)
        defer { try? store.removeCalendar(cal, commit: true) }
        calendarStore.demoCalendarID = cal.calendarIdentifier

        let c = Calendar.current
        let now = c.date(bySettingHour: 14, minute: 20, second: 0, of: Date())!   // inside today's demo
        func add(_ title: String, day: Int, _ h: Int, _ m: Int, minutes: Int) {
            let e = EKEvent(eventStore: store); e.calendar = cal; e.title = title
            e.startDate = c.date(byAdding: DateComponents(day: day, hour: h, minute: m), to: c.startOfDay(for: now))!
            e.endDate = e.startDate.addingTimeInterval(Double(minutes) * 60)
            try? store.save(e, span: .thisEvent, commit: false)
        }
        for d in -27...(-1) {
            add("Standup", day: d, 9, 0, minutes: 30)
            if d % 2 == 0 { add("Prep", day: d, 13, 35, minutes: 20); add("Design review", day: d, 14, 0, minutes: 60) }
            else { add("Finance sync", day: d, 15, 0, minutes: 45) }
            if d % 3 == 0 { add("Movie night", day: d, 19, 0, minutes: 120) }
            if d % 3 == 1 { add("Lunch walk", day: d, 12, 30, minutes: 30) }
        }
        add("Demo prep", day: 0, 13, 35, minutes: 20); add("Client demo – rehearsal", day: 0, 14, 0, minutes: 60)
        add("Prototype prep", day: 2, 13, 35, minutes: 20); add("Product walkthrough – customer rollout", day: 2, 14, 0, minutes: 45)
        try store.commit()

        let groupFile = directory.appendingPathComponent("snapshot.json")
        let model = AppModel(health: FakeHealth(), calendar: calendarStore,
                             defaults: UserDefaults(suiteName: UUID().uuidString)!,
                             groupFileURL: { directory.appendingPathComponent($0) }, now: { now })
        model.profile = .moviePerson
        await model.loadSamples()

        let snap = try #require(model.snapshot)
        #expect(SnapshotStore.read(from: groupFile, now: now) != nil)
        #expect(snap.factorScores.contains { $0.factor == .backToBack && $0.isStressor })
        #expect(snap.recovery.first?.activity == .movie)
        let timeline = try #require(model.timeline)
        #expect(timeline.windows.contains { $0.state == .stress })
        #expect(timeline.windows.contains { $0.state == .recovery })
        #expect(!timeline.peaks.isEmpty)
        #expect(model.timelineStart == now.addingTimeInterval(-Double(AppModel.historyDays) * 86400))
        // A meeting with a timeline peak inside asks the question.
        #expect(model.pastMeetings.contains { m in timeline.peaks.contains { m.event.interval.contains($0.time) } && m.evidence.elevation != .none })
        #expect(!model.confirmations.isEmpty)
        // Meetings with a peak carry trigger flags (these test events have no attendees, so only meetings).
        #expect(model.triggers.contains { $0.flags > 0 })

        let plan = model.plan(afterEventID: nil)
        #expect(plan.current?.title == "Client demo – rehearsal")
        #expect(plan.move?.title == "Product walkthrough – customer rollout")
        #expect(plan.move?.slot != nil)
        #expect(plan.explanation?.contains("back-to-back") == true)
        #expect(model.flaggedUpcoming.contains { $0.event.title.hasPrefix("Product walkthrough") })

        // The extension's view of the same moment.
        let pushed = compose(PushPayload(kind: .endEvent, hr: 104, at: now.addingTimeInterval(45 * 60), profile: .moviePerson),
                             snapshot: SnapshotStore.read(from: groupFile, now: now))
        #expect(pushed?.title == "Client demo – rehearsal looked stressful. Was it?")

        model.rate(try #require(model.calmHistory.first), helped: true)
        await model.reset()
        #expect(model.confirmations.isEmpty)
        #expect(model.activityRatings.isEmpty)
        #expect(model.trend == AppModel.Trend())
        #expect(model.timeline == nil)
        #expect(model.triggers.isEmpty)
        #expect(model.snapshot?.recovery.isEmpty == true)
        #expect(model.openCheckIns.isEmpty)
        #expect(model.currentHR == nil)
    }
}
#endif
