import FactumCore
import FactumDesign
import SwiftUI

/// Placeholder. The Go owner replaces this.
struct GoView: View {
    var body: some View {
        ZStack {
            Color.factumInk.ignoresSafeArea()
            VStack {
                Spacer()
                Button {
                } label: {
                    Text(L10n.string("go.start"))
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.factumTextOnLime)
                        .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight)
                        .background(Color.factumLime, in: .capsule)
                }
                .padding(.horizontal, Metrics.buttonMargin)
                .padding(.bottom, Metrics.buttonMargin)
                .accessibilityIdentifier("go.start")
            }
        }
    }
}
