import BurnoutCore
import SwiftUI

/// Person summary in a dark card, then two tabs: what calms them, and the stressful moments Doula recorded.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @Environment(ActivityLibrary.self) private var library
    @State private var tab = Tab.calming
    @State private var showingCatalog = false
    @State private var showingSettings = false

    enum Tab: String, CaseIterable { case calming = "Calming", stressful = "Stressful" }

    var body: some View {
        let calm = library.calmList(recovery: model.snapshot?.recovery ?? [], found: model.calendarCalmers)
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    summary(calmCount: calm.count)
                    GardenTabs(selection: $tab, titles: Tab.allCases.map { ($0, $0.rawValue) })
                    switch tab {
                    case .calming: calmingList(calm)
                    case .stressful: stressList
                    }
                }
                .padding(16)
            }
            .doulaBackground()
            .sheet(isPresented: $showingCatalog) { ActivitiesView(isSheet: true) }
            .sheet(isPresented: $showingSettings) { SettingsView() }

        }
    }

    private var initials: String {
        model.personName.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined()
    }

    private func summary(calmCount: Int) -> some View {
        VStack(spacing: 14) {
            HStack(alignment: .center) {
                Stat(value: "\(calmCount)", label: "Calmers")
                Spacer()
                ZStack {
                    Circle().fill(LinearGradient(colors: [Theme.olive, Theme.oliveLeaf], startPoint: .top, endPoint: .bottom))
                    Text(initials).font(.system(size: 40, weight: .light, design: .serif)).foregroundStyle(Theme.pitchBlack)
                }
                .frame(width: 118, height: 118)
                .overlay(Circle().strokeBorder(Theme.platinum.opacity(0.9), lineWidth: 3).padding(-6))
                .accessibilityHidden(true)
                Spacer()
                Stat(value: "\(model.stressMoments.count)", label: "Stress moments")
            }
            .padding(.top, 10)
            VStack(spacing: 4) {
                Text(model.personName).font(.title2.weight(.semibold)).foregroundStyle(Theme.card)
                SampleDataBadge().background(Theme.card, in: Capsule())
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.onDarkSecondary).multilineTextAlignment(.center)
            }
            OutlinePill(title: "Settings") { showingSettings = true }
        }
        .padding(20)
        .background(Theme.pitchBlack, in: RoundedRectangle(cornerRadius: 34, style: .continuous))
    }

    private var subtitle: String {
        let best = model.snapshot?.recovery.first(where: { $0.drop > 0 }).map { "Top recovery activity · \($0.activity.label)" }
        let cause = (model.snapshot?.factorScores ?? []).first(where: \.isStressor).map { model.label($0.factor) }
        return [best, cause.map { "watch out for \($0)" }].compactMap { $0 }.joined(separator: " · ")
            .capitalizedFirst.ifEmpty("Still learning your patterns")
    }

    @ViewBuilder private func calmingList(_ calm: [ActivityLibrary.CalmItem]) -> some View {
        if calm.isEmpty {
            Card { Text("Nothing yet. Add what helps you unwind.").foregroundStyle(Theme.muted) }
        }
        ForEach(calm, id: \.activity.id) { item in
            MomentRow(icon: item.activity.symbol, kicker: (item.score.map { "Measured · \($0.samples) times" } ?? (item.source == .calendar ? "Found in your calendar" : "Added by you")) + (library.isLiked(item.activity) ? " · ♥ liked" : ""),
                      title: item.activity.name,
                      detail: item.score.map { "Heart rate averaged \(Int($0.drop * 100))% lower" } ?? "Doula will learn how well this works",
                      tone: Theme.oliveLeaf, accent: Theme.calmText)
        }
    }

    @ViewBuilder private var stressList: some View {
        if model.stressMoments.isEmpty {
            Card { Text("No stressful moments recorded.").foregroundStyle(Theme.muted) }
        }
        ForEach(model.stressMoments) { m in
            MomentRow(icon: "waveform.path.ecg",
                      kicker: m.event.start.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)),
                      title: m.event.title,
                      detail: [m.lift.map { "\($0.formatted(.percent.precision(.fractionLength(0)).sign(strategy: .always()))) heart rate" },
                               m.answer.map { $0 == .very ? "you said very stressful" : $0 == .aBit ? "you said a bit stressful" : "you said not really" }]
                        .compactMap { $0 }.joined(separator: " · "),
                      tone: Theme.rosyGranite, accent: Theme.stressText)
        }
    }
}

private struct Stat: View {
    var value: String; var label: String
    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.title2.weight(.medium).monospacedDigit()).foregroundStyle(Theme.card)
            Text(label).font(.caption).foregroundStyle(Theme.onDarkSecondary)
        }
        .frame(width: 92)
        .accessibilityElement(children: .combine)
    }
}

private struct OutlinePill: View {
    var title: String; var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.card)
                .frame(maxWidth: .infinity).padding(.vertical, 12)
                .overlay(Capsule().strokeBorder(Theme.card.opacity(0.85), lineWidth: 1.2))
        }
        .buttonStyle(.plain)
    }
}

/// Light card with text on the left and a toned image block on the right (like the reference's lesson card).
private struct MomentRow: View {
    var icon: String; var kicker: String; var title: String; var detail: String; var tone: Color; var accent: Color
    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Label(kicker, systemImage: "sparkle").font(.caption).foregroundStyle(Theme.muted).labelStyle(.titleAndIcon)
                Text(title).font(.title3.weight(.semibold)).foregroundStyle(Theme.ink).lineLimit(2)
                Text(detail).font(.footnote.weight(.medium)).foregroundStyle(accent)
            }
            .padding(16)
            Spacer(minLength: 8)
            ZStack {
                LinearGradient(colors: [tone, Theme.pitchBlack], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: icon).font(.system(size: 30, weight: .light)).foregroundStyle(Theme.card.opacity(0.9))
            }
            .frame(width: 118)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .padding(6)
            .accessibilityHidden(true)
        }
        .frame(minHeight: 120)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}

/// Segmented tabs in the garden palette: Olive Leaf pill for the selected tab on a Rosy Granite track.
struct GardenTabs<T: Hashable>: View {
    @Binding var selection: T
    var titles: [(T, String)]
    @Namespace private var pill
    var body: some View {
        HStack(spacing: 4) {
            ForEach(titles, id: \.0) { value, title in
                let on = value == selection
                Button { withAnimation(.snappy) { selection = value } } label: {
                    Text(title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(Theme.pitchBlack)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background {
                            if on { Capsule().fill(Theme.oliveLeaf).matchedGeometryEffect(id: "pill", in: pill) }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .padding(4)
        .background(Theme.rosyGranite.opacity(0.28), in: Capsule())
    }
}
