import BurnoutCore
import SwiftUI

/// Home: everything that has calmed you, learned or your own, one tap from your calendar.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(ActivityLibrary.self) private var library
    @State private var showingCatalog = false
    @State private var scheduling: CalmingActivity?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        let list = library.calmList(recovery: model.snapshot?.recovery ?? [], found: model.calendarCalmers)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header(best: list.first)
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(list, id: \.activity.id) { item in
                            ActivityCard(activity: item.activity, caption: caption(item),
                                         menu: AnyView(Image(systemName: "calendar.badge.plus").font(.title3).foregroundStyle(.white)),
                                         liked: library.isLiked(item.activity), onLike: { library.toggleLike(item.activity) })
                                .contentShape(Rectangle())
                                .onTapGesture { scheduling = item.activity }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityHint("Schedule in your calendar")
                        }
                        Button { showingCatalog = true } label: { AddActivityCard() }.buttonStyle(.plain)
                    }
                    history
                }
                .padding(20)
            }
            .doulaBackground()
            .refreshable { await model.refresh() }
            .sheet(isPresented: $showingCatalog) { ActivitiesView(isSheet: true) }
            .sheet(item: $scheduling) { a in ScheduleSheet(activity: a).presentationDetents([.medium]) }
        }
    }

    private func header(best: ActivityLibrary.CalmItem?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("DOULA").font(.subheadline.weight(.semibold)).tracking(2).foregroundStyle(Theme.umber)
                Spacer()
                SampleDataBadge()
            }
            Text("What calms you").font(.doulaTitle()).foregroundStyle(Theme.ink)
            Group {
                if let best, best.score != nil {
                    Text("\(best.activity.name) brings you back fastest. Tap any card to make room for it.")
                } else {
                    Text("Tap any card to make room for it in your week.")
                }
            }
            .font(.body).foregroundStyle(Theme.muted)
        }
    }

    private func caption(_ item: ActivityLibrary.CalmItem) -> String? {
        switch item.source {
        case .measured: item.score.map { "Settles you \(Int($0.drop * 100))% · \($0.samples)×" }
        case .calendar: "Found in your calendar"
        case .added: "Your pick"
        }
    }

    @ViewBuilder private var history: some View {
        let recent = model.calmHistory.prefix(6)
        if !recent.isEmpty {
            SectionTitle(text: "Calm over time")
            Card {
                ForEach(Array(recent.enumerated()), id: \.element.id) { i, m in
                    if i > 0 { Divider().overlay(Theme.line) }
                    HStack(spacing: 12) {
                        Image(systemName: CalmingActivity.catalog.first { $0.detects == m.activity }?.symbol ?? "leaf")
                            .frame(width: 28).foregroundStyle(Theme.calmText)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(m.event.title).font(.headline).foregroundStyle(Theme.ink)
                            Text(m.event.start.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                                .font(.subheadline).foregroundStyle(Theme.muted)
                        }
                        Spacer()
                        if let d = m.drop, d > 0.01 {
                            Text("−\(Int(d * 100))%").font(.subheadline.monospacedDigit().weight(.semibold)).foregroundStyle(Theme.calmText)
                                .accessibilityLabel("Heart rate settled \(Int(d * 100)) percent")
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}

/// One tap to put an activity in the calendar: the next free slots that fit it.
struct ScheduleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var activity: CalmingActivity
    @State private var done: DateInterval?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: activity.symbol).font(.title).foregroundStyle(Theme.calmText)
                VStack(alignment: .leading) {
                    Text(activity.name).font(.doulaTitle(.title2)).foregroundStyle(Theme.ink)
                    Text("\(activity.minutes) min").foregroundStyle(Theme.muted)
                }
            }
            if let done {
                Label("Added to your calendar for \(done.start.short)", systemImage: "checkmark.circle.fill")
                    .font(.headline).foregroundStyle(Theme.calmText)
                DoulaButton(title: "Done") { dismiss() }
            } else {
                Text("Free moments that fit").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
                let slots = model.freeSlots(minutes: activity.minutes)
                if slots.isEmpty { Text("No free time in the next few days.").foregroundStyle(Theme.muted) }
                ForEach(slots, id: \.start) { slot in
                    Button {
                        Task { if await model.book(activity.name, at: slot) { done = slot } }
                    } label: {
                        HStack {
                            Text("\(slot.start.short) – \(slot.end.time)").font(.headline).foregroundStyle(Theme.ink)
                            Spacer()
                            Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.cocoa)
                        }
                        .padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer()
        }
        .padding(24)
        .background(Theme.sand.ignoresSafeArea())
    }
}
