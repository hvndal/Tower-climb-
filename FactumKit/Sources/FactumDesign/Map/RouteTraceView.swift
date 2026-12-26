#if os(iOS) || os(watchOS)
import FactumCore
import SwiftUI

/// The route as a plain line, for share images (a live map cannot be rendered to an image).
public struct RouteTraceView: View {
    private let points: [RoutePoint]

    public init(_ points: [RoutePoint]) {
        self.points = points
    }

    public var body: some View {
        Canvas { context, size in
            let path = RouteProjection.points(points, in: size)
            guard let last = path.last else { return }
            context.stroke(Path(polyline: path), with: .color(.white),
                           style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
            let rect = CGRect(x: last.x - 9, y: last.y - 9, width: 18, height: 18)
            context.fill(Path(ellipseIn: rect), with: .color(.factumLime))
            context.stroke(Path(ellipseIn: rect), with: .color(.factumInk), lineWidth: 3)
        }
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }
}
#endif
