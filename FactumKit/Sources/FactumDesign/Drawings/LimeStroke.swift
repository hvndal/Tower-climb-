#if os(iOS) || os(watchOS)
import SwiftUI

extension GraphicsContext {
    /// A lime line with its static halo. The halo is painted as wider translucent strokes so it
    /// also appears on the watch and in exported images, where blur and shaders do not.
    mutating func strokeLime(_ path: Path, width: CGFloat, color: Color = .factumLime, opacity: Double = 1) {
        let halo: [(CGFloat, Double)] = [(width + 12, 0.07), (width + 7, 0.12), (width + 3, 0.2)]
        for (lineWidth, alpha) in halo {
            stroke(path, with: .color(color.opacity(alpha * opacity)),
                   style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
        }
        stroke(path, with: .color(color.opacity(opacity)),
               style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    /// The white dot at the end of a line: where "you" are.
    func fillDot(at point: CGPoint, radius: CGFloat) {
        let rect = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
        fill(Path(ellipseIn: rect), with: .color(.white))
    }
}

extension Path {
    init(polyline points: [CGPoint], closed: Bool = false) {
        self.init()
        guard let first = points.first else { return }
        move(to: first)
        for point in points.dropFirst() { addLine(to: point) }
        if closed { closeSubpath() }
    }
}
#endif
