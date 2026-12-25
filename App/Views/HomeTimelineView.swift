import BurnoutCore
import SwiftUI

/// What a tapped tile lights up on the graph for a moment.
enum TimelineHighlight: Sendable { case meetings, active, peaks, recovery }

/// The home graph: drag to go back in time, pinch between one and seven days. The tiles and
/// peak categories below always describe the stretch that is on screen.
struct HomeTimelineCard: View {
    let timeline: StressTimeline
    let earliest: Date
    let now: Date
    /// Who in the meeting at that moment carries trigger flags ("with Jan · 2 flags").
    var people: (Date) -> String? = { _ in nil }

    /// Nil follows now; set once the person scrolls or zooms.
    @State private var viewport: TimelineViewport?
    @State private var dragBase: TimelineViewport?
    @State private var pinchBase: TimelineViewport?
    /// The peak the person tapped, on the graph or in a category.
    @State private var selected: TimelinePeak?
    /// A tapped tile pulses its part of the graph once, over 1.5 seconds.
    @State private var highlight: TimelineHighlight?
    @State private var pulseStart: Date?
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var graphHeight = 340

    private var shown: TimelineViewport {
        viewport ?? TimelineViewport(end: now, span: TimelineViewport.minSpan)
    }

    var body: some View {
        let vp = shown
        let summary = timeline.summary(in: vp.range)
        let tiers = timeline.tiers(in: vp.range)
        VStack(alignment: .leading, spacing: 0) {
            graphCard(vp, summary: summary, tiers: tiers)
            tiles(summary).padding(.top, 14)
            categories(tiers).padding(.top, 12)
        }
    }

