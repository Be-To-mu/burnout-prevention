import Foundation

public struct MoveLog: Codable, Sendable {
    private var originalTimes: [String: DateInterval] = [:]
    private var createdEvents: Set<String> = []
    private var originalTitles: [String: String]?

    public init() {}

    public mutating func recordMove(eventID: String, originalStart: Date, originalEnd: Date) {
        guard originalStart < originalEnd, originalTimes[eventID] == nil, !createdEvents.contains(eventID) else {
            return
        }
        originalTimes[eventID] = DateInterval(start: originalStart, end: originalEnd)
    }

    public mutating func recordCreated(eventID: String) {
        originalTimes.removeValue(forKey: eventID)
        originalTitles?.removeValue(forKey: eventID)
        createdEvents.insert(eventID)
    }

    public mutating func recordTitleChange(eventID: String, originalTitle: String) {
        guard !createdEvents.contains(eventID), originalTitles?[eventID] == nil else { return }
        if originalTitles == nil { originalTitles = [:] }
        originalTitles?[eventID] = originalTitle
    }

    public mutating func replaceIdentifier(_ original: String, with saved: String) {
        guard original != saved else { return }
        if createdEvents.remove(original) != nil {
            recordCreated(eventID: saved)
        }
        if let interval = originalTimes.removeValue(forKey: original) {
            recordMove(eventID: saved, originalStart: interval.start, originalEnd: interval.end)
        }
        if let title = originalTitles?.removeValue(forKey: original) {
            recordTitleChange(eventID: saved, originalTitle: title)
        }
    }

    public var titlesToRestore: [String: String] { originalTitles ?? [:] }

    public var restorePlan: (moves: [String: DateInterval], deletes: [String]) {
        (originalTimes, createdEvents.sorted())
    }
}
