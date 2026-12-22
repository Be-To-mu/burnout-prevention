import Foundation
import Testing
@testable import BurnoutCore

struct SampleDataTests {
    private let walker = Profile(id: .walker, hiddenCause: .person("jan@example.test"), recovery: [.walk: 0.15, .movie: 0.02])

    @Test func deterministic() {
        let a = generate()
        let b = generate()
        #expect(a.heartRate == b.heartRate)
        #expect(a.hrv.elementsEqual(b.hrv, by: ==))
        #expect(a.restingHR.elementsEqual(b.restingHR, by: ==))
        #expect(a.spo2.elementsEqual(b.spo2, by: ==))
        #expect(a.sleep == b.sleep)
        #expect(a.steps.elementsEqual(b.steps, by: ==))
        #expect(a.confirmations == b.confirmations)
        #expect(a.heartRate != generate(seed: 43).heartRate)
    }

    @Test func hiddenCauseLiftsHR() {
        let meetings = (0..<8).map { day in
            ev("meeting-\(day)", "Review", 13, 0, 14, 30, day: day,
               attendees: day.isMultiple(of: 2) ? ["jan@example.test"] : [])
        }
        let sample = generate(meetings, days: 8)
        let stress = meetingAverage(sample, meetings: meetings.filter { !$0.attendeeEmails.isEmpty })
        let ordinary = meetingAverage(sample, meetings: meetings.filter { $0.attendeeEmails.isEmpty })
        #expect(stress >= 1.20 * ordinary)
        #expect(mean(sample.hrv.filter { testCal.component(.day, from: $0.0).isMultiple(of: 2) == false }.map(\.1))
            < mean(sample.hrv.filter { testCal.component(.day, from: $0.0).isMultiple(of: 2) }.map(\.1)))
    }

    @Test func hrvDipsInCauseMeetings() {
        let meetings = (0..<8).map { day in
            ev("meeting-\(day)", "Review", 13, 0, 14, 30, day: day,
               attendees: day.isMultiple(of: 2) ? ["jan@example.test"] : [])
        }
        let sample = generate(meetings, days: 8)
        let cause = meetings.filter { !$0.attendeeEmails.isEmpty }
        let inside = sample.hrv.filter { p in cause.contains { $0.start <= p.0 && p.0 < $0.end } }.map(\.1)
        let outside = sample.hrv.filter { p in
            cause.contains { testCal.isDate($0.start, inSameDayAs: p.0) } && !meetings.contains { $0.start <= p.0 && p.0 < $0.end }
        }.map(\.1)
        #expect(!inside.isEmpty)
        #expect(mean(inside) < 0.8 * mean(outside))
    }

    @Test func recoveryDropsHR() {
        let activities = (0..<8).map { day in
            ev("activity-\(day)", day.isMultiple(of: 2) ? "Lunch walk" : "Movie", 12, 0, 12, 30, day: day)
        }
        let sample = generate(activities, days: 8)
        let drops = activities.map { event in
            let before = averageHR(sample, from: event.start - 3600, to: event.start)
            let after = averageHR(sample, from: event.end, to: event.end + 3600)
            return (before - after) / before
        }
        #expect(mean(drops.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element)) >= 0.10)
        #expect(mean(drops.enumerated().filter { !$0.offset.isMultiple(of: 2) }.map(\.element)) < 0.05)
    }

    @Test func cadence() throws {
        let day = generate(days: 1)
        #expect(day.heartRate.count == 192)
        #expect(try #require(day.heartRate.first).date == at(0, 7, 0))
        #expect(try #require(day.heartRate.last).date == at(0, 22, 55))
        #expect(zip(day.heartRate, day.heartRate.dropFirst()).allSatisfy { $1.date.timeIntervalSince($0.date) == 300 })
        #expect(day.hrv.count == day.heartRate.count)
        #expect(zip(day.hrv, day.heartRate).allSatisfy { $0.0 == $1.date })
        #expect(day.restingHR.count == 1)
        #expect(day.spo2.count == 12)
        #expect(day.spo2.allSatisfy { (94...99).contains($0.1) })
        #expect(zip(day.spo2, day.spo2.dropFirst()).allSatisfy { $1.0.timeIntervalSince($0.0) == 7200 })
        #expect(day.steps.count == 96)
        #expect(zip(day.steps, day.steps.dropFirst()).allSatisfy { $1.0.timeIntervalSince($0.0) == 900 })
    }

    @Test func heavyDayShortensSleep() {
        let events = [
            ev("a", "Workshop", 9, 0, 11, 0),
            ev("b", "Client review", 14, 0, 16, 0),
            ev("c", "Short meeting", 9, 0, 9, 30, day: 1),
            ev("film", "Movie", 17, 0, 20, 30, day: 1),
        ]
        let bundle = generate(events, days: 3)
        let nights = [0, 1].map { day in
            bundle.sleep.filter { $0.start >= at(day, 22, 0) && $0.end <= at(day + 1, 8, 0) }
        }
        let asleep = nights.map { segments in
            segments.filter { $0.stage != .awake }.reduce(0) { $0 + $1.end.timeIntervalSince($1.start) }
        }
        #expect(asleep[0] <= asleep[1] - 45 * 60)
        #expect(nights[0].filter { $0.stage == .awake }.count > nights[1].filter { $0.stage == .awake }.count)
    }

    @Test func confirmationsForHalfOfCauseEvents() {
        let meetings = (0..<12).map { day in
            ev("meeting-\(day)", "Review", 9, 0, 10, 0, day: day,
               attendees: day < 10 ? ["jan@example.test"] : [])
        }
        let confirmations = generate(meetings, days: 8).confirmations
        #expect(confirmations.count == 4)
        #expect(confirmations.filter { $0.answer == .very }.count >= 3)
        #expect(Set(confirmations.map(\.eventID)).isSubset(of: Set(meetings.prefix(8).map(\.id))))
    }

    @Test func profileUsesRecurringNonSelfAttendee() {
        let events = [
            ev("a", "Budget", 9, 0, 10, 0, attendees: [selfEmail, "Jan@Example.test", "jan@example.test"]),
            ev("b", "Support", 11, 0, 12, 0, attendees: [selfEmail, "jan@example.test"]),
            ev("c", "Lunch walk", 12, 0, 12, 30, attendees: ["other@example.test"]),
        ]
        let walker = makeProfile(.walker, events: events, groupOf: { _ in nil })
        let moviePerson = makeProfile(.moviePerson, events: events, groupOf: { _ in nil })
        #expect(walker.hiddenCause == .person("jan@example.test"))
        #expect(walker.recovery[.walk] == 0.15)
        #expect(moviePerson.hiddenCause == .backToBack)
        #expect(moviePerson.recovery[.movie] == 0.15)
        #expect(makeProfile(.walker, events: [], groupOf: { _ in nil }).hiddenCause == .backToBack)
    }

    @Test func restrictsSamplesToRequestedRange() {
        let start = at(0, 1, 12)
        let end = at(0, 8, 2)
        let sample = generateSamples(events: [], profile: walker, from: start, to: end, seed: 42, calendar: testCal)
        #expect(sample.heartRate.allSatisfy { $0.date >= start && $0.date < end })
        #expect(sample.steps.allSatisfy { $0.0 >= start && $0.0 < end })
        #expect(sample.sleep.first?.start == start)
        #expect(sample.sleep.allSatisfy { $0.start >= start && $0.end <= end })
    }

    private func generate(_ events: [CalEvent] = [], days: Int = 2, seed: UInt64 = 42) -> SampleBundle {
        generateSamples(events: events, profile: walker, from: day0, to: at(days, 0, 0), seed: seed, calendar: testCal)
    }

    private func mean(_ values: [Double]) -> Double {
        values.reduce(0, +) / Double(values.count)
    }

    private func averageHR(_ sample: SampleBundle, from start: Date, to end: Date) -> Double {
        mean(sample.heartRate.filter { $0.date >= start && $0.date < end }.map(\.bpm))
    }

    private func meetingAverage(_ sample: SampleBundle, meetings: [CalEvent]) -> Double {
        mean(meetings.map { averageHR(sample, from: $0.start, to: $0.end) })
    }
}
