import BurnoutCore
import Foundation
import HealthKit

actor HealthStore {
    enum Source { case demo, appleHealth }
    private let source: Source

    enum Failure: LocalizedError {
        case readOnly, unavailable, sharingDenied, sampleUpdateInProgress, invalidSample, inactiveProfile

        var errorDescription: String? {
            switch self {
            case .readOnly: "Apple Health is read-only."
            case .unavailable: "Apple Health is unavailable on this device."
            case .sharingDenied: "Doula can’t write sample heart rate. In the Health app, open your profile → Apps → Doula and turn on Heart Rate (Turn On All is easiest)."
            case .sampleUpdateInProgress: "A sample data update is already running."
            case .invalidSample: "The sample health data contains an invalid reading."
            case .inactiveProfile: "Load sample data for this profile first."
            }
        }
    }

    private static let quantityIdentifiers: [HKQuantityTypeIdentifier] = [
        .heartRate, .heartRateVariabilitySDNN, .restingHeartRate, .oxygenSaturation, .stepCount,
    ]
    private static let sleepType = HKCategoryType(.sleepAnalysis)
    private static let beatsPerMinute = HKUnit.count().unitDivided(by: .minute())
    private static let milliseconds = HKUnit.secondUnit(with: .milli)
    private static let demoKey = "burnout_demo"
    private static let profileKey = "burnout_profile"
    private static let generationKey = "burnout_sample_generation"
    private static let activeGenerationKey = "activeHealthSampleGeneration"

    private let store: HKHealthStore
    private var updatingSamples = false

    init(store: HKHealthStore = HKHealthStore(), source: Source = .demo) {
        self.source = source
        self.store = store
    }

    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw Failure.unavailable }
        let types = sampleTypes
        // Workouts are read only, so exercise isn't read as stress. Sample data has none, and the
        // simulator can't answer a new permission prompt, so only Apple Health on an iPhone asks.
        #if targetEnvironment(simulator)
        let extra: [HKObjectType] = []
        #else
        let extra: [HKObjectType] = source == .appleHealth ? [HKObjectType.workoutType()] : []
        #endif
        try await store.requestAuthorization(toShare: source == .demo ? Set(types) : [], read: Set(types.map { $0 as HKObjectType } + extra))
        guard source == .demo else { return }
        // The graph needs heart rate. Other types are written only when allowed, so one switched-off
        // type (an earlier "Don't Allow", say) doesn't block the whole demo.
        guard store.authorizationStatus(for: HKQuantityType(.heartRate)) == .sharingAuthorized else {
            throw Failure.sharingDenied
        }
    }

    /// Replaces the demo history. Set `replacingHistory` to false when appending a live reading.
    func write(_ bundle: SampleBundle, profile: ProfileID, replacingHistory: Bool = true) async throws {
        guard source == .demo else { throw Failure.readOnly }
        guard !updatingSamples else { throw Failure.sampleUpdateInProgress }
        updatingSamples = true
        defer { updatingSamples = false }

        let prefix = profile.rawValue + "/"
        let generation: String
        if !replacingHistory, let active = activeGeneration {
            guard active.hasPrefix(prefix) else { throw Failure.inactiveProfile }
            generation = active
        } else {
            generation = prefix + UUID().uuidString
        }
        let quantities: [(HKQuantityTypeIdentifier, HKUnit, [(Date, Double)])] = [
            (.heartRate, Self.beatsPerMinute, bundle.heartRate.map { ($0.date, $0.bpm) }),
            (.heartRateVariabilitySDNN, Self.milliseconds, bundle.hrv),
            (.restingHeartRate, Self.beatsPerMinute, bundle.restingHR),
            (.oxygenSaturation, .percent(), bundle.spo2.map { ($0.0, $0.1 / 100) }),
            (.stepCount, .count(), bundle.steps),
        ]
        var samples: [HKSample] = []
        for (identifier, unit, readings) in quantities {
            let type = HKQuantityType(identifier)
            guard store.authorizationStatus(for: type) == .sharingAuthorized else { continue }
            for (date, value) in readings {
                guard value.isFinite, value >= 0, identifier != .oxygenSaturation || value <= 1 else {
                    throw Failure.invalidSample
                }
                samples.append(HKQuantitySample(
                    type: type, quantity: HKQuantity(unit: unit, doubleValue: value), start: date, end: date,
                    metadata: metadata(type: type, at: date, profile: profile, generation: generation)
                ))
            }
        }
        for segment in bundle.sleep where store.authorizationStatus(for: Self.sleepType) == .sharingAuthorized {
            guard segment.start < segment.end else { throw Failure.invalidSample }
            samples.append(HKCategorySample(
                type: Self.sleepType, value: healthStage(segment.stage).rawValue, start: segment.start, end: segment.end,
                metadata: metadata(type: Self.sleepType, at: segment.start, profile: profile, generation: generation)
            ))
        }
        guard !samples.isEmpty else { return }

        let previous = replacingHistory ? try await demoSamples() : []
        var savedCount = 0
        do {
            while savedCount < samples.count {
                let end = min(samples.count, savedCount + 2_000)
                try await store.save(Array(samples[savedCount..<end]))
                savedCount = end
            }
            if !previous.isEmpty { try await store.delete(previous) }
        } catch {
            if savedCount > 0 { try? await store.delete(Array(samples.prefix(savedCount))) }
            throw error
        }
        UserDefaults.standard.set(generation, forKey: Self.activeGenerationKey)
    }

    func deleteDemoSamples() async throws {
        guard source == .demo else { throw Failure.readOnly }
        guard !updatingSamples else { throw Failure.sampleUpdateInProgress }
        updatingSamples = true
        defer { updatingSamples = false }
        for type in sampleTypes where store.authorizationStatus(for: type) == .sharingAuthorized {
            _ = try await store.deleteObjects(of: type, predicate: demoPredicate)
        }
        UserDefaults.standard.removeObject(forKey: Self.activeGenerationKey)
    }

    func heartRate(from: Date, to: Date) async throws -> [HRPoint] {
        try await readings(.heartRate, unit: Self.beatsPerMinute, from: from, to: to)
            .map { HRPoint(date: $0.0, bpm: $0.1) }
    }

    func steps(from: Date, to: Date) async throws -> [(Date, Double)] {
        if source == .demo { return try await readings(.stepCount, unit: .count(), from: from, to: to) }
        guard from < to, let predicate = queryPredicate(from: from, to: to, options: []) else { return [] }
        // HealthKit combines overlapping devices. The movement filter expects 15-minute totals.
        let query = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(.stepCount), predicate: predicate),
            options: .cumulativeSum, anchorDate: Calendar.current.startOfDay(for: from),
            intervalComponents: DateComponents(minute: 15)
        )
        let collection = try await query.result(for: store)
        return collection.statistics().compactMap { interval in
            interval.sumQuantity().map { (interval.startDate, $0.doubleValue(for: .count())) }
        }
    }

    func workouts(from: Date, to: Date) async throws -> [DateInterval] {
        guard source == .appleHealth, from < to, let predicate = queryPredicate(from: from, to: to, options: []) else { return [] }
        let query = HKSampleQueryDescriptor(predicates: [.workout(predicate)], sortDescriptors: [SortDescriptor(\.startDate)])
        return try await query.result(for: store).compactMap { w in
            let start = max(from, w.startDate), end = min(to, w.endDate)
            return start < end ? DateInterval(start: start, end: end) : nil
        }
    }

    func sleep(from: Date, to: Date) async throws -> [SleepSegment] {
        guard from < to, let predicate = queryPredicate(from: from, to: to, options: []) else { return [] }
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: Self.sleepType, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let segments: [SleepSegment] = try await query.result(for: store).compactMap { sample in
            let start = max(from, sample.startDate)
            let end = min(to, sample.endDate)
            guard start < end, let stage = sampleStage(sample.value) else { return nil }
            return SleepSegment(start: start, end: end, stage: stage)
        }
        return source == .demo ? segments : Self.distinctSleep(segments)
    }

    // A tracker and a sleep app may record the same night. Prefer staged sleep
    // over generic asleep intervals and count each instant only once.
    static func distinctSleep(_ segments: [SleepSegment]) -> [SleepSegment] {
        let sorted = segments.sorted { $0.start < $1.start }
        let boundaries = Set(sorted.flatMap { [$0.start, $0.end] }).sorted()
        var active: [SleepSegment] = []
        var next = 0
        var result: [SleepSegment] = []
        for (start, end) in zip(boundaries, boundaries.dropFirst()) {
            active.removeAll { $0.end <= start }
            while next < sorted.count, sorted[next].start == start {
                active.append(sorted[next])
                next += 1
            }
            guard !active.isEmpty else { continue }
            // Conflicting sources must not double-count a wake interval as sleep.
            let stages = Set(active.map(\.stage)).subtracting([.unspecified])
            let stage: SleepStage = stages.contains(.awake) ? .awake : (stages.count == 1 ? stages.first! : .unspecified)
            result.append(SleepSegment(start: start, end: end, stage: stage))
        }
        return result
    }

    func hrv(from: Date, to: Date) async throws -> [(Date, Double)] {
        try await readings(.heartRateVariabilitySDNN, unit: Self.milliseconds, from: from, to: to)
    }

    func latestHRV() async throws -> [(Date, Double)] {
        guard let predicate = activePredicate else { return [] }
        return try await quantityQuery(.heartRateVariabilitySDNN, unit: Self.milliseconds, predicate: predicate, latest: true)
    }

    func restingTrend(from: Date, to: Date) async throws -> [(Date, Double)] {
        try await readings(.restingHeartRate, unit: Self.beatsPerMinute, from: from, to: to)
    }

    func latestSpO2(from: Date, to: Date) async throws -> Double? {
        guard from < to, let predicate = queryPredicate(from: from, to: to, options: .strictStartDate) else { return nil }
        let samples = try await quantityQuery(.oxygenSaturation, unit: .percent(), predicate: predicate, latest: true)
        return samples.first.map { $0.1 * 100 }
    }

    private var sampleTypes: [HKSampleType] {
        Self.quantityIdentifiers.map { HKQuantityType($0) } + [Self.sleepType]
    }

    private var demoPredicate: NSPredicate {
        HKQuery.predicateForObjects(withMetadataKey: Self.demoKey, allowedValues: [true])
    }

    private var activeGeneration: String? {
        UserDefaults.standard.string(forKey: Self.activeGenerationKey)
    }

    private var activePredicate: NSPredicate? {
        if source == .appleHealth { return NSCompoundPredicate(notPredicateWithSubpredicate: demoPredicate) }
        guard let generation = activeGeneration else { return nil }
        return NSCompoundPredicate(andPredicateWithSubpredicates: [
            demoPredicate,
            HKQuery.predicateForObjects(withMetadataKey: Self.generationKey, allowedValues: [generation]),
        ])
    }

    private func demoSamples() async throws -> [HKSample] {
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            demoPredicate, HKQuery.predicateForObjects(from: HKSource.default()),
        ])
        let query = HKSampleQueryDescriptor(
            predicates: sampleTypes.map { .sample(type: $0, predicate: predicate) }, sortDescriptors: []
        )
        return try await query.result(for: store)
    }

    private func queryPredicate(from: Date, to: Date, options: HKQueryOptions) -> NSPredicate? {
        guard let active = activePredicate else { return nil }
        return NSCompoundPredicate(andPredicateWithSubpredicates: [
            active, HKQuery.predicateForSamples(withStart: from, end: to, options: options),
        ])
    }

    private func readings(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, from: Date, to: Date) async throws -> [(Date, Double)] {
        guard from < to, let predicate = queryPredicate(from: from, to: to, options: .strictStartDate) else { return [] }
        return try await quantityQuery(identifier, unit: unit, predicate: predicate).filter { $0.0 < to }
    }

    private func quantityQuery(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit,
                               predicate: NSPredicate, latest: Bool = false) async throws -> [(Date, Double)] {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(identifier), predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate, order: latest ? .reverse : .forward)],
            limit: latest ? 1 : nil
        )
        return try await query.result(for: store).map { ($0.startDate, $0.quantity.doubleValue(for: unit)) }
    }

    private func metadata(type: HKSampleType, at date: Date, profile: ProfileID, generation: String) -> [String: Any] {
        [
            Self.demoKey: true,
            Self.profileKey: profile.rawValue,
            Self.generationKey: generation,
            HKMetadataKeySyncIdentifier: "\(generation)/\(type.identifier)/\(date.timeIntervalSinceReferenceDate)",
            HKMetadataKeySyncVersion: 1,
        ]
    }

    private func healthStage(_ stage: SleepStage) -> HKCategoryValueSleepAnalysis {
        switch stage {
        case .unspecified: .asleepUnspecified
        case .core: .asleepCore
        case .deep: .asleepDeep
        case .rem: .asleepREM
        case .awake: .awake
        }
    }

    private func sampleStage(_ value: Int) -> SleepStage? {
        switch HKCategoryValueSleepAnalysis(rawValue: value) {
        case .asleepUnspecified: .unspecified
        case .asleepCore: .core
        case .asleepDeep: .deep
        case .asleepREM: .rem
        case .awake: .awake
        default: nil
        }
    }
}
