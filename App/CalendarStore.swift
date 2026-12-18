import BurnoutCore
import EventKit
import Foundation

@MainActor
final class CalendarStore {
    enum Failure: LocalizedError {
        case accessDenied, noDemoCalendar, eventUnavailable, outsideDemoCalendar, notOrganizer
        case readOnlyCalendar, invalidSlot, missingIdentifier, unreadableMoveLog
        case missingTitle, calendarChanged, eventChanged, slotTaken

        var errorDescription: String? {
            switch self {
            case .accessDenied: "Calendar access is off. Open Settings to allow full access."
            case .noDemoCalendar: "Choose a demo calendar."
            case .eventUnavailable: "This event is no longer available."
            case .outsideDemoCalendar: "This event is outside the demo calendar."
            case .notOrganizer: "Ask the organiser to change this event."
            case .readOnlyCalendar: "This calendar is read-only."
            case .invalidSlot: "The end must be after the start."
            case .missingIdentifier: "Calendar couldn’t identify the saved event."
            case .unreadableMoveLog: "The demo calendar’s move history couldn’t be read."
            case .missingTitle: "Enter an event title."
            case .calendarChanged: "Open the editor again to use the selected calendar."
            case .eventChanged: "Open this event again to see the latest details."
            case .slotTaken: "That time is no longer available. Review a new time in Today."
            }
        }
    }

    struct Draft: Identifiable {
        struct Details: Equatable {
            var title: String
            var start: Date
            var end: Date

            var hasTitle: Bool { !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        }

        let id = UUID()
        let calendarID: String
        let calendarName: String
        let eventID: String?
        let isAllDay: Bool
        let original: Details?
        var details: Details

        var canSave: Bool { details.hasTitle && details.start < details.end && details != original }
    }

