import BurnoutCore
import SwiftUI

/// Person summary in a dark card, then two tabs: what calms them, and the stressful moments Doula recorded.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(ActivityLibrary.self) private var library
    @State private var tab = Tab.calming
    @State private var showingSettings = false
    @Environment(\.dynamicTypeSize) private var typeSize

    enum Tab: String, CaseIterable { case calming = "Calming", stressful = "Stressful" }

    var body: some View {
        let calm = library.calmList(recovery: model.snapshot?.recovery ?? [], found: model.calendarCalmers)
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    HStack {
                        Text("Profile").font(.doulaTitle().weight(.medium)).accessibilityAddTraits(.isHeader)
                        Spacer()
                        RoundIcon(symbol: "gearshape", label: "Settings") { showingSettings = true }
                        RoundIcon(symbol: "xmark", label: "Close profile") { dismiss() }
                    }.padding(.bottom, 17)
                    summary(calmCount: calm.count)
                    Picker("Activities", selection: $tab) {
                        ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented).controlSize(.large).padding(.vertical, 20)
                    switch tab {
                    case .calming: calmingList(calm)
                    case .stressful: stressList
                    }
                }
                .foregroundStyle(Theme.ink).padding(.horizontal, 20).padding(.vertical, 24)
            }
            .toolbar(.hidden, for: .navigationBar)
            .doulaBackground()
            .sheet(isPresented: $showingSettings) { SettingsView() }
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

    @ViewBuilder private func calmingList(_ calm: [ActivityLibrary.CalmItem]) -> some View {
        if calm.isEmpty { Card { Text("Nothing yet. Add what helps you unwind.").foregroundStyle(Theme.muted) } }
        ForEach(calm, id: \.activity.id) { item in
            if item.activity.id != calm.first?.activity.id { Divider().padding(.leading, 84) }
            let liked = library.isLiked(item.activity)
            HStack(spacing: 16) {
                ActivityPhoto(activity: item.activity).frame(width: 68, height: 68)
                    .clipShape(RoundedRectangle(cornerRadius: 17))
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                layout {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 7) {
                            Text(item.activity.name).font(.headline)
                            if liked {
                                Image(systemName: "heart.fill").font(.footnote).foregroundStyle(Theme.calmText)
                                    .accessibilityLabel("Liked")
                            }
                        }
                        Text(item.score.map { "\($0.samples) sessions" } ?? (item.source == .calendar ? "Found in your calendar" : "Added by you"))
                            .font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                    if let score = item.score {
                        VStack(alignment: typeSize.isAccessibilitySize ? .leading : .trailing, spacing: 4) {
                            Text("↓ \(Int(score.drop * 100))%").font(.title3.weight(.semibold)).foregroundStyle(Theme.calmText)
                            Text("Avg. heart rate").font(.footnote).foregroundStyle(Theme.muted)
                        }
                        .accessibilityElement(children: .ignore).accessibilityLabel("Heart rate averaged \(Int(score.drop * 100)) percent lower")
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: 95, alignment: .leading)
            .accessibilityElement(children: .combine)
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
