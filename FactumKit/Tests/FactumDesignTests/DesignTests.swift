#if canImport(CoreGraphics)
import CoreGraphics
#endif
import FactumCore
import Foundation
import Testing

@testable import FactumDesign

@Suite struct TypographyTests {
    @Test func scriptsPickTheRightFace() {
        #expect(ScriptProfile.of("You almost circled the Colosseum ten times.") == .archivo)
        #expect(ScriptProfile.of("Bạn đã leo 16 tầng.") == .archivo)
        #expect(ScriptProfile.of("Zażółć gęślą jaźń — 5,2 km") == .archivo)
        #expect(ScriptProfile.of("Ты поднялся на 16 этажей.") == .systemWide)
        #expect(ScriptProfile.of("Ανέβηκες 16 ορόφους.") == .systemWide)
        #expect(ScriptProfile.of("コロッセオを9周半。") == .cjk)
        #expect(ScriptProfile.of("你绕了斗兽场 9 圈") == .cjk)
        #expect(ScriptProfile.of("콜로세움 9바퀴") == .cjk)
        #expect(ScriptProfile.of("טיפסת 16 קומות") == .rightToLeft)
        #expect(ScriptProfile.of("صعدت 16 طابقًا") == .rightToLeft)
        #expect(ScriptProfile.of("आप 16 मंज़िल चढ़े") == .tall)
        #expect(ScriptProfile.of("ਤੁਸੀਂ 16 ਮੰਜ਼ਿਲਾਂ ਚੜ੍ਹੇ") == .tall)
        #expect(ScriptProfile.of("คุณขึ้น 16 ชั้น") == .tall)
        // Invisible direction marks and narrow spaces do not change the face.
        #expect(ScriptProfile.of("5.2\u{202F}km\u{200E}") == .archivo)
    }

    @Test func joinedAndTallScriptsKeepSystemSpacing() {
        #expect(ScriptProfile.rightToLeft.allowsTracking == false)
        #expect(ScriptProfile.tall.lineHeight(for: .cardHeadline) == nil)
        #expect(ScriptProfile.rightToLeft.lineHeight(for: .cardHeadline) == nil)
        #expect(ScriptProfile.cjk.lineHeight(for: .cardHeadline) == 1.15)
        #expect(ScriptProfile.archivo.lineHeight(for: .cardHeadline) == 1)
    }

    @Test func highlightFindsTheLimePart() throws {
        let text = "You almost circled the Colosseum ten times."
        let range = try #require(HeadlineHighlight.range(in: text, highlight: "ten times."))
        #expect(String(text[range]) == "ten times.")
        #expect(HeadlineHighlight.range(in: text, highlight: nil) == nil)
        #expect(HeadlineHighlight.range(in: text, highlight: "Eiffel") == nil)
    }
}

@Suite struct ColorTests {
    @Test func textContrastIsAtLeastFourAndAHalf() {
        #expect(TokenColor.textPrimary.contrast(against: .ink) >= 4.5)
        #expect(TokenColor.textOnLime.contrast(against: .lime) >= 4.5)
        #expect(TokenColor.lime.contrast(against: .ink) >= 4.5)
        #expect(TokenColor.textPrimary.contrast(against: .deepTeal) >= 4.5)
    }

    @Test func filmGradeStaysInRangeAndTintsShadowsTeal() {
        for value in stride(from: 0.0, through: 1.0, by: 0.05) {
            let out = FilmGrade.apply(red: value, green: value, blue: value)
            #expect((0...1).contains(out.red) && (0...1).contains(out.green) && (0...1).contains(out.blue))
        }
        let shadow = FilmGrade.apply(red: 0.2, green: 0.2, blue: 0.2)
        #expect(shadow.blue > shadow.red)
        let white = FilmGrade.apply(red: 1, green: 1, blue: 1)
        #expect(white.red < 0.97)
        #expect(FilmGrade.colorCube(dimension: 4).count == 4 * 4 * 4 * 4)
    }
}

@Suite struct PolicyTests {
    @Test func reduceMotionStopsMovement() {
        let policy = EffectsPolicy(reduceMotion: true)
        #expect(!policy.animatesGrain && !policy.speedBlur && !policy.countsUp && !policy.movesContent)
        #expect(!policy.animatesDrawings)
        #expect(policy.reveal == .fade)
    }

    @Test func lowPowerAndTransparency() {
        let low = EffectsPolicy(lowPower: true)
        #expect(!low.animatesGrain && !low.speedBlur && !low.shaderGlow && !low.animatesDrawings)
        #expect(!EffectsPolicy(reduceTransparency: true).usesGlass)
    }

    @Test func exportUsesNoShadersOrGlass() {
        let export = EffectsPolicy(isExport: true)
        #expect(!export.shaderGrade && !export.shaderGlow && !export.usesGlass)
        #expect(export.reveal == .none)
    }

