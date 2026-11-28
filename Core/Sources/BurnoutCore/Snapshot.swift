import Foundation

public let appGroupID = "group.com.betomu.burnout"

/// Everything the notification extension needs, written by the app to the App Group.
public struct Snapshot: Codable, Sendable {
    public var written: Date
    public var events: [CalEvent]           // −1 d … +14 d
    public var groups: [String: Int]
    public var factorScores: [FactorScore]
    public var recovery: [RecoveryScore]
    public var baseline: Baseline
    public var threshold: StressThreshold
    public var profile: ProfileID
    public var demoMode: Bool

    public init(written: Date, events: [CalEvent], groups: [String: Int], factorScores: [FactorScore],
                recovery: [RecoveryScore], baseline: Baseline, threshold: StressThreshold, profile: ProfileID, demoMode: Bool) {
        self.written = written; self.events = events; self.groups = groups; self.factorScores = factorScores
        self.recovery = recovery; self.baseline = baseline; self.threshold = threshold; self.profile = profile; self.demoMode = demoMode
    }

    public func factorsOf(_ e: CalEvent, calendar: Calendar = .current) -> Set<Factor> {
        factors(for: e, in: events, groupOf: { groups[$0] }, calendar: calendar)
    }
}

private func coder() -> (JSONEncoder, JSONDecoder) {
    let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601
    let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601
    return (e, d)
}

/// Small JSON files in the App Group container.
public enum GroupFile {
    public static func url(_ name: String) -> URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent(name)
    }
    public static func write<T: Encodable>(_ v: T, to url: URL) throws {
        try coder().0.encode(v).write(to: url, options: .atomic)
    }
    public static func read<T: Decodable>(_ t: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? coder().1.decode(t, from: data)
    }
}

public enum SnapshotStore {
    public static func containerURL() -> URL { GroupFile.url("snapshot.json") }
    public static func write(_ s: Snapshot, to url: URL = containerURL()) throws { try GroupFile.write(s, to: url) }
    /// Nil when missing, unreadable, or older than 24 h.
    public static func read(from url: URL = containerURL(), now: Date = Date()) -> Snapshot? {
        guard let s = GroupFile.read(Snapshot.self, from: url), now.timeIntervalSince(s.written) <= 24 * 3600 else { return nil }
        return s
    }
}

public struct PendingSpike: Codable, Sendable, Hashable {
    public var eventID: String?
    public var at: Date
    public var hr: Double
}

/// Extension → app handoff of spikes seen while the app was suspended.
public enum PendingStore {
    public static func appendSpike(eventID: String?, at: Date, hr: Double, url: URL = GroupFile.url("pending.json")) {
        var all = GroupFile.read([PendingSpike].self, from: url) ?? []
        all.append(PendingSpike(eventID: eventID, at: at, hr: hr))
        try? GroupFile.write(all, to: url)
    }
    public static func takeAll(url: URL = GroupFile.url("pending.json")) -> [PendingSpike] {
        let all = GroupFile.read([PendingSpike].self, from: url) ?? []
        try? FileManager.default.removeItem(at: url)
        return all
    }
}
