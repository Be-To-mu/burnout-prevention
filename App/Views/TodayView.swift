import BurnoutCore
import SwiftUI

/// Home: favourites as wide photo cards, everything that calms you as tiles, then calm over time.
struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(ActivityLibrary.self) private var library
    @State private var showingCatalog = false
    @State private var showingProfile = false
    @State private var showingCalendar = false
    @State private var showingSettings = false
    @State private var scheduling: CalmingActivity?

    var body: some View {
        let list = library.calmList(recovery: model.snapshot?.recovery ?? [], found: model.calendarCalmers)
        let favourites = list.filter { library.isLiked($0.activity) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    today
                    if !favourites.isEmpty {
                        SectionTitle(text: "Your favourites")
                        ForEach(favourites, id: \.activity.id) { item in
                            FavouriteCard(item: item) { scheduling = item.activity }
                        }
                    }
                    SectionTitle(text: "What calms you")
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

                    let flagged = model.flaggedUpcoming
                    if !flagged.isEmpty {
                        SectionTitle(text: "This week")
                        ForEach(flagged) { f in FlaggedRow(flagged: f) }
                    }
                    history
                }
                .padding(20)
            }
            .doulaBackground()
            .refreshable { await model.refresh() }
            .sheet(isPresented: $showingCalendar) { CalendarView(store: model.calendar) { Task { await model.refresh() } } }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .sheet(isPresented: $showingCatalog) { ActivitiesView(isSheet: true) }
            .sheet(isPresented: $showingProfile) { ProfileView().presentationDragIndicator(.visible) }
            .sheet(item: $scheduling) { a in ScheduleSheet(activity: a) }
        }
    }

    private var header: some View {
        HStack {
            Text("Doula").font(.brand).foregroundStyle(Theme.ink)
            Spacer()
            RoundIcon(symbol: "calendar", label: "Calendar") { showingCalendar = true }
            RoundIcon(symbol: "person.fill", label: "Profile") { showingProfile = true }
        }
    }

    @ViewBuilder private var today: some View {
        Card {
            HStack {
                Text("Today").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                SampleDataBadge()
            }
            if let hr = model.currentHR {
                let elevated = model.status != .calm
                let state = model.hasRecentReading ? (elevated ? "Spike" : "Calm") : "Last reading"
                Label("\(state) · \(Int(hr.rounded())) bpm", systemImage: "waveform.path.ecg")
                    .font(.title3.weight(.semibold)).foregroundStyle(elevated ? Theme.stressText : Theme.calmText)
                DisclosureGroup("Four-week trends") {
                    Spark(title: "Resting heart rate", unit: "bpm", points: model.trend.restingHR, color: Theme.bark)
                    Spark(title: "Heart rate variability", unit: "ms", points: model.trend.hrv, color: Theme.sage)
                    Spark(title: "Sleep", unit: "h", points: model.trend.sleepHours, color: Theme.plum)
                    if let oxygen = model.trend.latestSpO2 {
                        Text("Blood oxygen \(Int(oxygen.rounded()))%").frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                if let d = model.proposedDowntime {
                    DoulaButton(title: "Review \(d.activity.label.lowercased()) · \(d.slot.start.short)") {
                        model.notificationSheet = .init(content: .proposal(.init(downtime: d,
                            calendarID: model.calendar.demoCalendarID, calendarName: model.calendar.demoCalendarName)))
                    }
                }
            } else if model.isWorking {
                ProgressView()
            } else if model.calendar.demoCalendarName == nil {
                DoulaButton(title: "Choose demo calendar") { showingCalendar = true }
            } else {
                DoulaButton(title: "Load sample data") { Task { await model.loadSamples() } }
            }
            if let issue = model.permissionProblems.first(where: { $0 != CalendarStore.Failure.noDemoCalendar.localizedDescription }) ?? model.lastError {
                Button(issue) { showingSettings = true }.foregroundStyle(Theme.stressText)
            }
        }
    }

    @ViewBuilder private var history: some View {
        let recent = model.calmHistory.prefix(6)
        VStack(alignment: .leading, spacing: 4) {
            Text("Calm over time").font(.title2.weight(.semibold)).foregroundStyle(Theme.ink)
        }
        Card {
            if recent.isEmpty { Text("Nothing yet — book something you love.").foregroundStyle(Theme.muted) }
            ForEach(Array(recent.enumerated()), id: \.element.id) { i, m in
                if i > 0 { Divider().overlay(Theme.line) }
                HStack(spacing: 12) {
                    Image(systemName: CalmingActivity.catalog.first { $0.detects == m.activity }?.symbol ?? "leaf")
                        .font(.headline).foregroundStyle(Theme.onAccent)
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
            Image(systemName: symbol).font(.title3.weight(.medium)).foregroundStyle(Theme.onAccent)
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
                Image(systemName: "arrow.right").font(.headline).foregroundStyle(Theme.onAccent)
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
        if let s = item.score { return "\(length) · \(Int(s.drop * 100))% lower heart rate" }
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
                .overlay(Image(systemName: activity.symbol).font(.system(size: 34, weight: .regular)).foregroundStyle(liked ? Theme.platinum : Theme.onAccent))
                .overlay(alignment: .topTrailing) {
                    Button(action: like) {
                        Image(systemName: liked ? "heart.fill" : "heart").font(.caption.weight(.bold)).foregroundStyle(liked ? Theme.platinum : Theme.onAccent)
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

/// One tap to put an activity in the calendar, then the day around it so you see what's next to it.
struct ScheduleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var activity: CalmingActivity
    @State private var done: DateInterval?
    @State private var detent: PresentationDetent = .medium

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: activity.symbol).font(.title2).foregroundStyle(Theme.onAccent)
                        .frame(width: 48, height: 48).background(Theme.oliveLeaf, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    VStack(alignment: .leading) {
                        Text(activity.name).font(.doulaTitle(.title2)).foregroundStyle(Theme.ink)
                        Text("\(activity.minutes) min").foregroundStyle(Theme.muted)
                    }
                }
                if let done {
                    Label("Added for \(done.start.short)", systemImage: "checkmark.circle.fill")
                        .font(.headline).foregroundStyle(Theme.calmText)
                    DayTimeline(day: done.start, highlight: done, events: dayEvents(done.start))
                    HStack {
                        Button("Open in Calendar") {
                            if let u = URL(string: "calshow:\(done.start.timeIntervalSinceReferenceDate)") { openURL(u) }
                        }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.pitchBlack)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Theme.rosyGranite.opacity(0.25), in: Capsule())
                        Spacer()
                        DoulaButton(title: "Done") { dismiss() }
                    }
                } else {
                    let calendarID = model.calendar.demoCalendarID
                    let name = model.calendar.demoCalendarName
                    Label(name ?? "Choose a demo calendar", systemImage: "calendar").foregroundStyle(Theme.muted)
                    let slots = name == nil ? [] : model.freeSlots(minutes: activity.minutes)
                    if let error = model.lastError { Text(error).foregroundStyle(Theme.stressText) }
                    if name != nil && slots.isEmpty { Text("No free time in the next few days.").foregroundStyle(Theme.muted) }
                    ForEach(slots, id: \.start) { slot in
                        Button {
                            Task {
                                if let calendarID, await model.book(activity.name, at: slot, calendarID: calendarID) {
                                    withAnimation { done = slot; detent = .large }
                                }
                            }
                        } label: {
                            HStack {
                                Text("\(slot.start.short) – \(slot.end.time)").font(.headline).foregroundStyle(Theme.ink)
                                Spacer()
                                Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.oliveLeaf)
                            }
                            .padding(14).background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(24)
        }
        .background(Theme.sand.ignoresSafeArea())
        .presentationDetents([.medium, .large], selection: $detent)
    }

    private func dayEvents(_ d: Date) -> [CalEvent] {
        let start = Calendar.current.startOfDay(for: d)
        return model.calendar.events(from: start, to: start.addingTimeInterval(86400))
    }
}

/// The day's calendar as a simple timeline, with the newly booked slot highlighted.
struct DayTimeline: View {
    var day: Date
    var highlight: DateInterval
    var events: [CalEvent]
    var highlightLabel = "Just added"

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(day.formatted(.dateTime.weekday(.wide).day().month(.wide))).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.muted)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 6) {
                        if events.isEmpty { Text("Nothing else that day.").foregroundStyle(Theme.muted) }
                        ForEach(events) { e in
                            let isNew = e.start == highlight.start && e.end == highlight.end
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .trailing, spacing: 0) {
                                    Text(e.start.time).font(.subheadline.monospacedDigit().weight(.semibold))
                                    Text(e.end.time).font(.caption.monospacedDigit())
                                }
                                .foregroundStyle(Theme.muted).frame(width: 52, alignment: .trailing)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(e.title).font(.headline).foregroundStyle(isNew ? Theme.onAccent : Theme.ink)
                                    if isNew { Text(highlightLabel).font(.caption.weight(.semibold)).foregroundStyle(Theme.onAccent) }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(isNew ? Theme.oliveLeaf : Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .id(e.id)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
                .onAppear {
                    if let e = events.first(where: { $0.start == highlight.start }) { proxy.scrollTo(e.id, anchor: .center) }
                }
            }
        }
    }
}
