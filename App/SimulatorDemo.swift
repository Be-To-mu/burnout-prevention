#if DEBUG && targetEnvironment(simulator)
import BurnoutCore
import EventKit
import Foundation

/// Debug-only: `-simDemo <path to events.tsv>` fills a local Simulator calendar from an export of the demo
/// calendar and uses in-memory health data, so the screens can be checked without Google or the Health sheet.
enum SimulatorDemo {
    static var tsvPath: String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-simDemo"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }
    static var showOnboarding: Bool { ProcessInfo.processInfo.arguments.contains("-onboarding") }
    static var tab: String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-tab"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }

    actor MemoryHealth: HealthSource {
        var b = SampleBundle()
        func requestAuthorization() async throws {}
        func write(_ x: SampleBundle, profile: ProfileID, replacingHistory: Bool) async throws {
            if replacingHistory { b = x } else { b.heartRate += x.heartRate }
        }
        func deleteDemoSamples() async throws { b = SampleBundle() }
        func heartRate(from: Date, to: Date) async throws -> [HRPoint] { b.heartRate.filter { $0.date >= from && $0.date < to } }
        func steps(from: Date, to: Date) async throws -> [(Date, Double)] { b.steps }
        func sleep(from: Date, to: Date) async throws -> [SleepSegment] { b.sleep }
        func hrv(from: Date, to: Date) async throws -> [(Date, Double)] { b.hrv }
        func workouts(from: Date, to: Date) async throws -> [DateInterval] { [] }
        func restingTrend(from: Date, to: Date) async throws -> [(Date, Double)] { b.restingHR.filter { $0.0 >= from && $0.0 < to } }
        func latestSpO2(from: Date, to: Date) async throws -> Double? { b.spo2.last { $0.0 >= from && $0.0 < to }?.1 }
    }

    /// Recreates the "Doula demo (Simulator)" calendar from the TSV and selects it.
    @MainActor static func seed(_ calendarStore: CalendarStore, path: String) async {
        let store = calendarStore.simulatorStore
        guard (try? await calendarStore.requestAccess()) == true,
              let text = try? String(contentsOfFile: path, encoding: .utf8),
              let source = store.sources.first(where: { $0.sourceType == .local }) else { return }
        for c in store.calendars(for: .event) where c.title == "Doula demo (Simulator)" { try? store.removeCalendar(c, commit: true) }
        let cal = EKCalendar(for: .event, eventStore: store)
        cal.title = "Doula demo (Simulator)"; cal.source = source
        guard (try? store.saveCalendar(cal, commit: true)) != nil else { return }
        let f = DateFormatter(); f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"; f.timeZone = .gmt
        for row in text.split(separator: "\n") {
            let c = row.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            guard c.count >= 7, let s = f.date(from: c[2]), let e = f.date(from: c[3]) else { continue }
            let ev = EKEvent(eventStore: store); ev.calendar = cal; ev.title = c[1]; ev.startDate = s; ev.endDate = e
            ev.notes = c[6].replacingOccurrences(of: "\\n", with: "\n")
            do { try store.save(ev, span: .thisEvent, commit: false) } catch { store.reset(); return }
        }
        do { try store.commit() } catch { store.reset(); return }
        calendarStore.demoCalendarID = cal.calendarIdentifier
    }
}
#endif
