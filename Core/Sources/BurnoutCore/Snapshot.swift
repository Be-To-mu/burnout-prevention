import Foundation
import Darwin

public let appGroupID = "group.com.betomu.burnout"

/// Everything the notification extension needs, written by the app to the App Group.
public struct Snapshot: Codable, Sendable {
    public var written: Date
    public var events: [CalEvent]           // Yesterday through the end of the last possible move week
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
    public var profile: ProfileID?
    public var kind: PushPayload.Kind?

    public init(eventID: String?, at: Date, hr: Double, profile: ProfileID? = nil, kind: PushPayload.Kind? = nil) {
        self.eventID = eventID
        self.at = at
        self.hr = hr
        self.profile = profile
        self.kind = kind
    }
}

/// App and extension share a queue. Lock the separate lock file because JSON writes replace the inode.
public enum PendingStore {
    private static func update(_ url: URL, _ change: (inout [PendingSpike]) -> Void) {
        let fd = open(url.path + ".lock", O_CREAT | O_RDWR, 0o600)
        guard fd >= 0 else { return }
        defer { close(fd) }
        guard flock(fd, LOCK_EX) == 0 else { return }
        var items = read(url: url)
        change(&items)
        try? GroupFile.write(items, to: url)
    }

    public static func read(url: URL) -> [PendingSpike] {
        GroupFile.read([PendingSpike].self, from: url) ?? []
    }

    public static func appendSpike(eventID: String?, at: Date, hr: Double, profile: ProfileID? = nil,
                                   kind: PushPayload.Kind = .spike, url: URL = GroupFile.url("pending.json")) {
        let reading = PendingSpike(eventID: eventID, at: at, hr: hr, profile: profile, kind: kind)
        update(url) { items in
            if !items.contains(reading) { items.append(reading) }
        }
    }

    public static func remove(_ reading: PendingSpike, url: URL) {
        update(url) { $0.removeAll { $0 == reading } }
    }

    public static func takeAll(url: URL = GroupFile.url("pending.json")) -> [PendingSpike] {
        var result: [PendingSpike] = []
        update(url) { result = $0; $0.removeAll() }
        return result
    }
}
