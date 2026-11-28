import AVFoundation
import CoreGraphics
import CoreImage
import Foundation
import UIKit

/// Burns the analysis into a vertical clip you can post.
///
/// This is the loop the whole app turns on. A club bowler has no idea how fast
/// they bowl and no way to show anyone — so the output is not a report, it is
/// a nine-by-sixteen clip with their own release frame, their own skeleton and
/// one big number, ready for the share sheet.
///
/// Rendered frame by frame rather than with a Core Animation overlay: the
/// skeleton has to change every frame, and hand-drawing each one is both
/// simpler to reason about and exact.
enum VideoExport {

    static let width = 1080
    static let height = 1920
    /// Seconds of clip kept either side of release.
    static let leadIn = 1.6
    static let leadOut = 1.1
    /// Posted clips of a delivery want to be slow enough to see.
    static let slowdown = 2.0

    /// `credit` is the club the delivery came from. It goes on the clip
    /// because that is what makes the loop social rather than personal: a
    /// number is a brag, a number with a club under it is a challenge to
    /// everyone else at that club.
    static func render(analysis: Analysis, credit: String? = nil,
                       progress: @MainActor @escaping (Double) -> Void) async -> URL? {
        let kin = analysis.kinematics
        let asset = AVURLAsset(url: analysis.videoURL)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first,
              let reader = try? AVAssetReader(asset: asset) else { return nil }
        // The reader hands back the stored frames with the rotation not
        // applied, so the painter has to apply it. Use the same orientation
        // enum Vision was given rather than the raw transform: Core Image's
        // y-up space and the transform's y-down convention disagree, and
        // applying the matrix directly turns the clip upside down.
        let transform = (try? await track.load(.preferredTransform)) ?? .identity
        let orientation = PoseExtractor.orientation(for: transform)

        let releaseTime = kin.time(analysis.moments.release)
        let start = max(releaseTime - leadIn, 0)
        let end = min(releaseTime + leadOut, kin.time(kin.frameCount - 1))
        reader.timeRange = CMTimeRange(
            start: CMTime(seconds: start, preferredTimescale: 600),
            duration: CMTime(seconds: max(end - start, 0.5), preferredTimescale: 600))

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
        reader.add(output)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("bowliq-\(Int(Date().timeIntervalSince1970)).mp4")
        try? FileManager.default.removeItem(at: url)
        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return nil }

        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 9_000_000],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
            ])
        guard writer.canAdd(input) else { return nil }
        writer.add(input)

        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        reader.startReading()

        let painter = Painter(analysis: analysis, width: width, height: height,
                              range: start...end, orientation: orientation, credit: credit)
        let ciContext = CIContext()
        let expected = max(Int((end - start) * kin.fps), 1)
        var written = 0

        while let sample = output.copyNextSampleBuffer() {
            guard let source = CMSampleBufferGetImageBuffer(sample) else { continue }
            let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
            let frameIndex = min(max(Int((time * kin.fps).rounded()), 0), kin.frameCount - 1)

            guard let pool = adaptor.pixelBufferPool else { break }
            var target: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target)
            guard let target else { break }

            painter.draw(source: source, poseFrame: frameIndex,
                         into: target, ciContext: ciContext)

            // Stretch the timeline to slow the delivery down.
            let presentation = CMTime(seconds: (time - start) * slowdown,
                                      preferredTimescale: 600)
            while !input.isReadyForMoreMediaData {
                try? await Task.sleep(for: .milliseconds(8))
            }
            adaptor.append(target, withPresentationTime: presentation)

            written += 1
            if written % 3 == 0 {
                let value = min(Double(written) / Double(expected), 1)
                await progress(value)
            }
        }

        input.markAsFinished()
        await writer.finishWriting()
        await progress(1)
        return writer.status == .completed ? url : nil
    }
}

/// Draws one output frame: the clip, the telestration, and the numbers.
private extension CGRect {
    /// Core Graphics draws with y up; text is laid out with y down. This is
    /// the same edge, expressed in the other one's terms.
    func maxYInFlippedSpace(height: CGFloat) -> CGFloat { height - minY }
}

private final class Painter {
    let analysis: Analysis
    let width: Int
    let height: Int
    /// Where the video sits inside the vertical frame.
    let videoRect: CGRect
    /// The part of the source frame we actually show, in normalised source
    /// coordinates.
    let crop: CGRect

    let orientation: CGImagePropertyOrientation
    let credit: String?

