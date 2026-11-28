import CoreGraphics
import Foundation

/// Landmarks for a clip, saved to disk.
///
/// Two reasons this exists. The first is honest engineering: Vision's body
/// pose does not run in the iOS Simulator at all, so without this the whole
/// app is unreviewable anywhere but on a device. The second is that the
/// bundled sample clips do not need re-reading on every launch — their
/// landmarks were extracted once, by the same code, and shipping the result
/// makes opening a sample instant.
///
/// A clip the user films or picks is always read live on the phone. This is
/// a cache for the samples and a safety net, never a substitute.
nonisolated struct ClipArchive: Codable, Sendable {
    struct Frame: Codable, Sendable {
        let t: Double
        /// joint name → [x, y, confidence]
        let p: [String: [Double]]
    }

    let fps: Double
    let width: Double
    let height: Double
    let duration: Double
    let frames: [Frame]

    var clip: PoseExtractor.Clip {
        let poseFrames = frames.enumerated().map { index, frame -> PoseFrame in
            var points: [Joint: CGPoint] = [:]
            var confidence: [Joint: Float] = [:]
            for (name, triple) in frame.p where triple.count >= 3 {
                guard let joint = Joint(rawValue: name) else { continue }
                points[joint] = CGPoint(x: triple[0], y: triple[1])
                confidence[joint] = Float(triple[2])
            }
            return PoseFrame(index: index, time: frame.t,
                             points: points, confidence: confidence)
        }
        return PoseExtractor.Clip(frames: poseFrames, fps: fps,
                                  size: CGSize(width: width, height: height),
                                  duration: duration)
    }

    static func bundled(_ name: String) -> ClipArchive? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(ClipArchive.self, from: data)
    }

    static func make(from clip: PoseExtractor.Clip) -> ClipArchive {
        ClipArchive(
            fps: clip.fps, width: clip.size.width, height: clip.size.height,
            duration: clip.duration,
            frames: clip.frames.map { frame in
                var p: [String: [Double]] = [:]
                for (joint, point) in frame.points {
                    p[joint.rawValue] = [Double(point.x).rounded(to: 5),
                                         Double(point.y).rounded(to: 5),
                                         Double(frame.confidence[joint] ?? 0).rounded(to: 3)]
                }
                return Frame(t: frame.time.rounded(to: 4), p: p)
            })
    }
}

extension Double {
    /// Trim the stored precision. Landmarks are accurate to nothing like five
    /// decimal places, and the extra digits only make the bundle bigger.
    nonisolated func rounded(to places: Int) -> Double {
        let factor = pow(10.0, Double(places))
        return (self * factor).rounded() / factor
    }
}
