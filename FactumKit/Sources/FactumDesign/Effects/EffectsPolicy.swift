/// Which motion and material effects may run, from the accessibility and power settings.
public struct EffectsPolicy: Hashable, Sendable {
    public enum Reveal: Hashable, Sendable {
        /// The signature dawn sweep (Metal).
        case light
        /// A plain fade.
        case fade
        /// Already finished.
        case none
    }

    public var reduceMotion: Bool
    public var reduceTransparency: Bool
    public var increaseContrast: Bool
    public var lowPower: Bool
    /// Rendering to an image: shaders, glass and blur cannot be drawn.
    public var isExport: Bool
    /// Metal shaders exist (iPhone only).
    public var hasShaders: Bool

    public init(
        reduceMotion: Bool = false,
        reduceTransparency: Bool = false,
        increaseContrast: Bool = false,
        lowPower: Bool = false,
        isExport: Bool = false,
        hasShaders: Bool = true
    ) {
        self.reduceMotion = reduceMotion
        self.reduceTransparency = reduceTransparency
        self.increaseContrast = increaseContrast
        self.lowPower = lowPower
        self.isExport = isExport
        self.hasShaders = hasShaders
    }

    public var animatesGrain: Bool { hasShaders && !reduceMotion && !lowPower && !isExport }
    public var speedBlur: Bool { hasShaders && !reduceMotion && !lowPower && !isExport }
    public var shaderGlow: Bool { hasShaders && !lowPower && !isExport && !reduceTransparency }
    public var shaderGrade: Bool { hasShaders && !isExport }
    public var usesGlass: Bool { !reduceTransparency && !isExport }
    public var countsUp: Bool { !reduceMotion && !isExport }
    public var movesContent: Bool { !reduceMotion && !isExport }
    /// Drawings race and move the camera. Off means they appear finished.
    public var animatesDrawings: Bool { !reduceMotion && !lowPower && !isExport }

    public var reveal: Reveal {
        if isExport { return .none }
        if reduceMotion || lowPower || !hasShaders { return .fade }
        return .light
    }
}
