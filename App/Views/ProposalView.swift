import BurnoutCore
import SwiftUI

/// Opened by tapping a Doula notification: the same choices as its buttons.
struct ProposalView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var plan: AppModel.Plan

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Protect your week").font(.doulaTitle(.title)).foregroundStyle(Theme.plum)
                    if let e = plan.current {
                        Text("After \(e.title)").font(.subheadline).foregroundStyle(Theme.muted)
                    }
                    if let why = plan.explanation {
                        Card { Text(why).font(.body).foregroundStyle(Theme.ink) }
                    }
                    if let m = plan.move {
                        Card {
                            Text(m.title).font(.headline).foregroundStyle(Theme.ink)
                            if let from = model.snapshot?.events.first(where: { $0.id == m.eventID })?.start {
                                Text("\(from.short) → \(m.slot?.start.short ?? "next week")").foregroundStyle(Theme.plum)
                            }
                            if let slot = m.slot {
                                DayTimeline(day: slot.start, highlight: slot,
                                            events: landingDay(slot, moving: m), highlightLabel: "Proposed")
                                    .frame(maxHeight: 280)
                            }
                            HStack {
                                DoulaButton(title: m.mode == .own ? "Move it" : "Ask to move") { act(m.mode == .own ? "move" : "ask", info(m)) }
                                DoulaButton(title: "Can't move this", prominent: false) { act("cant", info(m)) }
                                DoulaButton(title: "Keep it", prominent: false) { act("keep", info(m)) }
                            }
                        }
                    }
                    if let d = plan.downtime {
                        Card {
                            Label("\(d.activity.label), \(d.slot.start.short)–\(d.slot.end.time)", systemImage: "leaf")
                                .foregroundStyle(Theme.sage)
                            DoulaButton(title: "Book it") {
                                act("book", ["activity": d.activity.rawValue, "start": d.slot.start.iso, "end": d.slot.end.iso])
                            }
                        }
                    }
                    if plan.move == nil && plan.downtime == nil {
                        Text("Nothing to change right now.").foregroundStyle(Theme.muted)
                    }
                }
                .padding(20)
            }
            .doulaBackground()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
    }

    /// The day the event would land on, with the event shown in its proposed slot.
    private func landingDay(_ slot: DateInterval, moving m: MoveProposal) -> [CalEvent] {
        let start = Calendar.current.startOfDay(for: slot.start)
        var day = model.calendar.events(from: start, to: start.addingTimeInterval(86400)).filter { $0.id != m.eventID }
        day.append(CalEvent(id: "proposed-" + m.eventID, title: m.title, notes: "", start: slot.start, end: slot.end,
                            organizerEmail: nil, organizerIsSelf: true, attendeeEmails: [], isOnline: false, calendarID: ""))
        return day.sorted { $0.start < $1.start }
    }

    private func info(_ m: MoveProposal) -> [String: String] {
        var i = ["eventID": m.eventID, "title": m.title]
        if let s = m.slot { i["start"] = s.start.iso; i["end"] = s.end.iso }
        if let o = m.organizerEmail { i["organizer"] = o }
        return i
    }

    private func act(_ action: String, _ info: [String: String]) {
        Task { await NotificationActions.shared.handle(action: action, info: info); dismiss() }
    }
}
