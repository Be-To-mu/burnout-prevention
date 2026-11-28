import Foundation

public struct MoveLog: Codable, Sendable {
    private var originalTimes: [String: DateInterval] = [:]
    private var createdEvents: Set<String> = []

    public init() {}

    public mutating func recordMove(eventID: String, originalStart: Date, originalEnd: Date) {
        guard originalStart < originalEnd, originalTimes[eventID] == nil, !createdEvents.contains(eventID) else {
            return
        }
        originalTimes[eventID] = DateInterval(start: originalStart, end: originalEnd)
    }

    public mutating func recordCreated(eventID: String) {
        originalTimes.removeValue(forKey: eventID)
        createdEvents.insert(eventID)
    }

    public mutating func replaceIdentifier(_ original: String, with saved: String) {
        guard original != saved else { return }
        if createdEvents.remove(original) != nil {
            recordCreated(eventID: saved)
        } else if let interval = originalTimes.removeValue(forKey: original) {
            recordMove(eventID: saved, originalStart: interval.start, originalEnd: interval.end)
        }
    }

    public var restorePlan: (moves: [String: DateInterval], deletes: [String]) {
        (originalTimes, createdEvents.sorted())
    }
}
