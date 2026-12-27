#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import Testing

@testable import FactumDesign

@Suite struct LogoTraceTests {
    /// The artwork in the brief, found from this file.
    private func artwork() throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<4 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent("brief/logo/logo/mark-on-dark.svg"), encoding: .utf8)
    }

    @Test func pathDataIsTheArtworks() throws {
        let svg = try artwork()
        let fills: [LogoTrace.Layer: String] = [
            .shadow5: "#0F3F33", .shadow3: "#347A35", .shadow1: "#93D030", .runner: "#C6FF3D",
        ]
        for layer in LogoTrace.Layer.allCases {
            let fill = try #require(fills[layer])
            #expect(svg.contains("fill=\"\(fill)\" d=\"\(layer.data)\""), "\(layer)")
        }
        #expect(svg.contains("viewBox=\"-500 90 1430 840\""))
        #expect(LogoTrace.viewBox == CGRect(x: -500, y: 90, width: 1430, height: 840))
    }

    @Test func everyOutlineIsOneClosedRunOfCurves() {
        let curves: [LogoTrace.Layer: Int] = [.shadow5: 70, .shadow3: 82, .shadow1: 123, .runner: 184]
        for layer in LogoTrace.Layer.allCases {
            let segments = LogoTrace.segments(layer.data)
            guard case .move = segments.first, case .close = segments.last else {
                Issue.record("\(layer) is not one closed outline")
                continue
            }
            let inner = segments.dropFirst().dropLast()
            var found = 0
            for segment in inner {
                switch segment {
                case .curve(let end, let first, let second):
                    found += 1
                    for point in [end, first, second] { #expect(LogoTrace.viewBox.contains(point)) }
                case .line(let end):
                    #expect(LogoTrace.viewBox.contains(end))
                case .move, .close:
                    Issue.record("\(layer) has a second subpath")
                }
            }
            #expect(found == curves[layer], "\(layer)")
        }
    }

    @Test func readsMovesLinesCurvesAndNegativeNumbers() {
        #expect(
            LogoTrace.segments("M1.5,-2C3,4 5,6 7,8-9,10 11,12 13,14L-1,-1Z") == [
                .move(CGPoint(x: 1.5, y: -2)),
                .curve(CGPoint(x: 7, y: 8), control1: CGPoint(x: 3, y: 4), control2: CGPoint(x: 5, y: 6)),
                .curve(CGPoint(x: 13, y: 14), control1: CGPoint(x: -9, y: 10), control2: CGPoint(x: 11, y: 12)),
                .line(CGPoint(x: -1, y: -1)),
                .close,
            ])
    }

    @Test func fitsAsScaledToFitDoes() {
        // A square slot, as on the loading screen: full width, centred.
        let fit = LogoTrace.fit(in: CGRect(x: 0, y: 0, width: 143, height: 143))
        #expect(abs(fit.scale - 0.1) < 1e-9)
        #expect(abs(fit.offset.x - 50) < 1e-9)
        #expect(abs(fit.offset.y - (71.5 - 510 * 0.1)) < 1e-9)
    }

    @Test func aQuickLoadShowsTheLogoAlone() {
        for time in [0, 0.1, LogoTrace.delay - 0.001] {
            #expect(LogoTrace.opacities(at: time) == (1, 0))
            #expect(LogoTrace.pulse(at: time) == 1)
            for layer in LogoTrace.Layer.allCases { #expect(LogoTrace.drawn(layer, at: time) == 0) }
        }
    }

    @Test func theLoopTracesThenHandsOverToTheLogo() {
        let start = LogoTrace.delay
        // Half way through the first turn the lines are on screen, the runner ahead of the shadows.
        let middle = start + 0.45
        #expect(LogoTrace.opacities(at: middle) == (LogoTrace.ghost, 1))
        #expect(LogoTrace.drawn(.runner, at: middle) > LogoTrace.drawn(.shadow1, at: middle))
        #expect(LogoTrace.drawn(.shadow1, at: middle) > LogoTrace.drawn(.shadow5, at: middle))
        // Every outline is complete before the logo comes back.
        for layer in LogoTrace.Layer.allCases { #expect(LogoTrace.drawn(layer, at: start + 0.95) == 1) }
        let end = LogoTrace.opacities(at: start + LogoTrace.period - 0.05)
        #expect(end.logo == 1 && end.lines == 0)
        // No jump anywhere, including where one turn ends and the next begins.
        var last = LogoTrace.opacities(at: 0)
        for time in stride(from: 0.0, through: 3 * LogoTrace.period, by: 0.001) {
            let now = LogoTrace.opacities(at: time)
            #expect(abs(now.logo - last.logo) < 0.02)
            // The lines return at full strength only while nothing of them is drawn.
            let drawn = LogoTrace.Layer.allCases.map { LogoTrace.drawn($0, at: time) }
            #expect(abs(now.lines - last.lines) < 0.02 || drawn.allSatisfy { $0 == 0 })
            last = now
        }
    }
}

@Suite struct FeedbackMathTests {
    @Test func shakeStartsAndEndsAtRest() {
        for phase in [0.0, 1.0] {
            #expect(abs(Shake.offset(at: phase)) < 1e-9)
            #expect(abs(Shake.opacity(at: phase) - 1) < 1e-9)
        }
        for phase in stride(from: 0.0, through: 1.0, by: 0.01) {
            #expect(abs(Shake.offset(at: phase)) <= 1)
            #expect((0.4...1).contains(Shake.opacity(at: phase)))
        }
    }

    @Test func loaderBarsPulseInTurn() {
        for time in stride(from: 0.0, through: 2.0, by: 0.01) {
            #expect((0...1).contains(LoaderPulse.level(bar: 0, at: time)))
        }
        #expect(abs(LoaderPulse.level(bar: 0, at: 0.45) - 1) < 1e-9)
        // The second bar reaches the same strength a little later.
        #expect(abs(LoaderPulse.level(bar: 1, at: 0.45 + 0.18 * LoaderPulse.period) - 1) < 1e-9)
    }
}
