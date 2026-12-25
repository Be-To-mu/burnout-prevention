#if targetEnvironment(simulator)
import BurnoutCore
import EventKit
import Foundation
import Testing
import UserNotifications
@testable import Burnout

@MainActor
@Suite(.serialized)
struct NotificationFlowTests {
    /// Check-in "Very" → move proposal (+ 60 s fallback) → "Move it" moves the event and offers downtime.
    @Test func checkInThenMove() async throws {
        let (model, store, cal, ids, now) = try await makeWorld()
        defer { try? store.removeCalendar(cal, commit: true) }

        let actions = NotificationActions()
        var sent: [UNNotificationRequest] = [], cancelled: [String] = []
        actions.model = model
        actions.send = { sent.append($0) }
        actions.cancel = { cancelled.append($0) }

        await actions.handle(action: "very", info: ["eventID": ids.demo, "at": now.iso, "hr": "104"])
        let move = try #require(sent.first { $0.identifier.hasPrefix("move-") })
        #expect(move.content.categoryIdentifier == Category.moveOwn)
        #expect(move.content.body.contains("back-to-back"))
        #expect(move.content.body.contains("Product walkthrough"))
        #expect(move.content.body.contains(cal.title))
        let fallback = try #require(sent.first { $0.identifier.hasPrefix("fallback-") })
        #expect((fallback.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval == 60)
        #expect(model.confirmations.contains { $0.eventID == ids.demo && $0.answer == .very })

        let info = move.content.userInfo as! [String: String]
        let target = try #require(info.slot)
        await actions.handle(action: "move", info: info)
        #expect(cancelled.contains("fallback-\(info["eventID"]!)"))
        let moved = try #require(store.event(withIdentifier: info["eventID"]!))
        #expect(moved.startDate == target.start)
        #expect(sent.contains { $0.identifier == "downtime" && $0.content.title.hasPrefix("Moved Product walkthrough") })
        try model.calendar.resetDemo()
    }

    /// Answer the multiple-choice question → a reschedule notification → "Review calendar move" opens the proposal.
    @Test func answerPushesRescheduleAndReviewOpensProposal() async throws {
        let (model, store, cal, ids, _) = try await makeWorld()
        defer { try? store.removeCalendar(cal, commit: true) }
        let actions = NotificationActions()
        var sent: [UNNotificationRequest] = []
        actions.model = model; actions.send = { sent.append($0) }; actions.cancel = { _ in }

        await actions.handle(action: "abit", info: ["eventID": ids.demo])     // no "at": as if answered later in Insights
        let move = try #require(sent.first { $0.identifier.hasPrefix("move-") })
        #expect(move.content.categoryIdentifier == Category.moveOwn)
        let info = move.content.userInfo as! [String: String]
        #expect(info["source"] == ids.demo)
        #expect(info["eventID"] == ids.walkthrough)

        await actions.handle(action: "review", info: info)
        guard case .proposal(let plan)? = model.notificationSheet?.content else { Issue.record("no proposal sheet"); return }
        #expect(plan.move?.eventID == ids.walkthrough)
        #expect(plan.move?.slot != nil)
        try model.calendar.resetDemo()
    }

    @Test func cantMoveGivesFallbackNowAndNotReallyStops() async throws {
        let (model, store, cal, ids, now) = try await makeWorld()
        defer { try? store.removeCalendar(cal, commit: true) }
        let actions = NotificationActions()
        var sent: [UNNotificationRequest] = []
        actions.model = model; actions.send = { sent.append($0) }; actions.cancel = { _ in }

        await actions.handle(action: "notreally", info: ["eventID": ids.demo, "at": now.iso, "hr": "104"])
        #expect(sent.isEmpty)

        await actions.handle(action: "cant", info: ["eventID": ids.walkthrough, "title": "Product walkthrough – customer rollout"])
        let fb = try #require(sent.first { $0.identifier == "fallback-\(ids.walkthrough)" })
        #expect(fb.trigger == nil)
        #expect(fb.content.categoryIdentifier == Category.fallback)
        // Prep slot is taken by "Prototype prep" (13:35–13:55 overlaps 13:45–14:00), recovery is free.
        #expect(fb.content.body.contains("20 min to recover"))
        #expect(!fb.content.body.contains("15 min to prepare"))

        let info = fb.content.userInfo as! [String: String]
        await actions.handle(action: UNNotificationDefaultActionIdentifier, info: info, category: Category.fallback)
        guard case .proposal(let plan)? = model.notificationSheet?.content else {
            Issue.record("Expected a review of the proposed blocks")
            return
        }
        #expect(plan.fallback?.recover == info.interval("recover"))
        #expect(plan.move == nil)
        #expect(plan.calendarID == cal.calendarIdentifier)
        await actions.handle(action: "addblocks", info: info)
        let day = Calendar.current.startOfDay(for: store.event(withIdentifier: ids.walkthrough)!.startDate)
        #expect(model.calendar.events(from: day, to: day + 86400).contains { $0.title.hasPrefix("Recover after") })
        try model.calendar.resetDemo()
    }

