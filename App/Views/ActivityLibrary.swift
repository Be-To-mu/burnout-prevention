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
    /// Activities the person simply enjoys (separate from whether they measurably calm them).
    private(set) var liked: Set<String>
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        // Demo default: a few things that calm the sample person, until onboarding replaces them.
        added = (defaults.data(forKey: "calmList")).flatMap { try? JSONDecoder().decode([CalmingActivity].self, from: $0) }
            ?? CalmingActivity.catalog.filter { Self.demoDefaults.contains($0.id) }
        liked = Set(defaults.stringArray(forKey: "likedActivities") ?? ["walk", "movie"])
    }

    func isLiked(_ a: CalmingActivity) -> Bool { liked.contains(a.id) }
    func toggleLike(_ a: CalmingActivity) {
        if liked.contains(a.id) { liked.remove(a.id) } else { liked.insert(a.id) }
        defaults.set(Array(liked), forKey: "likedActivities")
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

    struct CalmItem {
        enum Source { case measured, calendar, added }
        var activity: CalmingActivity
        var score: RecoveryScore?
        var source: Source
    }

    /// Home list: what Doula measured as calming (best first), then calming activities found in the calendar
    /// (demo: even with fewer than 3 samples), then what the person added.
    func calmList(recovery: [RecoveryScore], found: [Activity] = []) -> [CalmItem] {
        var out: [CalmItem] = []
        func has(_ a: CalmingActivity) -> Bool { out.contains { $0.activity.id == a.id } }
        for r in recovery where r.drop > 0.02 {
            if let a = CalmingActivity.catalog.first(where: { $0.detects == r.activity }), !has(a) { out.append(.init(activity: a, score: r, source: .measured)) }
        }
        for f in found {
            if let a = CalmingActivity.catalog.first(where: { $0.detects == f }), !has(a) { out.append(.init(activity: a, score: nil, source: .calendar)) }
        }
        for a in added where !has(a) { out.append(.init(activity: a, score: nil, source: .added)) }
        return out
    }
}

/// Tall rounded card: black-and-white photo under a black overlay, white text on the card, optional heart.
struct ActivityCard: View {
    var activity: CalmingActivity
    var caption: String?
    var menu: AnyView? = nil
    var liked: Bool? = nil
    var onLike: (() -> Void)? = nil

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            if let photo = UIImage(named: "activity-\(activity.id)") {
                Color.clear.overlay(Image(uiImage: photo).resizable().scaledToFill().grayscale(1))
                Color.black.opacity(0.38)
            } else {
                LinearGradient(colors: [Color(white: 0.22), .black], startPoint: .top, endPoint: .bottom)
                Image(systemName: activity.symbol)
                    .font(.system(size: 54, weight: .light)).foregroundStyle(.white.opacity(0.85))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 4) {
                if let caption {
                    Text(caption).font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.9))
                }
                HStack(alignment: .lastTextBaseline) {
                    Text(activity.name.uppercased()).font(.cardTitle).tracking(0.8).foregroundStyle(.white)
                        .lineLimit(2).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    if let menu { menu }
                }
            }
            .padding(14)
        }
        .aspectRatio(0.72, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if let onLike, let liked {
                Button(action: onLike) {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.headline).foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(.black.opacity(0.35), in: Circle())
                        .symbolEffect(.bounce, value: liked)
                }
                .buttonStyle(.plain)
                .padding(10)
                .accessibilityLabel(liked ? "Unlike \(activity.name)" : "Like \(activity.name)")
            }
        }
        .accessibilityElement(children: .contain)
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
        }
        .accessibilityLabel("Add an activity that calms you")
    }
}
