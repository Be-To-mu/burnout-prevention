import BurnoutCore
import SwiftUI

/// What a tapped tile lights up on the graph for a moment.
enum TimelineHighlight: Sendable { case meetings, active, peaks, recovery }

private enum TimelineStyle: String, CaseIterable {
    case line, contours, bars

    var label: String {
        switch self {
        case .line: "Line"
        case .contours: "Contours"
        case .bars: "Bars"
        }
    }

    /// Miniatures of the three plots, all on the same scale.
    var icon: some View {
        Canvas { context, _ in
            if self == .bars {
                for (i, height) in [6.0, 12, -5, 8, 4].enumerated() {
                    let bar = CGRect(x: Double(i) * 5, y: 12 - max(0, height), width: 3, height: abs(height))
                    context.fill(Path(roundedRect: bar, cornerRadius: 1.5), with: .foreground)
                }
            } else {
                var curve = Path()
                curve.move(to: CGPoint(x: 1, y: 12))
                curve.addCurve(to: CGPoint(x: 12, y: 8), control1: CGPoint(x: 6, y: 12), control2: CGPoint(x: 5, y: -5))
                curve.addCurve(to: CGPoint(x: 23, y: 7), control1: CGPoint(x: 17, y: 18), control2: CGPoint(x: 17, y: 6))
                context.stroke(curve, with: .foreground, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                if self == .contours {
                    for offset in [3.0, 6] {
                        context.stroke(curve.offsetBy(dx: 0, dy: offset), with: .foreground, lineWidth: 1.2)
                    }
                }
            }
        }
        .frame(width: 24, height: 18)
    }
}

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
    @AppStorage("homeTimelineStyle") private var style = TimelineStyle.line
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .body) private var graphHeight = 340
    @ScaledMetric(relativeTo: .footnote) private var nowWidth = 66

    private var shown: TimelineViewport {
        viewport ?? TimelineViewport(end: now, span: TimelineViewport.minSpan)
    }

    var body: some View {
        let vp = shown
        let summary = timeline.summary(in: vp.range)
        let tiers = timeline.tiers(in: vp.range)
        VStack(alignment: .leading, spacing: 0) {
            graphCard(vp, tiers: tiers)
            tiles(summary).padding(.top, 14)
            categories(tiers).padding(.top, 12)
        }
    }

    private var stylePicker: some View {
        HStack(spacing: 0) {
            ForEach(TimelineStyle.allCases, id: \.self) { option in
                Button { style = option } label: {
                    option.icon
                        .foregroundStyle(style == option ? Theme.sand : Theme.muted)
                        .frame(width: 44, height: 32)
                        .background(style == option ? Theme.moss : Color.clear, in: Capsule())
                        .frame(height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(option.label) chart")
                .accessibilityAddTraits(style == option ? .isSelected : [])
            }
        }
        .padding(.horizontal, 3)
        .background { Capsule().fill(Theme.sand).frame(height: 38) }
    }

    @ViewBuilder private func nowControl(_ vp: TimelineViewport) -> some View {
        if vp.end < now - 300 {
            Button { withAnimation(.snappy) { viewport = nil } } label: {
                Text("Now →").font(.footnote.weight(.semibold)).foregroundStyle(Theme.moss)
                    .padding(.horizontal, 10).frame(minHeight: 30).background(Theme.pale, in: Capsule())
            }
            .buttonStyle(.plain).frame(minHeight: 44)
            .accessibilityLabel("Back to now")
        } else {
            Text("Now").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
                .frame(minHeight: 44)
        }
    }

    private func graphCard(_ vp: TimelineViewport, tiers: [PeakTierSummary]) -> some View {
        // The whole-history scale is unchanged throughout a tile animation.
        let scale = timeline.scale
        return VStack(alignment: .leading, spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 6) {
                    axisLabel("↑ Stressed", color: Theme.stressText).fixedSize()
                    Spacer(minLength: 0)
                    stylePicker
                    Spacer(minLength: 0)
                    nowControl(vp).fixedSize().frame(minWidth: nowWidth, alignment: .trailing)
                }
                VStack(spacing: 0) {
                    stylePicker
                    HStack {
                        axisLabel("↑ Stressed", color: Theme.stressText)
                        Spacer()
                        nowControl(vp)
                    }
                }
            }
            .padding(.bottom, 8)
            GeometryReader { geo in
                TimelineView(.animation(paused: pulseStart == nil)) { clock in
                    let elapsed = pulseStart.map { clock.date.timeIntervalSince($0) } ?? Self.pulse
                    TimelineGraph(timeline: timeline, style: style, scale: scale, viewport: vp, now: now, earliest: earliest,
                                  selected: selected?.time, highlight: highlight, intensity: elapsed < Self.pulse ? sin(.pi * elapsed / Self.pulse) : 0)
                }
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        guard geo.size.width > 0 else { return }
                        // Only peaks are tappable: the nearest dot within a finger's width.
                        let px = { (p: TimelinePeak) in CGFloat((p.time + StressTimeline.step / 2).timeIntervalSince(vp.range.start) / vp.span) * geo.size.width }
                        let hit = timeline.peaks.filter { $0.time >= vp.range.start && $0.time < vp.range.end }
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
                        Circle().fill(t.tier.tint).frame(width: 9, height: 9).accessibilityHidden(true)
                        Text(t.tier.label).font(.subheadline.weight(.semibold)).foregroundStyle(t.tier.tint)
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
                                .foregroundStyle(p == selected ? t.tier.tint : Theme.ink)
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

private extension PeakTier {
    var tint: Color {
        switch self {
        case .most: Theme.mostStressed
        case .more: Theme.stressText
        case .stressful: Theme.attention
        }
    }
}

/// Keep the time axis, event bands, baseline and hit targets common to all three plots.
private struct TimelineGraph: View {
    let timeline: StressTimeline
    let style: TimelineStyle
    let scale: ClosedRange<Double>
    let viewport: TimelineViewport
    let now: Date
    let earliest: Date
    let selected: Date?
    let highlight: TimelineHighlight?
    /// 0 to 1 and back during a tile's pulse.
    let intensity: Double
    @ScaledMetric(relativeTo: .caption2) private var tickRow: CGFloat = 26
    @ScaledMetric(relativeTo: .caption) private var peakInset: CGFloat = 36

    var body: some View {
        Canvas { ctx, size in
            let range = viewport.range
            let plot = CGRect(x: 0, y: 0, width: size.width, height: size.height - tickRow)
            let x = { (t: Date) -> CGFloat in plot.minX + CGFloat(t.timeIntervalSince(range.start) / range.duration) * plot.width }
            let span = range.duration
            // Clock-aligned buckets stay still while panning. Leave room between adjacent bars.
            let spacing: CGFloat = style == .bars ? 6.5 : 3
            let bucket = max(StressTimeline.step, span / Double(max(1, plot.width / spacing)))
            let points = timeline.smoothed(in: DateInterval(start: range.start - bucket, end: min(range.end + bucket, now)), bucket: bucket)
            let half = (points.count > 1 ? points[1].time.timeIntervalSince(points[0].time) : StressTimeline.step) / 2
            // One fixed scale for the whole history (so nothing jumps while scrolling), sized to what the
            // person's data actually uses: recovery rarely falls as far below usual as stress rises above it.
            let hi = scale.upperBound, lo = scale.lowerBound
            let y = { (level: Double) -> CGFloat in
                plot.minY + peakInset + CGFloat((hi - min(hi, max(lo, level))) / (hi - lo)) * (plot.height - peakInset - 6)
            }
            let zero = y(0)
            let band = { (i: DateInterval) -> CGRect in
                let a = max(plot.minX, x(i.start)), b = min(plot.maxX, x(i.end))
                return CGRect(x: a, y: plot.minY, width: max(0, b - a), height: plot.height)
            }

            // Sleep, meetings and activity stay visible behind the graph.
            for z in timeline.asleep where z.end > range.start && z.start < range.end {
                ctx.fill(Path(band(z)), with: .color(Theme.sleep.opacity(style == .line ? 0.065 : 0.11)))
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
            let gaps = unknownRuns(in: range)
            for gap in gaps {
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
            if style == .line {
                ctx.stroke(center, with: .color(Theme.moss.opacity(0.42)), lineWidth: 0.9)
            } else {
                ctx.stroke(center, with: .color(Theme.moss.opacity(0.18)), style: StrokeStyle(lineWidth: 0.7, dash: [3, 4]))
            }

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
                let t = Text(text).font(.caption2.monospacedDigit()).foregroundStyle(Theme.muted)
                let w = ctx.resolve(t).measure(in: CGSize(width: 200, height: 40)).width
                guard px - w / 2 >= leftLimit, px + w / 2 <= plot.maxX else { return }
                ctx.draw(t, at: CGPoint(x: px, y: tickY))
                leftLimit = px + w / 2 + 3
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
                        label(hour == 0 ? t.formatted(.dateTime.weekday(.abbreviated).day()) : String(format: "%02d:00", hour), at: x(t))
                    }
                    t += 3600
                }
            }
            // In Line, the moon sits just above the recovery fill.
            let moonY = style == .line ? zero - tickRow * 0.65 : plot.minY + tickRow / 2
            for night in timeline.nights where night.end > range.start && night.start < range.end {
                let r = band(night)
                guard r.width > 14 else { continue }
                let mx = r.midX
                ctx.draw(Text(Image(systemName: "moon.fill")).font(.caption2).foregroundStyle(Theme.sleep.opacity(0.85)),
                         at: CGPoint(x: mx, y: moonY))
            }

            if let t = selected, range.contains(t), let m = timeline.meeting(at: t) {
                ctx.stroke(Path(roundedRect: band(m.interval).insetBy(dx: 0.5, dy: 0.5), cornerRadius: 3),
                           with: .color(Theme.calmText.opacity(0.7)), lineWidth: 1.2)
            }

            var samples = points.map { sample in
                sample.level.map { CGPoint(x: x(sample.time + half), y: y($0)) }
            }
            // Keep a short peak at its actual height in every style. In a wide bucket,
            // averaging it with a subsequent recovery could put its dot below usual.
            let peaks = timeline.peaks.filter { $0.time >= range.start && $0.time < range.end }
            let focus = peaks.first { $0.time == selected } ?? peaks.max { $0.level < $1.level }
            var markers: [(peak: TimelinePeak, index: Int)] = []
            for peak in peaks {
                guard let index = points.lastIndex(where: { $0.time <= peak.time }), let sample = samples[index] else { continue }
                samples[index]?.y = min(sample.y, y(peak.level))
                markers.append((peak, index))
            }

            // A partly filled bucket can straddle a gap. Leave the exact missing and active
            // intervals blank, even when zoomed out to a week.
            var trace = ctx
            trace.clip(to: Path(plot))
            var breaks = Path()
            for interval in gaps + timeline.active where interval.intersects(range) {
                breaks.addRect(band(interval))
            }
            if !breaks.isEmpty { trace.clip(to: breaks, options: .inverse) }
            trace.opacity = dim
            let stepWidth = CGFloat(2 * half / span) * plot.width
            drawTrace(in: &trace, samples: samples, zero: zero, stepWidth: stepWidth, y: y)

            // Draw the focused marker last so its time stays legible on dense days.
            if let i = markers.firstIndex(where: { $0.peak == focus }) {
                let focused = markers.remove(at: i)
                markers.append(focused)
            }
            for (p, index) in markers {
                guard var c = samples[index] else { continue }
                c.x = min(plot.maxX - 4, max(4, c.x))
                c.y = y(p.level)
                let tint = style == .line ? PeakTier(level: p.level).tint : Theme.stressText
                if highlight == .peaks, lit > 0 {
                    let r = 4 + 10 * lit
                    ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)), with: .color(tint.opacity(0.35 * lit)))
                }
                if p.time == selected {
                    var guide = Path()
                    guide.move(to: CGPoint(x: c.x, y: c.y + 8))
                    guide.addLine(to: CGPoint(x: c.x, y: plot.maxY))
                    ctx.stroke(guide, with: .color(Theme.ink.opacity(0.55)), style: StrokeStyle(lineWidth: 1, dash: [2, 3]))
                }
                if p == focus {
                    drawTime(p.time.time, above: c, tint: tint, samples: samples, in: &ctx, plot: plot)
                }
                let r: CGFloat = style == .line ? 4.8 : (p == focus ? 5 : 3.5)
                let dot = Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r))
                ctx.fill(dot, with: .color(tint))
                ctx.stroke(dot, with: .color(Theme.card), lineWidth: style == .line ? 1.9 : 1.5)
                if p.time == selected {
                    ctx.stroke(Path(ellipseIn: CGRect(x: c.x - 8, y: c.y - 8, width: 16, height: 16)),
                               with: .color(tint), lineWidth: 1.5)
                }
            }

            // Never carry a previous reading across an active or missing interval to "Now".
            if range.end >= now - 300, let latest = timeline.windows.last, latest.start + StressTimeline.step >= now,
               latest.level != nil, !markers.contains(where: { $0.index == samples.count - 1 }),
               let last = samples.last ?? nil {
                let dot = Path(ellipseIn: CGRect(x: min(plot.maxX - 4, last.x) - 4, y: last.y - 4, width: 8, height: 8))
                ctx.fill(dot, with: .color(Theme.ink))
                ctx.stroke(dot, with: .color(Theme.card), lineWidth: 1.5)
            }
        }
    }

    private func drawTrace(in ctx: inout GraphicsContext, samples: [CGPoint?], zero: CGFloat,
                           stepWidth: CGFloat, y: (Double) -> CGFloat) {
        let top = y(1.65), bottom = y(-1.2)
        let shading = GraphicsContext.Shading.linearGradient(Gradient(stops: [
            .init(color: Theme.stressText, location: 0),
            .init(color: style == .line ? Theme.moss.mix(with: Theme.stressText, by: 0.5) : Theme.attention,
                  location: (y(0.85) - top) / (bottom - top)),
            .init(color: style == .line ? Theme.moss : Theme.calmText, location: (zero - top) / (bottom - top)),
            .init(color: Theme.oxygen, location: (y(-0.75) - top) / (bottom - top)),
            .init(color: Theme.oxygen, location: 1)
        ]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom))

        if style == .bars {
            let width = max(1, stepWidth * 0.7)
            var bars = Path()
            for case let p? in samples {
                let height = max(2, abs(p.y - zero))
                let rect = CGRect(x: p.x - width / 2, y: p.y < zero ? zero - height : zero, width: width, height: height)
                bars.addRoundedRect(in: rect, cornerSize: CGSize(width: width / 2, height: width / 2))
            }
            ctx.fill(bars, with: shading)
            return
        }

        var line = Path()
        var area = Path()
        for run in samples.split(separator: nil) {
            let points = run.compactMap { $0 }
            guard let first = points.first, let last = points.last else { continue }
            var path = Path()
            path.move(to: CGPoint(x: first.x - stepWidth / 2, y: first.y))
            path.addLine(to: first)
            for (a, b) in zip(points, points.dropFirst()) {
                // Keep both controls between the two samples so the curve cannot invent a peak.
                let dx = (b.x - a.x) / 3
                path.addCurve(to: b, control1: CGPoint(x: a.x + dx, y: a.y), control2: CGPoint(x: b.x - dx, y: b.y))
            }
            path.addLine(to: CGPoint(x: last.x + stepWidth / 2, y: last.y))
            line.addPath(path)
            path.addLine(to: CGPoint(x: last.x + stepWidth / 2, y: zero))
            path.addLine(to: CGPoint(x: first.x - stepWidth / 2, y: zero))
            path.closeSubpath()
            area.addPath(path)
        }

        guard !line.isEmpty else { return }
        var fill = ctx
        if style == .contours {
            fill.opacity *= 0.12
            fill.fill(area, with: shading)
            var contours = Path()
            let count = viewport.span > 60 * 3600 ? 15 : 26
            for i in 1..<count {
                let fraction = CGFloat(i) / CGFloat(count)
                let transform = CGAffineTransform(a: 1, b: 0, c: 0, d: fraction, tx: 0, ty: zero * (1 - fraction))
                contours.addPath(line, transform: transform)
            }
            fill.opacity = ctx.opacity * 0.55
            fill.stroke(contours, with: shading, lineWidth: 0.7)
        } else {
            // Shade only the distance to the baseline, in steps matching the peak tiers.
            // Each continuous run closes separately, keeping missing readings unfilled.
            fill.clip(to: area)
            let bounds = area.boundingRect
            let bands: [(Double, Double, Color, Double)] = [
                (0, 0.7, Theme.attention, 0.28), (0.7, 1, Theme.attention, 0.46),
                (1, 1.645, Theme.stressText, 0.68), (1.645, 3, Theme.mostStressed, 0.82),
                (-0.7, 0, Theme.oxygen, 0.16), (-1, -0.7, Theme.oxygen, 0.26),
                (-1.645, -1, Theme.oxygen, 0.38), (-3, -1.645, Theme.oxygen, 0.49)
            ]
            for (low, high, tint, opacity) in bands where y(low) > y(high) {
                let band = CGRect(x: bounds.minX, y: y(high), width: bounds.width, height: y(low) - y(high))
                fill.fill(Path(band), with: .color(tint.opacity(opacity)))
            }
        }
        ctx.stroke(line, with: shading, style: StrokeStyle(lineWidth: style == .line ? 2 : 1.6, lineCap: .round, lineJoin: .round))
    }

    private func drawTime(_ time: String, above point: CGPoint, tint: Color, samples: [CGPoint?],
                          in ctx: inout GraphicsContext, plot: CGRect) {
        let label = ctx.resolve(Text(time).font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(style == .line ? tint : Theme.card))
        let size = label.measure(in: plot.size)
        if style == .line {
            // A selected peak may have taller neighbours. Try both sides before backing the text.
            let top = max(plot.minY, point.y - size.height - 5)
            let sides = [point.x + 9, point.x - size.width - 9]
            for x in sides where x >= plot.minX && x + size.width <= plot.maxX {
                let crowded = samples.contains { sample in
                    guard let sample else { return false }
                    return sample.x >= x - 5 && sample.x <= x + size.width + 5 && sample.y <= top + size.height + 5
                }
                if !crowded {
                    ctx.draw(label, at: CGPoint(x: x, y: top), anchor: .topLeading)
                    return
                }
            }
            let x = min(plot.maxX - size.width, max(plot.minX, point.x - size.width / 2))
            let frame = CGRect(origin: CGPoint(x: x, y: max(plot.minY, top - 6)), size: size)
            ctx.fill(Path(roundedRect: frame.insetBy(dx: -3, dy: -1), cornerRadius: 3), with: .color(Theme.card.opacity(0.94)))
            ctx.draw(label, at: frame.origin, anchor: .topLeading)
            return
        }
        let width = size.width + 16, height = size.height + 7
        let left = min(plot.maxX - width, max(plot.minX, point.x - width / 2))
        let rect = CGRect(x: left, y: max(plot.minY, point.y - 12 - height), width: width, height: height)
        let anchor = min(rect.maxX - 8, max(rect.minX + 8, point.x))
        var leader = Path()
        leader.move(to: CGPoint(x: anchor, y: rect.maxY - 2))
        leader.addLine(to: point)
        ctx.stroke(leader, with: .color(Theme.stressText), lineWidth: 1)
        ctx.fill(Path(roundedRect: rect, cornerRadius: 7), with: .color(Theme.stressText))
        ctx.draw(label, at: CGPoint(x: rect.midX, y: rect.midY))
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
