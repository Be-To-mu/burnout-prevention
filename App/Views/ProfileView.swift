import BurnoutCore
import SwiftUI

/// The Profile tab: the person, their Apple Health connection, what Doula has learned, stressful moments and demo setup.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @Environment(ActivityLibrary.self) private var library
    @State private var showingSettings = false
    @State private var showingCalendar = false
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let calm = library.calmList(recovery: model.snapshot?.recovery ?? [], found: model.calendarCalmers)
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    HStack {
                        PageTitle(text: "Profile")
                        Spacer()
                        RoundIcon(symbol: "gearshape", label: "Settings") { showingSettings = true }
                    }.padding(.bottom, 17)
                    summary(calmCount: calm.count)
                    VStack(alignment: .leading, spacing: 13) {
                        if model.usesAppleHealth {
                            SectionTitle(text: "Apple Health")
                            appleHealth
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 25)
                    ProfileSections().frame(maxWidth: .infinity, alignment: .leading).padding(.top, 24)
                    VStack(alignment: .leading, spacing: 13) {
                        SectionTitle(text: "Stressful moments")
                        Card { stressList }
                        if !model.usesAppleHealth {
                            SectionTitle(text: "Demo setup").padding(.top, 12)
                            demoSetup
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 25)
                }
                .foregroundStyle(Theme.ink).padding(.horizontal, 20).padding(.top, 11).padding(.bottom, 20)
            }
            .toolbar(.hidden, for: .navigationBar)
            .tabScrollBackground()
            .refreshable { await model.refresh() }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .sheet(isPresented: $showingCalendar) { CalendarView(store: model.calendar) { Task { await model.refresh() } } }
        }
    }

    private var initials: String {
        model.personName.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }

    private func summary(calmCount: Int) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 12)) : AnyLayout(HStackLayout(spacing: 0))
        return VStack(spacing: 0) {
            layout {
                stat(calmCount, "Calmers")
                Text(initials).font(.doulaTitle()).minimumScaleFactor(0.5).lineLimit(1)
                    .foregroundStyle(Theme.pitchBlack)
                    .frame(width: 85, height: 85).background(Color(hex: 0xDFE9BD), in: Circle())
                    .overlay(Circle().stroke(Theme.platinum.opacity(0.5), lineWidth: 0.8).padding(-5))
                    .accessibilityHidden(true)
                stat(model.stressMoments.count, "Stress moments")
            }
            Text(model.personName).font(.doulaTitle(.title).weight(.medium)).padding(.top, 14)
            Text(model.sourceLabel).font(.footnote.weight(.medium)).foregroundStyle(Theme.onDarkSecondary).padding(.top, 4)
            if let best = model.snapshot?.recovery.first(where: { $0.drop > 0 }) {
                detail("Top recovery activity", best.activity.label, symbol: CalmingActivity.matching(best.activity)?.symbol ?? "leaf")
            }
            if let factor = model.snapshot?.factorScores.first(where: \.isStressor)?.factor {
                detail("Watch for", model.label(factor), symbol: "waveform.path.ecg")
            }
        }
        .multilineTextAlignment(.center).foregroundStyle(Theme.platinum)
        .frame(maxWidth: .infinity).padding(.top, 24).padding(.bottom, 20)
        .background(LinearGradient(colors: [Color(hex: 0x445134), Color(hex: 0x283822)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text("\(value)").font(.doulaTitle(.title))
            Text(label).font(.footnote.weight(.medium)).foregroundStyle(Theme.onDarkSecondary)
        }
        .frame(maxWidth: .infinity).accessibilityElement(children: .combine)
    }

    private func detail(_ label: String, _ value: String, symbol: String) -> some View {
        VStack {
            Theme.platinum.opacity(0.2).frame(height: 0.7).padding(.top, 15).padding(.bottom, 6)
            LabeledContent {
                Text(value).fontWeight(.semibold).foregroundStyle(Theme.platinum)
            } label: {
                Label(label, systemImage: symbol)
            }
            .font(.subheadline)
        }.padding(.horizontal, 20)
    }

    /// Shown once Apple Health is connected; before that, "Connect Apple Health" is on the home screen.
    private var appleHealth: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label("Connected", systemImage: "heart.fill").font(.headline).foregroundStyle(Theme.calmText)
                if let steps = model.todaySteps {
                    LabeledContent("Steps today", value: steps.formatted()).font(.subheadline.weight(.medium))
                }
                DoulaButton(title: "Switch to sample data", prominent: false) { Task { await model.useAppleHealth(false) } }
                    .disabled(!model.canSwitchHealthSource)
            }
        }
    }

    private var demoSetup: some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Text(model.calendar.demoCalendarName.map { "Calendar: \($0)" } ?? "No demo calendar chosen")
                    .font(.subheadline).foregroundStyle(Theme.muted)
                DoulaButton(title: "Choose demo calendar", prominent: model.calendar.demoCalendarName == nil) { showingCalendar = true }
                if model.calendar.demoCalendarName != nil {
                    DoulaButton(title: model.isWorking ? "Loading…" : "Load sample data") { Task { await model.loadSamples() } }
                        .disabled(model.isWorking)
                }
                if let issue = model.permissionProblems.first(where: { $0.contains("Health") }) {
                    Text(issue).font(.subheadline).foregroundStyle(Theme.stressText).fixedSize(horizontal: false, vertical: true)
                    Button("Open the Health app") { openURL(URL(string: "x-apple-health://")!) }
                        .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
                }
            }
        }
    }

    @ViewBuilder private var stressList: some View {
        if model.stressMoments.isEmpty { Card { Text("No stressful moments recorded.").foregroundStyle(Theme.muted) } }
        ForEach(model.stressMoments) { m in
            if m.id != model.stressMoments.first?.id { Divider() }
            VStack(alignment: .leading, spacing: 5) {
                Text(m.event.start.short).font(.footnote).foregroundStyle(Theme.muted)
                Text(m.event.title).font(.headline)
                let details = [m.lift.map { $0.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always())) + " heart rate" },
                               m.answer.map { $0 == .very ? "Very stressful" : $0 == .aBit ? "A bit stressful" : "Not really" }].compactMap { $0 }
                if !details.isEmpty { Text(details.joined(separator: " · ")).font(.subheadline).foregroundStyle(Theme.stressText) }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 14)
            .accessibilityElement(children: .combine)
        }
    }
}

extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}
