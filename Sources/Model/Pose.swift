import CoreGraphics
import Foundation
import Vision

/// The joints we use. Vision reports a few more (eyes, ears) that no
/// measurement here depends on, so they are left out rather than carried
/// around and ignored.
nonisolated enum Joint: String, CaseIterable, Sendable, Hashable {
    case nose, neck
    case leftShoulder, rightShoulder
    case leftElbow, rightElbow
    case leftWrist, rightWrist
    case leftHip, rightHip, root
    case leftKnee, rightKnee
    case leftAnkle, rightAnkle

    var visionName: VNHumanBodyPoseObservation.JointName {
        switch self {
        case .nose:          .nose
        case .neck:          .neck
        case .leftShoulder:  .leftShoulder
        case .rightShoulder: .rightShoulder
        case .leftElbow:     .leftElbow
        case .rightElbow:    .rightElbow
        case .leftWrist:     .leftWrist
        case .rightWrist:    .rightWrist
        case .leftHip:       .leftHip
        case .rightHip:      .rightHip
        case .root:          .root
        case .leftKnee:      .leftKnee
        case .rightKnee:     .rightKnee
        case .leftAnkle:     .leftAnkle
        case .rightAnkle:    .rightAnkle
        }
    }
}

/// Which arm bowls, which leg lands. Everything downstream is expressed in
/// terms of these rather than left and right, so a left-armer gets the same
/// measurements without a single special case at the call site.
nonisolated enum Side: String, Sendable, Hashable {
    case left, right

    var other: Side { self == .left ? .right : .left }
    var label: String { self == .left ? "Left" : "Right" }

    func shoulder() -> Joint { self == .left ? .leftShoulder : .rightShoulder }
    func elbow() -> Joint    { self == .left ? .leftElbow    : .rightElbow }
    func wrist() -> Joint    { self == .left ? .leftWrist    : .rightWrist }
    func hip() -> Joint      { self == .left ? .leftHip      : .rightHip }
    func knee() -> Joint     { self == .left ? .leftKnee     : .rightKnee }
    func ankle() -> Joint    { self == .left ? .leftAnkle    : .rightAnkle }
}

/// One frame of landmarks.
///
/// Points are in Vision's normalised space: origin bottom-left, y upwards,
/// 0...1 on both axes. They are kept normalised all the way through the
/// measurements and only turned into pixels at the moment something is drawn.
nonisolated struct PoseFrame: Sendable {
    let index: Int
    /// Seconds from the start of the clip.
    let time: Double
    var points: [Joint: CGPoint]
    var confidence: [Joint: Float]

    /// Nothing was found in this frame — the bowler is out of shot, or too
    /// blurred to read.
    var isEmpty: Bool { points.isEmpty }

    func point(_ joint: Joint, minConfidence: Float = 0.2) -> CGPoint? {
        guard let p = points[joint], (confidence[joint] ?? 0) >= minConfidence else { return nil }
        return p
    }

    /// The midpoint of two joints, when both are visible. Used for the pelvis
    /// and shoulder centres, which are more stable than either side alone.
    func midpoint(_ a: Joint, _ b: Joint, minConfidence: Float = 0.2) -> CGPoint? {
        guard let p = point(a, minConfidence: minConfidence),
              let q = point(b, minConfidence: minConfidence) else { return nil }
        return CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
    }

    var pelvis: CGPoint? { midpoint(.leftHip, .rightHip) ?? point(.root) }
    var shoulderCentre: CGPoint? { midpoint(.leftShoulder, .rightShoulder) ?? point(.neck) }
}

/// The bones we draw. Broadcast telestration: a clean stick figure, no
/// decoration, no joint labels cluttering the frame.
nonisolated enum Skeleton {
    static let bones: [(Joint, Joint)] = [
        (.leftShoulder, .rightShoulder),
        (.leftShoulder, .leftElbow), (.leftElbow, .leftWrist),
        (.rightShoulder, .rightElbow), (.rightElbow, .rightWrist),
        (.leftShoulder, .leftHip), (.rightShoulder, .rightHip),
        (.leftHip, .rightHip),
        (.leftHip, .leftKnee), (.leftKnee, .leftAnkle),
        (.rightHip, .rightKnee), (.rightKnee, .rightAnkle),
    ]
}
