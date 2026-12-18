#if targetEnvironment(simulator)
import EventKit
import Foundation
import Testing
@testable import Burnout

@MainActor
@Suite(.serialized)
struct CalendarStoreTests {
    @Test func canMoveTwiceAndResetToOriginalTime() async throws {
        try await withTestCalendar { store, calendarStore, calendar, day in
            let original = DateInterval(start: day + 12 * 3600, duration: 1800)
            let firstMove = DateInterval(start: original.start + 3600, duration: original.duration)
            let secondMove = DateInterval(start: firstMove.start + 3600, duration: original.duration)
            let id = try seed(in: calendar, store: store, slot: original)

            try calendarStore.move(eventID: id, to: firstMove)
            try calendarStore.move(eventID: id, to: secondMove)
            let prepID = try calendarStore.create(
                title: "Prep", slot: DateInterval(start: secondMove.start - 900, duration: 900)
            )
            let afterMoves = calendarStore.events(from: day, to: day + 86400)
            #expect(afterMoves.first { $0.id == id }?.start == secondMove.start)
            #expect(afterMoves.contains { $0.id == prepID })

            try calendarStore.resetDemo()
            let restored = try #require(calendarStore.events(from: day, to: day + 86400).first)
            #expect(restored.id == id)
            #expect(restored.start == original.start)
            #expect(restored.end == original.end)
            #expect(store.event(withIdentifier: prepID) == nil)
            try calendarStore.resetDemo()
        }
    }

    @Test func movesOnlyTheSelectedOccurrenceAndRestoresIt() async throws {
        try await withTestCalendar { store, calendarStore, calendar, day in
            let original = DateInterval(start: day + 12 * 3600, duration: 1800)
            _ = try seed(in: calendar, store: store, slot: original, recurring: true)
            let last = day + 3 * 86400
            let occurrences = calendarStore.events(from: day, to: last)
            try #require(occurrences.count == 3)
            #expect(Set(occurrences.map(\.id)).count == occurrences.count)
            let second = occurrences[1]
            let moved = DateInterval(start: second.start + 3600, duration: original.duration)
            try calendarStore.move(eventID: second.id, to: moved)
            #expect(calendarStore.events(from: day, to: last).map(\.start) == [original.start, moved.start, occurrences[2].start])
            try calendarStore.resetDemo()
            #expect(calendarStore.events(from: day, to: last).map(\.start) == occurrences.map(\.start))
        }
    }

    @Test func resetOnlyAffectsSelectedCalendar() async throws {
        try await withTestCalendar { store, calendarStore, first, day in
            let second = try makeCalendar(in: store)
            defer { try? store.removeCalendar(second, commit: true) }
            let slot = DateInterval(start: day + 12 * 3600, duration: 1800)
            let firstID = try calendarStore.create(title: "First prep", slot: slot)
            calendarStore.demoCalendarID = second.calendarIdentifier
            let secondID = try calendarStore.create(title: "Second prep", slot: slot)

            try calendarStore.resetDemo()
            #expect(store.event(withIdentifier: secondID) == nil)
            #expect(store.event(withIdentifier: firstID) != nil)
            calendarStore.demoCalendarID = first.calendarIdentifier
            try calendarStore.resetDemo()
            #expect(store.event(withIdentifier: firstID) == nil)
        }
    }

    @Test func savesConfirmedDraftsAndResetsOriginalDetails() async throws {
        try await withTestCalendar { store, calendarStore, calendar, day in
            let slot = DateInterval(start: day + 12 * 3600, duration: 1800)
            let id = try seed(in: calendar, store: store, slot: slot)
            var edit = try calendarStore.draft(eventID: id)
            edit.details.title = "Updated review"
            edit.details.start += 3600
            edit.details.end += 3600
            var addition = try calendarStore.draft(startingAt: slot.start - 3600)
            addition.details.title = "Prep"

            let beforeSave = calendarStore.events(from: day, to: day + 86400)
            #expect(beforeSave.map(\.title) == ["Synthetic review"])
            #expect(beforeSave.first?.start == slot.start)

            try calendarStore.saveConfirmedDraft(edit)
            try calendarStore.saveConfirmedDraft(addition)
            let afterSave = calendarStore.events(from: day, to: day + 86400)
            #expect(afterSave.map(\.title) == ["Prep", "Updated review"])
            #expect(afterSave.map(\.start) == [addition.details.start, edit.details.start])
            #expect(afterSave.map(\.end) == [addition.details.end, edit.details.end])

            try calendarStore.resetDemo()
            let restored = calendarStore.events(from: day, to: day + 86400)
            #expect(restored.map(\.title) == ["Synthetic review"])
            #expect(restored.first?.interval == slot)
        }
    }

    @Test func rejectsDraftsWhenTheCalendarOrEventChanges() async throws {
        try await withTestCalendar { store, calendarStore, calendar, day in
            let slot = DateInterval(start: day + 12 * 3600, duration: 1800)
            let id = try seed(in: calendar, store: store, slot: slot)
            var addition = try calendarStore.draft(startingAt: slot.start)
            addition.details.title = "Prep"
            let other = try makeCalendar(in: store)
            defer { try? store.removeCalendar(other, commit: true) }
            calendarStore.demoCalendarID = other.calendarIdentifier
            #expect(throws: CalendarStore.Failure.self) { try calendarStore.saveConfirmedDraft(addition) }
            #expect(calendarStore.events(from: day, to: day + 86400).isEmpty)

            calendarStore.demoCalendarID = calendar.calendarIdentifier
            var edit = try calendarStore.draft(eventID: id)
            edit.details.title = "Draft title"
            let event = try #require(store.event(withIdentifier: id))
            event.title = "Changed in Calendar"
            try store.save(event, span: .thisEvent, commit: true)
            #expect(throws: CalendarStore.Failure.self) { try calendarStore.saveConfirmedDraft(edit) }
            #expect(calendarStore.events(from: day, to: day + 86400).map(\.title) == ["Changed in Calendar"])
        }
    }

