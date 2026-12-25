import SwiftUI

struct TrendsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var weekly = true
    @State private var date: Date?
    @State private var peakTime: Date?
    @State private var showingInfo = false
    @State private var choosingCalendar = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    HStack {
                        PageTitle(text: "Trends")
                        Spacer()
                        HealthSourceBadge()
                    }
                    TimelineView(.everyMinute) { _ in
                        let now = model.currentTime
                        let week = StressWeek(points: model.snapshot?.baseline.mean.isEmpty == false ? model.stressSeries : [],
                                              meetings: model.meetingIntervals, now: now)
                        chart(week, now: now)
                    }
                }
                .padding(.horizontal, 16).padding(.top, 11).padding(.bottom, 20)
            }
            .toolbar(.hidden, for: .navigationBar)
            .tabScrollBackground()
            .refreshable { await model.refresh() }
            .sheet(isPresented: $choosingCalendar) {
                CalendarView(store: model.calendar) { Task { await model.refresh() } }
            }
        }
    }

    private func chart(_ week: StressWeek, now: Date) -> some View {
        let days = week.days
        let day = days.first { $0.id == date } ?? days[6]
        let peak = day.peaks.first { $0.time == peakTime } ?? day.high
        let hasReadings = weekly ? days.contains { !$0.points.isEmpty } : !day.points.isEmpty
        let total = weekly ? days.compactMap(\.load).reduce(0, +) : (day.load ?? 0)
        return VStack(spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Stress estimate").font(.doulaTitle(.title)).tracking(-0.8)
                    Text(weekly ? (days[0].id..<now).formatted(.interval.month(.abbreviated).day())
                                : day.id.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                        .font(.subheadline).foregroundStyle(Theme.muted)
                }
                Spacer()
                Button { showingInfo = true } label: {
                    Image(systemName: "info.circle").frame(width: 44, height: 44)
                }
                .accessibilityLabel("How stress and meeting load are calculated")
                .popover(isPresented: $showingInfo) {
                    Text("Each half hour compares heart rate with your usual level for that hour. Movement can raise it too. Peaks are estimates, and an overlap doesn’t establish a cause. Meeting load counts time in meetings on your selected calendar, counting overlaps once. Both charts cover 08:00–18:00, through now.")
                        .padding().frame(idealWidth: 310).foregroundStyle(Theme.ink)
                        .presentationCompactAdaptation(.popover)
                }
            }
            .padding(.horizontal, 18).padding(.top, 16)
            HStack(spacing: 0) {
                rangeButton("Day", isWeek: false)
                rangeButton("Week", isWeek: true)
            }
            .padding(3)
            .background(Color(hex: 0xEEEEE5), in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 15)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Time range")
            if !typeSize.isAccessibilitySize {
                dates(days, current: day, expanded: false).frame(height: 48)
            } else {
                Picker("Day", selection: Binding(get: { day.id }, set: select)) {
                    ForEach(days) { item in Text(item.id, format: .dateTime.weekday().day()).tag(item.id) }
                }
            }
            VStack(spacing: 6) {
                if weekly && hasReadings {
                    HStack {
                        Text("Daily high").font(.doulaTitle(.title3))
                        Spacer()
                        Text("08:00–18:00").font(.footnote.monospacedDigit()).foregroundStyle(Theme.muted)
                    }.padding(.horizontal, 18)
                }
                if hasReadings {
                    StressRibbon(days: weekly ? days : [day], selected: weekly ? nil : peak?.time)
                        .frame(height: weekly ? 180 : 198)
                } else {
                    Label("No comparable readings", systemImage: "waveform.path.ecg")
                        .font(.subheadline).foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, minHeight: 78)
                }
                if day.load != nil {
                    HStack {
                        Text("Meeting load").font(.doulaTitle(.title3)).background(Theme.card)
                        Spacer()
                        Text(duration(total)).font(.subheadline.monospacedDigit()).foregroundStyle(Theme.moss)
                    }.padding(.horizontal, 18)
                    MeetingField(days: weekly ? days : [day])
                        .frame(height: weekly ? 139 : 106)
                } else if !weekly {
                    timeAxis.padding(.bottom, 4)
                }
            }
            .background {
                if !weekly && hasReadings {
                    Canvas { context, size in
                        for i in 0...5 {
                            let x = 20 + (size.width - 40) * Double(i) / 5
                            context.guide(x: x, from: 18, to: size.height - 25)
                        }
                        if let peak {
                            let x = timelineX(peak.time + 900, in: day, width: size.width)
                            context.guide(x: x, from: 198, to: size.height - 25, selected: true)
                        }
                    }
                }
            }
            .overlay {
                if weekly && (hasReadings || day.load != nil) {
                    dates(days, current: day, expanded: true).accessibilityHidden(true)
                }
            }
            if !weekly && !day.peaks.isEmpty {
                ViewThatFits {
                    HStack { peakButtons(day, peak: peak) }
                    VStack { peakButtons(day, peak: peak) }
                }.padding(.horizontal, 14)
            }
            if day.load == nil {
                Button { choosingCalendar = true } label: {
                    HStack {
                        Label("Choose calendar", systemImage: "calendar.badge.plus")
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption)
                    }
                    .font(.subheadline.weight(.medium)).foregroundStyle(Theme.moss)
                    .frame(minHeight: 48).contentShape(Rectangle())
                }
                .padding(.horizontal, 18).padding(.bottom, hasReadings ? 0 : 10)
            }
            if hasReadings {
                HStack(spacing: 10) {
                    Image(systemName: "waveform.path.ecg").accessibilityHidden(true)
                    Text(summary(days: days, day: day, peak: peak)).font(.subheadline)
                    Spacer(minLength: 0)
                }
                .padding(16).foregroundStyle(Theme.moss).background { Theme.pale }
            }
        }
        .foregroundStyle(Theme.ink).tint(Theme.moss)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .gardenSurface(radius: 26)
    }

    private func rangeButton(_ title: LocalizedStringKey, isWeek: Bool) -> some View {
        let active = weekly == isWeek
        return Button { weekly = isWeek } label: {
            Text(title).font(.subheadline.weight(active ? .semibold : .regular))
                .foregroundStyle(active ? Theme.moss : Theme.ink)
                .frame(maxWidth: .infinity, minHeight: 36)
                .background {
                    if active {
                        RoundedRectangle(cornerRadius: 11).fill(Theme.card)
                            .shadow(color: Theme.ink.opacity(0.12), radius: 2, y: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func select(_ value: Date) {
        date = value
        peakTime = nil
        weekly = false
    }

    private func dates(_ days: [StressWeek.Day], current: StressWeek.Day, expanded: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(days) { item in
                let active = !weekly && item.id == current.id
                Button { select(item.id) } label: {
                    VStack(spacing: 1) {
                        Text(item.id, format: .dateTime.weekday(.abbreviated)).textCase(.uppercase)
                            .font(.system(size: 10, weight: .semibold))
                        Text(item.id, format: .dateTime.day()).font(.system(size: 16, weight: .medium))
                    }
                    .foregroundStyle(active ? Theme.pitchBlack : Theme.ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(active ? Theme.oliveLeaf : .clear, in: Capsule())
                    .opacity(expanded ? 0 : 1).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.id.formatted(.dateTime.weekday(.wide).month().day()))
                .accessibilityValue(dayDescription(item))
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
    }

    private func peakButtons(_ day: StressWeek.Day, peak: StressWeek.Point?) -> some View {
        ForEach(day.peaks) { p in
            let active = p.time == peak?.time
            Button { peakTime = p.time } label: {
                Text(clock(p.time)).font(.subheadline.monospacedDigit()).fixedSize()
                    .foregroundStyle(active ? Theme.pitchBlack : Theme.ink)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(active ? Theme.oliveLeaf : Theme.sand, in: RoundedRectangle(cornerRadius: 14))
            }
            .accessibilityAddTraits(active ? .isSelected : [])
        }
    }

    private func summary(days: [StressWeek.Day], day: StressWeek.Day, peak: StressWeek.Point?) -> String {
        if weekly {
            guard let high = days.compactMap(\.high).max(by: { $0.level < $1.level }) else { return "No stress readings this week" }
            let weekday = high.time.formatted(.dateTime.weekday(.wide))
            return "Highest estimate · \(weekday) at \(clock(high.time))"
        }
        guard let peak else { return "No stress readings this day" }
        let time = clock(peak.time) + "–" + clock(peak.time + 1800)
        guard let overlap = day.overlaps(peak) else { return "Selected peak · \(time)" }
        return time + (overlap ? " · Overlaps a meeting" : " · No meeting scheduled")
    }
}

private func clock(_ date: Date) -> String {
    date.formatted(.verbatim("\(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits)", timeZone: .current, calendar: .current))
}

private func duration(_ seconds: TimeInterval) -> String {
    Duration.seconds(seconds).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
}

private func dayDescription(_ day: StressWeek.Day) -> String {
    let high = day.high.map { "High at " + clock($0.time) } ?? "No readings"
    let load = day.load.map { duration($0) + " in meetings" } ?? "Calendar unavailable"
    return high + ", " + load
}

private func timelineX(_ time: Date, in day: StressWeek.Day, width: CGFloat) -> CGFloat {
    20 + time.timeIntervalSince(day.start) / 36000 * (width - 40)
}

private extension GraphicsContext {
    func guide(x: CGFloat, from: CGFloat, to: CGFloat, selected: Bool = false) {
        let path = Path { p in
            p.move(to: CGPoint(x: x, y: from))
            p.addLine(to: CGPoint(x: x, y: to))
        }
        let color = selected ? Theme.stressText.opacity(0.75) : Theme.rosyGranite.opacity(0.25)
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: selected ? 1 : 0.7, dash: selected ? [3, 3] : [2, 5]))
    }
}

private struct StressRibbon: View {
    let days: [StressWeek.Day]
    let selected: Date?

    var body: some View {
        Canvas { context, size in
            let weekly = days.count > 1
            let width = size.width
            // Keep the zero line near the foot of the ribbon while leaving room for below-usual readings.
            let low = weekly ? days.compactMap { $0.high?.level }.min() : days[0].points.map(\.level).min()
            let floor = min(weekly ? 0 : -0.8, low ?? 0)
            let scale = (size.height - (weekly ? 56 : 48)) / (3 - floor)
            let usual = 29 + scale * 3
            let bottom = weekly ? usual : size.height - 8
            let ink = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [Color(hex: 0xAD5231), Color(hex: 0xCE7956), Color(hex: 0x99A868), Theme.calmText]),
                startPoint: CGPoint(x: 0, y: 29), endPoint: CGPoint(x: 0, y: weekly ? usual + 8 : bottom))
            let baseline = Path { p in
                p.move(to: CGPoint(x: 18, y: usual))
                p.addLine(to: CGPoint(x: width - 18, y: usual))
            }
            context.stroke(baseline, with: .color(Theme.rosyGranite.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
            if weekly {
                for i in days.indices {
                    context.guide(x: width * (Double(i) + 0.5) / 7, from: 12, to: usual)
                }
            }
            var previous: CGPoint?
            var lastTime: Date?
            var curves = Array(repeating: Path(), count: weekly ? 43 : 38)
            var marks: [(CGPoint, StressWeek.Point)] = []
            for (i, day) in days.enumerated() {
                let readings = weekly ? [day.high].compactMap { $0 } : day.points
                if readings.isEmpty { previous = nil }
                for point in readings {
                    let x = weekly ? width * (Double(i) + 0.5) / 7 : timelineX(point.time + 900, in: day, width: width)
                    let y = usual - point.level * scale
                    let next = CGPoint(x: x, y: y)
                    if let previous, weekly || point.time.timeIntervalSince(lastTime ?? point.time) == 1800 {
                        // Sample the folds along each span so the strands flow between readings.
                        let steps = weekly ? 36 : 12
                        for step in 0...steps {
                            let f = Double(step) / Double(steps)
                            let ease = weekly ? (1 - cos(.pi * f)) / 2 : f * f * (3 - 2 * f)
                            let x = previous.x + (next.x - previous.x) * f
                            let y = previous.y + (next.y - previous.y) * ease
                            let phase = (x / width) * (weekly ? 20 : 21)
                            for layer in curves.indices {
                                let t = Double(layer) / Double(curves.count)
                                let fold = (weekly ? 0.85 : 0.76) + (weekly ? 0.14 : 0.19) * sin(phase + 3 * t)
                                let p = CGPoint(x: x, y: y + t * (bottom - y) * fold)
                                if step == 0 { curves[layer].move(to: p) } else { curves[layer].addLine(to: p) }
                            }
                        }
                    }
                    marks.append((next, point))
                    previous = next
                    lastTime = point.time
                }
            }
            context.drawLayer { glow in
                glow.addFilter(.blur(radius: 7))
                glow.opacity = weekly ? 0.28 : 0.38
                glow.stroke(curves[0], with: ink, lineWidth: 10)
            }
            for (i, curve) in curves.enumerated() {
                var strand = context
                strand.opacity = i == 0 ? 1 : (weekly ? 0.63 : 0.48) - Double(i) * (weekly ? 0.013 : 0.011)
                strand.stroke(curve, with: ink, lineWidth: i == 0 ? 2.6 : 0.85)
            }
            let highlighted = selected ?? marks.max { $0.1.level < $1.1.level }?.1.time
            let peakTimes = Set(days[0].peaks.map(\.time))
            var labelPositions = marks.filter { $0.1.time == highlighted }.map { $0.0 }
            for (p, point) in marks {
                let active = point.time == highlighted
                let marker = point.level > 0 ? Theme.stressText : Theme.calmText
                func circle(_ r: CGFloat) -> Path {
                    Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: 2*r, height: 2*r))
                }
                if active && !weekly {
                    context.guide(x: p.x, from: p.y, to: size.height, selected: true)
                }
                if weekly || active || peakTimes.contains(point.time) {
                    context.fill(circle(active ? 12 : 7), with: .color(marker.opacity(0.18)))
                    context.fill(circle(active ? 5 : 3.5), with: .color(marker))
                    if active || weekly || !labelPositions.contains(where: { abs($0.x - p.x) < 42 && abs($0.y - p.y) < 17 }) {
                        labelPositions.append(p)
                        let label = Text(clock(point.time)).font(.system(size: 12, weight: .medium))
                            .foregroundColor(active ? marker : Theme.moss)
                        context.draw(label, at: CGPoint(x: p.x, y: p.y - 19))
                    }
                } else if !marks.contains(where: { abs($0.1.time.timeIntervalSince(point.time)) == 1800 }) {
                    context.fill(circle(3), with: .color(marker))
                }
            }
            let label = Text("Usual").font(.system(size: 11)).foregroundColor(Theme.muted)
            if weekly {
                context.draw(label, at: CGPoint(x: 34, y: usual + 11))
            } else {
                // Keep the reference outside the data even when the first reading is near zero.
                var caption = context
                let y = min(usual, size.height - 18)
                caption.translateBy(x: 12, y: y)
                caption.rotate(by: .degrees(-90))
                caption.draw(label, at: .zero)
            }
        }
        .accessibilityHidden(true)
    }
}

private var timeAxis: some View {
    HStack(spacing: 0) {
        ForEach(0..<6) { i in
            if i > 0 { Spacer(minLength: 0) }
            Text(String(format: "%02d:00", 8 + 2*i)).font(.system(size: 12).monospacedDigit())
                .foregroundStyle(Theme.muted).frame(width: 40)
        }
    }
}

private struct MeetingField: View {
    let days: [StressWeek.Day]

    var body: some View {
        Canvas { context, size in
            let width = size.width
            let weekly = days.count > 1
            let maxLoad = max(5 * 3600, days.compactMap(\.load).max() ?? 0)
            for (i, day) in days.enumerated() {
                guard let load = day.load, let meetings = day.meetings else { continue }
                if weekly {
                    let x = width * (Double(i) + 0.5) / 7
                    let height = 104 * load / maxLoad
                    let shape = CGRect(x: x - 17, y: 109 - height, width: 34, height: height)
                    if load > 0 {
                        drawBundle(context, shape, vertical: true)
                    } else {
                        context.fill(Path(ellipseIn: CGRect(x: x - 2, y: 105, width: 4, height: 4)), with: .color(Theme.rosyGranite))
                    }
                    context.draw(Text(duration(load)).font(.system(size: load.truncatingRemainder(dividingBy: 3600) == 0 ? 12 : 10)).foregroundColor(Theme.moss),
                                 at: CGPoint(x: x, y: 129))
                } else {
                    let axis = Path { p in
                        p.move(to: CGPoint(x: 20, y: 40))
                        p.addLine(to: CGPoint(x: width - 20, y: 40))
                    }
                    context.stroke(axis, with: .color(Theme.rosyGranite.opacity(0.6)))
                    for (index, meeting) in meetings.enumerated() {
                        let x = timelineX(meeting.start, in: day, width: width)
                        let w = timelineX(meeting.end, in: day, width: width) - x
                        let h = min(80, 30 + 26 * meeting.duration / 3600)
                        drawBundle(context, CGRect(x: x, y: 40 - h/2, width: w, height: h), vertical: false, index: index)
                    }
                }
            }
        }
        .overlay {
            if days.count == 1 {
                timeAxis.frame(maxHeight: .infinity, alignment: .bottom)
            }
            if days.count == 1 && days.first?.load == 0 {
                Text("No meetings").font(.subheadline).background(Theme.card).offset(y: -13)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(days.map { $0.id.formatted(.dateTime.weekday(.wide)) + ", " + dayDescription($0) }.joined(separator: ". "))
    }

    private func drawBundle(_ context: GraphicsContext, _ rect: CGRect, vertical: Bool, index: Int = 0) {
        let colors = [Theme.calmText, Color(hex: 0x778D55), Theme.oxygen, Theme.sleep]
        let ink: GraphicsContext.Shading = vertical
            ? .linearGradient(Gradient(colors: [Color(hex: 0xAABF70), Color(hex: 0x748D4E), Theme.moss]),
                              startPoint: rect.origin, endPoint: CGPoint(x: rect.minX, y: rect.maxY))
            : .color(colors[index % colors.count])
        func strand(_ phase: Double) -> Path {
            Path { path in
                for step in 0...60 {
                    let t = Double(step) / 60
                    let radius = pow(max(0, sin(t * .pi)), vertical ? 0.42 : 0.52)
                    let offset = radius * cos(phase * .pi + t * (vertical ? 2.3 : 1.7)) / 2
                    let p = CGPoint(x: rect.minX + rect.width * (vertical ? 0.5 + offset : t),
                                    y: rect.minY + rect.height * (vertical ? 1 - t : 0.5 + offset))
                    if step == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }
            }
        }
        context.drawLayer { glow in
            glow.addFilter(.blur(radius: 5))
            glow.opacity = vertical ? 0.8 : 0.38
            glow.stroke(strand(vertical ? 0.4 : 0.2), with: vertical ? .color(Theme.oliveLeaf) : ink, lineWidth: 12)
        }
        var strands = context
        strands.opacity = 0.52
        for layer in 0..<46 {
            strands.stroke(strand(Double(layer) / 23), with: ink, lineWidth: 0.85)
        }
        context.stroke(strand(0.6), with: .color(Theme.pale.opacity(0.72)), lineWidth: 0.7)
    }
}
