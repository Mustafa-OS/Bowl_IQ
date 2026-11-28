import Foundation

/// The feed behind the three measured deliveries.
///
/// A map of the country with thirteen dots on it is a prototype; a map with
/// a hundred is a product, and the difference matters when the thing you are
/// showing someone is "people near you bowl like this". So this builds a
/// full feed from the footage that ships with the app: real cricket, with
/// invented clubs, bowlers and dates attached.
///
/// Everything here is generated from a fixed seed, which is the whole point.
/// A feed that reshuffles on every launch cannot be demonstrated, cannot be
/// screenshotted twice the same way, and makes "this bowler is #4" a lie the
/// moment you scroll. Same seed, same hundred deliveries, every time.
///
/// Nothing in this file is a measurement of the person named.
nonisolated enum DemoFeed {

    static let posts: [Post] = build()

    /// How many deliveries the demo set carries.
    private static let count = 104

    // MARK: - The ingredients

    private static let bowlers = [
        "T. Okafor", "J. Whitfield", "A. Deshmukh", "R. Iqbal", "K. Osei",
        "S. Nandy", "M. Threlfall", "P. Sangha", "L. Brennan", "D. Carlisle",
        "H. Mortimer", "O. Adeyemi", "N. Chaudhry", "F. Mbeki", "C. Rowntree",
        "V. Patel", "G. Lindqvist", "B. Ferreira", "W. Ashworth", "I. Haq",
        "E. Donnelly", "Z. Mahmood", "Q. Fairweather", "Y. Tanaka", "R. Mensah",
        "A. Kowalski", "J. Pennington", "S. Okonkwo", "D. Villeneuve", "M. Rafiq",
        "T. Bergkamp", "L. Fitzgerald", "N. Varadkar", "C. Mwangi", "H. Sorensen",
        "P. Dhaliwal", "O. Castellanos", "K. Lindgren", "B. Ngata", "F. Rossi",
        "W. Kowalczyk", "E. Siddiqui", "G. Ferreira", "I. Olatunji", "J. Marchetti",
        "D. Abbott", "R. Sturridge", "A. Petrov", "M. Keane", "S. Lindsay",
        "C. Ndlovu", "V. Reddy", "T. Hollins", "L. Baptiste", "N. Grieve",
        "H. Ozturk", "P. Wainwright", "B. Achebe", "K. Moriarty", "O. Svensson",
    ]

    private static let notes = [
        "Thursday nets", "2nd XI, league game", "Indoor session",
        "Pre-season, outdoor", "Saturday friendly", "Midweek T20",
        "Under lights", "Back garden, full run-up", "Sunday league",
        "Winter nets", "Club trial", "Colts coaching night",
        "Astro nets after work", "Cup quarter-final", "Net session, new ball",
        "Bank holiday fixture", "Last over of the day", "Nets before the game",
    ]

    /// Which bundled footage each entry plays, with its release time. The
    /// release is what lets the card jump straight to the moment the ball
    /// leaves the hand.
    private static let clips: [(id: String, ext: String, release: Double?)] = [
        ("nets", "mov", 1.69),
        ("astro", "mp4", 3.27),
        ("garden", "mp4", 6.13),
        ("hatfield", "mp4", 2.52),
        ("floodlit", "mp4", nil),
        ("parry", "mp4", 5.60),
    ]

    // MARK: - Building it

    private static func build() -> [Post] {
        // Every club except the three the measured posts already sit on, so
        // the map fills out rather than stacking.
        let taken = Set(Clubs.measured.map(\.clubID))
        let open = Clubs.all.map(\.id).filter { !taken.contains($0) }
        guard !open.isEmpty else { return [] }

        var random = Seeded(seed: 0x51C_E7E5)
        var made: [Post] = []
        made.reserveCapacity(count)

        for index in 0..<count {
            // Walk the clubs in order first, so every club gets one before
            // any club gets two. A map with half the dots dark and the other
            // half three deep looks broken rather than busy.
            let club = open[index % open.count]
            let clip = clips[random.next(upTo: clips.count)]

            // A club bowler's spread. Weighted towards the middle, because a
            // feed where everyone bowls 80 is a feed nobody believes.
            let base = 44 + random.next(upTo: 26) + random.next(upTo: 14)
            let speed = min(base, 86)

            // Spread over the last seven weeks, bunched on weekends the way
            // club cricket actually is.
            let daysAgo = random.next(upTo: 48)
            let hour = 10 + random.next(upTo: 11)
            let minute = random.next(upTo: 60)
            let when = Calendar.current.date(
                byAdding: .day, value: -daysAgo,
                to: Calendar.current.startOfDay(for: .now))?
                .addingTimeInterval(Double(hour * 3600 + minute * 60)) ?? .now

            made.append(Post(
                id: "d-\(index)",
                clubID: club,
                clipID: clip.id,
                clipExtension: clip.ext,
                bowler: bowlers[random.next(upTo: bowlers.count)],
                note: notes[random.next(upTo: notes.count)],
                speedMPH: speed,
                releaseTime: clip.release,
                date: when,
                // Faster deliveries pick up more likes, which is both true to
                // life and keeps the Trending tab from looking arbitrary.
                seedLikes: max(0, (speed - 40) * 3 + random.next(upTo: 60))))
        }
        return made
    }
}

/// A tiny deterministic generator.
///
/// `SystemRandomNumberGenerator` would give a different feed on every launch.
/// This is SplitMix64: eight lines, no dependencies, and the same sequence
/// on every device for a given seed — which is what makes the demo set
/// something you can rehearse against.
nonisolated struct Seeded: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func next(upTo bound: Int) -> Int {
        guard bound > 0 else { return 0 }
        return Int(next() % UInt64(bound))
    }
}
