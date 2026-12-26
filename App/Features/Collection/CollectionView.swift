import FactumCore
import FactumDesign
import SwiftUI

/// Placeholder. The Collection and Settings owner replaces this.
struct CollectionView: View {
    var body: some View {
        ZStack {
            Color.factumInk.ignoresSafeArea()
            Text(L10n.string("collection.empty"))
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color.factumTextPrimary)
                .padding(.horizontal, Metrics.textMargin)
                .accessibilityIdentifier("collection.empty")
        }
    }
}
