import Foundation
import WatchConnectivity

/// Sends the session to the watch, if there is one.
///
/// The phone does all the work — Vision, the clipping, the speeds — and the
/// watch is a second screen for the one number the bowler wants between
/// deliveries. So this only ever sends, never asks, and a session with no
/// watch paired is not an error: `isReachable` and friends simply stay false
/// and every call here is a no-op.
///
/// `updateApplicationContext` rather than `sendMessage` because it keeps the
/// latest state for a watch that is asleep in the bowler's bag and delivers
/// it when the app comes up, which is exactly what a scoreboard wants. A
/// message is sent as well when the watch is awake, because a context update
/// alone can take a moment to arrive.
@MainActor final class WatchBridge: NSObject {
    static let shared = WatchBridge()

    private var session: WCSession? {
        guard WCSession.isSupported() else { return nil }
        return .default
    }

    private override init() {
        super.init()
        guard let session else { return }
        session.delegate = self
        session.activate()
    }

    func send(_ snapshot: NetsSnapshot) {
        guard let session, session.activationState == .activated else { return }
        try? session.updateApplicationContext(snapshot.payload)
        guard session.isReachable else { return }
        session.sendMessage(snapshot.payload, replyHandler: nil, errorHandler: nil)
    }
}

extension WatchBridge: WCSessionDelegate {
    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith state: WCSessionActivationState,
                             error: (any Error)?) {}
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) {}
}
