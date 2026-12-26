import Foundation

/// The one film grade: teal shadows, held highlights, lower saturation.
/// The Metal shader `factumFilmGrade` uses the same constants; keep them in step.
public enum FilmGrade {
    public static let saturation = 0.78
    public static let shadowTint = (red: -0.030, green: 0.020, blue: 0.035)
    public static let highlightKnee = 0.72
    public static let highlightSlope = 0.72
    public static let contrast = 1.08

    public static func apply(red: Double, green: Double, blue: Double) -> (red: Double, green: Double, blue: Double) {
        let luma = 0.2126 * red + 0.7152 * green + 0.0722 * blue
        var channels = [red, green, blue].map { luma + ($0 - luma) * saturation }
        channels = channels.map { ($0 - 0.45) * contrast + 0.45 }
        let shadow = 1 - smoothstep(0.0, 0.6, luma)
        channels[0] += shadowTint.red * shadow
        channels[1] += shadowTint.green * shadow
        channels[2] += shadowTint.blue * shadow
        channels = channels.map { value in
            let held = value > highlightKnee ? highlightKnee + (value - highlightKnee) * highlightSlope : value
            return min(max(held, 0), 1)
        }
        return (channels[0], channels[1], channels[2])
    }

    static func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
        let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
        return t * t * (3 - 2 * t)
    }

    /// RGBA Float32 cube for `CIColorCubeWithColorSpace`, red changing fastest.
    public static func colorCube(dimension: Int) -> [Float] {
        let n = max(2, dimension)
        var data = [Float]()
        data.reserveCapacity(n * n * n * 4)
        for b in 0..<n {
            for g in 0..<n {
                for r in 0..<n {
                    let out = apply(
                        red: Double(r) / Double(n - 1),
                        green: Double(g) / Double(n - 1),
                        blue: Double(b) / Double(n - 1)
                    )
                    data.append(Float(out.red))
                    data.append(Float(out.green))
                    data.append(Float(out.blue))
                    data.append(1)
                }
            }
        }
        return data
    }
}
