#if os(iOS) || os(watchOS)
import SwiftUI
#if os(iOS)
import AudioToolbox
#endif

/// The short sounds of the app. They follow the ringer switch and never interrupt music.
/// The watch uses its own haptics, which have sounds built in.
public enum FactumSound: String, CaseIterable, Sendable {
    case start, soon, hit, finish, reveal

    /// The `UserDefaults` key behind the Sounds switch in Settings. Unset means on.
    public static let enabledKey = "factum.sounds"

    @MainActor
    public func play() {
        #if os(iOS)
        guard UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true,
            let id = FactumSoundIDs.id(for: self)
        else { return }
        AudioServicesPlaySystemSound(id)
        #endif
    }
}

#if os(iOS)
/// Each file is registered once and kept.
@MainActor
private enum FactumSoundIDs {
    private static var ids: [FactumSound: SystemSoundID] = [:]

    static func id(for sound: FactumSound) -> SystemSoundID? {
        if let id = ids[sound] { return id }
        guard let url = Bundle.module.url(forResource: "factum-\(sound.rawValue)", withExtension: "wav") else {
            return nil
        }
        var id: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return nil }
        ids[sound] = id
        return id
    }
}
#endif

extension EnvironmentValues {
    /// The button is waiting for what it started.
    @Entry public var factumIsBusy = false
}

extension View {
    /// Shows a spinner in place of a Factum button's label and ignores taps while `busy`.
    public func factumBusy(_ busy: Bool) -> some View {
        environment(\.factumIsBusy, busy).allowsHitTesting(!busy)
    }

    /// A tap under the finger as the button goes down.
    public func factumPressHaptic(_ isPressed: Bool) -> some View {
        sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: isPressed) { _, pressed in pressed }
    }
}

/// For buttons that draw themselves: they dip and tap back when pressed.
public struct FactumPressStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        PressBody(configuration: configuration)
    }

    private struct PressBody: View {
        let configuration: ButtonStyleConfiguration
        @FactumEffects private var effects

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed && effects.movesContent ? 0.96 : 1)
                .opacity(configuration.isPressed ? 0.8 : 1)
                .animation(.smooth(duration: 0.14), value: configuration.isPressed)
                .factumPressHaptic(configuration.isPressed)
        }
    }
}

/// The screen while the app is reading what it stored: the mark inside a turning lime arc.
public struct FactumLoadingView: View {
    @State private var turning = false
    /// A fast launch shows the mark alone.
    @State private var isSlow = false
    @FactumEffects private var effects

    public init() {}

    public var body: some View {
        ZStack {
            Color.factumInk.ignoresSafeArea()
            ZStack {
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 3)
                Circle()
                    .opacity(isSlow && effects.animatesDrawings ? 1 : 0)
                    .trim(from: 0, to: 0.28)
                    .stroke(Color.factumLime, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .animation(turning ? .linear(duration: 0.9).repeatForever(autoreverses: false) : nil) {
                        $0.rotationEffect(.degrees(turning ? 360 : 0))
                    }
                FactumLogo(.markOnDark, decorative: true).padding(22)
            }
            .frame(width: 112, height: 112)
            // Without motion the arc would look frozen, so the system's indicator stands in.
            .overlay(alignment: .bottom) {
                if isSlow, !effects.animatesDrawings {
                    ProgressView().tint(Color.factumLime).offset(y: 40)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Factum"))
        .accessibilityAddTraits(.updatesFrequently)
        .onAppear { turning = effects.animatesDrawings }
        .task {
            try? await Task.sleep(for: .milliseconds(200))
            isSlow = true
        }
    }
}

/// A band of light crossing a placeholder while its picture loads.
public struct FactumShimmer: View {
    @State private var across = false
    @State private var isSlow = false
    @FactumEffects private var effects

    public init() {}

    public var body: some View {
        GeometryReader { proxy in
            LinearGradient(colors: [.clear, .white.opacity(0.12), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: proxy.size.width * 0.6)
                .animation(across ? .linear(duration: 1.1).repeatForever(autoreverses: false) : nil) {
                    $0.offset(x: across ? proxy.size.width : -proxy.size.width * 0.6)
                }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // A picture that is already cached arrives before this shows.
        .opacity(isSlow && effects.animatesDrawings ? 1 : 0)
        .onAppear { across = effects.animatesDrawings }
        .task {
            try? await Task.sleep(for: .milliseconds(200))
            isSlow = true
        }
    }
}

/// A very slow push into a photo and back, so a still picture breathes. Off with Reduce Motion, Low
/// Power Mode, in exports, and under the UI tests, which wait for the screen to come to rest.
private struct DriftEffect: ViewModifier {
    let isOn: Bool
    @State private var isIn = false
    @FactumEffects private var effects

    private static let isTesting = ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("-factum.") }

    init(isOn: Bool) {
        self.isOn = isOn
    }

    func body(content: Content) -> some View {
        content
            // Scoped, so no layout change is ever caught up in the repeating animation.
            .animation(isIn ? .easeInOut(duration: 14).repeatForever(autoreverses: true) : nil) {
                $0.scaleEffect(isIn ? 1.08 : 1)
            }
            .onAppear { isIn = isOn && effects.animatesDrawings && !Self.isTesting }
    }
}

extension View {
    public func factumDrift(_ isOn: Bool = true) -> some View { modifier(DriftEffect(isOn: isOn)) }
}
#endif
