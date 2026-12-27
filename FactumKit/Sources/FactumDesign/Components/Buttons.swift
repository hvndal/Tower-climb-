#if os(iOS) || os(watchOS)
import SwiftUI

/// The one solid lime button on a screen. 60 pt, continuous capsule, near-black text.
public struct LimeButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        LimeButtonBody(configuration: configuration)
    }
}

/// A view of its own so the environment is read reliably.
private struct LimeButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.factumIsBusy) private var isBusy
    @FactumEffects private var effects

    var body: some View {
        configuration.label
            .opacity(isBusy ? 0 : 1)
            .overlay { if isBusy { FactumLoader().transition(.opacity) } }
            .animation(Motion.fade, value: isBusy)
            .font(.body.weight(.bold))
            .foregroundStyle(Color.factumTextOnLime)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight)
            .background(Color.factumLime, in: .capsule)
            .contentShape(.capsule)
            .opacity(isEnabled || isBusy ? (configuration.isPressed ? 0.85 : 1) : 0.45)
            .scaleEffect(configuration.isPressed && effects.movesContent ? Motion.pressScale : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
            .factumPressHaptic(configuration.isPressed)
    }
}

/// Glass with Reduce Transparency and export fallbacks: a solid ink-teal fill.
struct FactumGlass<S: Shape>: ViewModifier {
    let shape: S
    var interactive = true
    @FactumEffects private var effects

    func body(content: Content) -> some View {
        if effects.usesGlass {
            content.glassEffect(.regular.interactive(interactive), in: shape)
        } else {
            content.background(Color.factumDeepTeal, in: shape)
        }
    }
}

extension View {
    /// Glass for the floating layer only (bars and buttons over photos).
    public func factumGlass(in shape: some Shape, interactive: Bool = true) -> some View {
        modifier(FactumGlass(shape: shape, interactive: interactive))
    }
}

/// The secondary action under a lime button.
public struct GlassSecondaryButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        GlassSecondaryBody(configuration: configuration)
    }
}

private struct GlassSecondaryBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.factumIsBusy) private var isBusy
    @FactumEffects private var effects

    var body: some View {
        configuration.label
            .opacity(isBusy ? 0 : 1)
            .overlay { if isBusy { FactumLoader().transition(.opacity) } }
            .animation(Motion.fade, value: isBusy)
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.factumTextPrimary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: Metrics.buttonHeight)
            .contentShape(.capsule)
            .factumGlass(in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed && effects.movesContent ? Motion.pressScale : 1)
            .animation(Motion.snappy, value: configuration.isPressed)
            .factumPressHaptic(configuration.isPressed)
    }
}

extension ButtonStyle where Self == LimeButtonStyle {
    public static var factumLime: LimeButtonStyle { LimeButtonStyle() }
}

extension ButtonStyle where Self == GlassSecondaryButtonStyle {
    public static var factumGlassSecondary: GlassSecondaryButtonStyle { GlassSecondaryButtonStyle() }
}

/// The small round glass button for close and share: 36 pt drawn, 44 pt touch target.
public struct GlassCircleButton: View {
    private let systemImage: String
    private let label: String
    private let action: () -> Void

    /// `label` is the localized VoiceOver name.
    public init(systemImage: String, label: String, action: @escaping () -> Void) {
        self.systemImage = systemImage
        self.label = label
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .contentTransition(.symbolEffect(.replace))
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.factumTextPrimary)
                .frame(width: Metrics.circleButton, height: Metrics.circleButton)
                .factumGlass(in: Circle())
                .frame(width: Metrics.minimumHitTarget, height: Metrics.minimumHitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(FactumPressStyle())
        .accessibilityLabel(Text(label))
    }
}

/// One action of the last recap card's bar. The lime one is the main action.
public struct ShareBarItem: View {
    private let title: String
    private let systemImage: String
    private let isPrimary: Bool
    private let action: () -> Void

    public init(title: String, systemImage: String, isPrimary: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.isPrimary = isPrimary
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: systemImage)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(isPrimary ? Color.factumTextOnLime : Color.factumTextPrimary)
                    .frame(width: Metrics.shareBarCircle, height: Metrics.shareBarCircle)
                    .background(isPrimary ? Color.factumLime : Color.white.opacity(0.16), in: .circle)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.factumTextPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, minHeight: Metrics.minimumHitTarget)
            .contentShape(.rect)
        }
        .buttonStyle(FactumPressStyle())
        // Like a tab bar: larger labels would break inside words. A long press shows them large.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityShowsLargeContentViewer {
            Label(title, systemImage: systemImage)
        }
    }
}

/// The floating glass bar that holds `ShareBarItem`s.
public struct ShareBar<Content: View>: View {
    private let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        HStack(alignment: .top, spacing: 0) { content }
            .padding(.vertical, 16)
            .padding(.horizontal, 6)
            .frame(minHeight: Metrics.shareBarHeight)
            .factumGlass(in: RoundedRectangle(cornerRadius: Metrics.shareBarCornerRadius, style: .continuous),
                         interactive: false)
    }
}

#Preview("Buttons") {
    VStack(spacing: 12) {
        Button("Connect Apple Health") {}.buttonStyle(.factumLime)
        Button("See it with example numbers") {}.buttonStyle(.factumGlassSecondary)
        HStack {
            GlassCircleButton(systemImage: "square.and.arrow.up", label: "Share") {}
            GlassCircleButton(systemImage: "xmark", label: "Close") {}
        }
        ShareBar {
            ShareBarItem(title: "Share", systemImage: "square.and.arrow.up", isPrimary: true) {}
            ShareBarItem(title: "Save", systemImage: "arrow.down.to.line") {}
            ShareBarItem(title: "Edit", systemImage: "slider.horizontal.3") {}
        }
    }
    .padding(Metrics.buttonMargin)
    .background(Color.factumDeepTeal)
}
#endif
