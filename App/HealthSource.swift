import BurnoutCore
import Foundation

/// What AppModel needs from Apple Health; `HealthStore` is the real one, tests use an in-memory fake.
protocol HealthReader: Sendable {
    func requestAuthorization() async throws
    func heartRate(from: Date, to: Date) async throws -> [HRPoint]
    func steps(from: Date, to: Date) async throws -> [(Date, Double)]
    func sleep(from: Date, to: Date) async throws -> [SleepSegment]
    func hrv(from: Date, to: Date) async throws -> [(Date, Double)]
    /// Workout stretches, so exercise isn't read as stress.
    func workouts(from: Date, to: Date) async throws -> [DateInterval]
    func restingTrend(from: Date, to: Date) async throws -> [(Date, Double)]
    func latestSpO2(from: Date, to: Date) async throws -> Double?
}

protocol HealthSource: HealthReader {
    func write(_ bundle: SampleBundle, profile: ProfileID, replacingHistory: Bool) async throws
    func deleteDemoSamples() async throws
}

extension HealthStore: HealthSource {}

/// Each permission is independent. Preserve usable results when one query fails.
struct HealthHistory: Sendable {
    let hr: [HRPoint]
    let steps: [(Date, Double)]
    let sleep: [SleepSegment]
    let resting: [(Date, Double)]
    let hrv: [(Date, Double)]
    let oxygen: Double?
    let failed: Bool
    var workouts: [DateInterval] = []

    private static func read<T: Sendable>(_ query: @Sendable () async throws -> T) async -> Result<T, Error> {
        do { return .success(try await query()) }
        catch { return .failure(error) }
    }

    static func load(from reader: any HealthReader, start: Date, end: Date) async -> Self {
        async let hr = read { try await reader.heartRate(from: start, to: end) }
        async let steps = read { try await reader.steps(from: start, to: end) }
        async let sleep = read { try await reader.sleep(from: start, to: end) }
        async let resting = read { try await reader.restingTrend(from: start, to: end) }
        async let hrv = read { try await reader.hrv(from: start, to: end) }
        async let oxygen = read { try await reader.latestSpO2(from: start, to: end) }
        async let workouts = read { try await reader.workouts(from: start, to: end) }
        var failed = false
        func value<T>(_ result: Result<T, Error>, or fallback: T) -> T {
            switch result {
            case .success(let value): return value
            case .failure: failed = true; return fallback
            }
        }
        return await Self(hr: value(hr, or: []), steps: value(steps, or: []), sleep: value(sleep, or: []),
                          resting: value(resting, or: []), hrv: value(hrv, or: []),
                          oxygen: value(oxygen, or: nil), failed: failed, workouts: value(workouts, or: []))
    }
}