    init(analysis: Analysis, width: Int, height: Int, range: ClosedRange<Double>,
         orientation: CGImagePropertyOrientation, credit: String?) {
        self.credit = credit
        self.analysis = analysis
        self.width = width
        self.height = height
        self.orientation = orientation

        // The lower third carries the numbers; the clip gets everything above.
        // The clip gets everything above the numbers. These two add up with
        // the text block below to exactly 1920 — change one and check the
        // other, or the wordmark lands on top of a stat.
        let topInset: CGFloat = 150
        let videoHeight: CGFloat = 1080
        videoRect = CGRect(x: 0, y: CGFloat(height) - topInset - videoHeight,
                           width: CGFloat(width), height: videoHeight)

        // Crop to the bowler rather than letterboxing the whole ground. A wide
        // shot squeezed into a vertical frame leaves the bowler about a
        // seventh of the width, which is unwatchable at thumbnail size — and a
        // clip nobody watches is a loop that never closes.
        let aspect = CGFloat(analysis.kinematics.aspect)
        let outputAspect = videoRect.width / videoRect.height
        let cropWidth = min(outputAspect / aspect, 1.0)
        let cropHeight = min(cropWidth * aspect / outputAspect, 1.0)

        let kin = analysis.kinematics
        var centres: [CGFloat] = []
        for i in kin.frames.indices where range.contains(kin.time(i)) {
            if let p = kin.frames[i].pelvis { centres.append(p.x) }
        }
        centres.sort()
        let centre = centres.isEmpty ? 0.5 : centres[centres.count / 2]
        let x = min(max(centre - cropWidth / 2, 0), 1 - cropWidth)
        crop = CGRect(x: x, y: (1 - cropHeight) / 2, width: cropWidth, height: cropHeight)
    }

    func draw(source: CVPixelBuffer, poseFrame: Int,
              into target: CVPixelBuffer, ciContext: CIContext) {
        CVPixelBufferLockBaseAddress(target, [])
        defer { CVPixelBufferUnlockBaseAddress(target, []) }

        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(target),
            width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(target),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue
                | CGBitmapInfo.byteOrder32Little.rawValue) else { return }

