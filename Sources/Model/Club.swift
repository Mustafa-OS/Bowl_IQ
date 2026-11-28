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
    /// Where in the clip the ball leaves the hand. Measured once by
    /// Tools/ingest.sh, which runs this app's own pipeline on a Mac, so the
    /// card can jump to the release frame without re-reading the video.
    let releaseTime: Double?
    /// When it was bowled.
    let date: Date
    /// Likes it already had before this phone saw it.
    let seedLikes: Int

    init(id: String, clubID: String, clipID: String, clipExtension: String,
         bowler: String, note: String, speedMPH: Int, releaseTime: Double? = nil,
         date: Date = .now, seedLikes: Int = 0) {
        self.id = id
        self.clubID = clubID
        self.clipID = clipID
        self.clipExtension = clipExtension
        self.bowler = bowler
        self.note = note
        self.speedMPH = speedMPH
        self.releaseTime = releaseTime
        self.date = date
        self.seedLikes = seedLikes
    }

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

        // The rest of the country. A national map with fourteen dots on it
        // is a map of London with some decoration; these are the grounds a
        // club cricketer in Leeds or Cardiff would actually recognise.
        .init(id: "headingley", name: "Leeds CC", where_: "Headingley", lat: 53.8180, lon: -1.5830),
        .init(id: "sheffcoll", name: "Sheffield Collegiate CC", where_: "Abbeydale", lat: 53.3400, lon: -1.5050),
        .init(id: "barnsley", name: "Barnsley CC", where_: "Shaw Lane", lat: 53.5520, lon: -1.4890),
        .init(id: "yorkshiremen", name: "York CC", where_: "Clifton Park", lat: 53.9720, lon: -1.0920),
        .init(id: "harrogate", name: "Harrogate CC", where_: "St George's Road", lat: 53.9930, lon: -1.5450),
        .init(id: "scarborough", name: "Scarborough CC", where_: "North Marine Road", lat: 54.2870, lon: -0.4000),
        .init(id: "durhamcity", name: "Durham City CC", where_: "Green Lane", lat: 54.7740, lon: -1.5680),
        .init(id: "sunderland", name: "Sunderland CC", where_: "Ashbrooke", lat: 54.8930, lon: -1.3850),
        .init(id: "tynemouth", name: "Tynemouth CC", where_: "Preston Avenue", lat: 55.0180, lon: -1.4320),
        .init(id: "carlisle", name: "Carlisle CC", where_: "Edenside", lat: 54.8980, lon: -2.9340),
        .init(id: "kendal", name: "Kendal CC", where_: "Shap Road", lat: 54.3410, lon: -2.7420),
        .init(id: "blackpool", name: "Blackpool CC", where_: "Stanley Park", lat: 53.8130, lon: -3.0180),
        .init(id: "preston", name: "Preston CC", where_: "West Cliff", lat: 53.7580, lon: -2.7100),
        .init(id: "bolton", name: "Bolton CC", where_: "Green Lane", lat: 53.5720, lon: -2.4400),
        .init(id: "liverpool", name: "Liverpool CC", where_: "Aigburth", lat: 53.3700, lon: -2.9150),
        .init(id: "wirral", name: "Wallasey CC", where_: "The Oval", lat: 53.4180, lon: -3.0620),
        .init(id: "chester", name: "Chester Boughton Hall CC", where_: "Filkins Lane", lat: 53.1870, lon: -2.8700),
        .init(id: "stoke", name: "Porthill Park CC", where_: "Stoke-on-Trent", lat: 53.0360, lon: -2.2160),
        .init(id: "derby", name: "Derbyshire CCC", where_: "The Incora", lat: 52.9140, lon: -1.4680),
        .init(id: "leicester", name: "Leicestershire CCC", where_: "Grace Road", lat: 52.6150, lon: -1.1340),
        .init(id: "northants", name: "Northamptonshire CCC", where_: "Wantage Road", lat: 52.2410, lon: -0.8820),
        .init(id: "worcs", name: "Worcestershire CCC", where_: "New Road", lat: 52.1890, lon: -2.2290),
        .init(id: "shrewsbury", name: "Shrewsbury CC", where_: "London Road", lat: 52.7000, lon: -2.7290),
        .init(id: "wolves", name: "Wolverhampton CC", where_: "Danescourt", lat: 52.6040, lon: -2.1700),
        .init(id: "moseley", name: "Moseley CC", where_: "Birmingham", lat: 52.4390, lon: -1.8830),
        .init(id: "coventry", name: "Coventry & North Warwick CC", where_: "Binley Road", lat: 52.4060, lon: -1.4680),
        .init(id: "oxford", name: "Oxford CC", where_: "The Parks", lat: 51.7600, lon: -1.2550),
        .init(id: "banbury", name: "Banbury CC", where_: "White Post Road", lat: 52.0450, lon: -1.3280),
        .init(id: "cambridge", name: "Cambridge CC", where_: "Fenner's", lat: 52.2000, lon: 0.1280),
        .init(id: "norwich", name: "Norfolk CCC", where_: "Horsford", lat: 52.7140, lon: 1.2520),
        .init(id: "ipswich", name: "Ipswich CC", where_: "Freston", lat: 52.0210, lon: 1.1540),
        .init(id: "colchester", name: "Colchester & East Essex CC", where_: "Castle Park", lat: 51.8930, lon: 0.9000),
        .init(id: "chelmsford", name: "Essex CCC", where_: "Chelmsford", lat: 51.7390, lon: 0.4760),
        .init(id: "southend", name: "Southend-on-Sea CC", where_: "Southchurch Park", lat: 51.5400, lon: 0.7290),
        .init(id: "maidstone", name: "Maidstone CC", where_: "The Mote", lat: 51.2690, lon: 0.5420),
        .init(id: "tunbridge", name: "Tunbridge Wells CC", where_: "Nevill Ground", lat: 51.1200, lon: 0.2690),
        .init(id: "brighton", name: "Brighton & Hove CC", where_: "Hove", lat: 50.8340, lon: -0.1690),
        .init(id: "eastbourne", name: "Eastbourne CC", where_: "The Saffrons", lat: 50.7690, lon: 0.2800),
        .init(id: "horsham", name: "Horsham CC", where_: "Cricket Field Road", lat: 51.0620, lon: -0.3230),
        .init(id: "guildford", name: "Guildford CC", where_: "Woodbridge Road", lat: 51.2430, lon: -0.5760),
        .init(id: "woking", name: "Woking & Horsell CC", where_: "Horsell Moor", lat: 51.3240, lon: -0.5690),
        .init(id: "basingstoke", name: "Basingstoke & North Hants CC", where_: "May's Bounty", lat: 51.2630, lon: -1.0920),
        .init(id: "southampton", name: "Hampshire CCC", where_: "The Ageas Bowl", lat: 50.9240, lon: -1.3220),
        .init(id: "portsmouth", name: "Portsmouth CC", where_: "Burnaby Road", lat: 50.7980, lon: -1.1010),
        .init(id: "bournemouth", name: "Bournemouth CC", where_: "Dean Park", lat: 50.7290, lon: -1.8700),
        .init(id: "dorchester", name: "Dorchester CC", where_: "Came Down", lat: 50.6950, lon: -2.4380),
        .init(id: "exeter", name: "Exeter CC", where_: "County Ground", lat: 50.7140, lon: -3.5230),
        .init(id: "plymouth", name: "Plymouth CC", where_: "Peverell Park", lat: 50.3820, lon: -4.1450),
        .init(id: "truro", name: "Truro CC", where_: "Boscawen Park", lat: 50.2610, lon: -5.0220),
        .init(id: "bath", name: "Bath CC", where_: "North Parade", lat: 51.3800, lon: -2.3540),
        .init(id: "cheltenham", name: "Cheltenham CC", where_: "Victoria Ground", lat: 51.8940, lon: -2.0730),
        .init(id: "swindon", name: "Swindon CC", where_: "County Ground", lat: 51.5680, lon: -1.7760),
        .init(id: "cardiff", name: "Cardiff CC", where_: "Diamond Ground", lat: 51.4830, lon: -3.1760),
        .init(id: "swansea", name: "Swansea CC", where_: "St Helen's", lat: 51.6130, lon: -3.9640),
        .init(id: "newportwales", name: "Newport CC", where_: "Spytty Park", lat: 51.5660, lon: -2.9640),
        .init(id: "wrexham", name: "Northop Hall CC", where_: "Flintshire", lat: 53.2080, lon: -3.1210),
        .init(id: "edinburgh", name: "Grange CC", where_: "Edinburgh", lat: 55.9600, lon: -3.2210),
        .init(id: "glasgow", name: "Clydesdale CC", where_: "Glasgow", lat: 55.8330, lon: -4.2800),
        .init(id: "aberdeen", name: "Aberdeenshire CC", where_: "Mannofield", lat: 57.1330, lon: -2.1340),
        .init(id: "belfast", name: "Civil Service North CC", where_: "Belfast", lat: 54.6080, lon: -5.9460),
    ]

    /// The deliveries on the map.
    ///
    /// These three are measured: the number on each is what this app's own
    /// pipeline read from that clip, and the bowler named is the bowler in
    /// it. Tools/ingest.sh prints them, so they can be checked.
    static let measured: [Post] = [
        .init(id: "p-imperial", clubID: "imperial", clipID: "nets", clipExtension: "mov",
              bowler: "Mustafa", note: "Indoor nets, right-arm seam", speedMPH: 63,
              releaseTime: 1.69, date: .now.addingTimeInterval(-3 * 3600), seedLikes: 412),
        .init(id: "p-hatfield", clubID: "hatfieldheath", clipID: "hatfield",
              clipExtension: "mp4", bowler: "Hatfield Heath 1st XI",
              note: "Saturday league, filmed from square", speedMPH: 31,
              releaseTime: 2.52, date: .now.addingTimeInterval(-2 * 86400), seedLikes: 168),
        .init(id: "p-lancs", clubID: "lancashire", clipID: "parry", clipExtension: "mp4",
              bowler: "Lancashire left-arm spin", note: "County T20, from the boundary",
              speedMPH: 16, releaseTime: 5.60,
              date: .now.addingTimeInterval(-5 * 86400), seedLikes: 91),
    ]

    /// Everything on the map: the three above, and the demo feed behind them.
    static let posts: [Post] = measured + DemoFeed.posts

    static func club(_ id: String) -> Club? { all.first { $0.id == id } }

    static func posts(at clubID: String) -> [Post] { posts.filter { $0.clubID == clubID } }

    static func hasPosts(_ clubID: String) -> Bool { posts.contains { $0.clubID == clubID } }
}
