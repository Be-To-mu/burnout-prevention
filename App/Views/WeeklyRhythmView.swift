import SwiftUI

struct WeeklyRhythmView: View {
    @Environment(AppModel.self) private var model
    let rhythm: WeeklyRhythm
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption2) private var weekdaySize = 9
    @ScaledMetric(relativeTo: .subheadline) private var dayNumberSize = 15
    @State private var selectedDate: Date?
    @State private var showingKey = false
    @State private var inView = false

    private let secondaryInk = Color(hex: 0xC5C4DA)

    private var selectedIndex: Int {
        rhythm.days.firstIndex { $0.date == selectedDate }
            ?? rhythm.days.lastIndex { $0.count > 0 }
            ?? 6
    }

    var body: some View {
        let day = rhythm.days[selectedIndex]
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline) {
                        title
                        Spacer(minLength: 8)
                        sampleLabel
                    }
                    VStack(alignment: .leading, spacing: 6) { title; sampleLabel }
                }
                Text((rhythm.days[0].date..<rhythm.days[6].date).formatted(.interval.month(.abbreviated).day()))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(secondaryInk)
            }
            .padding(.horizontal, 20).padding(.top, 18)

            ZStack {
                RhythmField(days: rhythm.days, selectedIndex: selectedIndex, animates: inView)
                if !typeSize.isAccessibilitySize {
                    GeometryReader { geometry in
                        let side = min(geometry.size.width, geometry.size.height)
                        ForEach(rhythm.days.indices, id: \.self) { i in
                            let angle = Double(i + 1) * 2 * .pi / 7 - .pi / 2
                            dayButton(at: i)
                                .position(x: side * (0.5 + 0.424 * cos(angle)),
                                          y: side * (0.5 + 0.424 * sin(angle)))
                        }
                    }
                }
                VStack(spacing: 3) {
                    Image(systemName: "waveform.path.ecg")
                        .font(.caption.weight(.semibold)).foregroundStyle(secondaryInk)
                    Text(stateText(day)).font(.doulaTitle(.title2).weight(.medium))
                }
                .dynamicTypeSize(...DynamicTypeSize.large)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 3)

            if typeSize.isAccessibilitySize {
                Picker("Day", selection: Binding(get: { day.date }, set: { selectedDate = $0 })) {
                    ForEach(rhythm.days) { day in
                        Text(day.date.formatted(.dateTime.weekday(.wide).month().day())).tag(day.date)
                    }
                }
                .tint(.white).padding(.horizontal, 16)
            }

            Button { showingKey = true } label: {
                HStack(spacing: 8) {
                    Text("Below usual")
                    RhythmField.legend.frame(minWidth: 18, maxWidth: .infinity).frame(height: 4)
                        .clipShape(Capsule())
                    Text("Above usual")
                    Image(systemName: "info.circle")
                }
                .font(.caption.weight(.medium)).foregroundStyle(secondaryInk)
                .padding(.horizontal, 20).frame(minHeight: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("How to read your weekly rhythm")
            .popover(isPresented: $showingKey) {
                Text("Each half-hour is compared with your usual heart rate for that time. The ribbon shows the middle 50% of those values, from lower on the inside to higher on the outside. The center shows the selected day’s average.")
                    .font(.body).foregroundStyle(Theme.ink)
                    .padding(20).frame(idealWidth: 290)
                    .presentationCompactAdaptation(.popover)
            }

            Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
            HStack(alignment: .firstTextBaseline, spacing: 11) {
                Image(systemName: "circle.hexagongrid.fill")
                    .font(.footnote).foregroundStyle(RhythmField.color(for: day.level))
                    .accessibilityHidden(true)
                Text(summary(day))
                    .font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("\(stateText(day)). \(summary(day))")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.vertical, 15)
            .background(.white.opacity(0.035))
        }
        .foregroundStyle(Color(hex: 0xFAF8FF))
        .background(LinearGradient(colors: [Color(hex: 0x252338), Color(hex: 0x161729), Color(hex: 0x222037)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .onScrollVisibilityChange(threshold: 0.1) { inView = $0 }
        .onDisappear { inView = false }
        .sensoryFeedback(.selection, trigger: selectedDate)
    }

    private var title: some View {
        Text("Weekly rhythm").font(.doulaTitle(.title).weight(.medium)).tracking(-0.8)
            .accessibilityAddTraits(.isHeader)
    }

    private var sampleLabel: some View {
        Text(model.sourceLabel).font(.caption.weight(.medium)).foregroundStyle(secondaryInk)
    }

    private func dayButton(at index: Int) -> some View {
        let day = rhythm.days[index]
        let selected = selectedIndex == index
        return Button { selectedDate = day.date } label: {
            VStack(spacing: 1) {
                Text(day.date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                    .font(.system(size: weekdaySize, weight: .bold)).tracking(0.6)
                Text(day.date.formatted(.dateTime.day()))
                    .font(.system(size: dayNumberSize, weight: .medium, design: .rounded)).monospacedDigit()
            }
            .foregroundStyle(selected ? Color(hex: 0x252338) : Color(hex: 0xE8E7F5))
            .frame(width: 44, height: 44)
            .background {
                if selected { Circle().fill(Color(hex: 0xE5E1F7)).padding(2) }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.date.formatted(.dateTime.weekday(.wide).month().day()))
        .accessibilityValue(stateText(day))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func stateText(_ day: WeeklyRhythm.Day) -> String {
        guard let level = day.level else { return "No data" }
        if level < -0.5 { return "Lower" }
        if level > 0.5 { return "Higher" }
        return "Typical"
    }

    private func summary(_ day: WeeklyRhythm.Day) -> String {
        let weekday = day.date.formatted(.dateTime.weekday(.wide))
        guard day.count > 0 else {
            return "No heart rate comparison available for \(weekday)."
        }
        let lower = day.belowUsualCount
        if day.count == 1 {
            return lower == 1 ? "\(weekday)’s only half-hour reading was below your usual heart rate."
                              : "\(weekday)’s only half-hour reading was at or above your usual heart rate."
        }
        return "\(weekday) · \(lower) of \(day.count) half-hour readings fell below your usual heart rate."
    }
}
