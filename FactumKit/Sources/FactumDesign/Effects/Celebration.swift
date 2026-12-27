#if os(iOS) || os(watchOS)
import SwiftUI

/// A burst of confetti and a cheer, once, when something was reached. It removes itself, never takes
/// a touch, and with Reduce Motion or Low Power Mode shows the cheer alone.
public struct CelebrationOverlay: View {
    private let cheer: String
    @State private var startedAt: Date?
    @State private var isOver = false
    @FactumEffects private var effects

    private static let seconds = 2.8

    public init(cheer: String) {
        self.cheer = cheer
    }

    public var body: some View {
        ZStack(alignment: .top) {
            if !isOver {
                if effects.animatesDrawings, let startedAt {
                    TimelineView(.animation) { timeline in
                        Canvas { context, size in
                            Self.draw(context, size: size, at: timeline.date.timeIntervalSince(startedAt))
                        }
                    }
                    .ignoresSafeArea()
                }
                Text(cheer)
                    .font(.system(.largeTitle, design: .rounded).weight(.black))
                    .foregroundStyle(Color.factumTextOnLime)
                    .padding(.horizontal, 22)
                    .padding(.vertical, 10)
                    .background(Color.factumLime, in: .capsule)
                    .shadow(color: Color.factumLime.opacity(0.5), radius: 18)
                    .scaleEffect(startedAt == nil && effects.movesContent ? 0.3 : 1)
                    .rotationEffect(.degrees(effects.movesContent ? -4 : 0))
                    .padding(.top, 72)
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .transition(.opacity)
        .task {
            withAnimation(effects.movesContent ? .spring(duration: 0.5, bounce: 0.55) : .linear(duration: 0.2)) {
                startedAt = .now
            }
            try? await Task.sleep(for: .seconds(Self.seconds))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.3)) { isOver = true }
        }
    }

    /// Pieces thrown from a third of the way down, falling under their own weight. Placed by their
    /// number, so every run looks the same and nothing is stored.
    private static func draw(_ context: GraphicsContext, size: CGSize, at time: Double) {
        let colours: [Color] = [.factumLime, .white, Color(red: 0.25, green: 0.85, blue: 0.85), Color(red: 1, green: 0.55, blue: 0.2)]
        let fade = min(1, max(0, (seconds - time) / 0.7))
        for piece in 0..<110 {
            func spread(_ salt: Double) -> Double {
                let value = sin(Double(piece) * 12.9898 + salt) * 43758.5453
                return value - value.rounded(.down)
            }
            let angle = -Double.pi / 2 + (spread(1) - 0.5) * 2.4
            let speed = 260 + spread(2) * 620
            let drag = (1 - exp(-1.6 * time)) / 1.6
            let x = size.width / 2 + cos(angle) * speed * drag + sin(time * 4 + Double(piece)) * 8
            let y = size.height * 0.36 + sin(angle) * speed * drag + 170 * time * time
            var copy = context
            copy.opacity = fade
            copy.translateBy(x: x, y: y)
            copy.rotate(by: .radians(time * (spread(3) - 0.5) * 16))
            let width = 6 + spread(4) * 6
            copy.fill(
                Path(roundedRect: CGRect(x: -width / 2, y: -3, width: width, height: 6 + spread(5) * 5), cornerRadius: 2),
                with: .color(colours[piece % colours.count]))
        }
    }
}
#endif
