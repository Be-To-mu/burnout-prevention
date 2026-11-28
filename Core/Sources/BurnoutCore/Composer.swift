import Foundation

public struct PushPayload: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case spike, endEvent, calm }
    public var kind: Kind
    public var hr: Double
    public var at: Date
    public var profile: ProfileID

    public init(kind: Kind, hr: Double, at: Date, profile: ProfileID) { self.kind = kind; self.hr = hr; self.at = at; self.profile = profile }

    /// Parses the laptop's custom keys from a notification's userInfo.
    public init?(userInfo: [AnyHashable: Any]) {
        guard let k = (userInfo["kind"] as? String).flatMap(Kind.init(rawValue:)) else { return nil }
        kind = k
        hr = (userInfo["hr"] as? Double) ?? (userInfo["hr"] as? Int).map(Double.init) ?? 0
        let f = ISO8601DateFormatter()
        at = (userInfo["at"] as? String).flatMap(f.date(from:)) ?? Date()
        profile = (userInfo["profile"] as? String).flatMap(ProfileID.init(rawValue:)) ?? .walker
    }
}

public enum Category {
    public static let checkIn = "CHECKIN"        // very, abit, notreally
    public static let moveOwn = "MOVE_OWN"       // move, cant, keep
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
    var info = ["kind": p.kind.rawValue, "at": ISO8601DateFormatter().string(from: p.at), "hr": String(Int(p.hr))]
    if let c = current { info["eventID"] = c.id }

    switch p.kind {
    case .spike:
        if let c = current, c.start <= p.at, p.at < c.end {
            return ComposedNotification(title: "Noted", body: "I'll check in after \(c.title).",
                                        category: "", passive: true, userInfo: info)
        }
        return checkIn(current, info)
    case .endEvent:
        return checkIn(current, info)
    case .calm:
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
