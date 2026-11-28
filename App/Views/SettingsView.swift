import BurnoutCore
import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var showingCalendar = false

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            Form {
                Section {
                    Text("Doula uses sample health data so the demo works without a watch. Everything stays on this iPhone.")
                        .font(.footnote).foregroundStyle(Theme.muted)
                }
                Section("You") {
                    TextField("Name", text: $model.personName)
                    Button("Choose what calms you again") { UserDefaults.standard.set(false, forKey: "onboarded"); dismiss() }
                }
                Section("Demo controller") {
                    TextField("Laptop address", text: $model.laptopURLString)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Label(model.laptopConnected ? "Connected" : "Not connected",
                          systemImage: model.laptopConnected ? "checkmark.circle.fill" : "circle.dashed")
                        .foregroundStyle(model.laptopConnected ? Theme.calmText : Theme.muted)
                    Toggle("Demo mode (fallback after 1 min)", isOn: $model.demoMode).tint(Theme.plum)
                }
                Section("Sample person") {
                    Picker("Profile", selection: $model.profile) {
                        Text("Walker").tag(ProfileID.walker)
                        Text("Movie lover").tag(ProfileID.moviePerson)
                    }
                    .pickerStyle(.segmented)
                    Button("Load sample data") { Task { await model.loadSamples() } }.disabled(model.isWorking)
                    Button("Reset demo", role: .destructive) { Task { await model.reset() } }.disabled(model.isWorking)
                    if model.isWorking { ProgressView() }
                }
                Section("Calendar") {
                    Button("Open calendar") { showingCalendar = true }
                    Picker("Demo calendar", selection: Binding(
                        get: { model.calendar.demoCalendarID ?? "" },
                        set: { model.calendar.demoCalendarID = $0; Task { await model.refresh() } })) {
                        ForEach(model.calendar.calendars(), id: \.calendarIdentifier) { c in
                            Text("\(c.title) · \(c.source.title)").tag(c.calendarIdentifier)
                        }
                    }
                }
                if !model.permissionProblems.isEmpty || model.lastError != nil {
                    Section("Needs attention") {
                        ForEach(model.permissionProblems, id: \.self) { Text($0) }
                        if let e = model.lastError { Text(e) }
                        Button("Open Settings") { if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) } }
                    }
                    .foregroundStyle(Theme.stressText)
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showingCalendar) { CalendarView(store: model.calendar) { Task { await model.refresh() } } }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .doulaBackground()
        }
    }
}