    private let store: EKEventStore
    #if DEBUG && targetEnvironment(simulator)
    // Seed and query the same store. A second EKEventStore may not see the new calendar until its change notification.
    var simulatorStore: EKEventStore { store }
    #endif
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
                $0.allowsContentModifications && ($0.source.title.localizedCaseInsensitiveContains(account) ||
                    $0.title.localizedCaseInsensitiveCompare(selfEmail) == .orderedSame)
            }?.calendarIdentifier
        }
        set { defaults.set(newValue, forKey: selectionKey) }
    }

    var demoCalendarName: String? {
        guard hasAccess, let calendar = demoCalendar else { return nil }
        return "\(calendar.title) (\(calendar.source.title))"
    }

    func requestAccess() async throws -> Bool {
        if hasAccess { return true }
        let granted = try await store.requestFullAccessToEvents()
        if granted { store.reset() }
        return granted
    }

    var authorizationStatus: EKAuthorizationStatus { EKEventStore.authorizationStatus(for: .event) }

    var permissionProblem: Failure? {
        switch authorizationStatus {
        case .notDetermined: nil
        case .fullAccess: demoCalendar == nil ? .noDemoCalendar : nil
        default: .accessDenied
        }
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
                calendarID: calendar.calendarIdentifier, isAllDay: event.isAllDay
            )
        }.sorted { $0.start == $1.start ? $0.id < $1.id : $0.start < $1.start }
    }

    func draft(eventID: String? = nil, startingAt start: Date = .now) throws -> Draft {
        let calendar = try writableDemoCalendar()
        let event = try eventID.map { try writableEvent($0, in: calendar) }
        let original = try event.map(details(for:))
        return Draft(
            calendarID: calendar.calendarIdentifier,
            calendarName: "\(calendar.title) (\(calendar.source.title))",
            eventID: eventID,
            isAllDay: event?.isAllDay ?? false,
            original: original,
            details: original ?? .init(title: "", start: start, end: start + 3600)
        )
    }

    func saveConfirmedDraft(_ draft: Draft) throws {
        let calendar = try writableDemoCalendar()
        guard calendar.calendarIdentifier == draft.calendarID else { throw Failure.calendarChanged }
        guard draft.details.hasTitle else { throw Failure.missingTitle }
        guard draft.details.start < draft.details.end else { throw Failure.invalidSlot }
        let slot = DateInterval(start: draft.details.start, end: draft.details.end)

        if let eventID = draft.eventID {
            let event = try writableEvent(eventID, in: calendar)
            guard try details(for: event) == draft.original, event.isAllDay == draft.isAllDay else {
                throw Failure.eventChanged
            }
            try update(event, eventID: eventID, title: draft.details.title, slot: slot, in: calendar)
        } else {
            _ = try create(title: draft.details.title, slot: slot, in: calendar)
        }
    }

    func move(eventID: String, to slot: DateInterval) throws {
        guard slot.duration > 0 else { throw Failure.invalidSlot }
        let calendar = try writableDemoCalendar()
        let event = try writableEvent(eventID, in: calendar)
        try update(event, eventID: eventID, title: nil, slot: slot, in: calendar)
    }

    /// A quick action must still refer to the exact event and free slot the person reviewed.
    func moveConfirmed(eventID: String, original: Draft.Details, to slot: DateInterval,
                       calendarID: String, at now: Date) throws {
        let calendar = try writableDemoCalendar()
        guard calendar.calendarIdentifier == calendarID else { throw Failure.calendarChanged }
        let event = try writableEvent(eventID, in: calendar)
        guard try details(for: event) == original, !event.isAllDay, original.start > now,
              slot.duration == original.end.timeIntervalSince(original.start) else { throw Failure.eventChanged }
        try checkAvailability(slot, at: now, excluding: eventID)
        try update(event, eventID: eventID, title: nil, slot: slot, in: calendar)
    }

    private func checkAvailability(_ slot: DateInterval, at now: Date, excluding id: String? = nil) throws {
        guard slot.start > now, slot.duration > 0 else { throw Failure.slotTaken }
        guard !events(from: slot.start, to: slot.end).contains(where: {
            $0.id != id && $0.start < slot.end && $0.end > slot.start
        }) else { throw Failure.slotTaken }
    }

    /// Validate every block before staging a single EventKit transaction and reset log.
    func bookConfirmed(_ blocks: [(title: String, slot: DateInterval)], calendarID: String, at now: Date,
                       around event: CalEvent? = nil) throws {
        let calendar = try writableDemoCalendar()
        guard calendar.calendarIdentifier == calendarID else { throw Failure.calendarChanged }
        if let event {
            guard events(from: event.start, to: event.end).contains(event) else { throw Failure.eventChanged }
        }
        guard !blocks.isEmpty else { throw Failure.invalidSlot }
        for (index, block) in blocks.enumerated() {
            guard !block.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw Failure.missingTitle }
            try checkAvailability(block.slot, at: now)
            guard !blocks.prefix(index).contains(where: {
                $0.slot.start < block.slot.end && block.slot.start < $0.slot.end
            }) else { throw Failure.slotTaken }
        }
        try saveChanges(in: calendar) { log in
            for block in blocks {
                _ = try stage(title: block.title, slot: block.slot, in: calendar, log: &log)
            }
        }
    }

    func validate(_ suggestion: BackToBackMove, at now: Date = .now) throws {
        let calendar = try writableDemoCalendar()
        guard calendar.calendarIdentifier == suggestion.event.calendarID else { throw Failure.calendarChanged }

        let event = suggestion.event
        let neighbour = suggestion.neighbour
        let buffer = BackToBackMove.minimumBreak
        let scheduled = events(from: min(event.start, neighbour.start, suggestion.slot.start - buffer),
                               to: max(event.end, neighbour.end, suggestion.slot.end + buffer))
        guard min(event.start, neighbour.start) > now, scheduled.contains(event), scheduled.contains(neighbour) else {
            throw Failure.eventChanged
        }
        guard suggestion.slotIsFree(in: scheduled) else { throw Failure.slotTaken }
    }

    func move(_ suggestion: BackToBackMove, at now: Date = .now) throws {
        try validate(suggestion, at: now)
        try move(eventID: suggestion.event.id, to: suggestion.slot)
    }

    private func update(_ event: EKEvent, eventID: String, title: String?, slot: DateInterval, in calendar: EKCalendar) throws {
        let moves = event.startDate != slot.start || event.endDate != slot.end
        let renames = title != nil && title != event.title
        guard moves || renames else { return }
        try saveChanges(in: calendar) { log in
            if moves {
                log.recordMove(eventID: eventID, originalStart: event.startDate, originalEnd: event.endDate)
                event.startDate = slot.start
                event.endDate = slot.end
            }
            if renames {
                log.recordTitleChange(eventID: eventID, originalTitle: event.title ?? "")
                event.title = title
            }
            try store.save(event, span: .thisEvent, commit: false)
            if let savedID = identifier(for: event, exactOccurrence: occurrenceStart(in: eventID) != nil) {
                log.replaceIdentifier(eventID, with: savedID)
            }
        }
    }

    func create(title: String, slot: DateInterval) throws -> String {
        guard slot.duration > 0 else { throw Failure.invalidSlot }
        let calendar = try writableDemoCalendar()
        return try create(title: title, slot: slot, in: calendar)
    }

    private func create(title: String, slot: DateInterval, in calendar: EKCalendar) throws -> String {
        try saveChanges(in: calendar) { log in
            try stage(title: title, slot: slot, in: calendar, log: &log)
        }
    }

    private func stage(title: String, slot: DateInterval, in calendar: EKCalendar, log: inout MoveLog) throws -> String {
        let event = EKEvent(eventStore: store)
        event.calendar = calendar
        event.title = title
        event.startDate = slot.start
        event.endDate = slot.end
        try store.save(event, span: .thisEvent, commit: false)
        guard let id = event.eventIdentifier else { throw Failure.missingIdentifier }
        log.recordCreated(eventID: id)
        return id
    }

    func resetDemo() throws {
        guard hasAccess else { throw Failure.accessDenied }
        guard let calendar = demoCalendar else { throw Failure.noDemoCalendar }
        var logs = try readMoveLogs()
        guard let log = logs.removeValue(forKey: calendar.calendarIdentifier) else { return }
        let plan = log.restorePlan
        let titles = log.titlesToRestore
        do {
            for id in Set(plan.moves.keys).union(titles.keys) {
                guard let event = event(withID: id, in: calendar) else { continue }
                try verifyWritable(event, in: calendar)
                if let slot = plan.moves[id] {
                    event.startDate = slot.start
                    event.endDate = slot.end
                }
                if let title = titles[id] { event.title = title }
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

    private var hasAccess: Bool { authorizationStatus == .fullAccess }

    private var demoCalendar: EKCalendar? {
        guard let id = demoCalendarID else { return nil }
        return store.calendar(withIdentifier: id)
    }

    private func writableDemoCalendar() throws -> EKCalendar {
        guard hasAccess else { throw Failure.accessDenied }
        guard let calendar = demoCalendar else { throw Failure.noDemoCalendar }
        guard calendar.allowsContentModifications else { throw Failure.readOnlyCalendar }
        return calendar
    }

    private func writableEvent(_ id: String, in calendar: EKCalendar) throws -> EKEvent {
        guard let event = event(withID: id, in: calendar) else { throw Failure.eventUnavailable }
        try verifyWritable(event, in: calendar)
        return event
    }

    private func details(for event: EKEvent) throws -> Draft.Details {
        guard let start = event.startDate, let end = event.endDate else { throw Failure.eventUnavailable }
        return .init(title: event.title ?? "", start: start, end: end)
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
