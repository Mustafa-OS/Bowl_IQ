import AVFoundation
import SwiftUI
import UIKit

/// The thing that leaves the app.
///
/// This is the growth loop, and it only works if the card is worth posting on
/// its own: the frame the ball leaves the hand, the skeleton that proves a
/// machine measured it, and one number big enough to read at thumbnail size.
/// A club bowler has never seen their own release frame with a number on it.
enum ShareCard {

    static func render(analysis: Analysis, frameIndex: Int) async -> URL? {
        let index = analysis.moments.release
        guard let still = await still(from: analysis, at: index) else { return nil }

        let card = CardView(analysis: analysis, frameIndex: index, still: Image(uiImage: still))
            .frame(width: 1080, height: 1920)

        let renderer = ImageRenderer(content: card)
        renderer.scale = 1
        renderer.isOpaque = true
        guard let image = renderer.uiImage,
              let data = image.jpegData(compressionQuality: 0.92) else { return nil }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("bowliq-\(Int(Date().timeIntervalSince1970)).jpg")
        guard (try? data.write(to: url)) != nil else { return nil }
        return url
    }

    private static func still(from analysis: Analysis, at index: Int) async -> UIImage? {
        let asset = AVURLAsset(url: analysis.videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let time = CMTime(seconds: analysis.kinematics.time(index), preferredTimescale: 600)
        guard let cg = try? await generator.image(at: time).image else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// 1080 × 1920, the shape every vertical feed wants.
private struct CardView: View {
    let analysis: Analysis
    let frameIndex: Int
    let still: Image

    private var speed: Measurement? { analysis.measurement("release_hand_speed") }

    private var supporting: [Measurement] {
        analysis.measurements
            .filter { $0.key != "release_hand_speed" && $0.isAvailable }
            .prefix(2)
            .map { $0 }
    }

    var body: some View {
        ZStack {
            Color.ground

            VStack(spacing: 0) {
                Spacer(minLength: 0)

                ZStack {
                    still
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                    GeometryReader { proxy in
                        let rect = AVMakeRect(
                            aspectRatio: CGSize(width: analysis.kinematics.aspect, height: 1),
                            insideRect: CGRect(origin: .zero, size: proxy.size))
                        SkeletonOverlay(analysis: analysis, frameIndex: frameIndex,
                                        showsSkeleton: true, showsTrail: true)
                            .frame(width: rect.width, height: rect.height)
                            .offset(x: rect.minX, y: rect.minY)
                    }
                }
                .frame(width: 1080)
                .clipped()

                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 0) {
                Spacer()

                HStack(alignment: .lastTextBaseline, spacing: 16) {
                    Text(speed?.formatted ?? "—")
                        .font(.system(size: 250, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white)
                    VStack(alignment: .leading, spacing: -6) {
                        Text("km/h")
                            .font(.system(size: 66, weight: .bold))
                            .foregroundStyle(Color.pitchLight)
                        Text("hand speed at release")
                            .font(.system(size: 30, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    Spacer()
                }

                HStack(spacing: 14) {
                    ForEach(supporting) { m in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(m.label)
                                .font(.system(size: 24, weight: .medium))
                                .foregroundStyle(.white.opacity(0.5))
                            HStack(alignment: .lastTextBaseline, spacing: 5) {
                                Text(m.formatted)
                                    .font(.system(size: 46, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(.white)
                                Text(m.unit)
                                    .font(.system(size: 24))
                                    .foregroundStyle(.white.opacity(0.45))
                            }
                        }
                        .padding(22)
                        .background(Color.elevated.opacity(0.92),
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, 26)

                HStack(spacing: 12) {
                    Circle().fill(Color.ball).frame(width: 22, height: 22)
                    Text("BowlIQ")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(.white)
                    Text("· measured on a phone")
                        .font(.system(size: 28))
                        .foregroundStyle(.white.opacity(0.45))
                    Spacer()
                }
                .padding(.top, 40)
            }
            .padding(.horizontal, 64)
            .padding(.bottom, 110)
            .background(alignment: .bottom) {
                LinearGradient(colors: [.clear, Color.ground.opacity(0.85), Color.ground],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 1150)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(width: 1080, height: 1920)
    }
}
