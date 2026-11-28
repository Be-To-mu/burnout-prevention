import BurnoutCore
import EventKit
import Foundation

@MainActor
final class CalendarStore {
    enum Failure: LocalizedError {
        case accessDenied, noDemoCalendar, eventUnavailable, outsideDemoCalendar, notOrganizer
        case readOnlyCalendar, invalidSlot, missingIdentifier, unreadableMoveLog

        var errorDescription: String? {
            switch self {
            case .accessDenied: "Calendar access is off. Open Settings to allow full access."
            case .noDemoCalendar: "Choose a demo calendar in Settings."
            case .eventUnavailable: "This event is no longer available."
            case .outsideDemoCalendar: "This event is outside the demo calendar."
            case .notOrganizer: "Ask the organiser to move this event."
            case .readOnlyCalendar: "This calendar is read-only."
            case .invalidSlot: "Choose a slot with a start and end time."
            case .missingIdentifier: "Calendar couldn’t identify the saved event."
            case .unreadableMoveLog: "The demo calendar’s move history couldn’t be read."
            }
        }
    }

    private let store: EKEventStore
    private let defaults: UserDefaults
    private let moveLogURL: URL
    private let selectionKey = "demoCalendarID"

    init(store: EKEventStore = EKEventStore(), defaults: UserDefaults = .standard,
         moveLogURL: URL = GroupFile.url("movelog.json")) {
        self.store = store
        self.defaults = defaults
        self.moveLogURL = moveLogURL
    }

    var demoCalendarID: String? {
        get {
            if let selection = defaults.string(forKey: selectionKey) { return selection }
            let account = selfEmail.split(separator: "@")[0]
            return calendars().first {
                $0.source.title.localizedCaseInsensitiveContains(account)
            }?.calendarIdentifier
        }
        set { defaults.set(newValue, forKey: selectionKey) }
    }

    func requestAccess() async throws -> Bool {
        if hasAccess { return true }
        let granted = try await store.requestFullAccessToEvents()
        if granted { store.reset() }
        return granted
    }

    func calendars() -> [EKCalendar] {
        guard hasAccess else { return [] }
        return store.calendars(for: .event)
    }

    func events(from: Date, to: Date) -> [CalEvent] {
        guard from < to, hasAccess, let calendar = demoCalendar else { return [] }
        let query = store.predicateForEvents(withStart: from, end: to, calendars: [calendar])
        return store.events(matching: query).compactMap { event in
            guard let id = identifier(for: event), let start = event.startDate, let end = event.endDate else { return nil }
            let location = (event.url?.absoluteString ?? "") + " " + (event.location ?? "")
            return CalEvent(
                id: id, title: event.title ?? "", notes: event.notes ?? "", start: start, end: end,
                organizerEmail: event.organizer.flatMap(email), organizerIsSelf: event.organizer?.isCurrentUser ?? true,
                attendeeEmails: (event.attendees ?? []).filter { !$0.isCurrentUser }.compactMap(email),
                isOnline: ["meet.google", "zoom", "teams"].contains { location.localizedCaseInsensitiveContains($0) },
                calendarID: calendar.calendarIdentifier
            )
        }.sorted { $0.start == $1.start ? $0.id < $1.id : $0.start < $1.start }
    }

    func move(eventID: String, to slot: DateInterval) throws {
        guard slot.duration > 0 else { throw Failure.invalidSlot }
        guard hasAccess else { throw Failure.accessDenied }
        guard let calendar = demoCalendar else { throw Failure.noDemoCalendar }
        guard let event = event(withID: eventID, in: calendar) else { throw Failure.eventUnavailable }
        try verifyWritable(event, in: calendar)
        try saveChanges(in: calendar) { log in
            log.recordMove(eventID: eventID, originalStart: event.startDate, originalEnd: event.endDate)
            event.startDate = slot.start
            event.endDate = slot.end
            try store.save(event, span: .thisEvent, commit: false)
            if let savedID = identifier(for: event, exactOccurrence: occurrenceStart(in: eventID) != nil) {
                log.replaceIdentifier(eventID, with: savedID)
            }
        }
    }

