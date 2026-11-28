import SwiftUI

/// Browse activity types and add the ones that calm you, or type your own.
struct ActivitiesView: View {
    @Environment(ActivityLibrary.self) private var library
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var isSheet = false
    @State private var custom = ""

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Tap an activity to add it to what calms you. Use the heart for the ones you simply enjoy.")
                        .font(.title3).foregroundStyle(Theme.muted)
                    HStack {
                        TextField("Something else that calms you", text: $custom)
                            .padding(12).background(Theme.card, in: Capsule())
                            .submitLabel(.done).onSubmit(addCustom)
                        DoulaButton(title: "Add", action: addCustom).disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    LazyVGrid(columns: columns, spacing: 18) {
                        let inList = Set(library.calmList(recovery: model.snapshot?.recovery ?? [], found: model.calendarCalmers).map(\.activity.id))
                        let available = CalmingActivity.catalog.filter { !inList.contains($0.id) }
                        ForEach(available) { a in
                            ActivityCard(activity: a, caption: nil,
                                         menu: AnyView(Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(.white)),
                                         liked: library.isLiked(a), onLike: { library.toggleLike(a) })
                                .contentShape(Rectangle())
                                .onTapGesture { withAnimation { library.add(a) } }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityHint("Adds to the things that calm you")
                        }
                    }
                }
                .padding(20)
            }
            .doulaBackground()
            .navigationTitle("Activities")
            .toolbar { if isSheet { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } } }
        }
    }

    private func addCustom() { library.addCustom(custom); custom = "" }
}
