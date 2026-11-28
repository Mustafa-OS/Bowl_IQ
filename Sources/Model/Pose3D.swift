import AVFoundation
import CoreGraphics
import Foundation
import Vision

/// The release position in three dimensions.
///
/// Vision's 3D body pose returns joint positions in metres relative to the
/// bowler's own root, estimated from a single ordinary frame — no depth
/// sensor, no second camera. For a bowler that is the one view a video can
/// never give you: side-on footage cannot show how far the shoulders have
/// rotated towards or away from the camera, and that rotation is most of what
/// a coach is looking at.
///
/// So this is not decoration. It is the axis the clip is missing.
nonisolated struct Pose3D: Codable, Sendable, Hashable {
    /// Joint name → position in metres, x right, y up, z towards the camera.
    let joints: [String: [Double]]
    /// Vision's own estimate of the bowler's height, in metres.
    let bodyHeight: Double

    func point(_ joint: Joint) -> SIMD3<Double>? {
        guard let v = joints[joint.rawValue], v.count >= 3 else { return nil }
        return SIMD3(v[0], v[1], v[2])
    }

    var isUsable: Bool { joints.count >= 8 }

    /// The bones worth drawing, as a stick figure.
    static let bones: [(Joint, Joint)] = Skeleton.bones
}

nonisolated enum Pose3DExtractor {

    private static let wanted: [(Joint, VNHumanBodyPose3DObservation.JointName)] = [
        (.root, .root),
        (.leftShoulder, .leftShoulder), (.rightShoulder, .rightShoulder),
        (.leftElbow, .leftElbow), (.rightElbow, .rightElbow),
        (.leftWrist, .leftWrist), (.rightWrist, .rightWrist),
        (.leftHip, .leftHip), (.rightHip, .rightHip),
        (.leftKnee, .leftKnee), (.rightKnee, .rightKnee),
        (.leftAnkle, .leftAnkle), (.rightAnkle, .rightAnkle),
        (.nose, .topHead),
    ]

    /// Read one frame — the moment of release — in three dimensions.
    static func pose(url: URL, at seconds: Double) async -> Pose3D? {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero

        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        guard let cg = try? await generator.image(at: time).image else { return nil }

        let request = VNDetectHumanBodyPose3DRequest()
        let handler = VNImageRequestHandler(cgImage: cg)
        guard (try? handler.perform([request])) != nil,
              let observation = request.results?.first else { return nil }

        var joints: [String: [Double]] = [:]
        for (joint, name) in wanted {
            guard let recognised = try? observation.recognizedPoint(name) else { continue }
            let m = recognised.position.columns.3
            joints[joint.rawValue] = [Double(m.x), Double(m.y), Double(m.z)]
        }
        guard joints.count >= 8 else { return nil }
        return Pose3D(joints: joints, bodyHeight: Double(observation.bodyHeight))
    }
}
