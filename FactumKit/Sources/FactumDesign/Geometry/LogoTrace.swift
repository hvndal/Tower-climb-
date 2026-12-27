import Foundation
#if canImport(CoreGraphics)
import CoreGraphics // CGFloat, CGPoint and friends on Apple platforms; Foundation has them on Linux.
#endif

/// The splash trace: four outlines of the mark, and when each is drawn.
enum LogoTrace {
    /// The viewBox of mark-on-dark.svg, so the trace lies exactly on the artwork.
    static let viewBox = CGRect(x: -500, y: 90, width: 1430, height: 840)

    /// Back to front, as in the artwork.
    enum Layer: CaseIterable, Sendable {
        case shadow5, shadow3, shadow1, runner

        var data: String {
            switch self {
            case .shadow5: LogoTraceData.shadow5
            case .shadow3: LogoTraceData.shadow3
            case .shadow1: LogoTraceData.shadow1
            case .runner: LogoTraceData.runner
            }
        }

        /// The runner leads; each shadow follows one step later.
        var place: Int {
            switch self {
            case .runner: 0
            case .shadow1: 1
            case .shadow3: 2
            case .shadow5: 3
            }
        }

        /// Of the lime line. The farthest greens of the artwork would be lost on ink.
        var opacity: Double { 1 - Double(place) * 0.25 }
    }

    enum Segment: Equatable, Sendable {
        case move(CGPoint)
        case line(CGPoint)
        case curve(CGPoint, control1: CGPoint, control2: CGPoint)
        case close
    }

    /// Reads SVG path data made of absolute M, L, C and Z, which is all the artwork uses.
    static func segments(_ data: String) -> [Segment] {
        var segments: [Segment] = []
        var command: UInt8 = 0
        var numbers: [Double] = []
        var number: [UInt8] = []

        func point(_ index: Int) -> CGPoint { CGPoint(x: numbers[index], y: numbers[index + 1]) }

        func endNumber() {
            guard !number.isEmpty else { return }
            numbers.append(Double(String(decoding: number, as: UTF8.self)) ?? 0)
            number.removeAll(keepingCapacity: true)
            switch (command, numbers.count) {
            case (UInt8(ascii: "M"), 2):
                segments.append(.move(point(0)))
                // Further pairs after a move are lines.
                command = UInt8(ascii: "L")
            case (UInt8(ascii: "L"), 2):
                segments.append(.line(point(0)))
            case (UInt8(ascii: "C"), 6):
                segments.append(.curve(point(4), control1: point(0), control2: point(2)))
            default:
                return
            }
            numbers.removeAll(keepingCapacity: true)
        }

        for byte in data.utf8 {
            switch byte {
            case UInt8(ascii: "0")...UInt8(ascii: "9"), UInt8(ascii: "."):
                number.append(byte)
            case UInt8(ascii: "-"):
                endNumber()
                number.append(byte)
            case UInt8(ascii: "M"), UInt8(ascii: "L"), UInt8(ascii: "C"), UInt8(ascii: "Z"):
                endNumber()
                command = byte
                if byte == UInt8(ascii: "Z") { segments.append(.close) }
            default:
                endNumber()
            }
        }
        endNumber()
        return segments
    }

    /// Where the viewBox lands in `rect`: aspect fitted and centred, as `scaledToFit` places the artwork.
    /// A point `p` of the outlines is drawn at `p * scale + offset`.
    static func fit(in rect: CGRect) -> (scale: CGFloat, offset: CGPoint) {
        let scale = min(rect.width / viewBox.width, rect.height / viewBox.height)
        return (scale, CGPoint(x: rect.midX - viewBox.midX * scale, y: rect.midY - viewBox.midY * scale))
    }

    // MARK: Timing

    /// A fast launch shows the mark alone for this long.
    static let delay = 0.2
    static let period = 1.4
    /// What stays of the artwork under the trace, so the screen is never empty.
    static let ghost = 0.2

    /// Opacity of the real logo and of the lines under it, `elapsed` seconds after the view appeared.
    /// Each turn starts on the logo, which dims to a ghost as the lines draw, and ends on the logo again.
    static func opacities(at elapsed: Double) -> (logo: Double, lines: Double) {
        guard elapsed >= delay else { return (1, 0) }
        let time = turn(at: elapsed)
        if time < 0.35 { return (1 - (1 - ghost) * time / 0.35, 1) }
        let back = unit((time - 0.95) / 0.25)
        return (ghost + (1 - ghost) * back, 1 - back)
    }

    /// How much of `layer`'s outline is drawn, 0...1.
    static func drawn(_ layer: Layer, at elapsed: Double) -> Double {
        guard elapsed >= delay else { return 0 }
        let x = unit((turn(at: elapsed) - 0.05 - Double(layer.place) * 0.06) / 0.7)
        // Smooth at both ends.
        return x * x * (3 - 2 * x)
    }

    /// Without movement the logo stays and only breathes.
    static func pulse(at elapsed: Double) -> Double {
        guard elapsed >= delay else { return 1 }
        return 0.75 + 0.25 * cos(turn(at: elapsed) / period * 2 * .pi)
    }

    private static func turn(at elapsed: Double) -> Double {
        (elapsed - delay).truncatingRemainder(dividingBy: period)
    }

    private static func unit(_ x: Double) -> Double { min(max(x, 0), 1) }
}
