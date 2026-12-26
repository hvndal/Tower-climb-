#if os(iOS) || os(watchOS)
import SwiftUI
#if os(iOS)
import FactumShaders

private var factumShaders: ShaderLibrary { ShaderLibrary.bundle(FactumShaderResources.bundle) }
#endif

extension View {
    /// Teal shadows, held highlights, lower saturation. Use on photos and drawings only.
    public func factumFilmGrade() -> some View { modifier(FilmGradeEffect()) }

    /// Very fine, slow grain. Off with Reduce Motion, in Low Power Mode and in exports.
    public func factumGrain(_ intensity: Double = 0.06) -> some View { modifier(GrainEffect(intensity: intensity)) }

    /// The reveal light: 0 is nearly black, 1 is fully lit. Animate `progress`.
    public func factumReveal(progress: Double) -> some View { modifier(RevealLightEffect(progress: progress)) }

    /// Gentle horizontal blur that follows pace (0...1). Apply to the live run photo, never to text.
    public func factumSpeedBlur(_ amount: Double) -> some View { modifier(SpeedBlurEffect(amount: amount)) }

    /// Soft bloom around a drawing. The drawings already paint a static halo, so without
    /// shaders (watch, Low Power Mode, exports) nothing is added.
    public func factumGlow(radius: CGFloat = 10, color: Color = .factumLime) -> some View {
        modifier(GlowEffect(radius: radius, color: color))
    }
}

struct FilmGradeEffect: ViewModifier {
    @FactumEffects private var effects

    func body(content: Content) -> some View {
        #if os(iOS)
        if effects.shaderGrade {
            content.colorEffect(factumShaders.factumFilmGrade())
        } else {
            fallback(content)
        }
        #else
        fallback(content)
        #endif
    }

    private func fallback(_ content: Content) -> some View {
        content.saturation(FilmGrade.saturation).contrast(FilmGrade.contrast)
    }
}

struct GrainEffect: ViewModifier {
    var intensity: Double
    @FactumEffects private var effects

    func body(content: Content) -> some View {
        #if os(iOS)
        if effects.animatesGrain {
            TimelineView(.animation(minimumInterval: 1.0 / 12.0)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 600)
                content.colorEffect(factumShaders.factumGrain(.float(time), .float(intensity)))
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

struct RevealLightEffect: ViewModifier, Animatable {
    var progress: Double
    @FactumEffects private var effects

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    init(progress: Double) {
        self.progress = progress
    }

    func body(content: Content) -> some View {
        let value = min(max(progress, 0), 1)
        switch effects.reveal {
        case .none:
            content
        case .fade:
            content.opacity(value)
        case .light:
            #if os(iOS)
            content.colorEffect(factumShaders.factumReveal(.boundingRect, .float(value)), isEnabled: value < 1)
            #else
            content.opacity(value)
            #endif
        }
    }
}

struct SpeedBlurEffect: ViewModifier {
    var amount: Double
    @FactumEffects private var effects
    private let maximumLength: CGFloat = 14

    func body(content: Content) -> some View {
        #if os(iOS)
        let length = maximumLength * CGFloat(min(max(amount, 0), 1))
        content.layerEffect(
            factumShaders.factumSpeedBlur(.float(length)),
            maxSampleOffset: CGSize(width: maximumLength, height: 0),
            isEnabled: effects.speedBlur && length > 0.5
        )
        #else
        content
        #endif
    }
}

struct GlowEffect: ViewModifier {
    var radius: CGFloat
    var color: Color
    @FactumEffects private var effects

    func body(content: Content) -> some View {
        #if os(iOS)
        content.layerEffect(
            factumShaders.factumGlow(.float(radius), .color(color)),
            maxSampleOffset: CGSize(width: radius, height: radius),
            isEnabled: effects.shaderGlow
        )
        #else
        content
        #endif
    }
}
#endif
