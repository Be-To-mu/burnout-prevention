import BurnoutCore
import Foundation
import HealthKit

actor HealthStore {
    enum Failure: LocalizedError {
        case unavailable, sharingDenied, sampleUpdateInProgress, invalidSample, inactiveProfile

        var errorDescription: String? {
            switch self {
            case .unavailable: "Apple Health is unavailable on this device."
            case .sharingDenied: "Allow Burnout to write sample data in Apple Health."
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

    init(store: HKHealthStore = HKHealthStore()) {
        self.store = store
    }

    func requestAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw Failure.unavailable }
        let types = sampleTypes
        try await store.requestAuthorization(toShare: Set(types), read: Set(types.map { $0 as HKObjectType }))
        guard types.allSatisfy({ store.authorizationStatus(for: $0) == .sharingAuthorized }) else {
            throw Failure.sharingDenied
        }
    }

    /// Replaces the demo history. Set `replacingHistory` to false when appending a live reading.
    func write(_ bundle: SampleBundle, profile: ProfileID, replacingHistory: Bool = true) async throws {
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
        for segment in bundle.sleep {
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
        guard !updatingSamples else { throw Failure.sampleUpdateInProgress }
        updatingSamples = true
        defer { updatingSamples = false }
        for type in sampleTypes {
            _ = try await store.deleteObjects(of: type, predicate: demoPredicate)
        }
        UserDefaults.standard.removeObject(forKey: Self.activeGenerationKey)
    }

    func heartRate(from: Date, to: Date) async throws -> [HRPoint] {
        try await readings(.heartRate, unit: Self.beatsPerMinute, from: from, to: to)
            .map { HRPoint(date: $0.0, bpm: $0.1) }
    }

    func steps(from: Date, to: Date) async throws -> [(Date, Double)] {
        try await readings(.stepCount, unit: .count(), from: from, to: to)
    }

    func sleep(from: Date, to: Date) async throws -> [SleepSegment] {
        guard from < to, let predicate = queryPredicate(from: from, to: to, options: []) else { return [] }
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: Self.sleepType, predicate: predicate)],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await query.result(for: store).compactMap { sample in
            let start = max(from, sample.startDate)
            let end = min(to, sample.endDate)
            guard start < end, let stage = sampleStage(sample.value) else { return nil }
            return SleepSegment(start: start, end: end, stage: stage)
        }
    }

    func hrv(from: Date, to: Date) async throws -> [(Date, Double)] {
        try await readings(.heartRateVariabilitySDNN, unit: Self.milliseconds, from: from, to: to)
    }

    func latestHRV() async throws -> [(Date, Double)] {
        guard let predicate = activePredicate else { return [] }
        return try await quantityQuery(.heartRateVariabilitySDNN, unit: Self.milliseconds, predicate: predicate, latest: true)
    }

    func restingTrend(days: Int) async throws -> [(Date, Double)] {
        let now = Date()
        guard days > 0, let start = Calendar.current.date(byAdding: .day, value: -days, to: now) else { return [] }
        return try await readings(.restingHeartRate, unit: Self.beatsPerMinute, from: start, to: now)
    }

    func latestSpO2() async throws -> Double? {
        guard let predicate = activePredicate else { return nil }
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
        case .core: .asleepCore
        case .deep: .asleepDeep
        case .rem: .asleepREM
        case .awake: .awake
        }
    }

    private func sampleStage(_ value: Int) -> SleepStage? {
        switch HKCategoryValueSleepAnalysis(rawValue: value) {
        case .asleepCore: .core
        case .asleepDeep: .deep
        case .asleepREM: .rem
        case .awake: .awake
        default: nil
        }
    }
}
