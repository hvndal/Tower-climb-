import FactumCore
import FactumDesign
import SwiftUI

/// Choosing a feat to run for. "Just go" stays the first choice.
struct GoTargetSheet: View {
    @Binding var selection: String?
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    // Written out: with Xcode 27's @State macro the memberwise initializer may not be synthesized.
    init(selection: Binding<String?>) {
        _selection = selection
    }

    private var options: [Feat] {
        let all = GoLogic.targetOptions(model.catalog.feats, wheelchair: model.usesWheelchair)
        guard !search.isEmpty else { return all }
        return all.filter { GoText.name($0.id).localizedStandardContains(search) }
    }

    var body: some View {
        NavigationStack {
            List {
                if search.isEmpty {
                    Section {
                        row(
                            id: nil, title: L10n.string("go.target.button.justGo"),
                            detail: L10n.string("go.target.justGo.detail"))
                    }
                }
                Section {
                    ForEach(options) { feat in
                        row(
                            id: feat.id, title: GoText.standaloneName(feat.id),
                            detail: FactumFormat.distance(feat.value, units: model.settings.units))
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .searchable(text: $search, prompt: Text(L10n.string("go.target.search")))
            .navigationTitle(Text(L10n.string("go.target.title")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.string("go.target.done")) { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func row(id: String?, title: String, detail: String) -> some View {
        Button {
            selection = id
            dismiss()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(Color.primary)
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
                Spacer(minLength: 0)
                if selection == id {
                    Image(systemName: "checkmark")
                        .foregroundStyle(Color.primary)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(selection == id ? .isSelected : [])
    }
}
