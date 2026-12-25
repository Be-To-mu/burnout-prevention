import BurnoutCore
import Foundation

/// What AppModel needs from Apple Health; `HealthStore` is the real one, tests use an in-memory fake.
protocol HealthReader: Sendable {
    func requestAuthorization() async throws
    func heartRate(from: Date, to: Date) async throws -> [HRPoint]
    func steps(from: Date, to: Date) async throws -> [(Date, Double)]
    func sleep(from: Date, to: Date) async throws -> [SleepSegment]
    func hrv(from: Date, to: Date) async throws -> [(Date, Double)]
    func restingTrend(days: Int) async throws -> [(Date, Double)]
    func latestSpO2() async throws -> Double?
}

protocol HealthSource: HealthReader {
    func write(_ bundle: SampleBundle, profile: ProfileID, replacingHistory: Bool) async throws
    func deleteDemoSamples() async throws
}

extension HealthStore: HealthSource {}
