import SwiftUI

/// Browse activity types and add the ones that calm you, or type your own.
struct ActivitiesView: View {
    @Environment(ActivityLibrary.self) private var library
    @Environment(\.dismiss) private var dismiss
    var isSheet = false
    @State private var custom = ""

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Find what helps you unwind. Add it, and Doula will make room for it.")
                        .font(.title3).foregroundStyle(Theme.muted)
                    HStack {
                        TextField("Something else that calms you", text: $custom)
                            .padding(12).background(Theme.card, in: Capsule())
                            .submitLabel(.done).onSubmit(addCustom)
                        DoulaButton(title: "Add", action: addCustom).disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(library.added.filter(\.custom) + CalmingActivity.catalog) { a in
                            Button { toggle(a) } label: {
                                ActivityCard(activity: a, caption: library.contains(a) ? "In your list" : nil,
                                             menu: AnyView(Image(systemName: library.contains(a) ? "checkmark.circle.fill" : "plus.circle")
                                                .font(.title3).foregroundStyle(library.contains(a) ? Theme.moss : Theme.umber)))
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(library.contains(a) ? "Removes from your list" : "Adds to your list")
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

    private func toggle(_ a: CalmingActivity) { library.contains(a) ? library.remove(a) : library.add(a) }
    private func addCustom() { library.addCustom(custom); custom = "" }
}
