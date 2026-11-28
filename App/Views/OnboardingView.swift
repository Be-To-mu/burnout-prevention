import SwiftUI

/// First run: swipe through activities — right if it calms you, left if not — then add your own.
struct OnboardingView: View {
    @Environment(ActivityLibrary.self) private var library
    var finish: () -> Void

    @State private var started = false
    @State private var index = 0
    @State private var chosen: [CalmingActivity] = []
    @State private var drag: CGSize = .zero
    @State private var custom = ""

    private let deck = Array(CalmingActivity.catalog.filter { $0.id != "meditate" }.prefix(10))

    var body: some View {
        ZStack {
            Theme.sand.ignoresSafeArea()
            if !started { intro } else if index < deck.count { swiping } else { wrapUp }
        }
        .animation(.spring(duration: 0.35), value: index)
        .animation(.easeInOut, value: started)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 18) {
            Spacer()
            Text("DOULA").font(.subheadline.weight(.semibold)).tracking(2).foregroundStyle(Theme.umber)
            Text("Let's find what calms you.").font(.doulaTitle()).foregroundStyle(Theme.ink)
            Text("Swipe right on things that help you unwind, left on things that don't. Doula will make room for them in your week and learn which work best.")
                .font(.title3).foregroundStyle(Theme.muted)
            Spacer()
            DoulaButton(title: "Start") { started = true }
            Button("Skip for now", action: finish).foregroundStyle(Theme.muted).padding(.top, 4)
        }
        .padding(28)
    }

    private var swiping: some View {
        VStack(spacing: 20) {
            HStack {
                Text("\(index + 1) of \(deck.count)").font(.subheadline).foregroundStyle(Theme.muted)
                Spacer()
                Text("\(chosen.count) calm you").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.calmText)
            }
            ZStack {
                ForEach(Array(deck.enumerated()).reversed().filter { $0.offset >= index && $0.offset < index + 3 }, id: \.element.id) { i, a in
                    let top = i == index
                    ActivityCard(activity: a, caption: nil)
                        .padding(14)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 34, style: .continuous))
                        .overlay(alignment: .topLeading) { if top { stamp } }
                        .scaleEffect(top ? 1 : 1 - CGFloat(i - index) * 0.05)
                        .offset(y: top ? 0 : CGFloat(i - index) * 14)
                        .offset(top ? drag : .zero)
                        .rotationEffect(.degrees(top ? Double(drag.width / 18) : 0))
                        .gesture(top ? DragGesture()
                            .onChanged { drag = $0.translation }
                            .onEnded { v in
                                if v.translation.width > 110 { decide(true) }
                                else if v.translation.width < -110 { decide(false) }
                                else { withAnimation(.spring) { drag = .zero } }
                            } : nil)
                        .accessibilityAddTraits(top ? .isButton : [])
                }
            }
            .frame(maxHeight: .infinity)
            HStack(spacing: 28) {
                RoundButton(symbol: "xmark", label: "Not for me", filled: false) { decide(false) }
                RoundButton(symbol: "heart.fill", label: "Calms me", filled: true) { decide(true) }
            }
        }
        .padding(24)
    }

    @ViewBuilder private var stamp: some View {
        if drag.width > 30 {
            Text("CALMS ME").font(.headline).tracking(1).foregroundStyle(Theme.card)
                .padding(10).background(Theme.deepMoss, in: Capsule()).padding(26).rotationEffect(.degrees(-10))
        } else if drag.width < -30 {
            Text("NOT FOR ME").font(.headline).tracking(1).foregroundStyle(Theme.card)
                .padding(10).background(Theme.stressText, in: Capsule()).padding(26).rotationEffect(.degrees(10))
        }
    }

    private var wrapUp: some View {
        VStack(alignment: .leading, spacing: 16) {
            Spacer()
            Text("Anything else?").font(.doulaTitle()).foregroundStyle(Theme.ink)
            Text(chosen.isEmpty ? "Add something that calms you, or carry on — you can add more later."
                                : "You picked \(chosen.map(\.name).joined(separator: ", ")).")
                .font(.title3).foregroundStyle(Theme.muted)
            HStack {
                TextField("e.g. Playing guitar", text: $custom)
                    .padding(12).background(Theme.card, in: Capsule()).onSubmit(addCustom)
                DoulaButton(title: "Add", action: addCustom)
            }
            Spacer()
            DoulaButton(title: "Done") {
                if !chosen.isEmpty { library.replace(with: chosen) }
                finish()
            }
        }
        .padding(28)
    }

    private func decide(_ yes: Bool) {
        let a = deck[index]
        withAnimation(.easeIn(duration: 0.25)) { drag = CGSize(width: yes ? 600 : -600, height: 40) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
            if yes { chosen.append(a) }
            drag = .zero
            index += 1
        }
    }

    private func addCustom() {
        let n = custom.trimmingCharacters(in: .whitespacesAndNewlines); guard !n.isEmpty else { return }
        chosen.append(CalmingActivity(id: "custom-" + n.lowercased(), name: n, symbol: "sparkles", tone: .umber, minutes: 30, detects: nil, custom: true))
        custom = ""
    }
}

private struct RoundButton: View {
    var symbol: String; var label: String; var filled: Bool; var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.title2.weight(.semibold))
                .foregroundStyle(filled ? Theme.card : Theme.stressText)
                .frame(width: 68, height: 68)
                .background(filled ? Theme.deepMoss : Theme.card, in: Circle())
                .overlay(Circle().strokeBorder(Theme.line))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}
