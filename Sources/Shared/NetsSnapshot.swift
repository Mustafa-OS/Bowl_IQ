import Foundation

/// What the watch is told about a session in progress.
///
/// Small on purpose: the watch shows three numbers and the phone is doing all
/// the work, so this is everything that needs to cross between them.
nonisolated struct NetsSnapshot: Codable, Hashable, Sendable {
    var balls: Int
    var lastMPH: Int?
    var fastestMPH: Int?
    var finished: Bool

    static let empty = NetsSnapshot(balls: 0, lastMPH: nil, fastestMPH: nil, finished: false)

    /// A dictionary, because WatchConnectivity carries plists rather than
    /// Codable values.
    var payload: [String: Any] {
        var out: [String: Any] = ["balls": balls, "finished": finished]
        if let lastMPH { out["lastMPH"] = lastMPH }
        if let fastestMPH { out["fastestMPH"] = fastestMPH }
        return out
    }

    init(balls: Int, lastMPH: Int?, fastestMPH: Int?, finished: Bool) {
        self.balls = balls
        self.lastMPH = lastMPH
        self.fastestMPH = fastestMPH
        self.finished = finished
    }

    init(payload: [String: Any]) {
        balls = payload["balls"] as? Int ?? 0
        lastMPH = payload["lastMPH"] as? Int
        fastestMPH = payload["fastestMPH"] as? Int
        finished = payload["finished"] as? Bool ?? false
    }
}
