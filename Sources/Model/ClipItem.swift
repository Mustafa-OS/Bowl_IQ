import Foundation
import Observation

/// Everything a clip card needs to show, wherever it is shown.
///
/// Discover, History, Profile, the Map and the Nets Mode summary all display
/// the same thing, so they all build one of these and hand it to one card.
nonisolated struct ClipItem: Identifiable, Hashable, Sendable {
    let id: String
    let videoURL: URL
    let bowler: String
    let club: String
    let speedMPH: Int
    /// Likes the clip already had. What this phone adds is kept separately,
    /// because there is no server and pretending otherwise would be a lie
    /// that shows up the moment two people compare screens.
    let seedLikes: Int
    /// Where in the clip the ball leaves the hand, for the share card's frame.
    let releaseTime: Double?
    /// Bundled landmarks, so the share card can draw the skeleton.
    let archiveName: String?
    let date: Date

    init(id: String, videoURL: URL, bowler: String, club: String, speedMPH: Int,
         seedLikes: Int = 0, releaseTime: Double? = nil, archiveName: String? = nil,
         date: Date = .now) {
        self.id = id
        self.videoURL = videoURL
        self.bowler = bowler
        self.club = club
        self.speedMPH = speedMPH
        self.seedLikes = seedLikes
        self.releaseTime = releaseTime
        self.archiveName = archiveName
        self.date = date
    }
}

extension Post {
    /// A posted delivery, as a card.
    func item(seedLikes: Int = 0) -> ClipItem? {
        guard let url = videoURL else { return nil }
        return ClipItem(id: id, videoURL: url, bowler: bowler,
                        club: Clubs.club(clubID)?.name ?? "", speedMPH: speedMPH,
                        seedLikes: seedLikes, releaseTime: releaseTime,
                        archiveName: clipID)
    }
}

extension HistoryEntry {
    func item(bowler: String, club: String) -> ClipItem {
        ClipItem(id: id, videoURL: url, bowler: bowler, club: club,
                 speedMPH: speedMPH, date: date)
    }
}

/// Where a speed places you.
///
/// Honest about what it is: a rank among the deliveries this app knows about,
/// which is the demo set plus whatever you have measured. It is not a national
/// ladder, and the share card says "in London" because every club in the set
/// that has a clip is in or near it.
nonisolated enum Leaderboard {
    static func rank(of mph: Int, among others: [Int]) -> Int {
        others.filter { $0 > mph }.count + 1
    }
}
