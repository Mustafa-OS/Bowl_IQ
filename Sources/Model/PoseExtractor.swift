import AVFoundation
import CoreGraphics
import Foundation
import Vision

/// Reads a clip and returns the bowler's landmarks, frame by frame.
///
/// Everything happens on the phone. No upload, no account, no waiting on a
/// server — which is also why this is an iOS app and not the web one: Vision
/// and the Neural Engine do in a few seconds what a browser would have to ship
/// a 40 MB video away to do.
///
/// An actor, so the work is off the main thread by construction rather than by
/// remembering to dispatch it.
actor PoseExtractor {

    struct Clip: Sendable {
        let frames: [PoseFrame]
        let fps: Double
        /// Pixel size of the video, needed to undo Vision's square-ish
        /// normalisation when measuring real distances.
        let size: CGSize
        let duration: Double
    }

    enum Failure: Error, LocalizedError {
        case noVideoTrack
        case noBowlerFound
        case vision(String)
        case diagnostics(frames: Int, expected: Int, readerStatus: Int)

        var errorDescription: String? {
            switch self {
            case .noVideoTrack:  "That file has no video in it."
            case .noBowlerFound: "No bowler found in this clip. The whole body needs to be in shot."
            case .vision(let detail): "Vision failed: \(detail)"
            case .diagnostics(let frames, let expected, let status):
                "Read \(frames) of ~\(expected) frames (reader status \(status)), found nobody."
            }
        }
    }

    /// `progress` is called with 0...1 as frames are read.
    func extract(url: URL, progress: @Sendable @escaping (Double) -> Void) async throws -> Clip {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw Failure.noVideoTrack
        }

        let fps = Double(try await track.load(.nominalFrameRate))
        let transform = try await track.load(.preferredTransform)
        let size = try await track.load(.naturalSize).applying(transform)
        let duration = try await asset.load(.duration).seconds

        // Phone video is almost always stored landscape with a rotation
        // attached, so the raw buffer has the bowler lying on their side.
        // Telling Vision which way is up is not a detail: an unrotated
        // portrait clip gives a pose that is ninety degrees wrong and
        // measurements to match.
        let orientation = Self.orientation(for: transform)
        let expected = max(Int((duration * fps).rounded()), 1)

        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            // Modern iPhone video is 10-bit HLG in BT.2020. Decoded as-is it
            // comes out blown to white, so ask the decoder to tone-map down to
            // ordinary Rec. 709 on the way out. This is the common case for
            // user footage, not an edge case.
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        reader.startReading()

        let request = VNDetectHumanBodyPoseRequest()
        let zoomed = VNDetectHumanBodyPoseRequest()
        /// Where the bowler was last seen, to aim the zoomed pass.
        var lastBox: CGRect?
        var frames: [PoseFrame] = []
        frames.reserveCapacity(expected)
        var index = 0
        var firstError: (any Error)?

        while let sample = output.copyNextSampleBuffer() {
            defer { index += 1 }
            guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
            let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds

            let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: orientation)
            do { try handler.perform([request]) }
            catch { if firstError == nil { firstError = error } }

            var points: [Joint: CGPoint] = [:]
            var confidence: [Joint: Float] = [:]

            // One bowler per clip. Where several people are in shot — a batter,
            // an umpire, slips — take the largest, which is the one filling the
            // frame because the camera is pointed at them.
            if let observation = subject(request.results, near: lastBox) {
                (points, confidence) = read(observation, mappedInto: nil)
            }

            // A bowler filmed from the boundary is a fifth of the frame high,
            // which leaves a wrist about four pixels across — not enough to
            // track through the blur of a delivery. So when the bowler is
            // small, look again at just the part of the frame they are in.
            // Vision then has a near-full-frame body to read and the landmarks
            // get dramatically steadier, which is the whole ball game: every
            // speed here is a difference between two landmark positions.
            let box = boundingBox(points) ?? lastBox
            if let box, box.height < 0.55 {
                zoomed.regionOfInterest = expand(box, by: 0.45)
                try? handler.perform([zoomed])
                if let observation = subject(zoomed.results, near: nil) {
                    let (zp, zc) = read(observation, mappedInto: zoomed.regionOfInterest)
                    // Keep whichever reading is more confident, joint by joint.
                    for (joint, p) in zp where (zc[joint] ?? 0) >= (confidence[joint] ?? 0) {
                        points[joint] = p
                        confidence[joint] = zc[joint]
                    }
                }
            }
            lastBox = boundingBox(points) ?? lastBox

            frames.append(PoseFrame(index: index, time: time,
                                    points: points, confidence: confidence))
            if index % 4 == 0 {
                progress(min(Double(index) / Double(expected), 1))
            }
        }
        progress(1)

        guard frames.contains(where: { !$0.isEmpty }) else {
            if let firstError { throw Failure.vision(String(describing: firstError)) }
            throw Failure.diagnostics(frames: frames.count, expected: expected,
                                      readerStatus: reader.status.rawValue)
        }
        return Clip(frames: frames, fps: fps > 1 ? fps : 30,
                    size: CGSize(width: abs(size.width), height: abs(size.height)),
                    duration: duration)
    }

    /// Which way up the stored frames are, from the track's own transform.
    /// Vision then reports landmarks in the orientation a viewer sees, which
    /// is the space every measurement downstream assumes.
    nonisolated static func orientation(for transform: CGAffineTransform) -> CGImagePropertyOrientation {
        switch (transform.a, transform.b, transform.c, transform.d) {
        case (0, 1, -1, 0):   .right     // portrait, home button down
        case (0, -1, 1, 0):   .left      // portrait upside down
        case (-1, 0, 0, -1):  .down      // landscape, rotated 180
        default:              .up
        }
    }

    /// Pull the joints out of an observation. With a region of interest,
    /// Vision reports positions inside that region, so they are mapped back
    /// into whole-frame coordinates here — everything downstream works in
    /// whole-frame space and should not have to know a crop happened.
    private func read(_ observation: VNHumanBodyPoseObservation,
                      mappedInto roi: CGRect?) -> ([Joint: CGPoint], [Joint: Float]) {
        var points: [Joint: CGPoint] = [:]
        var confidence: [Joint: Float] = [:]
        let recognised = (try? observation.recognizedPoints(.all)) ?? [:]
        for joint in Joint.allCases {
            guard let p = recognised[joint.visionName], p.confidence > 0.05 else { continue }
            var location = CGPoint(x: p.location.x, y: p.location.y)
            if let roi {
                location = CGPoint(x: roi.minX + location.x * roi.width,
                                   y: roi.minY + location.y * roi.height)
            }
            points[joint] = location
            confidence[joint] = p.confidence
        }
        return (points, confidence)
    }

    private func boundingBox(_ points: [Joint: CGPoint]) -> CGRect? {
        guard !points.isEmpty else { return nil }
        let xs = points.values.map(\.x), ys = points.values.map(\.y)
        guard let x0 = xs.min(), let x1 = xs.max(),
              let y0 = ys.min(), let y1 = ys.max(), y1 > y0 else { return nil }
        return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    /// Pad the crop generously. A bowling arm leaves the body's bounding box
    /// entirely at the top of its arc, and cropping it off would lose the one
    /// landmark everything depends on.
    private func expand(_ box: CGRect, by fraction: CGFloat) -> CGRect {
        let dx = box.width * fraction, dy = box.height * fraction
        let r = box.insetBy(dx: -dx, dy: -dy)
        let clamped = CGRect(x: max(0, r.minX), y: max(0, r.minY),
                             width: min(1 - max(0, r.minX), r.width),
                             height: min(1 - max(0, r.minY), r.height))
        return clamped.isEmpty ? CGRect(x: 0, y: 0, width: 1, height: 1) : clamped
    }

    /// Pick the bowler, and keep picking the same one.
    ///
    /// There are usually several people in shot — a batter, a keeper, an
    /// umpire, slips. Choosing the largest each frame looks reasonable and is
    /// badly wrong: the choice flips between people as they move, and a body
    /// that "jumps" across the frame between two frames reads downstream as a
    /// hand travelling at three hundred kilometres an hour. So after the first
    /// sighting the subject is whoever is closest to where the subject was,
    /// and size only breaks ties on the first frame.
    private func subject(_ results: [VNHumanBodyPoseObservation]?,
                         near previous: CGRect?) -> VNHumanBodyPoseObservation? {
        guard let results, !results.isEmpty else { return nil }
        guard let previous else { return results.max { extent($0) < extent($1) } }

        let anchor = CGPoint(x: previous.midX, y: previous.midY)
        var best: (observation: VNHumanBodyPoseObservation, distance: CGFloat)?
        for observation in results {
            guard let centre = centroid(observation) else { continue }
            let d = hypot(centre.x - anchor.x, centre.y - anchor.y)
            if best == nil || d < best!.distance { best = (observation, d) }
        }
        // If nobody is near where the subject was, they have left the frame or
        // the camera cut. Fall back to the largest rather than locking on to
        // someone on the other side of the pitch.
        guard let best, best.distance < max(previous.height, 0.25) else {
            return results.max { extent($0) < extent($1) }
        }
        return best.observation
    }

    private func centroid(_ observation: VNHumanBodyPoseObservation) -> CGPoint? {
        guard let points = try? observation.recognizedPoints(.all) else { return nil }
        let good = points.values.filter { $0.confidence > 0.3 }
        guard !good.isEmpty else { return nil }
        let x = good.reduce(0.0) { $0 + $1.location.x } / CGFloat(good.count)
        let y = good.reduce(0.0) { $0 + $1.location.y } / CGFloat(good.count)
        return CGPoint(x: x, y: y)
    }

    private func extent(_ observation: VNHumanBodyPoseObservation) -> CGFloat {
        guard let points = try? observation.recognizedPoints(.all) else { return 0 }
        let ys = points.values.filter { $0.confidence > 0.3 }.map(\.location.y)
        guard let lo = ys.min(), let hi = ys.max() else { return 0 }
        return hi - lo
    }
}
