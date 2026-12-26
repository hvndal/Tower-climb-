#if os(iOS) || os(watchOS)
import Observation
import SwiftUI

extension EnvironmentValues {
    /// Set on views that are rendered to an image (share cards): no shaders, glass or animation.
    @Entry public var factumIsExport: Bool = false
}

/// Low Power Mode, observed.
@MainActor @Observable
final class PowerState {
    static let shared = PowerState()
    private(set) var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private init() {
        _ = NotificationCenter.default.addObserver(
            forName: Notification.Name.NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                PowerState.shared.isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        }
    }
}

/// Reads the accessibility, power and export settings as one `EffectsPolicy`.
///
///     @FactumEffects private var effects
@propertyWrapper @MainActor
public struct FactumEffects: DynamicProperty {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.factumIsExport) private var isExport

    public init() {}

    public var wrappedValue: EffectsPolicy {
        #if os(iOS)
        let shaders = true
        #else
        let shaders = false
        #endif
        return EffectsPolicy(
            reduceMotion: reduceMotion,
            reduceTransparency: reduceTransparency,
            increaseContrast: contrast == .increased,
            lowPower: PowerState.shared.isLowPower,
            isExport: isExport,
            hasShaders: shaders
        )
    }
}
#endif
