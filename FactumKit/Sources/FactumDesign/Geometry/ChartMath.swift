import Foundation
#if canImport(CoreGraphics)
import CoreGraphics // CGFloat, CGPoint and friends on Apple platforms; Foundation has them on Linux.
#endif

/// The hour columns (Colosseum arches) and day bars (bars of light).
public enum ChartMath {
    public struct Window: Hashable, Sendable {
        /// Center of the window.
        public var x: CGFloat
        /// Bottom edge.
        public var bottom: CGFloat
        public var width: CGFloat
        /// Height of the straight sides; a half circle sits on top.
        public var sides: CGFloat

        public var top: CGFloat { bottom - sides - width / 2 }
    }

    public struct Column: Hashable, Sendable {
        public var index: Int
        public var frame: CGRect
        public var windows: [Window]
        public var isPeak: Bool
    }

    /// One column per value, standing on `size.height`. Bars start at zero.
    public static func arches(values: [Double], size: CGSize, mirrored: Bool = false) -> [Column] {
        guard !values.isEmpty, size.width > 0, size.height > 0 else { return [] }
        let maximum = values.max() ?? 0
        guard maximum > 0 else { return [] }
        let peak = values.firstIndex(of: maximum)
        let slot = size.width / CGFloat(values.count)
        let gap = min(1.1, slot * 0.1)
        return values.enumerated().compactMap { index, value in
            guard value > 0 else { return nil }
            let height = CGFloat(value / maximum) * size.height
            let width = slot - gap * 2
            var x = CGFloat(index) * slot + gap
            if mirrored { x = size.width - x - width }
            let frame = CGRect(x: x, y: size.height - height, width: width, height: height)
            var windows: [Window] = []
            var row = 0
            while CGFloat(row) * 22 + 17 < height {
                windows.append(Window(
                    x: frame.midX,
                    bottom: size.height - 3 - CGFloat(row) * 22,
                    width: width * 0.5,
                    sides: 9
                ))
                row += 1
            }
            return Column(index: index, frame: frame, windows: windows, isPeak: index == peak)
        }
    }

    /// Lengths of the day bars. Bars start at zero; the longest is 334 of 393 pt wide.
    public static func dayBarLengths(values: [Double], width: CGFloat) -> [CGFloat] {
        let maximum = values.max() ?? 0
        let full = width * 334 / 393
        return values.map { value in
            guard maximum > 0, value > 0 else { return 0 }
            return CGFloat(value / maximum) * full
        }
    }
}
