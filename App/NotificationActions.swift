import BurnoutCore
import Foundation
import UIKit
import UserNotifications

/// Notification categories and what each button does. Every change to the calendar follows a tap.
@MainActor
final class NotificationActions: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationActions()
    private nonisolated static let personalPrefix = "personal."

    private nonisolated static func source(of request: UNNotificationRequest) -> HealthStore.Source {
        // Remote controller pushes always belong to the demo, regardless of payload.
        request.trigger is UNPushNotificationTrigger || !request.identifier.hasPrefix(personalPrefix)
            ? .demo : .appleHealth
    }

    private func identifier(_ id: String) -> String {
        model?.usesAppleHealth == true ? Self.personalPrefix + id : id
    }
    override init() { super.init() }
    weak var model: AppModel?

    private let center = UNUserNotificationCenter.current()
    /// How notifications go out; tests replace it to capture them.
    var send: (UNNotificationRequest) -> Void = { UNUserNotificationCenter.current().add($0) { _ in } }
    /// How pending ones are cancelled; tests replace it.
    var cancel: (String) -> Void = { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [$0]) }

    func register() {
        func a(_ id: String, _ title: String, _ opts: UNNotificationActionOptions = []) -> UNNotificationAction {
            UNNotificationAction(identifier: id, title: title, options: opts)
        }
        center.setNotificationCategories([
            UNNotificationCategory(identifier: Category.checkIn, actions: [a("very", "Very stressful"), a("abit", "A bit"), a("notreally", "Not really")], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.moveOwn, actions: [a("review", "Review calendar move", .foreground), a("move", "Move it"), a("cant", "Can't move this"), a("keep", "Keep it")], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.noSlot, actions: [a("cant", "Can't move this"), a("keep", "Keep it")], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.moveAsk, actions: [a("review", "Review calendar move", .foreground), a("ask", "Ask to move", .foreground), a("cant", "Can't move this"), a("keep", "Keep it")], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.fallback, actions: [a("addblocks", "Add prep + recovery"), a("dismiss", "Dismiss", .destructive)], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.downtime, actions: [a("book", "Book it"), a("dismiss", "Not now")], intentIdentifiers: []),
        ])
        center.delegate = self
    }

    // Show banners while the app is open too (the demo often has it on screen).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions {
        let personal = Self.source(of: notification.request) == .appleHealth
        guard await model?.usesAppleHealth == personal else { return [] }
        return notification.request.content.interruptionLevel == .passive ? [.list] : [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping @Sendable () -> Void) {
        let source = Self.source(of: response.notification.request)
        let action = response.actionIdentifier
        let content = response.notification.request.content
        let category = content.categoryIdentifier
        let passive = content.interruptionLevel == .passive
        let info = content.userInfo.reduce(into: [String: String]()) { r, kv in
            if let k = kv.key as? String { r[k] = kv.value as? String ?? (kv.value as? NSNumber)?.stringValue }
        }
        Task { @MainActor in
            await handle(action: action, info: info, category: category, passive: passive, source: source)
            // UIKit completes the notification’s scene update on this thread.
            completionHandler()
        }
    }

    // MARK: Actions

    func handle(action: String, info: [String: String], category: String = "", passive: Bool = false,
                source: HealthStore.Source = .demo) async {
        guard let model, model.usesAppleHealth == (source == .appleHealth) else { return }
        if action == UNNotificationDefaultActionIdentifier && passive { return }
        if model.snapshot == nil { await model.refresh() }
        guard model.usesAppleHealth == (source == .appleHealth) else { return }
        if let profile = info["profile"], profile != model.profile.rawValue {
            await post(id: "profile-changed", title: "Sample profile changed", body: "Open Doula to review the active profile.")
            return
        }
        if let calendarID = info["calendarID"], calendarID != model.calendar.demoCalendarID {
            await post(id: "calendar-changed", title: "Calendar changed", body: "Open Doula to review the selected calendar.")
            return
        }
        switch action {
        case "very", "abit", "notreally":
            await answered(Answer(action: action), info: info, model: model)
        case "move":
            guard let id = info["eventID"], let original = info.original, let slot = info.slot,
                  let calendarID = info["calendarID"] else { return }
            do {
                try model.calendar.moveConfirmed(eventID: id, original: original, to: slot,
                                                 calendarID: calendarID, at: model.currentTime)
                cancelFallback(for: id)
                await model.refresh()
                await offerDowntime(model: model, prefix: "Moved \(original.title) to \(slot.start.short).")
            } catch {
                await post(id: "error-\(id)", title: "Couldn't move it", body: error.localizedDescription)
            }
        case "review":
            await review(category: category.isEmpty ? Category.moveOwn : category, info: info, model: model)
        case "ask":
            guard let id = info["eventID"] else { return }
            if let url = mailURL(info), await UIApplication.shared.open(url) {
                cancelFallback(for: id)
            } else {
                await post(id: "mail-error", title: "Couldn't open email", body: "Contact the organiser to request a change.")
            }
        case "cant":
            guard let id = info["eventID"] else { return }
            cancelFallback(for: id)
            await postFallback(eventID: id, model: model)
        case "keep":
            guard let id = info["eventID"] else { return }
            cancelFallback(for: id)
            await scheduleHeadsUp(eventID: id, model: model)
        case "addblocks", "book":
            guard let calendarID = info["calendarID"] else { return }
            do {
                var blocks: [(String, DateInterval)] = []
                var event: CalEvent?
                if action == "addblocks" {
                    guard let e = matchingEvent(info, model: model), let f = matchingFallback(info, event: e, model: model) else {
                        throw CalendarStore.Failure.eventChanged
                    }
                    event = e
                    if let p = f.prep { blocks.append(("Prep: \(e.title)", p)) }
                    if let r = f.recover { blocks.append(("Recover after \(e.title)", r)) }
                } else if let slot = info.slot, let a = info["activity"].flatMap(Activity.init(rawValue:)) {
                    blocks = [(a.label, slot)]
                }
                try model.calendar.bookConfirmed(blocks, calendarID: calendarID, at: model.currentTime, around: event)
                if let event { cancelFallback(for: event.id) }
                await model.refresh()
                await post(id: "booked", title: "Added to Calendar", body: blocks.map { $0.0 }.joined(separator: ", "))
            } catch {
                await post(id: "booking-error", title: "Couldn't book this time", body: error.localizedDescription)
            }
        case UNNotificationDefaultActionIdentifier:
            var eventID = info["eventID"]
            if category.isEmpty, eventID == nil, let observedAt = info.date("at") {
                eventID = currentEvent(at: observedAt, events: model.snapshot?.events ?? [])?.id
            }
            let kind = info["kind"].flatMap(PushPayload.Kind.init(rawValue:))
            if category == Category.checkIn || (category.isEmpty && (kind == .spike || kind == .endEvent)) {
                let title = model.snapshot?.events.first { $0.id == eventID }?.title
                model.notificationSheet = .init(content: .checkIn(
                    eventID: eventID, title: title, observedHR: info["hr"].flatMap(Double.init), at: info.date("at")
                ))
                return
            }

            await review(category: category, info: info, model: model)
        default:
            break
        }
    }

    private func matchingEvent(_ info: [String: String], model: AppModel) -> CalEvent? {
        guard let original = info.original, let event = model.snapshot?.events.first(where: { $0.id == info["eventID"] }),
              event.title == original.title, event.start == original.start, event.end == original.end,
              event.calendarID == info["calendarID"] else { return nil }
        return event
    }

    private func matchingFallback(_ info: [String: String], event: CalEvent, model: AppModel) -> FallbackProposal? {
        let f = proposeFallback(for: event, events: model.snapshot?.events ?? [])
        guard f.prep == info.interval("prep"), f.recover == info.interval("recover") else { return nil }
        return f
    }

    private func review(category: String, info: [String: String], model: AppModel) async {
        guard let calendarID = info["calendarID"] else { return }
        var plan = AppModel.Plan(calendarID: calendarID, calendarName: model.calendar.demoCalendarName)
        switch category {
        case Category.fallback:
            if let event = matchingEvent(info, model: model) {
                plan.target = event
                plan.fallback = matchingFallback(info, event: event, model: model)
            }
        case Category.downtime:
            if let activity = info["activity"].flatMap(Activity.init(rawValue:)), let slot = info.slot {
                plan.downtime = DowntimeProposal(activity: activity, slot: slot)
            }
        case Category.moveOwn, Category.moveAsk, Category.noSlot:
            let source = model.plan(afterEventID: info["source"])
            if let event = matchingEvent(info, model: model), source.move?.eventID == event.id, source.move?.slot == info.slot {
                plan = source
            }
        default:
            return
        }
        if plan.move == nil && plan.fallback == nil && plan.downtime == nil {
            await post(id: "stale", title: "Calendar changed", body: "Review the latest options in Doula.")
        } else {
            model.notificationSheet = .init(content: .proposal(plan))
        }
    }

    /// After the check-in: learn from the answer, then (unless "not really") always try to move first.
    private func answered(_ answer: Answer, info: [String: String], model: AppModel) async {
        let eventID = info["eventID"]
        if model.usesAppleHealth {
            guard let moment = model.pastMeetings.first(where: { $0.id == eventID }) else { return }
            await model.answer(moment, answer)
            guard model.usesAppleHealth, answer != .notReally else { return }
            // Personal explanations stay inside Doula.
            let plan = model.plan(afterEventID: eventID)
            if plan.move != nil || plan.downtime != nil {
                model.notificationSheet = .init(content: .proposal(plan))
            }
            return
        }
        if let eventID { cancel("checkin-\(eventID)") }
        model.record(answer: answer, eventID: eventID, observedHR: info["hr"].flatMap(Double.init), at: info.date("at"))
        await model.refresh()
        guard !model.usesAppleHealth, answer != .notReally else { return }
        // Never attach a context-free or deleted meeting to an unrelated event at answer time.
        guard let eventID else { return await offerDowntime(model: model, prefix: nil) }
        let plan = model.plan(afterEventID: eventID)
        guard let move = plan.move, let event = plan.target, let calendar = plan.calendarName else {
            return await offerDowntime(model: model, prefix: nil)
        }
        var u = event.actionInfo
        u["source"] = eventID
        if let slot = move.slot { u["start"] = slot.start.iso; u["end"] = slot.end.iso }
        if let o = move.organizerEmail { u["organizer"] = o }
        let why = plan.explanation ?? ""
        let ask = move.slot.map { "Move “\(move.title)” from \(event.start.short)–\(event.end.time) to \($0.start.short)–\($0.end.time)?" }
            ?? "No free time next week for “\(move.title)”."
        let category = move.mode == .ask
            ? (move.organizerEmail == nil ? Category.noSlot : Category.moveAsk)
            : (move.slot == nil ? Category.noSlot : Category.moveOwn)
        await post(id: "move-\(move.eventID)", title: "Protect your week", body: "\(ask) · \(calendar)\n\(why)",
                   category: category, info: u)
        await scheduleFallbackTimeout(eventID: move.eventID, model: model)
    }

    // MARK: Fallback (only after "Can't move this" or no answer)

    private func fallbackContent(eventID: String, model: AppModel) -> (String, String, [String: String])? {
        guard let snap = model.snapshot, let e = snap.events.first(where: { $0.id == eventID }) else { return nil }
        let f = proposeFallback(for: e, events: snap.events)
        guard f.prep != nil || f.recover != nil else { return nil }
        guard let calendar = model.calendar.demoCalendarName, e.calendarID == model.calendar.demoCalendarID else { return nil }
        var u = e.actionInfo
        if let p = f.prep { u["prepStart"] = p.start.iso; u["prepEnd"] = p.end.iso }
        if let r = f.recover { u["recoverStart"] = r.start.iso; u["recoverEnd"] = r.end.iso }
        let parts = [f.prep.map { "15 min to prepare at \($0.start.short)–\($0.end.time)" },
                     f.recover.map { "20 min to recover at \($0.start.short)–\($0.end.time)" }].compactMap { $0 }
        return ("Keep \(e.title), protect around it", "Block \(parts.joined(separator: " and "))? · \(calendar)", u)
    }

    private func postFallback(eventID: String, model: AppModel) async {
        guard let (title, body, u) = fallbackContent(eventID: eventID, model: model) else { return }
        await post(id: "fallback-\(eventID)", title: title, body: body, category: Category.fallback, info: u)
    }

    private func scheduleFallbackTimeout(eventID: String, model: AppModel) async {
        guard let (title, body, u) = fallbackContent(eventID: eventID, model: model) else { return }
        let delay: TimeInterval = model.demoMode ? 60 : 30 * 60
        await post(id: "fallback-\(eventID)", title: title, body: body, category: Category.fallback, info: u,
                   trigger: UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false))
    }

    private func cancelFallback(for eventID: String) {
        cancel(identifier("fallback-\(eventID)"))
        cancel(identifier("headsup-\(eventID)"))
    }

    /// A kept stressor gets a heads-up at 19:00 the evening before, offering prep + recovery.
    private func scheduleHeadsUp(eventID: String, model: AppModel) async {
        guard let e = model.snapshot?.events.first(where: { $0.id == eventID }),
              let (_, body, u) = fallbackContent(eventID: eventID, model: model) else { return }
        let c = Calendar.current
        guard let eve = c.date(byAdding: .day, value: -1, to: c.date(bySettingHour: 19, minute: 0, second: 0, of: e.start)!),
              eve > model.currentTime else { return }
        let trigger = UNCalendarNotificationTrigger(dateMatching: c.dateComponents([.year, .month, .day, .hour, .minute], from: eve), repeats: false)
        await post(id: "headsup-\(eventID)", title: "Tomorrow: \(e.title)", body: body, category: Category.fallback, info: u, trigger: trigger)
    }

    private func offerDowntime(model: AppModel, prefix: String?) async {
        guard let d = model.proposedDowntime, let calendarID = model.calendar.demoCalendarID,
              let calendar = model.calendar.demoCalendarName else {
            if let prefix { await post(id: "done", title: prefix, body: "") }
            return
        }
        let body = "Book \(d.activity.label) \(d.slot.start.short)–\(d.slot.end.time)? · \(calendar)"
        await post(id: "downtime", title: prefix ?? "Time to recover", body: body, category: Category.downtime,
                   info: ["calendarID": calendarID, "activity": d.activity.rawValue, "start": d.slot.start.iso, "end": d.slot.end.iso])
    }

    // MARK: Helpers

    private func post(id: String, title: String, body: String, category: String = "", info: [String: String] = [:],
                      trigger: UNNotificationTrigger? = nil) async {
        let c = UNMutableNotificationContent()
        c.title = title; c.body = body; c.categoryIdentifier = category; c.userInfo = info
        c.sound = .default; c.interruptionLevel = .timeSensitive
        send(UNNotificationRequest(identifier: identifier(id), content: c, trigger: trigger))
    }

    private func mailURL(_ info: [String: String]) -> URL? {
        guard let to = info["organizer"] else { return nil }
        let title = info["title"] ?? "our meeting"
        let when = info.slot.map { " to \($0.start.short)" } ?? " to next week"
        var c = URLComponents(); c.scheme = "mailto"; c.path = to
        c.queryItems = [URLQueryItem(name: "subject", value: "Could we move \(title)?"),
                        URLQueryItem(name: "body", value: "Hi,\n\nWould it work to move \"\(title)\"\(when)? My week is packed with back-to-back sessions.\n\nThanks!")]
        return c.url
    }
}

