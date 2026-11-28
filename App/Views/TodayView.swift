import BurnoutCore
import SwiftUI

/// Home: favourites as wide photo cards, everything that calms you as tiles, then calm over time.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(ActivityLibrary.self) private var library
    var openProfile: () -> Void = {}
    @State private var showingCatalog = false
    @State private var showingSettings = false
    @State private var scheduling: CalmingActivity?

    var body: some View {
        let list = library.calmList(recovery: model.snapshot?.recovery ?? [], found: model.calendarCalmers)
        let favourites = list.filter { library.isLiked($0.activity) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your favourites").font(.title2.weight(.semibold)).foregroundStyle(Theme.ink)
                        Text(favourites.isEmpty ? "Tap ♥ on anything below to keep it here." : "Things you love that calm you. Tap to make room for one.")
                            .font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    ForEach(favourites, id: \.activity.id) { item in
                        FavouriteCard(item: item) { scheduling = item.activity }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("What calms you").font(.title2.weight(.semibold)).foregroundStyle(Theme.ink)
                        if let best = list.first(where: { $0.source == .measured }) {
                            Text("\(best.activity.name) brings you back fastest.").font(.subheadline).foregroundStyle(Theme.muted)
                        }
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            ForEach(list, id: \.activity.id) { item in
                                CalmTile(activity: item.activity, liked: library.isLiked(item.activity),
                                         tap: { scheduling = item.activity }, like: { library.toggleLike(item.activity) })
                            }
                            Button { showingCatalog = true } label: {
                                VStack(spacing: 8) {
                                    RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card)
                                        .overlay(Image(systemName: "plus").font(.title.weight(.light)).foregroundStyle(Theme.bark))
                                        .frame(width: 84, height: 84)
                                    Text("Add").font(.footnote).foregroundStyle(Theme.ink)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Add something that calms you")
                        }
                        .padding(.horizontal, 20)
                    }
                    .padding(.horizontal, -20)

                    history
                }
                .padding(20)
            }
            .doulaBackground()
            .refreshable { await model.refresh() }
            .sheet(isPresented: $showingCatalog) { ActivitiesView(isSheet: true) }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .sheet(item: $scheduling) { a in ScheduleSheet(activity: a).presentationDetents([.medium]) }
        }
    }

    private var header: some View {
        HStack {
            RoundIcon(symbol: "person.fill", label: "Profile", action: openProfile)
            Spacer()
            Text("Doula").font(.brand).foregroundStyle(Theme.ink)
            Spacer()
            RoundIcon(symbol: "line.3.horizontal", label: "Settings") { showingSettings = true }
        }
    }

    @ViewBuilder private var history: some View {
        let recent = model.calmHistory.prefix(6)
        VStack(alignment: .leading, spacing: 4) {
            Text("Calm over time").font(.title2.weight(.semibold)).foregroundStyle(Theme.ink)
            Text("Recent downtime and how much it settled you.").font(.subheadline).foregroundStyle(Theme.muted)
        }
        Card {
            if recent.isEmpty { Text("Nothing yet — book something you love.").foregroundStyle(Theme.muted) }
            ForEach(Array(recent.enumerated()), id: \.element.id) { i, m in
                if i > 0 { Divider().overlay(Theme.line) }
                HStack(spacing: 12) {
                    Image(systemName: CalmingActivity.catalog.first { $0.detects == m.activity }?.symbol ?? "leaf")
                        .font(.headline).foregroundStyle(.white)
                        .frame(width: 36, height: 36).background(Theme.taupe, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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

private struct RoundIcon: View {
    var symbol: String; var label: String; var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.title3.weight(.medium)).foregroundStyle(.white)
                .frame(width: 56, height: 56).background(Theme.taupe, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// Wide photo card for a favourite: name and length top-left, arrow button top-right.
private struct FavouriteCard: View {
    var item: ActivityLibrary.CalmItem
    var go: () -> Void
    var body: some View {
        ZStack(alignment: .topLeading) {
            if let photo = UIImage(named: "activity-\(item.activity.id)") {
                Color.clear.overlay(Image(uiImage: photo).resizable().scaledToFill().grayscale(1))
                LinearGradient(colors: [.black.opacity(0.55), .black.opacity(0.15)], startPoint: .topLeading, endPoint: .bottomTrailing)
            } else {
                LinearGradient(colors: [Theme.bark, Theme.cocoa], startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: item.activity.symbol).font(.system(size: 60, weight: .light)).foregroundStyle(.white.opacity(0.7))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing).padding(30)
            }
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.activity.name).font(.title3.weight(.semibold)).foregroundStyle(.white)
                    Text(subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.85))
                }
                Spacer()
                Image(systemName: "arrow.right").font(.headline).foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(Theme.taupe, in: Circle())
                    .accessibilityHidden(true)
            }
            .padding(18)
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: go)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Schedule in your calendar")
    }
    private var subtitle: String {
        let length = "\(item.activity.minutes) min"
        if let s = item.score { return "\(length) · settles you \(Int(s.drop * 100))%" }
        return item.source == .calendar ? "\(length) · found in your calendar" : length
    }
}

/// Square taupe tile with a white glyph and the name below (like the reference's body-area row).
private struct CalmTile: View {
    var activity: CalmingActivity; var liked: Bool
    var tap: () -> Void; var like: () -> Void
    var body: some View {
        VStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(liked ? Theme.bark : Theme.taupe)
                .overlay(Image(systemName: activity.symbol).font(.system(size: 34, weight: .regular)).foregroundStyle(.white))
                .overlay(alignment: .topTrailing) {
                    Button(action: like) {
                        Image(systemName: liked ? "heart.fill" : "heart").font(.caption.weight(.bold)).foregroundStyle(.white)
                            .padding(7)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(liked ? "Unlike \(activity.name)" : "Like \(activity.name)")
                }
                .frame(width: 84, height: 84)
                .onTapGesture(perform: tap)
            Text(activity.name).font(.footnote).foregroundStyle(Theme.ink).lineLimit(1).frame(width: 88)
        }
        .accessibilityElement(children: .contain)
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
