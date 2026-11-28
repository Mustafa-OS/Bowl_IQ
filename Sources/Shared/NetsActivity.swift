import ActivityKit
import Foundation

/// What a nets session shows on the Lock Screen while it is happening.
///
/// Lives in its own folder because both the app and the widget extension
/// compile it — a Live Activity's state is a contract between two binaries,
/// and the only safe way to keep them agreeing is for there to be one file.
nonisolated struct NetsAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        /// Balls bowled so far.
        var balls: Int
        /// The one just bowled, if it has been measured yet.
        var lastMPH: Int?
        /// Quickest of the session.
        var fastestMPH: Int?
        /// Set when the over is done, so the activity can show a summary
        /// rather than pretending the session is still running.
        var finished: Bool = false
    }

    /// Where the session is happening. Fixed for the life of the activity.
    var club: String
}
