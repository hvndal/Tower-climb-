#if os(iOS) || os(watchOS)
import CoreLocation
import FactumCore
import Foundation

/// GPS through `CLLocationUpdate.liveUpdates(.fitness)`. A `CLBackgroundActivitySession` is held
/// while updates run, and both end with `stop()`. Only When In Use is ever asked for.
public actor CoreLocationSource: LocationSource {
    private var task: Task<Void, Never>?
    private var continuation: AsyncStream<LocationSample>.Continuation?
    private var background: CLBackgroundActivitySession?

    public init() {}

    public func authorization() async -> LocationAuthorization {
        await LocationPermission.shared.status
    }

    public func requestWhenInUseAuthorization() async -> LocationAuthorization {
        await LocationPermission.shared.request()
    }

    public var isActive: Bool { task != nil }

    public func updates() -> AsyncStream<LocationSample> {
        stop()
        let (stream, continuation) = AsyncStream<LocationSample>.makeStream()
        self.continuation = continuation
        // Must be created while the app is in the foreground, which starting a run is.
        background = CLBackgroundActivitySession()
        task = Task.detached {
            do {
                for try await update in CLLocationUpdate.liveUpdates(.fitness) {
                    if Task.isCancelled { break }
                    if update.authorizationDenied || update.authorizationDeniedGlobally { break }
                    if let location = update.location {
                        continuation.yield(Self.sample(location, reducedAccuracy: update.accuracyLimited))
                    }
                }
            } catch {
                // The run goes on from steps.
            }
            continuation.finish()
        }
        return stream
    }

    public func stop() {
        task?.cancel()
        task = nil
        continuation?.finish()
        continuation = nil
        background?.invalidate()
        background = nil
    }

    private static func sample(_ location: CLLocation, reducedAccuracy: Bool) -> LocationSample {
        LocationSample(
            latitude: location.coordinate.latitude, longitude: location.coordinate.longitude,
            horizontalAccuracy: location.horizontalAccuracy, timestamp: location.timestamp,
            speed: location.speed >= 0 ? location.speed : nil,
            altitude: location.verticalAccuracy > 0 ? location.altitude : nil,
            isReducedAccuracy: reducedAccuracy)
    }
}

/// `CLLocationManager` lives on the main thread, where its delegate is called.
@MainActor
private final class LocationPermission: NSObject, CLLocationManagerDelegate {
    static let shared = LocationPermission()

    private let manager = CLLocationManager()
    private var waiting: [CheckedContinuation<LocationAuthorization, Never>] = []

    override init() {
        super.init()
        manager.delegate = self
    }

    var status: LocationAuthorization {
        switch manager.authorizationStatus {
        case .notDetermined: .notDetermined
        case .restricted: .restricted
        case .denied: .denied
        case .authorizedAlways: .always
        case .authorizedWhenInUse: .whenInUse
        @unknown default: .denied
        }
    }

    func request() async -> LocationAuthorization {
        guard status == .notDetermined else { return status }
        return await withCheckedContinuation { continuation in
            waiting.append(continuation)
            manager.requestWhenInUseAuthorization()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in self.authorizationChanged() }
    }

    private func authorizationChanged() {
        let status = self.status
        guard status != .notDetermined else { return }
        let continuations = waiting
        waiting = []
        for continuation in continuations { continuation.resume(returning: status) }
    }
}
#endif
