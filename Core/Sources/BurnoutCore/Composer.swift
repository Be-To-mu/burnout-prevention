import Foundation

public struct PushPayload: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable, Hashable { case spike, endEvent, calm }
    public var kind: Kind
    public var hr: Double
    public var at: Date
    public var profile: ProfileID
    public var precedingSpike: HRPoint?

    public init(kind: Kind, hr: Double, at: Date, profile: ProfileID) { self.kind = kind; self.hr = hr; self.at = at; self.profile = profile }

    /// Parses the laptop's custom keys from a notification's userInfo.
    public init?(userInfo: [AnyHashable: Any]) {
        guard let k = (userInfo["kind"] as? String).flatMap(Kind.init(rawValue:)) else { return nil }
        kind = k
        guard let value = userInfo["hr"] as? NSNumber, (1...300).contains(value.doubleValue) else { return nil }
        hr = value.doubleValue
        let f = ISO8601DateFormatter()
        guard let date = (userInfo["at"] as? String).flatMap(f.date(from:)) else { return nil }
        at = date
        if let start = (userInfo["spikeAt"] as? String).flatMap(f.date(from:)),
           start <= date, date.timeIntervalSince(start) < 86400,
           let hr = userInfo["spikeHR"] as? NSNumber, (1...300).contains(hr.doubleValue) {
            precedingSpike = HRPoint(date: start, bpm: hr.doubleValue)
        }
        profile = (userInfo["profile"] as? String).flatMap(ProfileID.init(rawValue:)) ?? .walker
    }
}

public enum Category {
    public static let checkIn = "CHECKIN"        // very, abit, notreally
    public static let moveOwn = "MOVE_OWN"       // move, cant, keep
    public static let noSlot = "NO_SLOT"
    public static let moveAsk = "MOVE_ASK"       // ask, cant, keep
    public static let fallback = "FALLBACK"      // addblocks, dismiss
    public static let downtime = "DOWNTIME"      // book, dismiss
}

public struct ComposedNotification: Sendable, Equatable {
    public var title: String
    public var body: String
    public var category: String
    public var passive: Bool
    public var userInfo: [String: String]
}

/// Rewrites a laptop push using the snapshot. Nil = leave the laptop's generic text as is.
/// The move proposal itself is not composed here: the app posts it after the check-in answer.
public func compose(_ p: PushPayload, snapshot: Snapshot?) -> ComposedNotification? {
    guard let s = snapshot else { return nil }
    let current = currentEvent(at: p.at, events: s.events)
    var info = ["kind": p.kind.rawValue, "profile": p.profile.rawValue, "at": ISO8601DateFormatter().string(from: p.at), "hr": String(Int(p.hr))]
    if let c = current {
        info["eventID"] = c.id
        info["calendarID"] = c.calendarID
    }

    switch p.kind {
    case .spike:
        if let c = current, c.start <= p.at, p.at < c.end {
            return ComposedNotification(title: "Noted", body: "I'll check in after \(c.title).",
                                        category: "", passive: true, userInfo: info)
        }
        if current == nil && !s.demoMode {
            return ComposedNotification(title: "Noted", body: "I'll check in when things settle.",
                                        category: "", passive: true, userInfo: info)
        }
        return checkIn(current, info)
    case .endEvent:
        return checkIn(current, info)
    case .calm:
        if !s.demoMode, let spike = p.precedingSpike, currentEvent(at: spike.date, events: s.events) == nil,
           current.map({ $0.end <= p.at }) ?? true {
            return checkIn(nil, ["kind": PushPayload.Kind.endEvent.rawValue, "profile": p.profile.rawValue,
                                 "hr": String(spike.bpm), "at": ISO8601DateFormatter().string(from: spike.date)])
        }
        return ComposedNotification(title: "Back to normal", body: "Your heart rate has settled.",
                                    category: "", passive: true, userInfo: info)
    }
}

private func checkIn(_ e: CalEvent?, _ info: [String: String]) -> ComposedNotification {
    if let e {
        return ComposedNotification(title: "\(e.title) looked stressful. Was it?",
                                    body: "Your heart rate was well above your normal. Your answer helps me learn.",
                                    category: Category.checkIn, passive: false, userInfo: info)
    }
    return ComposedNotification(title: "That looked stressful. Was it?",
                                body: "Your heart rate was well above your normal. Your answer helps me learn.",
                                category: Category.checkIn, passive: false, userInfo: info)
}

/// In normal mode, keep the original observation time even when the meeting lasts several hours.
public func scheduledCheckIn(for payload: PushPayload, snapshot: Snapshot, now: Date) -> (Date, ComposedNotification)? {
    guard !snapshot.demoMode, payload.kind == .spike,
          let event = currentEvent(at: payload.at, events: snapshot.events),
          event.end > payload.at, event.end + 120 > now,
          let note = compose(PushPayload(kind: .endEvent, hr: payload.hr, at: payload.at, profile: payload.profile),
                             snapshot: snapshot) else { return nil }
    return (event.end + 120, note)
}

#if os(iOS)
import UserNotifications

/// Polling and APNs replace the same request, even when they arrive in the opposite order.
public func updateCheckIn(for payload: PushPayload, snapshot: Snapshot, now: Date = Date()) {
    guard let event = currentEvent(at: payload.at, events: snapshot.events) else { return }
    let id = "checkin-\(event.id)"
    let center = UNUserNotificationCenter.current()
    if payload.kind == .endEvent {
        center.removePendingNotificationRequests(withIdentifiers: [id])
    } else if let (date, note) = scheduledCheckIn(for: payload, snapshot: snapshot, now: now) {
        let content = UNMutableNotificationContent()
        content.title = note.title
        content.body = note.body
        content.categoryIdentifier = note.category
        content.userInfo = note.userInfo
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, date.timeIntervalSince(now)), repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }
}
#endif