        // Core Graphics has y up; the drawing below is written that way.
        context.setFillColor(Ink.backdrop.cgColor)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))

        // Turn the frame the right way up, then bring it back to the origin
        // so the crop below can work in plain 0...1 coordinates.
        var ci = CIImage(cvPixelBuffer: source).oriented(orientation)
        ci = ci.transformed(by: CGAffineTransform(translationX: -ci.extent.minX,
                                                  y: -ci.extent.minY))
        let full = ci.extent
        let cropped = CGRect(x: full.minX + crop.minX * full.width,
                             y: full.minY + crop.minY * full.height,
                             width: crop.width * full.width,
                             height: crop.height * full.height)
        if let cg = ciContext.createCGImage(ci, from: cropped) {
            context.draw(cg, in: videoRect)
            // Take a little light out of the clip so the telestration reads.
            context.setFillColor(Ink.backdrop.withAlphaComponent(
                PoseTelestration.videoDim).cgColor)
            context.fill(videoRect)
        }

        drawTelestration(poseFrame: poseFrame, in: context)
        drawNumbers(in: context)
    }

    private func screen(_ p: CGPoint) -> CGPoint {
        // Vision's origin is bottom-left with y up, and so is Core Graphics'.
        // The landmark is first expressed relative to the crop, so the
        // skeleton follows the same framing the picture does.
        let x = (p.x - crop.minX) / crop.width
        let y = (p.y - crop.minY) / crop.height
        return CGPoint(x: videoRect.minX + x * videoRect.width,
                       y: videoRect.minY + y * videoRect.height)
    }

    private func drawTelestration(poseFrame: Int, in context: CGContext) {
        let kin = analysis.kinematics
        guard kin.frames.indices.contains(poseFrame) else { return }
        let frame = kin.frames[poseFrame]

        // The hand's path over the last half second.
        let side = analysis.bowlingSide
        context.setLineWidth(5)
        context.setStrokeColor(Ink.gold.withAlphaComponent(0.6).cgColor)
        context.setLineCap(.round)
        var started = false
        for i in max(0, poseFrame - Int(kin.fps * 0.5))...poseFrame {
            guard let p = kin.frames[i].point(side.wrist(), minConfidence: 0.3) else { continue }
            let point = screen(p)
            if started { context.addLine(to: point) } else { context.move(to: point); started = true }
        }
        if started { context.strokePath() }

        // Limbs, coloured by what they are: the bowling arm is the thing
        // being measured, the front leg the thing being braced. Same scheme
        // as the app's own overlay, scaled up for a 1080-wide canvas.
        let front = analysis.frontSide
        context.setLineCap(.round)
        for (a, b) in Skeleton.bones {
            guard let p = frame.point(a, minConfidence: 0.25),
                  let q = frame.point(b, minConfidence: 0.25) else { continue }
            context.setLineWidth(11)
            context.setStrokeColor(UIColor(PoseTelestration.colour(a, b, arm: side,
                                                                   frontLeg: front)).cgColor)
            context.move(to: screen(p))
            context.addLine(to: screen(q))
            context.strokePath()
        }

        // Joints, each glowing in its own colour.
        for joint in Joint.allCases where joint != .nose && joint != .root {
            guard let p = frame.point(joint, minConfidence: 0.25) else { continue }
            let point = screen(p)
            let tint = UIColor(PoseTelestration.jointColour(joint, arm: side, frontLeg: front))
            context.saveGState()
            context.setShadow(offset: .zero, blur: 14, color: tint.cgColor)
            context.setFillColor(tint.cgColor)
            context.fillEllipse(in: CGRect(x: point.x - 8, y: point.y - 8,
                                           width: 16, height: 16))
            context.restoreGState()
        }

        // The decisive moment.
        if poseFrame == analysis.moments.release,
           let wrist = frame.point(side.wrist(), minConfidence: 0.2) {
            let point = screen(wrist)
            context.setStrokeColor(Ink.ballRed.cgColor)
            context.setLineWidth(5)
            context.strokeEllipse(in: CGRect(x: point.x - 34, y: point.y - 34,
                                             width: 68, height: 68))
        }
    }

    private func drawNumbers(in context: CGContext) {
        let speed = analysis.measurement("release_hand_speed")
        let supporting = analysis.measurements
            .filter { $0.key != "release_hand_speed" && $0.isAvailable }
            .prefix(2)

        // Text draws top-down, so flip for this section only.
        context.saveGState()
        context.translateBy(x: 0, y: CGFloat(height))
        context.scaleBy(x: 1, y: -1)

        let left: CGFloat = 72
        // Flipped space: y counts down from the top, so this sits just under
        // the clip.
        var y = videoRect.maxYInFlippedSpace(height: CGFloat(height)) + 76

        text(speed?.formatted ?? "—", font: .condensed(ExportSize.hero),
             colour: Ink.gold, at: CGPoint(x: left, y: y), in: context)

        let numberWidth = (speed?.formatted ?? "—").size(withAttributes: [
            .font: UIFont.condensed(ExportSize.hero)]).width
        text(speed?.unit ?? "mph", font: .condensed(ExportSize.unit),
             colour: Ink.gold,
             at: CGPoint(x: left + numberWidth + 22, y: y + 96), in: context)
        text("hand speed at release", font: .systemFont(ofSize: ExportSize.body, weight: .medium),
             colour: Ink.textSecondary,
             at: CGPoint(x: left + numberWidth + 24, y: y + 168), in: context)

        y += 268
        var x = left
        for m in supporting {
            text(m.label, font: .systemFont(ofSize: ExportSize.caption, weight: .medium),
                 colour: Ink.textSecondary,
                 at: CGPoint(x: x, y: y), in: context)
            text("\(m.formatted) \(m.unit)",
                 font: .condensed(ExportSize.title),
                 colour: Ink.textPrimary, at: CGPoint(x: x, y: y + 34), in: context)
            x += 400
        }

        // The loop: whoever sees this should know they can measure their own.
        y = CGFloat(height) - 170
        context.setFillColor(Ink.ballRed.cgColor)
        context.fillEllipse(in: CGRect(x: left, y: y + 12, width: 24, height: 24))
        text("BowlIQ", font: .condensed(ExportSize.wordmark),
             colour: Ink.textPrimary, at: CGPoint(x: left + 40, y: y), in: context)
        if let credit {
            let width = "BowlIQ".size(withAttributes: [
                .font: UIFont.condensed(ExportSize.wordmark)]).width
            text("· \(credit)", font: .systemFont(ofSize: ExportSize.body, weight: .medium),
                 colour: Ink.textSecondary,
                 at: CGPoint(x: left + 56 + width, y: y + 6), in: context)
        }
        text("How fast do you bowl?", font: .systemFont(ofSize: ExportSize.body, weight: .medium),
             colour: Ink.textSecondary,
             at: CGPoint(x: left, y: y + 58), in: context)

        context.restoreGState()
    }

    private func text(_ string: String, font: UIFont, colour: UIColor,
                      at point: CGPoint, in context: CGContext) {
        UIGraphicsPushContext(context)
        string.draw(at: point, withAttributes: [.font: font, .foregroundColor: colour])
        UIGraphicsPopContext()
    }
}