    func create(title: String, slot: DateInterval) throws -> String {
        guard slot.duration > 0 else { throw Failure.invalidSlot }
        guard hasAccess else { throw Failure.accessDenied }
        guard let calendar = demoCalendar else { throw Failure.noDemoCalendar }
        guard calendar.allowsContentModifications else { throw Failure.readOnlyCalendar }

        let event = EKEvent(eventStore: store)
        event.calendar = calendar
        event.title = title
        event.startDate = slot.start
        event.endDate = slot.end
        return try saveChanges(in: calendar) { log in
            try store.save(event, span: .thisEvent, commit: false)
            guard let id = event.eventIdentifier else { throw Failure.missingIdentifier }
            log.recordCreated(eventID: id)
            return id
        }
    }

    func resetDemo() throws {
        guard hasAccess else { throw Failure.accessDenied }
        guard let calendar = demoCalendar else { throw Failure.noDemoCalendar }
        var logs = try readMoveLogs()
        guard let log = logs.removeValue(forKey: calendar.calendarIdentifier) else { return }
        let plan = log.restorePlan
        do {
            for (id, slot) in plan.moves {
                guard let event = event(withID: id, in: calendar) else { continue }
                try verifyWritable(event, in: calendar)
                event.startDate = slot.start
                event.endDate = slot.end
                try store.save(event, span: .thisEvent, commit: false)
            }
            for id in plan.deletes {
                guard let event = event(withID: id, in: calendar) else { continue }
                try verifyWritable(event, in: calendar)
                try store.remove(event, span: .thisEvent, commit: false)
            }
            try store.commit()
        } catch {
            store.reset()
            throw error
        }
        try GroupFile.write(logs, to: moveLogURL)
    }

    private var hasAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    private var demoCalendar: EKCalendar? {
        guard let id = demoCalendarID else { return nil }
        return store.calendar(withIdentifier: id)
    }

    private func verifyWritable(_ event: EKEvent, in calendar: EKCalendar) throws {
        guard event.calendar.calendarIdentifier == calendar.calendarIdentifier else { throw Failure.outsideDemoCalendar }
        guard event.organizer?.isCurrentUser ?? true else { throw Failure.notOrganizer }
        guard event.calendar.allowsContentModifications else { throw Failure.readOnlyCalendar }
    }

    private func identifier(for event: EKEvent, exactOccurrence: Bool = false) -> String? {
        guard let id = event.eventIdentifier else { return nil }
        if exactOccurrence || event.hasRecurrenceRules || event.isDetached {
            return "\(id)|\(event.startDate.timeIntervalSinceReferenceDate)"
        }
        return id
    }

    private func occurrenceStart(in id: String) -> (rawID: String, start: Date)? {
        guard let separator = id.lastIndex(of: "|"),
              let seconds = TimeInterval(id[id.index(after: separator)...]), seconds.isFinite else { return nil }
        return (String(id[..<separator]), Date(timeIntervalSinceReferenceDate: seconds))
    }

    private func event(withID id: String, in calendar: EKCalendar) -> EKEvent? {
        guard let occurrence = occurrenceStart(in: id) else { return store.event(withIdentifier: id) }
        // EventKit's identifier lookup returns the first instance of a series.
        let query = store.predicateForEvents(
            withStart: occurrence.start - 1, end: occurrence.start + 1, calendars: [calendar]
        )
        return store.events(matching: query).first {
            $0.eventIdentifier == occurrence.rawID && $0.startDate == occurrence.start
        }
    }

    private func email(_ participant: EKParticipant) -> String? {
        guard let address = URLComponents(url: participant.url, resolvingAgainstBaseURL: false),
              address.scheme?.lowercased() == "mailto", address.path.contains("@") else { return nil }
        return address.path.lowercased()
    }

    private func readMoveLogs() throws -> [String: MoveLog] {
        if let logs = GroupFile.read([String: MoveLog].self, from: moveLogURL) { return logs }
        if FileManager.default.fileExists(atPath: moveLogURL.path) { throw Failure.unreadableMoveLog }
        return [:]
    }

    private func saveChanges<Result>(in calendar: EKCalendar, _ prepare: (inout MoveLog) throws -> Result) throws -> Result {
        let previous = try readMoveLogs()
        var updated = previous
        do {
            let result = try prepare(&updated[calendar.calendarIdentifier, default: MoveLog()])
            try GroupFile.write(updated, to: moveLogURL)
            do {
                try store.commit()
            } catch {
                try? GroupFile.write(previous, to: moveLogURL)
                throw error
            }
            return result
        } catch {
            store.reset()
            throw error
        }
    }
}
