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
    /// Shows `FactumLoader` in place of a Factum button's label and ignores taps while `busy`.
    public func factumBusy(_ busy: Bool) -> some View {
        environment(\.factumIsBusy, busy).allowsHitTesting(!busy)
    }

    /// A tap under the finger as the button goes down.
    public func factumPressHaptic(_ isPressed: Bool) -> some View {
        sensoryFeedback(FactumHaptic.tap.feedback, trigger: isPressed) { _, pressed in pressed }
    }

    /// Shakes sideways each time `trigger` changes, for an action that failed. Reduce Motion: a flash.
    public func factumShake(trigger: some Equatable & SendableMetatype, amplitude: CGFloat = 8) -> some View {
        modifier(ShakeEffect(trigger: trigger, amplitude: amplitude))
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
                .scaleEffect(configuration.isPressed && effects.movesContent ? Motion.smallPressScale : 1)
                .opacity(configuration.isPressed ? 0.8 : 1)
                .animation(Motion.snappy, value: configuration.isPressed)
                .factumPressHaptic(configuration.isPressed)
        }
    }
}

/// Loops wait out the UI tests, which wait for the screen to come to rest.
enum MotionUnderTest {
    static let isOn = ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("-factum.") }
}

private struct ShakeEffect<Trigger: Equatable & SendableMetatype>: ViewModifier {
    let trigger: Trigger
    let amplitude: CGFloat
    @FactumEffects private var effects

    init(trigger: Trigger, amplitude: CGFloat) {
        self.trigger = trigger
        self.amplitude = amplitude
    }

    func body(content: Content) -> some View {
        // Copies: the animator's closure may run off the main actor.
        let moves = effects.movesContent
        let amplitude = amplitude
        content.keyframeAnimator(initialValue: 0.0, trigger: trigger) { view, phase in
            view
                .offset(x: moves ? amplitude * CGFloat(Shake.offset(at: phase)) : 0)
                .opacity(moves ? 1 : Shake.opacity(at: phase))
        } keyframes: { _ in
            // The animator rests where the last shake ended, so each one starts over.
            MoveKeyframe(0.0)
            LinearKeyframe(1.0, duration: Shake.duration)
        }
    }
}

/// A band of light crossing a placeholder while its picture loads.
public struct FactumShimmer: View {
    @State private var across = false
    @State private var isSlow = false
    @FactumEffects private var effects
    private let peak: Double

    public init() {
        peak = 0.12
    }

    /// `peak` is the strength at the middle of the band: 1 when it is used as a mask.
    init(peak: Double) {
        self.peak = peak
    }

    private var runs: Bool { effects.animatesDrawings && !MotionUnderTest.isOn }

    public var body: some View {
        GeometryReader { proxy in
            LinearGradient(colors: [.clear, .white.opacity(peak), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: proxy.size.width * 0.6)
                .animation(across ? .linear(duration: 1.1).repeatForever(autoreverses: false) : nil) {
                    $0.offset(x: across ? proxy.size.width : -proxy.size.width * 0.6)
                }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // A picture that is already cached arrives before this shows.
        .opacity(isSlow && runs ? 1 : 0)
        .animation(Motion.fade, value: isSlow)
        .onAppear { across = runs }
        // Reduce Motion or Low Power Mode turned on or off while it is on screen.
        .onChange(of: runs) { _, runs in across = runs }
        .task {
            try? await Task.sleep(for: .milliseconds(200))
            isSlow = true
        }
    }
}

/// A very slow push into a photo and back, so a still picture breathes. Off with Reduce Motion, Low
/// Power Mode, in exports, and under the UI tests.
private struct DriftEffect: ViewModifier {
    let isOn: Bool
    @State private var isIn = false
    @FactumEffects private var effects

    init(isOn: Bool) {
        self.isOn = isOn
    }

    private var moves: Bool { isOn && effects.animatesDrawings && !MotionUnderTest.isOn }

    func body(content: Content) -> some View {
        content
            // Scoped, so no layout change is ever caught up in the repeating animation.
            .animation(isIn ? .easeInOut(duration: 14).repeatForever(autoreverses: true) : nil) {
                $0.scaleEffect(isIn ? 1.08 : 1)
            }
            .onAppear { isIn = moves }
            .onChange(of: moves) { _, moves in isIn = moves }
    }
}

extension View {
    public func factumDrift(_ isOn: Bool = true) -> some View { modifier(DriftEffect(isOn: isOn)) }
}
#endif