    @Test func notificationTapOpensCheckIn() async throws {
        let (model, store, cal, ids, now) = try await makeWorld()
        defer { try? store.removeCalendar(cal, commit: true) }
        let actions = NotificationActions()
        actions.model = model
        let tap = UNNotificationDefaultActionIdentifier

        await actions.handle(action: tap, info: ["eventID": ids.demo, "hr": "104"], category: Category.checkIn)
        guard case let .checkIn(id, title, hr, _)? = model.notificationSheet?.content else {
            Issue.record("A check-in notification should open its question.")
            return
        }
        #expect(id == ids.demo)
        #expect(title == "Client demo – rehearsal")
        #expect(hr == 104)

        model.record(answer: .aBit, eventID: id, observedHR: hr)
        await model.loadSamples(preservingResponses: true)
        #expect(model.confirmations.contains { $0.eventID == ids.demo && $0.answer == .aBit })

        model.notificationSheet = nil
        await actions.handle(action: tap, info: ["kind": "spike", "at": now.iso], passive: true)
        #expect(model.notificationSheet == nil)

        await actions.handle(action: tap, info: ["kind": "endEvent"])
        guard case .checkIn(nil, nil, nil, nil)? = model.notificationSheet?.content else {
            Issue.record("A check-in without calendar context should still open its question.")
            return
        }
    }

    @Test func staleNotificationCannotMoveIntoNewBooking() async throws {
        let (model, store, cal, ids, _) = try await makeWorld()
        defer { try? store.removeCalendar(cal, commit: true) }
        let actions = NotificationActions()
        var sent: [UNNotificationRequest] = [], cancelled: [String] = []
        actions.model = model
        actions.send = { sent.append($0) }
        actions.cancel = { cancelled.append($0) }
        await actions.handle(action: "very", info: ["eventID": ids.demo])
        let content = try #require(sent.first { $0.identifier.hasPrefix("move-") }?.content)
        let info = content.userInfo as! [String: String]
        let slot = try #require(info.slot)
        _ = try model.calendar.create(title: "New booking", slot: slot)
        await actions.handle(action: "move", info: info)
        #expect(store.event(withIdentifier: ids.walkthrough)?.startDate == info.date("originalStart"))
        #expect(sent.last?.identifier.hasPrefix("error-") == true)
        #expect(!cancelled.contains("fallback-" + ids.walkthrough))
        try model.calendar.resetDemo()
    }

    @Test func delayedContextFreeAnswerCannotTargetCurrentMeeting() async throws {
        let (model, store, cal, ids, now) = try await makeWorld()
        defer { try? store.removeCalendar(cal, commit: true) }
        let actions = NotificationActions()
        var sent: [UNNotificationRequest] = []
        actions.model = model
        actions.send = { sent.append($0) }
        await actions.handle(action: UNNotificationDefaultActionIdentifier, info: ["kind": "endEvent", "at": now.iso])
        guard case let .checkIn(id, _, _, _)? = model.notificationSheet?.content else {
            Issue.record("Missing generic check-in"); return
        }
        #expect(id == ids.demo)
        await actions.handle(action: "very", info: ["at": (now - 5 * 3600).iso])
        #expect(!sent.contains { $0.identifier.hasPrefix("move-") })
    }

    @Test func controllerFallbackUsesSpikeTimeAndOpensOnce() async throws {
        let (model, store, cal, ids, now) = try await makeWorld()
        defer { try? store.removeCalendar(cal, commit: true) }
        let fallback = LaptopState.CheckIn(id: UUID(), at: now, hr: 104, profile: .moviePerson)
        await model.showMissedCheckIn(fallback)
        guard case let .checkIn(id, _, hr, at)? = model.notificationSheet?.content else {
            Issue.record("Expected the foreground check-in"); return
        }
        #expect(id == ids.demo && hr == 104 && at == now)
        model.notificationSheet = nil
        await model.showMissedCheckIn(fallback)
        #expect(model.notificationSheet == nil)
    }

