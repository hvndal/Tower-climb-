#if os(iOS) || os(watchOS)
import CoreGraphics // CGPoint in a public default argument.
import FactumCore
import SwiftUI

/// The ink fade over a photo. Shares are of the card height.
public struct BackdropFade: Hashable, Sendable {
    /// Ink opacity at the very top.
    public var topShade: Double
    /// The photo is clear from 26% down to here.
    public var clearUntil: Double
    /// The ink is almost solid from here.
    public var solidFrom: Double
    public var bottomOpacity: Double

    public init(topShade: Double, clearUntil: Double, solidFrom: Double, bottomOpacity: Double = 0.93) {
        self.topShade = topShade
        self.clearUntil = clearUntil
        self.solidFrom = solidFrom
        self.bottomOpacity = bottomOpacity
    }

    /// Recap and reveal cards.
    public static let card = BackdropFade(topShade: 0.72, clearUntil: 0.40, solidFrom: 0.74)
    /// Text sits higher up, so the fade starts earlier.
    public static let tall = BackdropFade(topShade: 0.72, clearUntil: 0.30, solidFrom: 0.66)
    /// Onboarding and other screens with a headline and two buttons.
    public static let onboarding = BackdropFade(topShade: 0.55, clearUntil: 0.44, solidFrom: 0.84, bottomOpacity: 0.94)

    var stops: [Gradient.Stop] {
        let ink = Color.factumInk
        let clear = max(clearUntil, 0.27)
        let solid = min(max(solidFrom, clear + 0.01), 0.99)
        return [
            .init(color: ink.opacity(topShade), location: 0),
            .init(color: ink.opacity(0), location: 0.26),
            .init(color: ink.opacity(0), location: clear),
            .init(color: ink.opacity(bottomOpacity), location: solid),
            .init(color: ink, location: max(0.92, solid)),
            .init(color: ink, location: 1),
        ]
    }
}

/// Shades the top of a card so white text keeps 4.5:1, then fades the lower part to ink.
public struct InkFade: View {
    private let fade: BackdropFade
    @FactumEffects private var effects

    public init(_ fade: BackdropFade = .card) {
        self.fade = fade
    }

    public var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(stops: fade.stops, startPoint: .top, endPoint: .bottom)
            LinearGradient(
                stops: [
                    .init(color: .factumInk.opacity(0.72), location: 0),
                    .init(color: .factumInk.opacity(0.62), location: 0.5),
                    .init(color: .factumInk.opacity(0), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: Metrics.topShadeHeight)
            if effects.increaseContrast {
                Color.factumInk.opacity(0.25)
            }
        }
        .allowsHitTesting(false)
    }
}

/// Full-bleed photo, aspect filled around its focal point, graded and faded to ink.
/// Never mirrored.
public struct PhotoBackdrop: View {
    private let image: Image
    private let imageSize: CGSize
    private let focalPoint: FocalPoint
    private let anchor: CGPoint
    private let zoom: CGFloat
    private let fade: BackdropFade
    private let graded: Bool
    private let reveal: Double
    private let speed: Double
    private let drifts: Bool

    /// - Parameters:
    ///   - imageSize: Pixel or point size of `image`, needed to place the focal point.
    ///   - anchor: Where in the container the focal point should sit, keeping faces and landmarks
    ///     clear of the Dynamic Island and the text.
    ///   - reveal: 0...1 for the reveal light.
    ///   - speed: 0...1 speed blur for the live run.
    ///   - drifts: Slow movement. Leave off when something is drawn on top that must line up.
    public init(
        image: Image,
        imageSize: CGSize,
        focalPoint: FocalPoint = FocalPoint(),
        anchor: CGPoint = CGPoint(x: 0.5, y: 0.36),
        zoom: CGFloat = 1,
        fade: BackdropFade = .card,
        graded: Bool = true,
        reveal: Double = 1,
        speed: Double = 0,
        drifts: Bool = false
    ) {
        self.image = image
        self.imageSize = imageSize
        self.focalPoint = focalPoint
        self.anchor = anchor
        self.zoom = zoom
        self.fade = fade
        self.graded = graded
        self.reveal = reveal
        self.speed = speed
        self.drifts = drifts
    }

    public var body: some View {
        ZStack {
            Color.factumInk
            GeometryReader { proxy in
                let frame = PhotoLayout.aspectFill(
                    image: imageSize,
                    container: proxy.size,
                    focalPoint: focalPoint,
                    anchor: anchor,
                    zoom: zoom
                )
                treated(
                    image
                        .resizable()
                        .frame(width: frame.width, height: frame.height)
                )
                .factumReveal(progress: reveal)
                .factumSpeedBlur(speed)
                .factumDrift(drifts)
                .offset(x: frame.minX, y: frame.minY)
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
                .clipped()
            }
            InkFade(fade)
        }
        .factumGrain()
        .environment(\.layoutDirection, .leftToRight)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func treated(_ photo: some View) -> some View {
        if graded {
            photo.factumFilmGrade()
        } else {
            photo
        }
    }
}

/// The dark gradient used when a comparison has no photo.
public struct FactumGradientBackdrop: View {
    public init() {}

    public var body: some View {
        ZStack {
            Color.factumInk
            EllipticalGradient(
                colors: [Color(TokenColor(hex: 0x0F4650)), .factumInk],
                center: UnitPoint(x: 0.78, y: 0.4),
                startRadiusFraction: 0,
                endRadiusFraction: 0.7
            )
        }
        .factumGrain()
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

#Preview("Backdrop") {
    ZStack(alignment: .bottomLeading) {
        PhotoBackdrop(image: Image(systemName: "photo"), imageSize: CGSize(width: 4, height: 3))
        LimeHeadline("You topped Tokyo Tower.", highlight: "Tokyo Tower.")
            .padding(Metrics.textMargin)
    }
}
#endif