    @Test func normalPhone() {
        let policy = EffectsPolicy()
        #expect(policy.animatesGrain && policy.speedBlur && policy.usesGlass)
        #expect(policy.reveal == .light)
        #expect(EffectsPolicy(hasShaders: false).reveal == .fade)
    }
}

@Suite struct PhotoLayoutTests {
    @Test func aspectFillCoversAndFollowsFocalPoint() {
        let container = CGSize(width: 400, height: 800)
        let left = PhotoLayout.aspectFill(image: CGSize(width: 3000, height: 2000), container: container,
                                          focalPoint: FocalPoint(x: 0, y: 0.5))
        #expect(left.minX == 0 && left.height == 800 && left.width == 1200)
        let right = PhotoLayout.aspectFill(image: CGSize(width: 3000, height: 2000), container: container,
                                           focalPoint: FocalPoint(x: 1, y: 0.5))
        #expect(right.maxX == 400)
        let middle = PhotoLayout.aspectFill(image: CGSize(width: 3000, height: 2000), container: container)
        #expect(abs(middle.midX - 200) < 0.001)
        #expect(PhotoLayout.aspectFill(image: .zero, container: container) == .zero)
    }

    @Test func colosseumGeometryLoadsAndSitsWhereDesigned() throws {
        let geometry = try #require(HeroGeometry.load(photoID: "colosseum-from-above"))
        let container = CGSize(width: 393, height: 852)
        let frame = geometry.frame(in: container)
        let center = PhotoLayout.point(geometry.ring.center.cgPoint, in: frame)
        #expect(abs(center.x - 196.5) < 1)
        #expect(abs(center.y - 372.9) < 1)
        // 640 crop units at 0.268 pt each.
        #expect(abs(geometry.ring.radiusX * Double(frame.width) - 171.5) < 1)
        #expect(geometry.occluder.count > 10 && geometry.frontHidden.count > 10)
        #expect((geometry.occluder + geometry.frontHidden).allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) })
        #expect(HeroGeometry.load(photoID: "no-such-photo") == nil)
        let again = try HeroGeometry.decode(JSONEncoder().encode(geometry))
        #expect(again == geometry)
    }
}

@Suite struct LapRingTests {
    private func rings(_ laps: Double) -> LapRings {
        LapRings(laps: laps, center: CGPoint(x: 100, y: 100), radiusX: 100, radiusY: 30, step: 4)
    }

    @Test func wholeLapsCloseAndTheLastIsTrue() {
        let drawn = rings(9.5).rings()
        #expect(drawn.count == 10)
        #expect(drawn.dropLast().allSatisfy { $0.fraction == 1 && !$0.isNewest })
        #expect(abs((drawn.last?.fraction ?? 0) - 0.5) < 1e-9)
        #expect(drawn.last?.isNewest == true && drawn.last?.opacity == 1)
    }

    @Test func exactCountsAndProgress() {
        #expect(rings(10).rings().count == 10)
        #expect(rings(10).rings().last?.fraction == 1)
        #expect(rings(0).rings().isEmpty)
        #expect(rings(4).rings(progress: 0.5).count == 2)
        #expect(rings(.nan).count == 0)
        #expect(rings(5000).count == LapRings.maximumRings)
    }

    @Test func manyRingsAreSqueezedNotCut() {
        let drawn = rings(40).rings()
        #expect(drawn.count == 40)
        #expect((drawn.last?.radiusX ?? 0) <= 100 + 4 * 10 + 0.001)
    }

    @Test func startsAtTheFront() {
        let lap = rings(1)
        let ring = lap.rings()[0]
        let start = lap.point(on: ring, fraction: 0)
        #expect(abs(start.x - 100) < 1e-6 && abs(start.y - 130) < 1e-6)
        // A quarter lap later it is on the left: clockwise on screen.
        #expect(abs(lap.point(on: ring, fraction: 0.25).x - 0) < 1e-6)
    }
}

@Suite struct LineMathTests {
    @Test func acrossReturnsForEveryCrossing() {
        let legs = LineMath.across(crossings: 2.5, width: 100, baseline: 50, spacing: 10)
        #expect(legs.count == 3)
        #expect(legs[0].end.x == 100 && legs[1].end.x == 0 && legs[2].end.x == 50)
        #expect(legs[2].start.y == 30)
        let mirrored = LineMath.across(crossings: 0.25, width: 100, baseline: 0, mirrored: true)
        #expect(mirrored[0].start.x == 100 && mirrored[0].end.x == 75)
        #expect(LineMath.across(crossings: 0, width: 100, baseline: 0).isEmpty)
    }

    @Test func towardsStopsAtTheTrueShare() {
        #expect(LineMath.towards(fraction: 0.91, width: 100).end.x == 91)
        #expect(LineMath.towards(fraction: 2, width: 100).end.x == 100)
        #expect(LineMath.towards(fraction: 0.25, width: 100, mirrored: true).end.x == 75)
    }

