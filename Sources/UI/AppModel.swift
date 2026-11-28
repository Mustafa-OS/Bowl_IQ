import Foundation
import Observation
import SwiftUI

@Observable
final class AppModel {
    enum Stage: Equatable {
        case home
        case analysing(name: String)
        case results
        case failed(String)
    }

    private(set) var stage: Stage = .home
    private(set) var progress: Double = 0
    private(set) var analysis: Analysis?

    /// The bowler's height is the ruler every distance is measured against,
    /// so it is the one thing the app asks for. Defaulted to the average adult
    /// male height in the UK so nothing blocks a first run.
    var statureCM: Double = 178 {
        didSet { UserDefaults.standard.set(statureCM, forKey: "statureCM") }
    }

    /// What the share card and your own clips call you. Local to this phone
    /// — there is no account to attach it to — so it is a label, not an
    /// identity.
    var displayName: String = UserDefaults.standard.string(forKey: "bowlerName") ?? "You" {
        didSet { UserDefaults.standard.set(displayName, forKey: "bowlerName") }
    }

    /// Which arm bowls. Nets Mode watches it to spot each delivery, so this
    /// is a setting rather than something guessed per clip.
    var bowlingArm: Side = .right {
        didSet { UserDefaults.standard.set(bowlingArm.rawValue, forKey: "bowlingArm") }
    }

    /// Every delivery the app has measured on this phone.
    private(set) var history: [HistoryEntry] = HistoryStore.load()

    var fastestMPH: Int? { history.map(\.speedMPH).max() }

    private let extractor = PoseExtractor()

    /// The figure on the home screen: a real release, read off the lead
    /// sample. Loaded once, here, so there is one place that knows how a
    /// stored pose is found.
    let heroPose: Pose3D? = AppModel.loadPose("nets-3d")