    private func graphCard(_ vp: TimelineViewport, summary: TimelineSummary, tiers: [PeakTierSummary]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                axisLabel("↑ Stressed", color: Theme.stressText)
                Spacer()
                if vp.end < now - 300 {
                    Button { withAnimation(.snappy) { viewport = nil } } label: {
                        Text("Now →").font(.footnote.weight(.semibold)).foregroundStyle(Theme.moss)
                            .padding(.horizontal, 12).frame(minHeight: 30).background(Theme.pale, in: Capsule())
                    }
                    .buttonStyle(.plain).frame(minHeight: 44)
                    .accessibilityLabel("Back to now")
                } else {
                    Text("Now").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                        .padding(.horizontal, 12).frame(minHeight: 44)
                }
            }
            .frame(minHeight: 32)
            GeometryReader { geo in
                TimelineView(.animation(paused: pulseStart == nil)) { clock in
                    let elapsed = pulseStart.map { clock.date.timeIntervalSince($0) } ?? Self.pulse
                    TimelineGraph(timeline: timeline, viewport: vp, now: now, earliest: earliest, selected: selected?.time,
                                  highlight: highlight, intensity: elapsed < Self.pulse ? sin(.pi * elapsed / Self.pulse) : 0)
                }
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        guard geo.size.width > 0 else { return }
                        // Only peaks are tappable: the nearest dot within a finger's width.
                        let px = { (p: TimelinePeak) in CGFloat((p.time + StressTimeline.step / 2).timeIntervalSince(vp.range.start) / vp.span) * geo.size.width }
                        let hit = timeline.peaks.filter { vp.range.contains($0.time) }
                            .map { ($0, abs(px($0) - location.x)) }.filter { $0.1 <= 22 }.min { $0.1 < $1.1 }?.0
                        selected = hit == selected ? nil : hit
                    }
                    .gesture(drag(width: geo.size.width))
                    .simultaneousGesture(pinch(width: geo.size.width))
            }
            .frame(height: graphHeight)
            .accessibilityElement()
            .accessibilityLabel("Stress and recovery, \(rangeLabel(vp.range))")
            .accessibilityValue(spoken(tiers))
            .accessibilityAdjustableAction { direction in
                let step = direction == .increment ? vp.span / 2 : -vp.span / 2
                viewport = vp.panned(by: step, earliest: earliest, now: now)
            }
            .accessibilityHint("Swipe up or down to move through time")
            axisLabel("↓ Recovery", color: Theme.oxygen)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 25, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 25, style: .continuous).strokeBorder(Theme.moss.opacity(0.06), lineWidth: 0.7))
    }

    private func drag(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { g in
                guard abs(g.translation.width) > abs(g.translation.height) || dragBase != nil, width > 0 else { return }
                let base = dragBase ?? shown
                dragBase = base
                selected = nil
                viewport = base.panned(by: -Double(g.translation.width / width) * base.span, earliest: earliest, now: now)
            }
            .onEnded { _ in dragBase = nil }
    }

    private func pinch(width: CGFloat) -> some Gesture {
        MagnifyGesture()
            .onChanged { g in
                guard width > 0 else { return }
                let base = pinchBase ?? shown
                pinchBase = base
                viewport = base.zoomed(by: g.magnification, anchor: Double(g.startLocation.x / width), earliest: earliest, now: now)
            }
            .onEnded { _ in pinchBase = nil }
    }

    private func axisLabel(_ text: String, color: Color) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(color).padding(.vertical, 4)
            .accessibilityHidden(true)
    }

    private func rangeLabel(_ r: DateInterval) -> String {
        let end = r.end.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        let start = r.start.formatted(.dateTime.weekday(.abbreviated).day())
        return Calendar.current.isDate(r.start, inSameDayAs: r.end) ? end : "\(start) – \(end)"
    }

    static let pulse: TimeInterval = 1.5

    /// Pulse the matching parts of the graph once: up and back down over 1.5 seconds.
    private func flash(_ h: TimelineHighlight) {
        highlight = h
        let start = Date()
        pulseStart = start
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.pulse))
            if pulseStart == start { pulseStart = nil; highlight = nil }
        }
    }

    private func tiles(_ s: TimelineSummary) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: typeSize.isAccessibilitySize ? 2 : 4)
        return LazyVGrid(columns: columns, spacing: 8) {
            tile("Meetings", duration(s.meetings), color: Theme.calmText, .meetings)
            tile("Active", duration(s.active), color: Theme.muted, .active)
            tile("Peaks", "\(s.peaks)", color: Theme.stressText, .peaks)
            tile("Recovery", duration(s.recovery), color: Theme.oxygen, .recovery)
        }
    }

    private func tile(_ label: String, _ value: String, color: Color, _ h: TimelineHighlight) -> some View {
        Button { flash(h) } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(value).font(.headline.monospacedDigit()).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
                Text(label).font(.caption).foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10).padding(.vertical, 10)
            .background(highlight == h && pulseStart != nil ? color.opacity(0.14) : Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows them on the graph")
    }

    /// Most stressful, stressful, might require attention: every peak in view under its category, or "None".
    private func categories(_ tiers: [PeakTierSummary]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(tiers.enumerated()), id: \.element.tier) { i, t in
                if i > 0 { Divider().overlay(Theme.line) }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Circle().fill(tierColor(t.tier)).frame(width: 9, height: 9).accessibilityHidden(true)
                        Text(t.tier.label).font(.subheadline.weight(.semibold)).foregroundStyle(tierColor(t.tier))
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        if t.count > 0 {
                            Text(t.count == 1 ? "1 peak" : "\(t.count) peaks").font(.caption.weight(.medium)).foregroundStyle(Theme.muted)
                        }
                    }
                    .padding(.top, 12).padding(.bottom, t.peaks.isEmpty ? 4 : 6)
                    if t.peaks.isEmpty {
                        Text("None").font(.subheadline).foregroundStyle(Theme.muted).padding(.leading, 17).padding(.bottom, 12)
                    }
                    ForEach(t.peaks, id: \.time) { p in
                        Button { selected = p == selected ? nil : p } label: {
                            Text(details(p)).font(.subheadline)
                                .foregroundStyle(p == selected ? tierColor(t.tier) : Theme.ink)
                                .fontWeight(p == selected ? .semibold : .regular)
                                .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                                .padding(.leading, 17).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Shows it on the graph")
                    }
                    if !t.peaks.isEmpty { Spacer().frame(height: 6) }
                }
            }
        }
        .padding(.horizontal, 14)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// Three reds, deepest for the most stressful, so the categories are easy to tell apart.
    private func tierColor(_ tier: PeakTier) -> Color {
        switch tier {
        case .most: Theme.mostStressed
        case .more: Theme.stressText
        case .stressful: Theme.attention
        }
    }

    private func details(_ p: TimelinePeak) -> String {
        [when(p.time), timeline.meeting(at: p.time).map { "during \($0.title)" }, people(p.time),
         timeline.calm(after: p).map { "back to calm by \($0.time)" }].compactMap { $0 }.joined(separator: " · ")
    }

    private func when(_ d: Date) -> String { d.formatted(.dateTime.weekday(.wide)) + " " + d.time }

    private func spoken(_ tiers: [PeakTierSummary]) -> String {
        tiers.map { "\($0.tier.label): " + ($0.top.map { when($0.time) } ?? "none") }.joined(separator: ", ")
    }
}

