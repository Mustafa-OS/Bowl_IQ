import CoreGraphics
import Foundation

/// What the app knows about a bundled clip's action.
///
/// The landmarks already ship with the clip, so this is only the reading of
/// them — which arm bowls, which leg lands, where release is, what the front
/// knee was doing at that moment. It costs a few milliseconds over a couple
/// of hundred frames and no video decoding at all, but a feed scrolling past
/// a dozen cards would do it a dozen times, so it is worked out once per
/// clip and kept.
nonisolated struct ClipInsight: Sendable {
    let arm: Side
    let frontLeg: Side
    let releaseTime: Double
    /// The landmarks at release, for drawing.
    let releaseFrame: PoseFrame
    /// The pixel shape of the clip, so a skeleton drawn over a still lands
    /// on the body rather than beside it.
    let size: CGSize
    /// Front knee angle at release, degrees. The one posture number this
    /// pipeline is willing to stand behind.
    let frontKnee: Double?
    let armSpeed: Double?

    var aspect: CGFloat { size.height > 0 ? size.width / size.height : 0.8 }

    /// A braced front leg is the thing every coach shouts about: it stops the
    /// hips and turns the run-up into arm speed.
    var frontKneeVerdict: String? {
        guard let frontKnee else { return nil }
        return frontKnee >= 165 ? "braced" : "collapsing"
    }
}

@MainActor final class ClipInsights {
    static let shared = ClipInsights()
    private var cache: [String: ClipInsight?] = [:]

    private init() {}

    func insight(for item: ClipItem) -> ClipInsight? {
        guard let name = item.archiveName else { return nil }
        if let known = cache[name] { return known }
        let made = Self.read(name: name, url: item.videoURL)
        cache[name] = made
        return made
    }

    private static func read(name: String, url: URL) -> ClipInsight? {
        guard let archive = ClipArchive.bundled(name) else { return nil }
        let clip = archive.clip
        guard let analysis = Analyser.analyse(clip: clip, url: url, name: name,
                                              statureMetres: 1.78) else { return nil }
        let time = analysis.releaseTime
        guard let frame = clip.frames.min(by: { abs($0.time - time) < abs($1.time - time) })
        else { return nil }
        return ClipInsight(
            arm: analysis.bowlingSide,
            frontLeg: analysis.frontSide,
            releaseTime: time,
            releaseFrame: frame,
            size: clip.size,
            frontKnee: analysis.measurement("front_knee_release")?.value,
            armSpeed: analysis.measurement("arm_speed")?.value)
    }
}
