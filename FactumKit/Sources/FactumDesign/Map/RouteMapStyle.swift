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
    /// The whole route seen at a slant.
    public var tiltedCamera: MapCamera {
        let metres = max(latitudeSpan, longitudeSpan * cos(centerLatitude * .pi / 180)) * 111_000
        return MapCamera(
            centerCoordinate: CLLocationCoordinate2D(latitude: centerLatitude, longitude: centerLongitude),
            distance: max(metres * 2.6, 600), heading: 0, pitch: 45)
    }

    public var region: MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: centerLatitude, longitude: centerLongitude),
            span: MKCoordinateSpan(latitudeDelta: latitudeSpan, longitudeDelta: longitudeSpan)
        )
    }
}

/// The route: a lime glow under a white line, with a dot where it began.
public struct RouteLine: MapContent {
    private let points: [RoutePoint]

    public init(_ points: [RoutePoint]) {
        self.points = points
    }

    public var body: some MapContent {
        let line = points.map(\.coordinate)
        MapPolyline(coordinates: line)
            .stroke(Color.factumLime.opacity(0.22), style: StrokeStyle(lineWidth: 20, lineCap: .round, lineJoin: .round))
        MapPolyline(coordinates: line)
            .stroke(Color.factumLime, style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
        MapPolyline(coordinates: line)
            .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
        if let first = line.first {
            Annotation(coordinate: first, anchor: .center) {
                Image(systemName: "figure.run.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color.factumTextOnLime, Color.factumLime)
                    .accessibilityHidden(true)
            } label: {
                Text(verbatim: "")
            }
            .annotationTitles(.hidden)
        }
    }
}

/// A feat passed on the route. The newest one is lime and larger.
public struct RoutePin: MapContent {
    private let point: RoutePoint
    private let label: String
    private let isNewest: Bool
    private let photo: Image?

    /// `label` is the localized feat name. With a `photo` the pin is a round picture of the feat.
    public init(_ point: RoutePoint, label: String, isNewest: Bool = false, photo: Image? = nil) {
        self.photo = photo
        self.point = point
        self.label = label
        self.isNewest = isNewest
    }

    public var body: some MapContent {
        Annotation(coordinate: point.coordinate, anchor: .center) {
            marker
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
                        // Clear above the picture.
                        .offset(y: photo == nil ? -20 : -(pictureSide + 4))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(label))
        } label: {
            Text(label)
        }
        .annotationTitles(.hidden)
    }

    private var pictureSide: CGFloat { isNewest ? 54 : 40 }

    @ViewBuilder private var marker: some View {
        if let photo {
            photo
                .resizable()
                .scaledToFill()
                .frame(width: pictureSide, height: pictureSide)
                .clipShape(.circle)
                .overlay(Circle().stroke(isNewest ? Color.factumLime : Color.white, lineWidth: 3))
                .shadow(color: .black.opacity(0.5), radius: 6, y: 3)
        } else {
            RoutePinDot(isNewest: isNewest)
        }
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
    /// Muted dark map with buildings and hills in relief and no points of interest, so only the route
    /// and its feats stand out.
    public func factumMapStyle() -> some View {
        mapStyle(.standard(elevation: .realistic, emphasis: .muted, pointsOfInterest: .excludingAll, showsTraffic: false))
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
