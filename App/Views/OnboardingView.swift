import SwiftUI

/// First run, one screen: intro on top, a swipeable gallery of activities with a heart on each, Done / Skip below.
struct OnboardingView: View {
    @Environment(ActivityLibrary.self) private var library
    var finish: () -> Void

    @State private var liked: [CalmingActivity] = []
    @State private var custom = ""
    @State private var addingCustom = false

    private var deck: [CalmingActivity] {
        liked.filter(\.custom) + CalmingActivity.catalog.filter { $0.id != "meditate" }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text("DOULA").font(.subheadline.weight(.semibold)).tracking(2).foregroundStyle(Theme.umber)
                Text("What calms you?").font(.doulaTitle()).foregroundStyle(Theme.ink)
                Text("Swipe through and tap the heart on everything that helps you unwind. Doula will make room for them in your week and learn which work best.")
                    .font(.body).foregroundStyle(Theme.muted)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)

            gallery
                .padding(.vertical, 20)

            HStack {
                Text(liked.isEmpty ? "Nothing picked yet" : "\(liked.count) picked")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(liked.isEmpty ? Theme.muted : Theme.calmText)
                Spacer()
                Button { addingCustom = true } label: { Label("Add your own", systemImage: "plus") }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.umber)
            }
            .padding(.horizontal, 24)

            HStack(spacing: 12) {
                Button("Skip", action: finish)
                    .font(.headline).foregroundStyle(Theme.umber)
                    .frame(maxWidth: .infinity).padding(.vertical, 15)
                    .background(Theme.umber.opacity(0.08), in: Capsule())
                Button {
                    if !liked.isEmpty { library.replace(with: liked) }
                    finish()
                } label: {
                    Text("Done").font(.headline).foregroundStyle(Theme.card)
                        .frame(maxWidth: .infinity).padding(.vertical, 15)
                        .background(Theme.cocoa, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 12)
        }
        .background(Theme.sand.ignoresSafeArea())
        .alert("Something else that calms you", isPresented: $addingCustom) {
            TextField("e.g. Playing guitar", text: $custom)
            Button("Add") { addCustom() }
            Button("Cancel", role: .cancel) { custom = "" }
        }
    }

    private var gallery: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 16) {
                ForEach(deck) { a in
                    let isLiked = liked.contains { $0.id == a.id }
                    ActivityCard(activity: a, caption: nil)
                        .overlay(alignment: .topTrailing) {
                            Button { toggle(a) } label: {
                                Image(systemName: isLiked ? "heart.fill" : "heart")
                                    .font(.title2.weight(.semibold))
                                    .foregroundStyle(isLiked ? Theme.clay : Theme.cocoa)
                                    .frame(width: 54, height: 54)
                                    .background(Theme.card, in: Circle())
                                    .symbolEffect(.bounce, value: isLiked)
                            }
                            .buttonStyle(.plain)
                            .padding(14)
                            .accessibilityLabel(isLiked ? "Remove \(a.name)" : "\(a.name) calms me")
                        }
                        .onTapGesture(count: 2) { toggle(a) }
                        .containerRelativeFrame(.horizontal) { w, _ in w * 0.74 }
                        .scrollTransition(.interactive) { content, phase in
                            content.scaleEffect(phase.isIdentity ? 1 : 0.92).opacity(phase.isIdentity ? 1 : 0.7)
                        }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 24, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
    }

    private func toggle(_ a: CalmingActivity) {
        if let i = liked.firstIndex(where: { $0.id == a.id }) { liked.remove(at: i) } else { liked.append(a) }
    }

    private func addCustom() {
        let n = custom.trimmingCharacters(in: .whitespacesAndNewlines); guard !n.isEmpty else { return }
        liked.insert(CalmingActivity(id: "custom-" + n.lowercased(), name: n, symbol: "sparkles", tone: .umber, minutes: 30, detects: nil, custom: true), at: 0)
        custom = ""
    }
}
