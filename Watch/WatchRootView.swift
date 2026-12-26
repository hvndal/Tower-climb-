import FactumCore
import FactumDesign
import SwiftUI

/// Placeholder. The Watch owner replaces this.
struct WatchRootView: View {
    var body: some View {
        VStack(spacing: 8) {
            Text(verbatim: "Factum")
                .font(.headline)
                .foregroundStyle(Color.factumLime)
            Text(L10n.string("watch.placeholder"))
                .font(.footnote)
                .multilineTextAlignment(.center)
        }
    }
}
