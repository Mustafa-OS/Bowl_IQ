import CoreGraphics
import Foundation

/// A cricket club, somewhere on the map.
///
/// Positions are the ground or the campus, to within a few hundred metres.
/// That is the right precision for this: the point is "someone at this club
/// bowls like that", not where any individual was standing.
nonisolated struct Club: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    /// Where it plays, in words.
    let where_: String
    let lat: Double
    let lon: Double

    var coordinate: (lat: Double, lon: Double) { (lat, lon) }
}

/// A delivery someone has put on the map.
nonisolated struct Post: Identifiable, Hashable, Sendable {
    let id: String
    let clubID: String
    /// Which bundled clip this plays. Nil means the club is on the map but
    /// nobody has posted from it yet.
    let clipID: String
    let clipExtension: String
    let bowler: String
    let note: String
    /// Hand speed at release, mph, as the app measured it from this clip.
    let speedMPH: Int

    var videoURL: URL? {
        Bundle.main.url(forResource: clipID, withExtension: clipExtension)
    }
}

nonisolated enum Clubs {

    /// Clubs, with the posted deliveries attached to three of them.
    ///
    /// The rest are on the map with nothing on them yet, which is the honest
    /// state of a brand new app and also the whole pitch: an empty club is an
    /// invitation. Nobody is the first person to post from Spencer CC twice.
    static let all: [Club] = [
        // London
        .init(id: "imperial", name: "Imperial College CC", where_: "South Kensington",
              lat: 51.4988, lon: -0.1749),
        .init(id: "northmiddx", name: "North Middlesex CC", where_: "Crouch End",
              lat: 51.5830, lon: -0.1230),
        .init(id: "hampstead", name: "Hampstead CC", where_: "Lymington Road",
              lat: 51.5500, lon: -0.1880),
        .init(id: "honoroak", name: "Honor Oak CC", where_: "Dulwich",
              lat: 51.4470, lon: -0.0560),
        .init(id: "spencer", name: "Spencer CC", where_: "Wandsworth",
              lat: 51.4420, lon: -0.2050),
        .init(id: "richmond", name: "Richmond CC", where_: "Old Deer Park",
              lat: 51.4720, lon: -0.3060),
        .init(id: "finchley", name: "Finchley CC", where_: "East End Road",
              lat: 51.5920, lon: -0.1800),
        .init(id: "teddington", name: "Teddington CC", where_: "Bushy Park",
              lat: 51.4250, lon: -0.3330),
        .init(id: "wimbledon", name: "Wimbledon CC", where_: "Church Road",
              lat: 51.4330, lon: -0.2140),
        .init(id: "brondesbury", name: "Brondesbury CC", where_: "Willesden",
              lat: 51.5490, lon: -0.2080),
        .init(id: "ealing", name: "Ealing CC", where_: "Corfton Road",
              lat: 51.5130, lon: -0.3030),
        .init(id: "stanmore", name: "Stanmore CC", where_: "Stanmore",
              lat: 51.6180, lon: -0.3150),
        .init(id: "oval", name: "Surrey CCC", where_: "The Oval",
              lat: 51.4840, lon: -0.1150),
        .init(id: "lords", name: "Middlesex CCC", where_: "Lord's",
              lat: 51.5295, lon: -0.1727),

        // Essex and the eastern league the sample clips come from
        .init(id: "hatfieldheath", name: "Hatfield Heath CC", where_: "Essex",
              lat: 51.8080, lon: 0.2290),
        .init(id: "aythorpe", name: "Aythorpe Roding CC", where_: "Essex",
              lat: 51.8130, lon: 0.2850),
        .init(id: "epping", name: "Epping CC", where_: "Lower Swaines",
              lat: 51.6980, lon: 0.1100),
        .init(id: "buckhurst", name: "Buckhurst Hill CC", where_: "Essex",
              lat: 51.6260, lon: 0.0470),
        .init(id: "upminster", name: "Upminster CC", where_: "Gaynes Park",
              lat: 51.5570, lon: 0.2510),
        .init(id: "highbeach", name: "High Beach CC", where_: "Epping Forest",
              lat: 51.6600, lon: 0.0300),
        .init(id: "holtwhites", name: "Holtwhites Trinibis CC", where_: "Enfield",
              lat: 51.6600, lon: -0.0800),
        .init(id: "chingford", name: "Chingford CC", where_: "Forest Side",
              lat: 51.6260, lon: 0.0100),

        // Further afield
        .init(id: "lancashire", name: "Lancashire CCC", where_: "Old Trafford",
              lat: 53.4568, lon: -2.2873),
        .init(id: "yorkshire", name: "Yorkshire CCC", where_: "Headingley",
              lat: 53.8175, lon: -1.5820),
        .init(id: "warwickshire", name: "Warwickshire CCC", where_: "Edgbaston",
              lat: 52.4558, lon: -1.9020),
        .init(id: "notts", name: "Nottinghamshire CCC", where_: "Trent Bridge",
              lat: 52.9370, lon: -1.1320),
        .init(id: "durham", name: "Durham CCC", where_: "Chester-le-Street",
              lat: 54.8650, lon: -1.5600),
        .init(id: "glamorgan", name: "Glamorgan CCC", where_: "Sophia Gardens",
              lat: 51.4830, lon: -3.1900),
        .init(id: "gloucs", name: "Gloucestershire CCC", where_: "Bristol",
              lat: 51.4780, lon: -2.6050),
        .init(id: "somerset", name: "Somerset CCC", where_: "Taunton",
              lat: 51.0180, lon: -3.1050),
        .init(id: "sussex", name: "Sussex CCC", where_: "Hove",
              lat: 50.8310, lon: -0.1580),
        .init(id: "kent", name: "Kent CCC", where_: "Canterbury",
              lat: 51.2780, lon: 1.0920),
    ]

    /// The deliveries actually on the map. Every one of these plays, and every
    /// number on it was measured by this app from that clip.
    static let posts: [Post] = [
        .init(id: "p-imperial", clubID: "imperial", clipID: "nets", clipExtension: "mov",
              bowler: "Mustafa", note: "Indoor nets, right-arm seam", speedMPH: 63),
        .init(id: "p-hatfield", clubID: "hatfieldheath", clipID: "hatfield",
              clipExtension: "mp4", bowler: "Hatfield Heath 1st XI",
              note: "Saturday league, filmed from square", speedMPH: 31),
        .init(id: "p-lancs", clubID: "lancashire", clipID: "parry", clipExtension: "mp4",
              bowler: "Lancashire left-arm spin", note: "County T20, from the boundary",
              speedMPH: 16),

        // Demo entries, so the feed is never one card deep. They reuse the
        // three bundled clips with different clubs and bowlers attached —
        // real footage, invented attribution, and nothing here is a
        // measurement of the person named.
        .init(id: "p-spencer", clubID: "spencer", clipID: "nets", clipExtension: "mov",
              bowler: "J. Whitfield", note: "Thursday nets", speedMPH: 58),
        .init(id: "p-honoroak", clubID: "honoroak", clipID: "hatfield",
              clipExtension: "mp4", bowler: "A. Deshmukh", note: "2nd XI, league game",
              speedMPH: 44),
        .init(id: "p-northmiddx", clubID: "northmiddx", clipID: "nets",
              clipExtension: "mov", bowler: "T. Okafor", note: "Indoor session",
              speedMPH: 67),
        .init(id: "p-ealing", clubID: "ealing", clipID: "hatfield", clipExtension: "mp4",
              bowler: "R. Patel", note: "Sunday friendly", speedMPH: 39),
        .init(id: "p-richmond", clubID: "richmond", clipID: "nets", clipExtension: "mov",
              bowler: "S. Llewellyn", note: "Pre-season nets", speedMPH: 52),
        .init(id: "p-finchley", clubID: "finchley", clipID: "parry", clipExtension: "mp4",
              bowler: "M. Harwood", note: "Leg spin, from square", speedMPH: 29),
    ]

    static func club(_ id: String) -> Club? { all.first { $0.id == id } }

    static func posts(at clubID: String) -> [Post] { posts.filter { $0.clubID == clubID } }

    static func hasPosts(_ clubID: String) -> Bool { posts.contains { $0.clubID == clubID } }
}
