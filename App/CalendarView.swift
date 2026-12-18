import BurnoutCore
import EventKit
import SwiftUI
import UIKit

struct CalendarView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    let store: CalendarStore
    let calendarDidChange: () -> Void
    @State private var access: EKAuthorizationStatus = .notDetermined
    @State private var requestingAccess = false
    @State private var calendars: [EKCalendar] = []
    @State private var calendarID: String?
    @State private var day = Date.now
    @State private var events: [CalEvent] = []
    @State private var draft: CalendarStore.Draft?
    @State private var errorMessage = ""
    @State private var showingError = false

    var body: some View {
        NavigationStack {
            Group {
                if access != .fullAccess {
                    accessView
                } else if calendars.isEmpty {
                    ContentUnavailableView(
                        "No Writable Calendars", systemImage: "calendar",
                        description: Text("Add your Google account in iOS Calendar settings.")
                    )
                } else {
                    agenda
                }
            }
            .navigationTitle("Calendar")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                if calendarID != nil {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Add Event", systemImage: "plus") { openDraft() }
                    }
                }
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { reload() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in reload() }
        .onChange(of: day) { reloadEvents() }
        .sheet(item: $draft, onDismiss: reload) { draft in
            CalendarEventEditor(draft: draft) { confirmed in
                try store.saveConfirmedDraft(confirmed)
                day = confirmed.details.start
            }
        }
        .alert("Calendar", isPresented: $showingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private var accessView: some View {
        ContentUnavailableView {
            Label(access == .restricted ? "Calendar Access Restricted" : "Calendar Access Required",
                  systemImage: "calendar.badge.exclamationmark")
        } actions: {
            if access == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(.borderedProminent)
            } else if access != .restricted {
                Button("Allow Calendar Access") { Task { await requestAccess() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(requestingAccess)
            }
        }
    }

    private var agenda: some View {
        Form {
            Picker("Calendar", selection: Binding(get: { calendarID }, set: {
                store.demoCalendarID = $0
                reload()
                calendarDidChange()
            })) {
                if calendarID == nil { Text("Choose Calendar").tag(nil as String?) }
                ForEach(calendars, id: \.calendarIdentifier) { calendar in
                    Text("\(calendar.title) (\(calendar.source.title))").tag(Optional(calendar.calendarIdentifier))
                }
            }
            .pickerStyle(.navigationLink)

            if calendarID != nil {
                DatePicker("Date", selection: $day, displayedComponents: .date)
                Section {
                    if events.isEmpty {
                        Text("No Events").foregroundStyle(.secondary)
                    }
                    ForEach(events) { event in
                        Button {
                            openDraft(eventID: event.id)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(event.title.isEmpty ? "Untitled Event" : event.title)
                                Text(event.start..<max(event.start, event.end), format: .interval.hour().minute())
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func requestAccess() async {
        requestingAccess = true
        defer { requestingAccess = false }
        do {
            _ = try await store.requestAccess()
        } catch {
            showError(error)
        }
        reload()
        calendarDidChange()
    }

    private func reload() {
        access = store.authorizationStatus
        calendars = store.calendars().filter(\.allowsContentModifications)
        let selection = store.demoCalendarID
        calendarID = calendars.first { $0.calendarIdentifier == selection }?.calendarIdentifier
        reloadEvents()
    }

    private func reloadEvents() {
        guard calendarID != nil, let range = Calendar.current.dateInterval(of: .day, for: day) else {
            events = []
            return
        }
        events = store.events(from: range.start, to: range.end)
    }

    private func openDraft(eventID: String? = nil) {
        let start = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: day) ?? day
        do {
            draft = try store.draft(eventID: eventID, startingAt: start)
        } catch {
            showError(error)
        }
    }

    private func showError(_ error: any Error) {
        errorMessage = error.localizedDescription
        showingError = true
    }
}

private struct CalendarEventEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: CalendarStore.Draft
    let save: (CalendarStore.Draft) throws -> Void
    @State private var saving = false
    @State private var errorMessage = ""
    @State private var showingError = false

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title", text: $draft.details.title)
                Section {
                    DatePicker("Starts", selection: startDate, displayedComponents: components)
                    DatePicker("Ends", selection: endDate, in: draft.details.start..., displayedComponents: components)
                }
                LabeledContent("Calendar", value: draft.calendarName)
            }
            .navigationTitle(draft.eventID == nil ? "New Event" : "Edit Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", role: .cancel) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(draft.eventID == nil ? "Add" : "Save") { saveEvent() }
                        .disabled(!draft.canSave || saving)
                }
            }
        }
        .alert("Couldn’t Save Event", isPresented: $showingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    private var components: DatePickerComponents { draft.isAllDay ? .date : [.date, .hourAndMinute] }

    private var startDate: Binding<Date> {
        Binding { draft.details.start } set: { start in
            let previousStart = draft.details.start
            if draft.isAllDay {
                let days = Calendar.current.dateComponents([.day], from: previousStart, to: draft.details.end).day
                if let end = Calendar.current.date(byAdding: .day, value: max(days ?? 1, 1), to: start) {
                    draft.details.end = end
                }
            } else {
                draft.details.end += start.timeIntervalSince(previousStart)
            }
            draft.details.start = start
        }
    }

    private var endDate: Binding<Date> {
        guard draft.isAllDay else { return $draft.details.end }
        // An all-day event ends at midnight after the last day it occupies.
        return Binding {
            Calendar.current.date(byAdding: .day, value: -1, to: draft.details.end) ?? draft.details.end
        } set: { lastDay in
            if let end = Calendar.current.date(byAdding: .day, value: 1, to: lastDay) {
                draft.details.end = end
            }
        }
    }

    private func saveEvent() {
        guard !saving else { return }
        saving = true
        do {
            try save(draft)
            dismiss()
        } catch {
            saving = false
            errorMessage = error.localizedDescription
            showingError = true
        }
    }
}