    @Test func controllerMovesTheSelectedOccurrenceOfASharedTitle() async throws {
        try await withTestCalendar { store, calendarStore, calendar, day in
            let earlier = DateInterval(start: day + 13 * 3600, duration: 3600)
            let later = DateInterval(start: earlier.end, duration: earlier.duration)
            let earlierID = try seed(in: calendar, store: store, slot: earlier)
            let laterID = try seed(in: calendar, store: store, slot: later)

            let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: directory) }
            let model = AppModel(health: FakeHealth(), calendar: calendarStore,
                                 defaults: UserDefaults(suiteName: UUID().uuidString)!,
                                 groupFileURL: { directory.appendingPathComponent($0) }, now: { day })
            let target = LaptopCommand.Target(title: " Synthetic review", start: later.start)
            let firstReview = LaptopCommand(id: 1, name: .reviewCalendarMove, arg: "first", target: target)
            let firstReply = await model.handle(firstReview)
            let firstProposal = try #require(firstReply?.proposal)
            #expect(firstProposal.start == later.start)
            #expect(firstProposal.proposedStart == later.start + 30 * 60)
            #expect(store.event(withIdentifier: laterID)?.startDate == later.start)

            let slot = DateInterval(start: firstProposal.proposedStart, end: firstProposal.proposedEnd)
            let blocker = try seed(in: calendar, store: store, slot: slot)
            let rejected = await model.handle(.init(id: 2, name: .confirmCalendarMove, arg: firstProposal.id))
            #expect(rejected?.message == CalendarStore.Failure.slotTaken.localizedDescription)
            let booked = try #require(store.event(withIdentifier: blocker))
            try store.remove(booked, span: .thisEvent, commit: true)

            let renewed = await model.handle(.init(id: 3, name: .reviewCalendarMove, arg: "second", target: target))
            let proposal = try #require(renewed?.proposal)
            let confirm = LaptopCommand(id: 4, name: .confirmCalendarMove, arg: proposal.id)
            #expect(await model.handle(confirm)?.moved == true)
            #expect(await model.handle(confirm)?.moved == true)

            let readback = EKEventStore()
            #expect(readback.event(withIdentifier: earlierID)?.startDate == earlier.start)
            #expect(readback.event(withIdentifier: laterID)?.startDate == slot.start)
            #expect(readback.event(withIdentifier: laterID)?.endDate == slot.end)
            await model.refresh()
            try calendarStore.resetDemo()
            readback.reset()
            #expect(readback.event(withIdentifier: laterID)?.startDate == later.start)
        }
    }

    @Test func quickActionsRecheckSlotsAndNeverPartiallyBook() async throws {
        try await withTestCalendar { store, calendarStore, calendar, day in
            let first = DateInterval(start: day + 10 * 3600, duration: 1800)
            let second = DateInterval(start: day + 11 * 3600, duration: 1800)
            let id = try seed(in: calendar, store: store, slot: first)
            let original = try calendarStore.draft(eventID: id).details
            _ = try seed(in: calendar, store: store, slot: second)
            let name = calendar.calendarIdentifier
            #expect(throws: CalendarStore.Failure.slotTaken) {
                try calendarStore.moveConfirmed(eventID: id, original: original, to: second, calendarID: name, at: day)
            }
            let prep = DateInterval(start: first.start - 900, end: first.start)
            #expect(throws: CalendarStore.Failure.slotTaken) {
                try calendarStore.bookConfirmed([("Prep", prep), ("Recover", second)], calendarID: name, at: day)
            }
            #expect(throws: CalendarStore.Failure.calendarChanged) {
                try calendarStore.bookConfirmed([("Prep", prep)], calendarID: "other", at: day)
            }
            #expect(calendarStore.events(from: day, to: day + 86400).map(\.interval) == [first, second])
        }
    }

    private func withTestCalendar(_ body: @MainActor (EKEventStore, CalendarStore, EKCalendar, Date) async throws -> Void) async throws {
        let store = EKEventStore()
        let sandbox = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: sandbox, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: sandbox) }
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let calendarStore = CalendarStore(
            store: store, defaults: defaults, moveLogURL: sandbox.appendingPathComponent("movelog.json")
        )
        try #require(try await calendarStore.requestAccess())
        let calendar = try makeCalendar(in: store)
        defer { try? store.removeCalendar(calendar, commit: true) }
        calendarStore.demoCalendarID = calendar.calendarIdentifier
        try await body(store, calendarStore, calendar, Calendar.current.startOfDay(for: .now))
    }

    private func makeCalendar(in store: EKEventStore) throws -> EKCalendar {
        let calendar = EKCalendar(for: .event, eventStore: store)
        calendar.title = "Burnout verification"
        let source = try #require(store.sources.first { $0.sourceType == .local })
        calendar.source = source
        try store.saveCalendar(calendar, commit: true)
        return calendar
    }

    private func seed(in calendar: EKCalendar, store: EKEventStore, slot: DateInterval, recurring: Bool = false) throws -> String {
        let existing = EKEvent(eventStore: store)
        existing.calendar = calendar
        existing.title = "Synthetic review"
        existing.startDate = slot.start
        existing.endDate = slot.end
        if recurring {
            existing.addRecurrenceRule(EKRecurrenceRule(
                recurrenceWith: .daily, interval: 1, end: EKRecurrenceEnd(occurrenceCount: 3)
            ))
        }
        try store.save(existing, span: .thisEvent, commit: true)
        return try #require(existing.eventIdentifier)
    }
}
#endif
