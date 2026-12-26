#if (os(iOS) || os(watchOS)) && canImport(MapKit)
import FactumCore
import MapKit
import SwiftUI

extension RoutePoint {
    public var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}

extension RouteBounds {
    public var region: MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: centerLatitude, longitude: centerLongitude),
            span: MKCoordinateSpan(latitudeDelta: latitudeSpan, longitudeDelta: longitudeSpan)
        )
    }
}

/// The white route line: 6 pt, round caps.
public struct RouteLine: MapContent {
    private let points: [RoutePoint]

    public init(_ points: [RoutePoint]) {
        self.points = points
    }

    public var body: some MapContent {
        MapPolyline(coordinates: points.map(\.coordinate))
            .stroke(Color.white, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
    }
}

/// A feat passed on the route. The newest one is lime and larger.
public struct RoutePin: MapContent {
    private let point: RoutePoint
    private let label: String
    private let isNewest: Bool

    /// `label` is the localized feat name.
    public init(_ point: RoutePoint, label: String, isNewest: Bool = false) {
        self.point = point
        self.label = label
        self.isNewest = isNewest
    }

    public var body: some MapContent {
        Annotation(coordinate: point.coordinate, anchor: .center) {
            RoutePinDot(isNewest: isNewest)
                .overlay(alignment: .bottom) {
                    Text(label)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Color.white)
                        .shadow(color: Color(TokenColor.mapBackground), radius: 1)
                        .shadow(color: Color(TokenColor.mapBackground), radius: 3)
                        .fixedSize()
                        // Map labels stay small: larger ones cover each other and the route.
                        // VoiceOver reads the name either way.
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                        .offset(y: -20)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(label))
        } label: {
            Text(label)
        }
        .annotationTitles(.hidden)
    }
}

public struct RoutePinDot: View {
    private let isNewest: Bool

    public init(isNewest: Bool = false) {
        self.isNewest = isNewest
    }

    public var body: some View {
        let radius: CGFloat = isNewest ? 9 : 6.5
        Circle()
            .fill(isNewest ? Color.factumLime : Color.white)
            .stroke(Color.factumInk, lineWidth: 3)
            .frame(width: radius * 2, height: radius * 2)
    }
}

extension View {
    /// Muted dark map with no points of interest, so only the route and its feats stand out.
    public func factumMapStyle() -> some View {
        mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
            .environment(\.colorScheme, .dark)
    }
}

/// Ink at the top and bottom of a map so the text over it keeps its contrast.
public struct MapInkShade: View {
    public init() {}

    public var body: some View {
        LinearGradient(
            stops: [
                .init(color: .factumInk.opacity(0.85), location: 0),
                .init(color: .factumInk.opacity(0), location: 0.24),
                .init(color: .factumInk.opacity(0), location: 0.6),
                .init(color: .factumInk.opacity(0.95), location: 0.85),
                .init(color: .factumInk, location: 1),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .allowsHitTesting(false)
    }
}
#endif
