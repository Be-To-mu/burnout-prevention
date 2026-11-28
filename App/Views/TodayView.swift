import BurnoutCore
import SwiftUI

/// Home: only the positive. What calms you (measured or added), and the next moment to do it.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(ActivityLibrary.self) private var library
    @State private var showingCatalog = false
    @State private var booked: String?

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        let list = library.calmList(recovery: model.snapshot?.recovery ?? [])
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header(best: list.first)
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(list, id: \.activity.id) { item in
                            ActivityCard(activity: item.activity, caption: caption(item.score),
                                         menu: AnyView(menu(for: item.activity, measured: item.score != nil)))
                        }
                        Button { showingCatalog = true } label: { AddActivityCard() }.buttonStyle(.plain)
                    }
                    if let best = list.first { nextMoment(best.activity) }
                }
                .padding(20)
            }
            .doulaBackground()
            .refreshable { await model.refresh() }
            .sheet(isPresented: $showingCatalog) { ActivitiesView(isSheet: true) }
        }
    }

    private func header(best: (activity: CalmingActivity, score: RecoveryScore?)?) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Doula").font(.subheadline.weight(.semibold)).tracking(1.5).foregroundStyle(Theme.umber)
                Spacer()
                SampleDataBadge()
            }
            Text("What calms you").font(.doulaTitle()).foregroundStyle(Theme.ink)
            Group {
                if let best, best.score != nil {
                    Text("\(best.activity.name) brings you back fastest.")
                } else {
                    Text("Add the things that help you unwind. Doula will learn which work best.")
                }
            }
            .font(.title3).foregroundStyle(Theme.muted)
        }
    }

    private func caption(_ s: RecoveryScore?) -> String? {
        guard let s else { return "Added by you" }
        return "Settles you \(Int(s.drop * 100))% · \(s.samples)×"
    }

    private func menu(for a: CalmingActivity, measured: Bool) -> some View {
        Menu {
            Button("Book next free slot", systemImage: "calendar.badge.plus") { book(a) }
            if !measured { Button("Remove", systemImage: "minus.circle", role: .destructive) { library.remove(a) } }
        } label: {
            Image(systemName: "ellipsis").font(.headline).foregroundStyle(Theme.ink).frame(width: 32, height: 28)
        }
        .accessibilityLabel("Options for \(a.name)")
    }

    @ViewBuilder private func nextMoment(_ a: CalmingActivity) -> some View {
        if let slot = model.nextFree(minutes: a.minutes) {
            Card {
                Text(booked ?? "Your next free moment").font(.subheadline).foregroundStyle(Theme.muted)
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(a.name), \(slot.start.short)").font(.doulaTitle(.title3)).foregroundStyle(Theme.ink)
                        Text("\(a.minutes) min").font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    Spacer()
                    DoulaButton(title: "Book") { book(a) }
                }
            }
        }
    }

    private func book(_ a: CalmingActivity) {
        Task {
            if let s = await model.bookNext(a.name, minutes: a.minutes) { booked = "Booked \(a.name.lowercased()) for \(s.start.short)" }
        }
    }
}