/// "3h 20m", "45m", "0m": rounded to the minute first so it never reads "7h 60m".
func duration(_ seconds: TimeInterval) -> String {
    let minutes = Int((seconds / 60).rounded())
    return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
}

/// The drawing itself. Level ±3 maps to the top and bottom of the plot; the faint line in the middle is usual.
private struct TimelineGraph: View {
    let timeline: StressTimeline
    let viewport: TimelineViewport
    let now: Date
    let earliest: Date
    let selected: Date?
    let highlight: TimelineHighlight?
    /// 0 to 1 and back during a tile's pulse.
    let intensity: Double
    private let tickRow: CGFloat = 20

    var body: some View {
        Canvas { ctx, size in
            let range = viewport.range
            let plot = CGRect(x: 0, y: 0, width: size.width, height: size.height - tickRow)
            let x = { (t: Date) -> CGFloat in plot.minX + CGFloat(t.timeIntervalSince(range.start) / range.duration) * plot.width }
            let span = range.duration
            // Zoomed out, average into wider steps (about one per 3 points of width) so a week stays readable.
            let bucket = max(StressTimeline.step, span / Double(max(1, plot.width / 3)))
            let points = timeline.smoothed(in: DateInterval(start: range.start - bucket, end: min(range.end + bucket, now)), bucket: bucket)
            let half = (points.count > 1 ? points[1].time.timeIntervalSince(points[0].time) : StressTimeline.step) / 2
            // One fixed scale for the whole history (so nothing jumps while scrolling), sized to what the
            // person's data actually uses: recovery rarely falls as far below usual as stress rises above it.
            let hi = timeline.scale.upperBound, lo = timeline.scale.lowerBound
            let y = { (level: Double) -> CGFloat in
                plot.minY + 6 + CGFloat((hi - min(hi, max(lo, level))) / (hi - lo)) * (plot.height - 12)
            }
            let zero = y(0)
            let band = { (i: DateInterval) -> CGRect in
                let a = max(plot.minX, x(i.start)), b = min(plot.maxX, x(i.end))
                return CGRect(x: a, y: plot.minY, width: max(0, b - a), height: plot.height)
            }

            // Zones, days, meetings, activity and missing data, back to front.
            ctx.fill(Path(CGRect(x: 0, y: plot.minY, width: plot.width, height: zero - plot.minY)), with: .color(Theme.stressText.opacity(0.035)))
            ctx.fill(Path(CGRect(x: 0, y: zero, width: plot.width, height: plot.maxY - zero)), with: .color(Theme.oxygen.opacity(0.035)))
            // The three stress bands above the line and three recovery bands below it, darker further out.
            for (from, to, tint, alpha) in [(0.7, 1.0, Theme.attention, 0.16), (1.0, 1.645, Theme.stressText, 0.10), (1.645, 9.0, Theme.mostStressed, 0.06),
                                            (-1.0, -0.7, Theme.oxygen, 0.07), (-1.645, -1.0, Theme.oxygen, 0.11), (-9.0, -1.645, Theme.oxygen, 0.16)] {
                let a = max(plot.minY, y(to)), b = min(plot.maxY, y(from))
                if b > a { ctx.fill(Path(CGRect(x: 0, y: a, width: plot.width, height: b - a)), with: .color(tint.opacity(alpha))) }
            }
            // Asleep: a soft band in the sleep colour. The moon comes later, one per night, beside the dates.
            for z in timeline.asleep where z.end > range.start && z.start < range.end {
                ctx.fill(Path(band(z)), with: .color(Theme.sleep.opacity(0.11)))
            }
            // A tapped tile lights its part of the graph and dims the line for a moment.
            let lit = highlight == nil ? 0 : intensity
            let dim = 1 - 0.65 * lit
            if highlight == .recovery, lit > 0 {
                for w in timeline.windows where w.state == .recovery && w.start + StressTimeline.step > range.start && w.start < range.end {
                    ctx.fill(Path(band(DateInterval(start: w.start, duration: StressTimeline.step))), with: .color(Theme.oxygen.opacity(0.3 * lit)))
                }
            }
            for m in timeline.meetings where m.interval.end > range.start && m.interval.start < range.end {
                ctx.fill(Path(roundedRect: band(m.interval), cornerRadius: 3), with: .color(highlight == .meetings ? Theme.pale.mix(with: Theme.calmText, by: 0.45 * lit) : Theme.pale))
            }
            for a in timeline.active where a.end > range.start && a.start < range.end {
                let r = band(a)
                ctx.fill(Path(r), with: .color(Theme.rosyGranite.opacity(highlight == .active ? 0.16 + 0.34 * lit : 0.16)))
                if span <= 36 * 3600, r.width > 34 {
                    ctx.draw(Text("Active").font(.caption2.weight(.medium)).foregroundStyle(Theme.muted),
                             at: CGPoint(x: r.midX, y: plot.minY + 10))
                }
            }
            for gap in unknownRuns(in: range) {
                let r = band(gap)
                ctx.drawLayer { layer in
                    layer.clip(to: Path(r))
                    var hatch = Path()
                    var gx = r.minX - plot.height
                    while gx < r.maxX { hatch.move(to: CGPoint(x: gx, y: plot.maxY)); hatch.addLine(to: CGPoint(x: gx + plot.height, y: plot.minY)); gx += 7 }
                    layer.stroke(hatch, with: .color(Theme.rosyGranite.opacity(0.35)), lineWidth: 0.7)
                }
            }
            var center = Path(); center.move(to: CGPoint(x: 0, y: zero)); center.addLine(to: CGPoint(x: plot.width, y: zero))
            ctx.stroke(center, with: .color(Theme.moss.opacity(0.18)), style: StrokeStyle(lineWidth: 0.7, dash: [3, 4]))

            // Midnight lines. Along the bottom: "← older dates" at the left when there is more to scroll back to,
            // then hours (zoomed in) with the date at each midnight, or one date per day (zoomed out).
            let cal = Calendar.current
            let tickY = size.height - tickRow / 2
            var leftLimit = plot.minX
            if range.start > earliest + 60 {
                let older = Text("←").font(.caption2.weight(.medium)).foregroundStyle(Theme.muted)
                let w = ctx.resolve(older).measure(in: CGSize(width: 200, height: 40)).width
                ctx.draw(older, at: CGPoint(x: plot.minX, y: tickY), anchor: .leading)
                leftLimit = plot.minX + w + 8
            }
            func label(_ text: String, at px: CGFloat) {
                let t = tick(text)
                let w = ctx.resolve(t).measure(in: CGSize(width: 200, height: 40)).width
                guard px - w / 2 >= leftLimit, px + w / 2 <= plot.maxX else { return }
                ctx.draw(t, at: CGPoint(x: px, y: tickY))
            }
            var day = cal.startOfDay(for: range.start)
            while day < range.end {
                if day > range.start {
                    var line = Path(); line.move(to: CGPoint(x: x(day), y: plot.minY)); line.addLine(to: CGPoint(x: x(day), y: plot.maxY))
                    ctx.stroke(line, with: .color(Theme.line), lineWidth: 1)
                }
                if span > 60 * 3600 { label(day.formatted(.dateTime.weekday(.abbreviated).day()).uppercased(), at: x(day + 12 * 3600)) }
                day = cal.date(byAdding: .day, value: 1, to: day)!
            }
            if span <= 60 * 3600 {
                let every = span <= 30 * 3600 ? 3 : 6
                var t = Date(timeIntervalSinceReferenceDate: (range.start.timeIntervalSinceReferenceDate / 3600).rounded(.up) * 3600)
                while t < range.end {
                    let hour = cal.component(.hour, from: t)
                    if hour % every == 0 {
                        label(hour == 0 ? t.formatted(.dateTime.weekday(.abbreviated).day()).uppercased() : String(format: "%02d:00", hour), at: x(t))
                    }
                    t += 3600
                }
            }
            let topY = plot.minY + 11

            // One moon per night, at the top of its band.
            for night in timeline.nights where night.end > range.start && night.start < range.end {
                let r = band(night)
                guard r.width > 14 else { continue }
                let mx = r.midX
                ctx.draw(Text(Image(systemName: "moon.fill")).font(.caption2).foregroundStyle(Theme.sleep.opacity(0.85)),
                         at: CGPoint(x: mx, y: topY))
            }

            // The line: a soft glow, then the line itself, coloured by level and broken where there is no reading.
            // Zoomed out, average into wider steps (about one per 3 points of width) so a week stays readable.
            let visible = timeline.windows.filter { $0.start >= range.start - StressTimeline.step && $0.start <= range.end }
            let levelAt = { (t: Date) -> Double? in points.last { $0.time <= t }?.level }
            for (width, opacity) in [(CGFloat(7), 0.12), (CGFloat(2.2), 1.0)] {
                for (a, b) in zip(points, points.dropFirst()) {
                    guard let la = a.level, let lb = b.level else { continue }
                    var seg = Path()
                    seg.move(to: CGPoint(x: x(a.time + half), y: y(la)))
                    seg.addLine(to: CGPoint(x: x(b.time + half), y: y(lb)))
                    ctx.stroke(seg, with: .color(color((la + lb) / 2).opacity(opacity * dim)), style: StrokeStyle(lineWidth: width, lineCap: .round))
                }
            }

            // Peaks; the biggest one on screen gets a halo and its time.
            let peaks = timeline.peaks.filter { range.contains($0.time) }
            let top = peaks.max { $0.level < $1.level }
            for p in peaks {
                let c = CGPoint(x: x(p.time + StressTimeline.step / 2), y: y(levelAt(p.time) ?? p.level))
                if p == top {
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - 10, y: c.y - 10, width: 20, height: 20)), with: .color(Theme.stressText.opacity(0.18)))
                    let flip = c.x > plot.maxX - 46
                    ctx.draw(Text(p.time.time).font(.caption.weight(.semibold)).foregroundStyle(Theme.stressText),
                             at: CGPoint(x: c.x + (flip ? -14 : 14), y: max(plot.minY + 8, c.y - 12)), anchor: flip ? .trailing : .leading)
                }
                if highlight == .peaks, lit > 0 {
                    let r = 4 + 10 * lit
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(Theme.stressText.opacity(0.35 * lit)))
                }
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 3.5, y: c.y - 3.5, width: 7, height: 7)), with: .color(Theme.stressText))
            }

            // Now.
            if range.end >= now - 300, let level = points.last(where: { $0.level != nil })?.level ?? visible.last(where: { $0.level != nil })?.level {
                let c = CGPoint(x: min(plot.maxX - 4, x(now)), y: y(level))
                ctx.fill(Path(ellipseIn: CGRect(x: c.x - 4.5, y: c.y - 4.5, width: 9, height: 9)), with: .color(Theme.ink))
            }

            // The tapped moment: a thin line, and its meeting outlined.
            if let t = selected, range.contains(t) {
                if let m = timeline.meeting(at: t) {
                    ctx.stroke(Path(roundedRect: band(m.interval).insetBy(dx: 0.5, dy: 0.5), cornerRadius: 3),
                               with: .color(Theme.calmText.opacity(0.7)), lineWidth: 1.2)
                }
                let py = y(levelAt(t) ?? 0)
                ctx.stroke(Path(ellipseIn: CGRect(x: x(t + StressTimeline.step / 2) - 7, y: py - 7, width: 14, height: 14)),
                           with: .color(Theme.stressText), lineWidth: 1.5)
                let mx = x(t + StressTimeline.step / 2)
                var mark = Path(); mark.move(to: CGPoint(x: mx, y: plot.minY)); mark.addLine(to: CGPoint(x: mx, y: py - 8))
                ctx.stroke(mark, with: .color(Theme.ink.opacity(0.55)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
            }
        }
    }

    private func tick(_ s: String) -> Text { Text(s).font(.caption2.monospacedDigit()).foregroundStyle(Theme.muted) }

    private func color(_ level: Double) -> Color {
        level >= 0 ? Theme.moss.mix(with: Theme.stressText, by: min(1, level / 1.5))
                   : Theme.moss.mix(with: Theme.oxygen, by: min(1, -level / 1.5))
    }

    /// Stretches with no reading at all, hatched so a gap is never mistaken for calm.
    private func unknownRuns(in range: DateInterval) -> [DateInterval] {
        var runs: [DateInterval] = []
        for w in timeline.windows where w.state == .unknown && w.start + StressTimeline.step > range.start && w.start < range.end {
            let end = w.start + StressTimeline.step
            if let last = runs.last, last.end >= w.start { runs[runs.count - 1] = DateInterval(start: last.start, end: end) }
            else { runs.append(DateInterval(start: w.start, end: end)) }
        }
        return runs
    }
}
