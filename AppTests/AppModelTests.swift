#if targetEnvironment(simulator)
import BurnoutCore
import EventKit
import Foundation
import Testing
@testable import Burnout

/// In-memory Apple Health stand-in.
actor FakeHealth: HealthSource {
    var bundle = SampleBundle()
    func requestAuthorization() async throws {}
    func write(_ b: SampleBundle, profile: ProfileID, replacingHistory: Bool) async throws {
        if replacingHistory { bundle = b } else { bundle.heartRate += b.heartRate }
    }
    func deleteDemoSamples() async throws { bundle = SampleBundle() }
    func heartRate(from: Date, to: Date) async throws -> [HRPoint] { bundle.heartRate.filter { $0.date >= from && $0.date < to } }
    func steps(from: Date, to: Date) async throws -> [(Date, Double)] { bundle.steps }
    func sleep(from: Date, to: Date) async throws -> [SleepSegment] { bundle.sleep }
    func hrv(from: Date, to: Date) async throws -> [(Date, Double)] { bundle.hrv }
    func restingTrend(days: Int) async throws -> [(Date, Double)] { bundle.restingHR }
    func latestSpO2() async throws -> Double? { bundle.spo2.last?.1 }
}

@MainActor
@Suite(.serialized)
struct AppModelTests {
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
        #expect(!model.confirmations.isEmpty)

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

        await model.reset()
        #expect(model.confirmations.isEmpty)
    }
}
#endif
