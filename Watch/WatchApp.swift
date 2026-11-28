import SwiftUI
import WatchConnectivity

@main
struct BowlIQWatchApp: App {
    @State private var link = WatchLink()

    var body: some Scene {
        WindowGroup {
            WatchSessionView(state: link.snapshot)
        }
    }
}

/// Receives the session from the phone.
///
/// Both halves of WatchConnectivity are handled because they arrive by
/// different routes: the application context is the latest state, kept for
/// a watch that was asleep in the bowler's bag, and a message is the same
/// state pushed immediately when the watch is awake and on the wrist.
@Observable
final class WatchLink: NSObject, WCSessionDelegate {
    private(set) var snapshot: NetsSnapshot = .empty

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith state: WCSessionActivationState,
                             error: (any Error)?) {
        let waiting = session.receivedApplicationContext
        guard !waiting.isEmpty else { return }
        receive(waiting)
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveApplicationContext context: [String: Any]) {
        receive(context)
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(message)
    }

    nonisolated private func receive(_ payload: [String: Any]) {
        let incoming = NetsSnapshot(payload: payload)
        Task { @MainActor [weak self] in self?.snapshot = incoming }
    }
}
