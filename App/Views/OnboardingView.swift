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

    @ScaledMetric(relativeTo: .largeTitle) private var titleSize = 41
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        BalanceStones(ripples: false).frame(width: 52, height: 39).padding(.horizontal, -9)
                        Text("Doula").font(.doulaTitle(.title).weight(.medium))
                        Spacer()
                        Button("Skip", action: finish).frame(minHeight: 44)
                    }
                    .padding(.top, 10)
                    Spacer(minLength: 16)
                    Text("What calms you?").font(.system(size: titleSize, design: .serif)).tracking(-1.2)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 22)
                    gallery
                        .frame(height: max(310, min(468, proxy.size.height - 275)))
                        .padding(.horizontal, -22)
                    Spacer(minLength: 16)
                    let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
                    layout {
                        Label(liked.isEmpty ? "None picked" : "\(liked.count) picked",
                              systemImage: liked.isEmpty ? "heart" : "heart.fill")
                        Spacer(minLength: 0)
                        Button { addingCustom = true } label: { Label("Add your own", systemImage: "plus") }
                            .frame(minHeight: 44)
                    }
                    .font(.callout.weight(.medium)).foregroundStyle(Theme.calmText)
                    Button {
                        library.finishOnboarding(with: liked)
                        finish()
                    } label: {
                        HStack(spacing: 10) {
                            Text("Done")
                            Image(systemName: "arrow.right").accessibilityHidden(true)
                        }
                        .font(.headline).foregroundStyle(Theme.sand)
                        .frame(maxWidth: .infinity).padding(.vertical, 16)
                        .background(Theme.moss, in: Capsule())
                    }
                    .buttonStyle(.plain).padding(.top, 13).padding(.bottom, 17)
                }
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 22).frame(minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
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
            LazyHStack(spacing: 14) {
                ForEach(deck) { a in
                    let isLiked = liked.contains { $0.id == a.id }
                    ZStack(alignment: .bottomLeading) {
                        ActivityPhoto(activity: a)
                        LinearGradient(colors: [.clear, .black.opacity(0.8)], startPoint: .center, endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(a.name).font(.doulaTitle().weight(.medium)).lineLimit(3)
                            Label("\(a.minutes) min", systemImage: "clock").font(.callout.weight(.medium))
                        }
                        .foregroundStyle(.white).padding(22)
                        .scrollTransition(.animated.threshold(.visible(0.5))) { content, phase in content.opacity(phase.isIdentity ? 1 : 0) }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .onTapGesture(count: 2) { toggle(a) }
                    .overlay(alignment: .topTrailing) {
                        Button { toggle(a) } label: {
                            Image(systemName: isLiked ? "heart.fill" : "heart")
                                .font(.title2.weight(.medium)).foregroundStyle(Theme.pitchBlack)
                                .frame(width: 52, height: 52)
                                .background(isLiked ? Color(hex: 0xDDEAAB) : Theme.platinum, in: Circle())
                                .symbolEffect(.bounce, value: isLiked)
                        }
                        .buttonStyle(.plain).padding(16)
                        .accessibilityLabel(isLiked ? "Remove \(a.name)" : "\(a.name) calms me")
                        .accessibilityAddTraits(isLiked ? .isSelected : [])
                    }
                    .containerRelativeFrame(.horizontal) { w, _ in w * 0.86 }
                    .scrollTransition(.interactive) { content, phase in content.scaleEffect(y: phase.isIdentity ? 1 : 0.93) }
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 22, for: .scrollContent)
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
