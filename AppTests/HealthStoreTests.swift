#if targetEnvironment(simulator)
import BurnoutCore
import HealthKit
import Testing
@testable import Burnout

@MainActor
struct HealthStoreTests {
    @Test func overlappingSleepDoesNotDoubleCount() {
        let t = Date()
        let segments = HealthStore.distinctSleep([
            SleepSegment(start: t, end: t + 3600, stage: .unspecified),
            SleepSegment(start: t, end: t + 1800, stage: .deep),
            SleepSegment(start: t + 1800, end: t + 2400, stage: .awake),
        ])
        #expect(segments.map(\.stage) == [.deep, .awake, .unspecified])
        #expect(sleepMinutesByNight(segments).values.reduce(0, +) == 50)
    }

    @Test func conflictingSleepSourcesAgreeOnDurationRegardlessOfOrder() {
        let t = Date()
        let sleep = SleepSegment(start: t, end: t + 900, stage: .core)
        let awake = SleepSegment(start: t, end: t + 300, stage: .awake)
        let a = HealthStore.distinctSleep([sleep, awake])
        #expect(a == HealthStore.distinctSleep([awake, sleep]))
        #expect(sleepMinutesByNight(a).values.reduce(0, +) == 10)
    }

    @Test func writesAndResetsOnlyDemoSamples() async throws {
        let store = HKHealthStore()
        let health = HealthStore(store: store)
        try await health.requestAuthorization()
        let heartRateType = HKQuantityType(.heartRate)
        let end = Calendar.current.startOfDay(for: .now)
        let start = try #require(Calendar.current.date(byAdding: .day, value: -1, to: end))
        let profile = makeProfile(.walker, events: [], groupOf: { _ in nil })
        let bundle = generateSamples(events: [], profile: profile, from: start, to: end, seed: 42)
        let date = start + 10 * 3600
        let untagged = HKQuantitySample(
            type: heartRateType,
            quantity: HKQuantity(unit: HKUnit.count().unitDivided(by: .minute()), doubleValue: 63),
            start: date, end: date
        )
        try await health.deleteDemoSamples()
        try await store.save(untagged)
        do {
            let personal = HealthStore(store: store, source: .appleHealth)
            try await personal.requestAuthorization()
            let expectedHR = try await personal.heartRate(from: start, to: end)
            let expectedSteps = try await personal.steps(from: start, to: end).map(\.1)
            let expectedSleep = try await personal.sleep(from: start, to: end)
            #expect(expectedHR.contains(HRPoint(date: date, bpm: 63)))

            try await health.write(bundle, profile: profile.id)
            #expect(try await health.heartRate(from: start, to: end) == bundle.heartRate)
            #expect(try await personal.heartRate(from: start, to: end) == expectedHR)
            #expect(try await personal.steps(from: start, to: end).map(\.1) == expectedSteps)
            #expect(try await personal.sleep(from: start, to: end) == expectedSleep)
            await #expect(throws: HealthStore.Failure.readOnly) { try await personal.deleteDemoSamples() }
            await #expect(throws: HealthStore.Failure.readOnly) { try await personal.write(bundle, profile: .walker) }
            let oxygen = try #require(try await health.latestSpO2(from: start, to: end))
            #expect(try await health.latestSpO2(from: end, to: end + 3600) == nil)
            #expect(abs(oxygen - (bundle.spo2.last?.1 ?? 0)) < 0.0001)
            #expect(try await health.sleep(from: start, to: end) == bundle.sleep)

            let reloaded = generateSamples(events: [], profile: profile, from: start, to: end, seed: 43)
            try await health.write(reloaded, profile: profile.id)
            #expect(try await health.heartRate(from: start, to: end) == reloaded.heartRate)

            let other = makeProfile(.moviePerson, events: [], groupOf: { _ in nil })
            let otherBundle = generateSamples(events: [], profile: other, from: start, to: end, seed: 44)
            try await health.write(otherBundle, profile: other.id)
            let livePoint = HRPoint(date: end - 60, bpm: 104)
            try await health.write(SampleBundle(heartRate: [livePoint]), profile: other.id, replacingHistory: false)
            #expect(try await health.heartRate(from: start, to: end) == otherBundle.heartRate + [livePoint])

            try await health.deleteDemoSamples()
            #expect(try await health.heartRate(from: start, to: end).isEmpty)
            let query = HKSampleQueryDescriptor(
                predicates: [.quantitySample(type: heartRateType, predicate: HKQuery.predicateForObject(with: untagged.uuid))],
                sortDescriptors: []
            )
            #expect(try await query.result(for: store).map(\.uuid) == [untagged.uuid])
        } catch {
            try? await health.deleteDemoSamples()
            try? await store.delete(untagged)
            throw error
        }
        try await store.delete(untagged)
    }
}
#endif