    static func loadPose(_ name: String) -> Pose3D? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Pose3D.self, from: data)
    }

    init() {
        let saved = UserDefaults.standard.double(forKey: "statureCM")
        if saved > 100 { statureCM = saved }
        if let arm = UserDefaults.standard.string(forKey: "bowlingArm"),
           let side = Side(rawValue: arm) {
            bowlingArm = side
        }

        // Demo and screenshot deep-link: -sample <id> analyses a bundled clip
        // on launch so a run can land straight on the results.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-sample"), i + 1 < args.count,
           let sample = Self.samples.first(where: { $0.id == args[i + 1] }),
           let url = sample.url {
            Task { @MainActor in
                self.analyse(url: url, name: sample.title, archiveName: sample.id)
            }
        }
    }

    /// Clips that ship with the app, so there is always something to run even
    /// with no signal and nothing in the camera roll.
    struct Sample: Identifiable, Hashable {
        let id: String
        let title: String
        var ext: String = "mp4"
        let subtitle: String
        var url: URL? { Bundle.main.url(forResource: id, withExtension: ext) }
    }

    static let samples: [Sample] = [
        .init(id: "nets", title: "In the nets", ext: "mov",
              subtitle: "Shot portrait on a phone, 60 fps"),
        .init(id: "hatfield", title: "Seam up, side-on",
              subtitle: "Club quick, filmed from square"),
        .init(id: "parry", title: "Left-arm spin",
              subtitle: "Filmed from the boundary"),
    ]

    func analyse(url: URL, name: String, archiveName: String? = nil) {
        stage = .analysing(name: name)
        progress = 0
        let stature = statureCM / 100

        Task {
            do {
                let clip: PoseExtractor.Clip
                if let archived = archiveName.flatMap(ClipArchive.bundled)?.clip {
                    // A sample whose landmarks were extracted earlier by this
                    // same pipeline. Opens instantly, and keeps the app usable
                    // in the Simulator, where Vision's body pose does not run.
                    clip = archived
                    progress = 1
                } else {
                    clip = try await extractor.extract(url: url) { [weak self] value in
                        Task { @MainActor in self?.progress = value }
                    }
                }
                guard let result = Analyser.analyse(clip: clip, url: url, name: name,
                                                    statureMetres: stature) else {
                    stage = .failed("Couldn't read enough of the bowler to measure anything. "
                                    + "The whole body needs to be in shot.")
                    return
                }
                analysis = result
                stage = .results
                record(result)

                // The three-dimensional read of the release frame comes after,
                // because only now do we know which frame that is. It is one
                // frame, so it lands a moment after the results do rather than
                // holding them up.
                let releaseTime = result.releaseTime
                if let name = archiveName, let cached = Self.loadPose("\(name)-3d") {
                    analysis?.pose3D = cached
                } else if let live = await Pose3DExtractor.pose(url: url, at: releaseTime) {
                    analysis?.pose3D = live
                }
            } catch {
                stage = .failed(error.localizedDescription)
            }
        }
    }

    // MARK: - Likes
    //
    // Local to the phone. There is no account and no server, so a like is a
    // mark you put on something rather than a number you add to — which is
    // honest about what this is, and still the right gesture to build on.
    private(set) var likes: Set<String> = Set(
        UserDefaults.standard.stringArray(forKey: "likes") ?? [])

    func isLiked(_ id: String) -> Bool { likes.contains(id) }

    func toggleLike(_ id: String) {
        if likes.contains(id) { likes.remove(id) } else { likes.insert(id) }
        UserDefaults.standard.set(Array(likes), forKey: "likes")
    }

    /// Render a share clip for a posted delivery, running the real pipeline
    /// rather than handing back the source video.
    func exportShareClip(url: URL, archiveName: String?, credit: String? = nil,
                         completion: @escaping (URL?) -> Void) async {
        let stature = statureCM / 100
        let clip: PoseExtractor.Clip
        if let archived = archiveName.flatMap(ClipArchive.bundled)?.clip {
            clip = archived
        } else if let live = try? await extractor.extract(url: url, progress: { _ in }) {
            clip = live
        } else {
            completion(nil); return
        }
        guard let result = Analyser.analyse(clip: clip, url: url, name: "",
                                            statureMetres: stature) else {
            completion(nil); return
        }
        let made = await VideoExport.render(analysis: result, credit: credit) { _ in }
        completion(made)
    }

    /// Keep what was measured, and keep the clip it was measured from —
    /// a history of numbers with no video to look at is a spreadsheet.
    func record(_ analysis: Analysis, club: String? = nil) {
        guard let mph = analysis.releaseSpeedMPH else { return }
        guard let stored = HistoryStore.keep(analysis.videoURL) else { return }
        let entry = HistoryEntry(id: UUID().uuidString, file: stored,
                                 speedMPH: Int(mph.rounded()),
                                 date: .now, title: analysis.clipName, club: club)
        history.insert(entry, at: 0)
        HistoryStore.save(history)
    }

    /// Every speed the app knows about: the demo feed plus your own.
    var knownSpeeds: [Int] { Clubs.posts.map(\.speedMPH) + history.map(\.speedMPH) }

    /// Where a clip places among them. Honest about its scope — this is the
    /// set the app has, not a national ladder.
    /// What a clip's heart shows: what it came with, plus this phone.
    func likeCount(for item: ClipItem) -> Int {
        item.seedLikes + (isLiked(item.id) ? 1 : 0)
    }

    func rank(of item: ClipItem) -> Int {
        Leaderboard.rank(of: item.speedMPH,
                         among: knownSpeeds.filter { $0 != item.speedMPH } + [item.speedMPH])
    }

    /// The feed, as cards. Seed counts belong to the demo clips so the rail
    /// is not three zeroes; your own clips start where they really are.
    func feedItems() -> [ClipItem] {
        let seeds = [412, 168, 91]
        let posts = Clubs.posts.enumerated().compactMap { index, post in
            post.item(seedLikes: seeds.indices.contains(index) ? seeds[index] : 0)
        }
        let mine = history.map { $0.item(bowler: "You", club: "Your clips") }
        return (mine + posts).sorted { $0.speedMPH > $1.speedMPH }
    }

    func deleteHistory(_ entry: HistoryEntry) {
        history.removeAll { $0.id == entry.id }
        HistoryStore.save(history)
    }

    func reset() {
        analysis = nil
        progress = 0
        stage = .home
    }
}