private extension Answer {
    init(action: String) { self = action == "very" ? .very : action == "abit" ? .aBit : .notReally }
}

extension Date {
    var iso: String { ISO8601DateFormatter().string(from: self) }
    /// "Mon 7 Dec 09:00"
    var short: String { formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) + " " + time }
    var time: String {
        formatted(.verbatim("\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)",
                            timeZone: .current, calendar: .current))
    }
}

extension CalEvent {
    var actionInfo: [String: String] {
        ["eventID": id, "title": title, "calendarID": calendarID, "originalStart": start.iso, "originalEnd": end.iso]
    }
}

extension Dictionary where Key == String, Value == String {
    var original: CalendarStore.Draft.Details? {
        guard let title = self["title"], let interval = interval("original") else { return nil }
        return .init(title: title, start: interval.start, end: interval.end)
    }
    func date(_ key: String) -> Date? { self[key].flatMap { ISO8601DateFormatter().date(from: $0) } }
    var slot: DateInterval? { interval("") }
    /// "start"/"end", or "<prefix>Start"/"<prefix>End".
    func interval(_ prefix: String) -> DateInterval? {
        let s = prefix.isEmpty ? date("start") : date(prefix + "Start"), e = prefix.isEmpty ? date("end") : date(prefix + "End")
        guard let s, let e, s < e else { return nil }
        return DateInterval(start: s, end: e)
    }
}