    @Test func normalModeKeepCancelsTimeoutAndOffersEveningReminder() async throws {
        let (model, store, cal, ids, _) = try await makeWorld()
        defer { try? store.removeCalendar(cal, commit: true) }
        model.demoMode = false
        let actions = NotificationActions()
        var sent: [UNNotificationRequest] = [], cancelled: [String] = []
        actions.model = model
        actions.send = { sent.append($0) }
        actions.cancel = { cancelled.append($0) }
        await actions.handle(action: "very", info: ["eventID": ids.demo])
        let fallback = try #require(sent.first { $0.identifier == "fallback-" + ids.walkthrough })
        #expect((fallback.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval == 1800)
        await actions.handle(action: "keep", info: ["eventID": ids.walkthrough])
        #expect(cancelled.contains(fallback.identifier))
        let reminder = try #require(sent.last?.trigger as? UNCalendarNotificationTrigger)
        #expect(reminder.dateComponents.hour == 19)
        #expect(reminder.dateComponents.minute == 0)
        #expect(sent.last?.content.categoryIdentifier == Category.fallback)
    }

    @Test func personalActionsWorkWithoutAcceptingDemoPushes() async throws {
        let (model, store, cal, _, now) = try await makeWorld()
        defer { try? store.removeCalendar(cal, commit: true) }
        await model.useAppleHealth(true)
        let moment = try #require(model.pastMeetings.first)
        let actions = NotificationActions()
        actions.model = model
        var sent: [UNNotificationRequest] = []
        actions.send = { sent.append($0) }
        let info = ["eventID": moment.id]
        await actions.handle(action: "very", info: info)
        #expect(model.confirmations.isEmpty)
        await actions.handle(action: "notreally", info: info, source: .appleHealth)
        #expect(model.pastMeetings.first?.answer == .notReally)
        #expect(sent.isEmpty)
        let start = now + 86400
        let book = ["calendarID": cal.calendarIdentifier, "start": start.iso,
                    "end": (start + 1800).iso, "activity": "walk"]
        await actions.handle(action: "book", info: book)
        #expect(sent.isEmpty)
        await actions.handle(action: "book", info: book, source: .appleHealth)
        #expect(sent.last?.identifier == "personal.booked")
        #expect(model.calendar.events(from: start, to: start + 1800).contains { $0.title == "Walk" })
    }

    private func makeWorld() async throws -> (AppModel, EKEventStore, EKCalendar, (demo: String, walkthrough: String), Date) {
        let store = EKEventStore()
        let calendarStore = CalendarStore(store: store, defaults: UserDefaults(suiteName: UUID().uuidString)!,
                                          moveLogURL: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
        try #require(try await calendarStore.requestAccess())
        let cal = EKCalendar(for: .event, eventStore: store)
        cal.title = "Burnout notification test"
        let local = try #require(store.sources.first { $0.sourceType == .local })
        cal.source = local
        try store.saveCalendar(cal, commit: true)
        calendarStore.demoCalendarID = cal.calendarIdentifier

        let c = Calendar.current
        let now = c.date(bySettingHour: 14, minute: 20, second: 0, of: Date())!
        @discardableResult func add(_ title: String, day: Int, _ h: Int, _ m: Int, minutes: Int) -> String {
            let e = EKEvent(eventStore: store); e.calendar = cal; e.title = title
            e.startDate = c.date(byAdding: DateComponents(day: day, hour: h, minute: m), to: c.startOfDay(for: now))!
            e.endDate = e.startDate.addingTimeInterval(Double(minutes) * 60)
            try? store.save(e, span: .thisEvent, commit: true)
            return e.eventIdentifier!
        }
        for d in -27...(-1) {
            add("Standup", day: d, 9, 0, minutes: 30)
            if d % 2 == 0 { add("Prep", day: d, 13, 35, minutes: 20); add("Design review", day: d, 14, 0, minutes: 60) }
            else { add("Finance sync", day: d, 15, 0, minutes: 45) }
            if d % 3 == 0 { add("Movie night", day: d, 19, 0, minutes: 120) }
            if d % 3 == 1 { add("Lunch walk", day: d, 12, 30, minutes: 30) }
        }
        add("Demo prep", day: 0, 13, 35, minutes: 20)
        let demo = add("Client demo – rehearsal", day: 0, 14, 0, minutes: 60)
        add("Prototype prep", day: 2, 13, 35, minutes: 20)
        let walk = add("Product walkthrough – customer rollout", day: 2, 14, 0, minutes: 45)

        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        let model = AppModel(health: FakeHealth(), appleHealth: FakeHealth(), calendar: calendarStore, defaults: UserDefaults(suiteName: UUID().uuidString)!,
                             groupFileURL: { tmp.appendingPathComponent($0) }, now: { now })
        model.profile = .moviePerson
        await model.loadSamples()
        return (model, store, cal, (demo, walk), now)
    }
}
#endif
