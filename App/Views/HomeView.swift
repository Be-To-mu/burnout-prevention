import BurnoutCore
import SwiftUI

/// The Doula tab: when the body was stressed or recovered, next to the meetings and activity that explain it.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var showingCalendar = false
    @State private var showingSettings = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        PageTitle(text: "Doula")
                        Spacer()
                        HealthSourceBadge()
                    }
                    .padding(.bottom, 18)
                    if let timeline = model.timeline {
                        HomeTimelineCard(timeline: timeline, earliest: model.timelineStart, now: model.currentTime,
                                         people: { model.peopleNote(at: $0) })
                    } else {
                        setup
                    }
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 20).padding(.top, 11).padding(.bottom, 20)
            }
            .toolbar(.hidden, for: .navigationBar)
            .tabScrollBackground()
            .refreshable { await model.refresh() }
            .sheet(isPresented: $showingCalendar) { CalendarView(store: model.calendar) { Task { await model.refresh() } } }
            .sheet(isPresented: $showingSettings) { SettingsView() }
        }
    }

    /// No heart rate: either nothing is connected yet, or Apple Health has none. Never an empty graph.
    private var setup: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.isWorking || model.snapshot == nil {
                ProgressView().accessibilityLabel("Loading health data")
            } else if model.usesAppleHealth {
                Text("No heart rate readings in 4 weeks").font(.doulaTitle(.title3)).accessibilityAddTraits(.isHeader)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Check which data Doula can read in the Health app.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                DoulaButton(title: "Open the Health app") { openURL(URL(string: "x-apple-health://")!) }
            } else {
                Text("See when you were stressed and when you recovered").font(.doulaTitle(.title3))
                    .accessibilityAddTraits(.isHeader).fixedSize(horizontal: false, vertical: true)
                Text("Doula reads your heart rate, HRV, sleep and steps from Apple Health and shows them next to your meetings.")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                DoulaButton(title: "Connect Apple Health") { Task { await model.useAppleHealth(true) } }
                    .disabled(!model.canSwitchHealthSource)
                if model.calendar.demoCalendarName == nil {
                    Button("Choose demo calendar") { showingCalendar = true }
                        .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                } else {
                    Button("Load sample data") { Task { await model.loadSamples() } }
                        .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                }
            }
            if let issue = model.permissionProblems.first(where: { $0 != CalendarStore.Failure.noDemoCalendar.localizedDescription }) ?? model.lastError {
                VStack(alignment: .leading, spacing: 8) {
                    Text(issue).font(.subheadline).foregroundStyle(Theme.stressText).fixedSize(horizontal: false, vertical: true)
                    if issue.contains("Health") {
                        Button("Open the Health app") { openURL(URL(string: "x-apple-health://")!) }
                            .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    } else {
                        Button("Settings") { showingSettings = true }.font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.pale, in: RoundedRectangle(cornerRadius: 25, style: .continuous))
    }
}
