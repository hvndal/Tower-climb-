#if os(iOS) || os(watchOS)
import Foundation
@preconcurrency import WatchConnectivity

/// Sends the latest `SyncPayload` from the iPhone to the Watch, device to device. Only the newest
/// one matters, which is what the application context is for.
public final class WatchSync: NSObject, WCSessionDelegate, Sendable {
    private static let key = "factum.sync"
    private let onReceive: @Sendable (Data) -> Void
    private let onActivated: @Sendable () -> Void

    public init(
        onReceive: @escaping @Sendable (Data) -> Void = { _ in }, onActivated: @escaping @Sendable () -> Void = {}
    ) {
        self.onReceive = onReceive
        self.onActivated = onActivated
        super.init()
    }

    public func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    public func send(_ payload: SyncPayload) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated,
            let data = try? JSONEncoder().encode(payload)
        else { return }
        #if os(iOS)
        guard WCSession.default.isPaired, WCSession.default.isWatchAppInstalled else { return }
        #endif
        try? WCSession.default.updateApplicationContext([Self.key: data])
    }

    public func session(
        _ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: (any Error)?
    ) {
        // What arrived while the app was not running.
        if let data = session.receivedApplicationContext[Self.key] as? Data { onReceive(data) }
        if activationState == .activated { onActivated() }
    }

    public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        if let data = applicationContext[Self.key] as? Data { onReceive(data) }
    }

    #if os(iOS)
    public func sessionDidBecomeInactive(_ session: WCSession) {}

    public func sessionDidDeactivate(_ session: WCSession) {
        // The person switched watches.
        WCSession.default.activate()
    }
    #endif
}
#endif
