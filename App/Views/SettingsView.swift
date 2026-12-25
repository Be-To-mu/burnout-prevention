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
                Section("Health data") {
                    LabeledContent("Source", value: model.sourceLabel)
                    Button(model.usesAppleHealth ? "Switch to sample data" : "Connect Apple Health") {
                        Task { await model.useAppleHealth(!model.usesAppleHealth) }
                    }
                    .disabled(!model.canSwitchHealthSource)
                    if model.usesAppleHealth {
                        Text("Read-only. Manage access in Health → Profile → Apps and Services → Doula.")
                            .font(.footnote).foregroundStyle(Theme.muted)
                    }
                }
                Section("You") {
                    TextField("Name", text: $model.personName)
                    Button("Choose what calms you again") { UserDefaults.standard.set(false, forKey: "onboarded"); dismiss() }
                }
                if !model.usesAppleHealth {
                    Section("Demo controller") {
                        TextField("Laptop address", text: $model.laptopURLString)
                            .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        Label(model.laptopConnected ? "Connected" : "Not connected",
                              systemImage: model.laptopConnected ? "checkmark.circle.fill" : "circle.dashed")
                            .foregroundStyle(model.laptopConnected ? Theme.calmText : Theme.muted)
                        Toggle("Demo mode (fallback after 1 min)", isOn: $model.demoMode).tint(Theme.plum)
                            .onChange(of: model.demoMode) { Task { await model.refresh() } }
                    }
                    Section("Sample person") {
                        Picker("Profile", selection: Binding(get: { model.profile }, set: { profile in
                            guard profile != model.profile else { return }
                            Task { await model.loadSamples(for: profile) }
                        })) {
                            Text("Walker").tag(ProfileID.walker)
                            Text("Movie lover").tag(ProfileID.moviePerson)
                        }
                        .pickerStyle(.segmented).disabled(model.isWorking)
                        Button("Load sample data") { Task { await model.loadSamples() } }.disabled(model.isWorking)
                        Button("Reset demo", role: .destructive) { Task { await model.reset() } }.disabled(model.isWorking)
                        if model.isWorking { ProgressView() }
                    }
                }
                Section("Calendar") {
                    Button("Open calendar") { showingCalendar = true }
                    Picker(model.usesAppleHealth ? "Calendar" : "Demo calendar", selection: Binding(
                        get: { model.calendar.demoCalendarID ?? "" },
                        set: { model.calendar.demoCalendarID = $0.isEmpty ? nil : $0; Task { await model.refresh() } })) {
                        Text("Choose calendar").tag("")
                        ForEach(model.calendar.calendars().filter(\.allowsContentModifications), id: \.calendarIdentifier) { c in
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
