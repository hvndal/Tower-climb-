// "What should we call you?" Asked once, before the first recap, with a skip.

import FactumCore
import FactumDesign
import SwiftUI
import UIKit

struct RecapNameView: View {
    /// The trimmed first name, or nil for "Skip".
    private let done: (String?) -> Void
    private let close: () -> Void
    @State private var name = ""
    @FocusState private var isTyping: Bool

    // Written out: Xcode 27's @State macro stops the compiler synthesizing this one.
    init(done: @escaping (String?) -> Void, close: @escaping () -> Void) {
        self.done = done
        self.close = close
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            FactumGradientBackdrop()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    LimeHeadline(L10n.string("recap.name.title"))
                        .fixedSize(horizontal: false, vertical: true)
                    DetailText(L10n.string("recap.name.detail"))
                    TextField(L10n.string("recap.name.field"), text: $name)
                        .font(.title3.weight(.semibold))
                        .textContentType(.givenName)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($isTyping)
                        .onSubmit { done(trimmed.isEmpty ? nil : trimmed) }
                        .padding(.horizontal, 18)
                        .frame(minHeight: 56)
                        .background(Color.white.opacity(0.12), in: .rect(cornerRadius: 18))
                        .padding(.vertical, 8)
                        .accessibilityIdentifier("recap.name.field")
                    Button(L10n.string("recap.name.continue")) { done(trimmed) }
                        .buttonStyle(.factumLime)
                        .disabled(trimmed.isEmpty)
                    Button(L10n.string("recap.name.skip")) { done(nil) }
                        .buttonStyle(.factumGlassSecondary)
                        .accessibilityIdentifier("recap.name.skip")
                }
                .padding(.horizontal, Metrics.buttonMargin)
                .padding(.vertical, 16)
            }
            .defaultScrollAnchor(.bottom)
            // It bounces even when everything fits, so that a drag can pull the keyboard down.
            .scrollDismissesKeyboard(.interactively)
            GlassCircleButton(systemImage: "xmark", label: L10n.string("recap.a11y.close"), action: close)
                .padding(.trailing, 16)
                .padding(.top, 8)
        }
        .onAppear { isTyping = true }
    }
}