    @Test func verticalScale() {
        #expect(LineMath.height(of: 0, maximum: 100, from: 200, to: 0) == 200)
        #expect(LineMath.height(of: 25, maximum: 100, from: 200, to: 0) == 150)
        #expect(LineMath.height(of: 500, maximum: 100, from: 200, to: 0) == 0)
    }

    @Test func loopClosesAndMirrors() {
        let loop = LineMath.Loop(size: CGSize(width: 337, height: 44))
        let start = loop.point(at: 0), end = loop.point(at: 1)
        #expect(abs(start.x - 190) < 0.001 && start.y == 3)
        #expect(abs(end.x - start.x) < 0.001 && abs(end.y - start.y) < 0.001)
        // Just before closing it is still short of the start, as in the design (x = 138).
        #expect(abs(loop.point(at: 0.9275).x - 138) < 3)
        let mirrored = LineMath.Loop(size: CGSize(width: 337, height: 44), mirrored: true)
        #expect(abs(mirrored.point(at: 0).x - 147) < 0.001)
        for i in 0...50 {
            let p = loop.point(at: Double(i) / 50)
            #expect((2.9...334.1).contains(p.x) && (2.9...41.1).contains(p.y))
        }
    }

    @Test func archesAndBarsStartAtZero() {
        var hours = Array(repeating: 0.0, count: 24)
        hours[7] = 100
        hours[18] = 200
        let columns = ChartMath.arches(values: hours, size: CGSize(width: 240, height: 100))
        #expect(columns.count == 2)
        #expect(columns[0].frame.height == 50 && columns[1].frame.height == 100 && columns[1].isPeak)
        #expect(columns[1].frame.maxY == 100)
        #expect(!columns[1].windows.isEmpty && columns[1].windows.allSatisfy { $0.top > columns[1].frame.minY })
        let mirrored = ChartMath.arches(values: hours, size: CGSize(width: 240, height: 100), mirrored: true)
        #expect(abs((mirrored[0].frame.midX + columns[0].frame.midX) - 240) < 0.001)
        #expect(ChartMath.arches(values: [0, 0], size: CGSize(width: 10, height: 10)).isEmpty)

        let bars = ChartMath.dayBarLengths(values: [9.6, 4.8, 0], width: 393)
        #expect(abs(bars[0] - 334) < 0.001 && abs(bars[1] - 167) < 0.001 && bars[2] == 0)
    }
}

@Suite struct MotionTests {
    @Test func almostGestureSlowsStopsAndHolds() {
        let gesture = AlmostGesture(target: 0.95)
        #expect(!gesture.reached)
        var previous = 0.0
        for i in 0...40 {
            let value = gesture.drawn(at: Double(i) * 0.1)
            #expect(value >= previous && value <= 1)
            previous = value
        }
        let half = gesture.drawn(at: gesture.raceDuration / 2)
        #expect(half > 0.85)
        #expect(gesture.phase(at: 0.1) == .racing)
        #expect(gesture.phase(at: gesture.raceDuration + 0.2) == .holding)
        #expect(gesture.phase(at: gesture.landingTime) == .landed)
        #expect(abs(gesture.landingTime - gesture.raceDuration - 0.5) < 1e-9)
        #expect(AlmostGesture(target: 1.0).reached)
        #expect(Motion.countUpDuration < 0.8)
        #expect(Motion.delay(forItem: 3) == 3 * 0.05)
    }
}

@Suite struct RouteTests {
    @Test func boundsAndProjection() throws {
        let route = [
            RoutePoint(latitude: 37.80, longitude: -122.48),
            RoutePoint(latitude: 37.82, longitude: -122.47),
        ]
        let bounds = try #require(RouteBounds(route))
        #expect(abs(bounds.centerLatitude - 37.81) < 1e-9)
        #expect(bounds.latitudeSpan > 0.02)
        #expect(RouteBounds([]) == nil)
        let points = RouteProjection.points(route, in: CGSize(width: 100, height: 100), inset: 10)
        #expect(points.count == 2)
        #expect(points.allSatisfy { (9.9...90.1).contains($0.x) && (9.9...90.1).contains($0.y) })
        // North is up.
        #expect(points[1].y < points[0].y)
    }

    @Test func dateLineDoesNotWrapTheWorld() throws {
        let bounds = try #require(RouteBounds([
            RoutePoint(latitude: 0, longitude: 179.999),
            RoutePoint(latitude: 0, longitude: -179.999),
        ]))
        #expect(bounds.longitudeSpan < 0.01)
        #expect(abs(abs(bounds.centerLongitude) - 180) < 0.01)
    }

    @Test func singlePointGetsAMinimumSpan() throws {
        let bounds = try #require(RouteBounds([RoutePoint(latitude: 1, longitude: 2)]))
        #expect(bounds.latitudeSpan == 0.003)
        #expect(RouteProjection.points([RoutePoint(latitude: 1, longitude: 2)],
                                       in: CGSize(width: 100, height: 100)) == [CGPoint(x: 50, y: 50)])
    }
}
