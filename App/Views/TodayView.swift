import BurnoutCore
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(ActivityLibrary.self) private var library
    @State private var showingCatalog = false
    @State private var showingProfile = false
    @State private var showingCalendar = false
    @State private var showingSettings = false
    @State private var scheduling: CalmingActivity?
    @State private var showingTrends = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var statusSize = 44

    var body: some View {
        let list = library.calmList(recovery: model.snapshot?.recovery ?? [], found: model.calendarCalmers)
        let favourites = list.filter { library.isLiked($0.activity) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 10) {
                        PageTitle(text: "Doula")
                        Spacer()
                        RoundIcon(symbol: "calendar", label: "Calendar") { showingCalendar = true }
                        RoundIcon(symbol: "person", label: "Profile") { showingProfile = true }
                    }
                    .padding(.bottom, 20)
                    TimelineView(.everyMinute) { _ in
                        let rhythm = WeeklyRhythm(points: model.stressSeries, now: model.currentTime)
                        if rhythm.days.contains(where: { $0.count > 0 }) {
                            WeeklyRhythmView(rhythm: rhythm).padding(.bottom, 16)
                        }
                    }
                    today
                    if !favourites.isEmpty {
                        SectionTitle(text: "Your favourites").padding(.top, 25).padding(.bottom, 13)
                        let count = typeSize.isAccessibilitySize || favourites.count == 1 ? 1 : 2
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: count), spacing: 12) {
                            ForEach(favourites, id: \.activity.id) { item in
                                FavouriteCard(item: item) { scheduling = item.activity }
                            }
                        }
                    }
                    HStack {
                        SectionTitle(text: "What calms you")
                        Spacer()
                        Button { showingCatalog = true } label: {
                            Image(systemName: "plus").font(.body.weight(.semibold))
                                .foregroundStyle(Theme.calmText).frame(width: 32, height: 32)
                                .background(Theme.pale, in: Circle()).frame(width: 44, height: 44)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("Add something that calms you")
                    }
                    .padding(.trailing, -6).padding(.top, 18).padding(.bottom, 7)
                    if !list.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(alignment: .top, spacing: 10) {
                                ForEach(list, id: \.activity.id) { item in
                                    CalmTile(activity: item.activity, liked: library.isLiked(item.activity),
                                             tap: { scheduling = item.activity }, like: { library.toggleLike(item.activity) })
                                        .containerRelativeFrame(.horizontal, count: typeSize.isAccessibilitySize ? 2 : 4, spacing: 10)
                                }
                            }
                        }
                        .contentMargins(.horizontal, 20, for: .scrollContent).padding(.horizontal, -20)
                    }
                    VStack(alignment: .leading, spacing: 13) {
                        let flagged = model.flaggedUpcoming
                        if !flagged.isEmpty {
                            SectionTitle(text: "This week")
                            ForEach(flagged) { f in FlaggedRow(flagged: f) }
                        }
                        history
                    }.padding(.top, 32)
                }
                .padding(.horizontal, 20).padding(.top, 11).padding(.bottom, 20)
            }
            .toolbar(.hidden, for: .navigationBar)
            .tabScrollBackground()
            .refreshable { await model.refresh() }
            .sheet(isPresented: $showingCalendar) { CalendarView(store: model.calendar) { Task { await model.refresh() } } }
            .sheet(isPresented: $showingSettings) { SettingsView() }
            .sheet(isPresented: $showingCatalog) { ActivitiesView(isSheet: true) }
            .sheet(isPresented: $showingProfile) { ProfileView().presentationDragIndicator(.visible) }
            .sheet(item: $scheduling) { a in ScheduleSheet(activity: a) }
        }
    }

    private var today: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let hr = model.currentHR {
                reading(hr)
            } else {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 10) {
                        if model.isWorking || model.snapshot == nil {
                            ProgressView().accessibilityLabel("Loading health data")
                        } else if model.usesAppleHealth {
                            todayLabel
                            Text("No heart rate readings in 4 weeks")
                                .font(.doulaTitle(.title3)).fixedSize(horizontal: false, vertical: true)
                            DoulaButton(title: "Health settings") { showingSettings = true }
                        } else {
                            Text("Today").font(.doulaTitle(.title)).accessibilityAddTraits(.isHeader)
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
                    }
                    Spacer(minLength: 0)
                    if typeSize <= .xLarge {
                        BalanceStones(ripples: false).frame(width: 102, height: 76)
                            .accessibilityHidden(true)
                    }
                }.padding(20)
            }
            if model.usesAppleHealth, let steps = model.todaySteps {
                LabeledContent("Steps today", value: steps.formatted())
                    .font(.subheadline.weight(.medium)).padding(.horizontal, 20).padding(.bottom, 14)
            }
            if model.trend.hasData {
                Button {
                    withAnimation { showingTrends.toggle() }
                } label: {
                    HStack(spacing: 10) {
                        Label("Four-week trends", systemImage: "chart.xyaxis.line")
                        Spacer()
                        Image(systemName: showingTrends ? "chevron.up" : "chevron.down").font(.footnote.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium)).foregroundStyle(Theme.moss)
                    .frame(maxWidth: .infinity, minHeight: 49).contentShape(Rectangle())
                    .overlay(alignment: .top) { Theme.moss.opacity(0.14).frame(height: 0.7) }
                    .padding(.horizontal, 20)
                }
                .buttonStyle(.plain)
                .accessibilityValue(showingTrends ? "Expanded" : "Collapsed")
                if showingTrends {
                    VStack(spacing: 0) {
                        Spark(title: "Resting heart rate", unit: "bpm", points: model.trend.restingHR, color: Theme.moss)
                        Divider()
                        Spark(title: "Heart rate variability", unit: "ms", points: model.trend.hrv, color: Theme.calmText)
                        Divider()
                        Spark(title: "Sleep", unit: "h", points: model.trend.sleepHours, color: Theme.sleep)
                        if let oxygen = model.trend.latestSpO2 {
                            Divider()
                            LabeledContent("Blood oxygen", value: "\(Int(oxygen.rounded()))%")
                                .font(.subheadline.weight(.medium)).frame(minHeight: 51)
                        }
                    }.padding(.horizontal, 20).background(Theme.card)
                }
            }
            if let d = model.proposedDowntime, model.calendar.demoCalendarName != nil {
                DoulaButton(title: "Review \(d.activity.label.lowercased()) · \(d.slot.start.short)") {
                    model.notificationSheet = .init(content: .proposal(.init(downtime: d,
                        calendarID: model.calendar.demoCalendarID, calendarName: model.calendar.demoCalendarName)))
                }.padding([.horizontal, .bottom], 18).padding(.top, showingTrends ? 16 : 0)
            }
            if let issue = model.permissionProblems.first(where: { $0 != CalendarStore.Failure.noDemoCalendar.localizedDescription }) ?? model.lastError {
                Button(issue) { showingSettings = true }.foregroundStyle(Theme.stressText)
                    .padding(.horizontal, 20).padding(.bottom, 18)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Theme.ink).background(Theme.pale)
        .clipShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous).strokeBorder(Theme.moss.opacity(0.06), lineWidth: 0.7))
    }

    private var todayLabel: some View {
        HStack(spacing: 9) {
            Text("Today").font(.callout.weight(.semibold)).accessibilityAddTraits(.isHeader)
            Rectangle().fill(Theme.calmText.opacity(0.33)).frame(width: 1, height: 12)
            Text(model.sourceLabel).font(.caption.weight(.medium)).foregroundStyle(Theme.calmText)
        }
    }

    private func reading(_ hr: Double) -> some View {
        let showStatus = !model.usesAppleHealth && model.status != .unknown && model.hasRecentReading
        let elevated = showStatus && model.status != .calm
        let state = showStatus ? (elevated ? "Spike" : "Calm") : "Last reading"
        return HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                todayLabel
                Text(state).font(.system(size: showStatus ? statusSize : statusSize * 0.7, design: .serif))
                    .tracking(-1).padding(.top, 10)
                Label("\(Int(hr.rounded())) bpm", systemImage: "waveform.path.ecg")
                    .font(.body.weight(.medium)).padding(.top, 3)
                if model.usesAppleHealth, let time = model.latestSampleTime {
                    Text(time.formatted(date: .abbreviated, time: .shortened)).font(.caption).foregroundStyle(Theme.muted)
                }
            }
            .foregroundStyle(elevated ? Theme.stressText : Theme.moss)
            .padding(.leading, 20).padding(.vertical, 15).layoutPriority(1)
            Spacer(minLength: 0)
            if typeSize <= .xLarge {
                BalanceStones().aspectRatio(4 / 3, contentMode: .fit).frame(maxWidth: 186)
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .white, location: 0.2)],
                                         startPoint: .leading, endPoint: .trailing))
                    .offset(y: 6)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 146, alignment: .leading).clipped()
        .background(LinearGradient(colors: [Theme.pale, Color(hex: 0xDCE4C9, dark: 0x3B472F)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
    }

    @ViewBuilder private var history: some View {
        let recent = model.calmHistory.prefix(6)
        SectionTitle(text: "Calm over time").padding(.top, model.flaggedUpcoming.isEmpty ? 0 : 12)
        Card {
            if recent.isEmpty { Text("Nothing yet — book something you love.").foregroundStyle(Theme.muted) }
            ForEach(Array(recent.enumerated()), id: \.element.id) { i, m in
                if i > 0 { Divider().overlay(Theme.line) }
                HStack(spacing: 12) {
                    Image(systemName: CalmingActivity.matching(m.activity)?.symbol ?? "leaf")
                        .font(.headline).foregroundStyle(Theme.onAccent)
                        .frame(width: 36, height: 36).background(Theme.oliveLeaf, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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

private struct FavouriteCard: View {
    let item: ActivityLibrary.CalmItem
    let go: () -> Void
    @ScaledMetric(relativeTo: .title2) private var height = 190

    var body: some View {
        Button(action: go) {
            VStack(alignment: .leading, spacing: 4) {
                Spacer(minLength: 50)
                ViewThatFits(in: .horizontal) {
                    Text(item.activity.name).font(.doulaTitle(.title).weight(.medium)).fixedSize()
                    Text(item.activity.name).font(.doulaTitle(.title2).weight(.medium))
                }
                .tracking(-0.5)
                HStack(spacing: 5) {
                    Text("\(item.activity.minutes) min")
                    if let score = item.score {
                        Text("·")
                        HStack(spacing: 2) {
                            Image(systemName: "heart.fill").font(.caption2)
                            Image(systemName: "arrow.down").font(.caption2.weight(.semibold))
                            Text("\(Int(score.drop * 100))%")
                        }
                    } else if item.source == .calendar {
                        Image(systemName: "calendar")
                    }
                }.font(.footnote.weight(.medium))
            }
            .foregroundStyle(.white).multilineTextAlignment(.leading)
            .padding(15).frame(maxWidth: .infinity, minHeight: height, alignment: .bottomLeading)
            .background {
                ActivityPhoto(activity: item.activity)
                    .overlay(LinearGradient(stops: [
                        .init(color: .clear, location: 0.2),
                        .init(color: .black.opacity(0.45), location: 0.62),
                        .init(color: .black.opacity(0.86), location: 1)
                    ], startPoint: .top, endPoint: .bottom))
            }
            .clipShape(RoundedRectangle(cornerRadius: 21, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Image(systemName: "arrow.up.right").font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.pitchBlack).frame(width: 34, height: 34)
                    .background(Theme.platinum.opacity(0.96), in: Circle()).padding(12)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.activity.name)
        .accessibilityValue(subtitle)
        .accessibilityHint("Schedule in your calendar")
    }

    private var subtitle: String {
        let length = "\(item.activity.minutes) min"
        if let s = item.score { return "\(length) · \(Int(s.drop * 100))% lower heart rate" }
        return item.source == .calendar ? "\(length) · found in your calendar" : length
    }
}

private struct CalmTile: View {
    let activity: CalmingActivity
    let liked: Bool
    let tap: () -> Void
    let like: () -> Void

    var body: some View {
        Button(action: tap) {
            VStack(spacing: 8) {
                Image(systemName: activity.symbol).font(.title)
                    .foregroundStyle(liked ? Theme.moss : Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 76)
                    .background(liked ? Theme.pale : Theme.card, in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(liked ? .clear : Theme.line, lineWidth: 0.8))
                Text(activity.name).font(.footnote.weight(.medium)).foregroundStyle(Theme.ink)
            }
        }
        .buttonStyle(.plain).accessibilityLabel("Schedule \(activity.name)")
        .overlay(alignment: .topTrailing) {
            Button(action: like) {
                Image(systemName: liked ? "heart.fill" : "heart").font(.caption.weight(.semibold))
                    .foregroundStyle(liked ? Theme.calmText : Theme.muted)
                    .padding(8).frame(width: 44, height: 44, alignment: .topTrailing).contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityLabel(liked ? "Unlike \(activity.name)" : "Like \(activity.name)")
        }
    }
}

/// One tap to put an activity in the calendar, then the day around it so you see what's next to it.
struct ScheduleSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var activity: CalmingActivity
    @State private var done: DateInterval?
    @State private var choosingCalendar = false
    @State private var booking = false
    @State private var expanded = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 13) {
                    ActivityPhoto(activity: activity).frame(width: 68, height: 68)
                        .clipShape(RoundedRectangle(cornerRadius: 18))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(activity.name).font(.doulaTitle(.title).weight(.medium))
                        let name = model.calendar.demoCalendarName
                        Group {
                            if let name { Text("\(activity.minutes) min · \(Image(systemName: "calendar")) \(name)") }
                            else { Text("\(activity.minutes) min") }
                        }.font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    Spacer(minLength: 0)
                    RoundIcon(symbol: "xmark", label: "Close") { dismiss() }
                }
                if let done {
                    Label("Added for \(done.start.short)", systemImage: "checkmark.circle.fill")
                        .font(.headline).foregroundStyle(Theme.calmText)
                    DayTimeline(day: done.start, highlight: done, events: dayEvents(done.start))
                    HStack {
                        Button("Open in Calendar") {
                            if let u = URL(string: "calshow:\(done.start.timeIntervalSinceReferenceDate)") { openURL(u) }
                        }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(Theme.rosyGranite.opacity(0.25), in: Capsule())
                        Spacer()
                        DoulaButton(title: "Done") { dismiss() }
                    }
                } else {
                    if let error = model.lastError { Text(error).foregroundStyle(Theme.stressText) }
                    if let calendarID = model.calendar.demoCalendarID, model.calendar.demoCalendarName != nil {
                        slots(calendarID: calendarID).disabled(booking)
                    } else {
                        DoulaButton(title: "Choose calendar") { choosingCalendar = true }
                    }
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 22).padding(.top, 32).padding(.bottom, 20)
        }
        .sheet(isPresented: $choosingCalendar) {
            CalendarView(store: model.calendar) { Task { await model.refresh() } }
        }
        .presentationBackground(Theme.sand)
        .presentationDragIndicator(.visible)
        .presentationDetents([compactDetent, .large], selection: Binding(
            get: { expanded || typeSize.isAccessibilitySize ? .large : compactDetent },
            set: { expanded = $0 == .large }))
    }

    private var compactDetent: PresentationDetent {
        .height(model.calendar.demoCalendarName == nil ? 200 : 377)
    }

    @ViewBuilder private func slots(calendarID: String) -> some View {
        let days = Dictionary(grouping: model.freeSlots(minutes: activity.minutes)) { Calendar.current.startOfDay(for: $0.start) }
        if days.isEmpty { Text("No free time in the next few days.").foregroundStyle(Theme.muted) }
        ForEach(days.keys.sorted(), id: \.self) { day in
            let slots = days[day] ?? []
            VStack(spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    let today = Calendar.current.isDateInToday(day)
                    SectionTitle(text: today ? "Today" : day.formatted(.dateTime.weekday(.wide)))
                    Spacer()
                    Text(day.formatted(today ? .dateTime.weekday(.wide).day().month(.abbreviated) : .dateTime.day().month(.abbreviated)))
                        .font(.subheadline.weight(.medium)).foregroundStyle(Theme.muted)
                }
                VStack(spacing: 0) {
                    ForEach(slots, id: \.start) { slot in
                        if slot.start != slots.first?.start { Divider() }
                        Button {
                            guard !booking else { return }
                            booking = true
                            Task {
                                defer { booking = false }
                                if await model.book(activity.name, at: slot, calendarID: calendarID) {
                                    withAnimation { done = slot; expanded = true }
                                }
                            }
                        } label: {
                            HStack(spacing: 9) {
                                Text(slot.start.time).fontWeight(.semibold)
                                Text("– \(slot.end.time)").foregroundStyle(Theme.muted)
                                Spacer()
                                Image(systemName: "plus").font(.callout.weight(.semibold))
                                    .foregroundStyle(Theme.moss).frame(width: 35, height: 35)
                                    .background(Theme.pale, in: Circle())
                            }
                            .monospacedDigit().frame(minHeight: 64).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Add \(activity.name) on \(slot.start.short) until \(slot.end.time)")
                    }
                }.padding(.horizontal, 17).gardenSurface()
            }
        }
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
