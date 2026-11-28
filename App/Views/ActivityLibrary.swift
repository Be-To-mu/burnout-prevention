import BurnoutCore
import Observation
import SwiftUI
import UIKit

/// A calming activity: built-in ones map to what Doula can detect in the calendar; custom ones are the user's own.
struct CalmingActivity: Identifiable, Hashable, Codable {
    enum Tone: String, Codable { case moss, cocoa, clay, umber }
    var id: String
    var name: String
    var symbol: String
    var tone: Tone
    var minutes: Int
    var detects: Activity?      // which calendar activity Doula measures for it
    var custom = false

    static let catalog: [CalmingActivity] = [
        .init(id: "walk", name: "Walk", symbol: "figure.walk", tone: .moss, minutes: 30, detects: .walk),
        .init(id: "yoga", name: "Yoga", symbol: "figure.yoga", tone: .cocoa, minutes: 45, detects: .yoga),
        .init(id: "movie", name: "Movie night", symbol: "film", tone: .cocoa, minutes: 120, detects: .movie),
        .init(id: "gym", name: "Gym", symbol: "dumbbell", tone: .clay, minutes: 60, detects: .gym),
        .init(id: "run", name: "Run", symbol: "figure.run", tone: .moss, minutes: 30, detects: .run),
        .init(id: "reading", name: "Reading", symbol: "book", tone: .umber, minutes: 30, detects: .reading),
        .init(id: "lunch", name: "Lunch away", symbol: "fork.knife", tone: .clay, minutes: 45, detects: .lunchBreak),
        .init(id: "meditate", name: "Meditation", symbol: "figure.mind.and.body", tone: .cocoa, minutes: 15, detects: .yoga),
        .init(id: "garden", name: "Gardening", symbol: "leaf", tone: .moss, minutes: 45, detects: nil),
        .init(id: "music", name: "Music", symbol: "music.note", tone: .umber, minutes: 30, detects: nil),
        .init(id: "swim", name: "Swim", symbol: "figure.pool.swim", tone: .moss, minutes: 45, detects: nil),
        .init(id: "friend", name: "Call a friend", symbol: "phone", tone: .clay, minutes: 20, detects: nil),
        .init(id: "cook", name: "Cooking", symbol: "frying.pan", tone: .umber, minutes: 45, detects: nil),
        .init(id: "nap", name: "Nap", symbol: "bed.double", tone: .cocoa, minutes: 20, detects: nil),
    ]
}

/// The user's own calm list (added from the catalog or typed in), kept on device.
@MainActor @Observable
final class ActivityLibrary {
    private(set) var added: [CalmingActivity]
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Demo default: a few things that calm the sample person, until onboarding replaces them.
        added = (defaults.data(forKey: "calmList")).flatMap { try? JSONDecoder().decode([CalmingActivity].self, from: $0) }
            ?? CalmingActivity.catalog.filter { Self.demoDefaults.contains($0.id) }
    }

    static let demoDefaults = ["walk", "yoga", "movie", "reading", "friend"]

    func replace(with list: [CalmingActivity]) { added = list; save() }

    func contains(_ a: CalmingActivity) -> Bool { added.contains { $0.id == a.id } }
    func add(_ a: CalmingActivity) { guard !contains(a) else { return }; added.append(a); save() }
    func remove(_ a: CalmingActivity) { added.removeAll { $0.id == a.id }; save() }
    func addCustom(_ name: String) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines); guard !n.isEmpty else { return }
        add(CalmingActivity(id: "custom-" + n.lowercased(), name: n, symbol: "sparkles", tone: .umber, minutes: 30, detects: nil, custom: true))
    }
    private func save() { defaults.set(try? JSONEncoder().encode(added), forKey: "calmList") }

    /// Home list: what Doula measured as calming (best first), then what the user added.
    func calmList(recovery: [RecoveryScore]) -> [(activity: CalmingActivity, score: RecoveryScore?)] {
        var out: [(CalmingActivity, RecoveryScore?)] = []
        for r in recovery where r.drop > 0.02 {
            if let a = CalmingActivity.catalog.first(where: { $0.detects == r.activity }) { out.append((a, r)) }
        }
        for a in added where !out.contains(where: { $0.0.id == a.id }) { out.append((a, nil)) }
        return out
    }
}

/// Tall rounded card in the style of the reference: a warm light spot over a deep tone, a large glyph, title below.
struct ActivityCard: View {
    var activity: CalmingActivity
    var caption: String?
    var menu: AnyView? = nil

    private var colors: (Color, Color) {
        switch activity.tone {
        case .moss: (Theme.moss, Theme.deepMoss)
        case .cocoa: (Theme.umber, Theme.cocoa)
        case .clay: (Theme.clay, Theme.umber)
        case .umber: (Theme.clay.opacity(0.85), Theme.cocoa)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                if let photo = UIImage(named: "activity-\(activity.id)") {
                    Color.clear.overlay(Image(uiImage: photo).resizable().scaledToFill())
                    // One warm grade over every photo, darker at the bottom for the caption.
                    LinearGradient(colors: [Theme.amber.opacity(0.10), Theme.cocoa.opacity(0.10), Theme.cocoa.opacity(0.55)],
                                   startPoint: .top, endPoint: .bottom)
                } else {
                    LinearGradient(colors: [colors.0, colors.1], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Circle().fill(Theme.amber.opacity(activity.tone == .moss ? 0.18 : 0.55))
                        .frame(width: 150, height: 170).blur(radius: 18)
                        .offset(x: -28, y: -40)
                    Image(systemName: activity.symbol)
                        .font(.system(size: 54, weight: .light))
                        .foregroundStyle(Theme.card.opacity(0.92))
                        .shadow(color: Theme.cocoa.opacity(0.35), radius: 10, y: 6)
                }
                if let caption {
                    VStack { Spacer()
                        Text(caption).font(.caption.weight(.semibold)).foregroundStyle(Theme.card)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(.black.opacity(0.45), in: Capsule())
                            .padding(10)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .aspectRatio(0.72, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))

            HStack {
                Text(activity.name.uppercased()).font(.cardTitle).tracking(0.6).foregroundStyle(Theme.ink).lineLimit(1)
                Spacer()
                if let menu { menu }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(activity.name + (caption.map { ", \($0)" } ?? ""))
    }
}

struct AddActivityCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.card)
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(Theme.umber.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 6]))
                VStack(spacing: 8) {
                    Image(systemName: "plus").font(.system(size: 34, weight: .light))
                    Text("Add what\ncalms you").font(.subheadline).multilineTextAlignment(.center)
                }
                .foregroundStyle(Theme.umber)
            }
            .aspectRatio(0.72, contentMode: .fit)
            Text(" ").font(.cardTitle)
        }
        .accessibilityLabel("Add an activity that calms you")
    }
}
