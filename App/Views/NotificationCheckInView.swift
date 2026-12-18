import BurnoutCore
import SwiftUI

struct NotificationCheckInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var answered = false

    var eventID: String?
    var eventTitle: String?
    var observedHR: Double?
    var observedAt: Date?

    private var dark: Bool { colorScheme == .dark }
    private var surface: Color { dark ? Theme.pitchBlack : Theme.sand }
    private var ink: Color { dark ? Theme.platinum : Theme.ink }
    private var accent: Color { dark ? Color(red: 0.73, green: 0.75, blue: 0.42) : Theme.accent }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("How stressed did you feel?")
                            .font(.doulaTitle(.title))
                            .foregroundStyle(ink)
                            .accessibilityAddTraits(.isHeader)

                        if let eventTitle, !eventTitle.isEmpty {
                            Text(eventTitle)
                                .font(.subheadline)
                                .foregroundStyle(dark ? Theme.onDarkSecondary : Theme.muted)
                        }
                    }

                    VStack(spacing: 0) {
                        choice("Very stressed", answer: .very)
                        Divider().padding(.leading, 44)
                        choice("A little stressed", answer: .aBit)
                        Divider().padding(.leading, 44)
                        choice("Not stressed", answer: .notReally)
                    }
                    .background(dark ? Color(uiColor: .secondarySystemBackground) : Theme.card,
                                in: RoundedRectangle(cornerRadius: 16))
                    .disabled(answered)
                }
                .frame(maxWidth: 520, alignment: .leading)
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity)
            }
            .background(surface.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                }
            }
        }
        .tint(accent)
        .presentationBackground(surface)
        .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.medium, .large])
    }

    private func choice(_ title: String, answer: Answer) -> some View {
        Button {
            guard !answered else { return }
            answered = true
            dismiss()
            var info: [String: String] = [:]
            if let eventID { info["eventID"] = eventID }
            if let observedHR { info["hr"] = String(Int(observedHR)) }
            if let observedAt { info["at"] = ISO8601DateFormatter().string(from: observedAt) }
            let action = answer == .very ? "very" : answer == .aBit ? "abit" : "notreally"
            // Records the answer, then pushes the "Protect your week" notification to reschedule the next one.
            Task { await NotificationActions.shared.handle(action: action, info: info) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "circle")
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(ink)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
