import BurnoutCore
import Foundation
import UIKit
import UserNotifications

/// Notification categories and what each button does. Every change to the calendar follows a tap.
@MainActor
final class NotificationActions: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationActions()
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
            UNNotificationCategory(identifier: Category.moveAsk, actions: [a("review", "Review calendar move", .foreground), a("ask", "Ask to move", .foreground), a("cant", "Can't move this"), a("keep", "Keep it")], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.fallback, actions: [a("addblocks", "Add prep + recovery"), a("dismiss", "Dismiss", .destructive)], intentIdentifiers: []),
            UNNotificationCategory(identifier: Category.downtime, actions: [a("book", "Book it"), a("dismiss", "Not now")], intentIdentifiers: []),
        ])
        center.delegate = self
    }

    // Show banners while the app is open too (the demo often has it on screen).
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async
        -> UNNotificationPresentationOptions { [.banner, .list, .sound] }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                            didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping @Sendable () -> Void) {
        let action = response.actionIdentifier
        let content = response.notification.request.content
        let category = content.categoryIdentifier
        let passive = content.interruptionLevel == .passive
        let info = content.userInfo.reduce(into: [String: String]()) { r, kv in
            if let k = kv.key as? String { r[k] = kv.value as? String ?? (kv.value as? NSNumber)?.stringValue }
        }
        Task { @MainActor in
            await handle(action: action, info: info, category: category, passive: passive)
            // UIKit completes the notification’s scene update on this thread.
            completionHandler()
        }
    }

    // MARK: Actions

    func handle(action: String, info: [String: String], category: String = "", passive: Bool = false) async {
        guard let model else { return }
        if action == UNNotificationDefaultActionIdentifier && passive { return }
        if model.snapshot == nil { await model.refresh() }
        switch action {
        case "very", "abit", "notreally":
            await answered(Answer(action: action), info: info, model: model)
        case "move":
            guard let id = info["eventID"], let slot = info.slot else { return }
            cancelFallback(for: id)
            do {
                try model.calendar.move(eventID: id, to: slot)
                await model.refresh()
                await offerDowntime(model: model, prefix: "Moved \(info["title"] ?? "it") to \(slot.start.short).")
            } catch {
                await post(id: "error-\(id)", title: "Couldn't move it", body: error.localizedDescription)
            }
        case "review":
            // Open the app on the proposed move, with the day it would land on.
            let plan = model.plan(afterEventID: info["source"] ?? info["eventID"])
            if plan.move != nil { model.notificationSheet = .init(content: .proposal(plan)) }
        case "ask":
            guard let id = info["eventID"] else { return }
            cancelFallback(for: id)
            if let url = mailURL(info) { await UIApplication.shared.open(url) }
        case "cant":
            guard let id = info["eventID"] else { return }
            cancelFallback(for: id)
            await postFallback(eventID: id, model: model)
        case "keep":
            guard let id = info["eventID"] else { return }
            cancelFallback(for: id)
            await scheduleHeadsUp(eventID: id, model: model)
        case "addblocks":
            if let p = info.interval("prep") { _ = try? model.calendar.create(title: "Prep: \(info["title"] ?? "")", slot: p) }
            if let r = info.interval("recover") { _ = try? model.calendar.create(title: "Recover after \(info["title"] ?? "")", slot: r) }
            await model.refresh()
        case "book":
            if let slot = info.slot, let a = info["activity"].flatMap(Activity.init(rawValue:)) {
                _ = try? model.calendar.create(title: a.label, slot: slot)
                await model.refresh()
            }
        case UNNotificationDefaultActionIdentifier:
            let eventID = info["eventID"]
            let kind = info["kind"].flatMap(PushPayload.Kind.init(rawValue:))
            if category == Category.checkIn || (category.isEmpty && (kind == .spike || kind == .endEvent)) {
                let title = model.snapshot?.events.first { $0.id == eventID }?.title
                model.notificationSheet = .init(content: .checkIn(
                    eventID: eventID, title: title, observedHR: info["hr"].flatMap(Double.init)
                ))
                return
            }

            switch category {
            case Category.moveOwn, Category.moveAsk, Category.fallback, Category.downtime:
                let plan = model.plan(afterEventID: info["source"] ?? eventID, at: info.date("at"))
                if plan.move != nil || plan.downtime != nil {
                    model.notificationSheet = .init(content: .proposal(plan))
                }
            default:
                break
            }
        default:
            break
        }
    }

    /// After the check-in: learn from the answer, then (unless "not really") always try to move first.
    private func answered(_ answer: Answer, info: [String: String], model: AppModel) async {
        model.record(answer: answer, eventID: info["eventID"], observedHR: info["hr"].flatMap(Double.init))
        await model.refresh()
        guard answer != .notReally else { return }
        // Proposals look forward from now (the answer may come days after the event).
        let plan = model.plan(afterEventID: info["eventID"])
        guard let move = plan.move else { return await offerDowntime(model: model, prefix: nil) }

        var u: [String: String] = ["eventID": move.eventID, "title": move.title]
        if let source = info["eventID"] { u["source"] = source }
        if let slot = move.slot { u["start"] = slot.start.iso; u["end"] = slot.end.iso }
        if let o = move.organizerEmail { u["organizer"] = o }
        let why = plan.explanation.map { $0 + " " } ?? ""
        let ask = move.slot.map { "Move \"\(move.title)\" (\(eventStart(move.eventID, model)?.short ?? "")) to \($0.start.short)?" }
            ?? "Can \"\(move.title)\" move to next week?"
        await post(id: "move-\(move.eventID)", title: "Protect your week", body: why + ask,
                   category: move.mode == .own ? Category.moveOwn : Category.moveAsk, info: u)
        await scheduleFallbackTimeout(eventID: move.eventID, model: model)
    }

    // MARK: Fallback (only after "Can't move this" or no answer)

    private func fallbackContent(eventID: String, model: AppModel) -> (String, String, [String: String])? {
        guard let snap = model.snapshot, let e = snap.events.first(where: { $0.id == eventID }) else { return nil }
        let f = proposeFallback(for: e, events: snap.events)
        guard f.prep != nil || f.recover != nil else { return nil }
        var u = ["eventID": e.id, "title": e.title]
        if let p = f.prep { u["prepStart"] = p.start.iso; u["prepEnd"] = p.end.iso }
        if let r = f.recover { u["recoverStart"] = r.start.iso; u["recoverEnd"] = r.end.iso }
        let parts = [f.prep.map { "15 min to prepare at \($0.start.time)" }, f.recover.map { "20 min to recover at \($0.start.time)" }].compactMap { $0 }
        return ("Keep \(e.title), protect around it", "Block \(parts.joined(separator: " and "))?", u)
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
        cancel("fallback-\(eventID)")
    }

    /// A kept stressor gets a heads-up at 19:00 the evening before, offering prep + recovery.
    private func scheduleHeadsUp(eventID: String, model: AppModel) async {
        guard let e = model.snapshot?.events.first(where: { $0.id == eventID }),
              let (_, body, u) = fallbackContent(eventID: eventID, model: model) else { return }
        let c = Calendar.current
        guard let eve = c.date(byAdding: .day, value: -1, to: c.date(bySettingHour: 19, minute: 0, second: 0, of: e.start)!),
              eve > Date() else { return }
        let trigger = UNCalendarNotificationTrigger(dateMatching: c.dateComponents([.year, .month, .day, .hour, .minute], from: eve), repeats: false)
        await post(id: "headsup-\(eventID)", title: "Tomorrow: \(e.title)", body: body, category: Category.fallback, info: u, trigger: trigger)
    }

    private func offerDowntime(model: AppModel, prefix: String?) async {
        guard let d = model.plan(afterEventID: nil).downtime else {
            if let prefix { await post(id: "done", title: prefix, body: "") }
            return
        }
        let body = "\(d.activity.label) helps you recover most. Book \(d.activity.label.lowercased()) \(d.slot.start.short)–\(d.slot.end.time)?"
        await post(id: "downtime", title: prefix ?? "Time to recover", body: body, category: Category.downtime,
                   info: ["activity": d.activity.rawValue, "start": d.slot.start.iso, "end": d.slot.end.iso])
    }

    // MARK: Helpers

    private func post(id: String, title: String, body: String, category: String = "", info: [String: String] = [:],
                      trigger: UNNotificationTrigger? = nil) async {
        let c = UNMutableNotificationContent()
        c.title = title; c.body = body; c.categoryIdentifier = category; c.userInfo = info
        c.sound = .default; c.interruptionLevel = .timeSensitive
        send(UNNotificationRequest(identifier: id, content: c, trigger: trigger))
    }

    private func eventStart(_ id: String, _ model: AppModel) -> Date? { model.snapshot?.events.first { $0.id == id }?.start }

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
    var short: String { formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)) }
    var time: String { formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)) }
}

extension Dictionary where Key == String, Value == String {
    func date(_ key: String) -> Date? { self[key].flatMap { ISO8601DateFormatter().date(from: $0) } }
    var slot: DateInterval? { interval("") }
    /// "start"/"end", or "<prefix>Start"/"<prefix>End".
    func interval(_ prefix: String) -> DateInterval? {
        let s = prefix.isEmpty ? date("start") : date(prefix + "Start"), e = prefix.isEmpty ? date("end") : date(prefix + "End")
        guard let s, let e, s < e else { return nil }
        return DateInterval(start: s, end: e)
    }
}
