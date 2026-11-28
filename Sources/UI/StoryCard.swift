import AVFoundation
import SwiftUI
import UIKit

/// The thing that leaves the app: one 1080 x 1920 image, built to be read in
/// about a second while someone's thumb is already moving.
///
/// So: the release frame, the skeleton that proves a machine measured it, one
/// enormous number, and a question with the asker's name on it. Everything
/// else is small.
enum StoryCard {

    static func render(item: ClipItem, rank: Int?) async -> Image? {
        var release = item.releaseTime
        if release == nil { release = await releaseTime(for: item) }
        let frameTime = release ?? 0.8
        guard let still = await Thumbnails.uiFrame(of: item.videoURL, at: frameTime,
                                                   maxSize: 1600) else { return nil }
        let pose = await poseFrame(for: item, at: frameTime)

        let card = StoryCardView(item: item, rank: rank,
                                 still: Image(uiImage: still), pose: pose)
            .frame(width: 1080, height: 1920)

        let renderer = ImageRenderer(content: card)
        renderer.scale = 1
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return nil }
        return Image(uiImage: image)
    }

    /// Where the ball leaves the hand, if the clip's landmarks are bundled.
    private static func releaseTime(for item: ClipItem) async -> Double? {
        guard let archive = item.archiveName.flatMap(ClipArchive.bundled) else { return nil }
        let analysis = Analyser.analyse(clip: archive.clip, url: item.videoURL,
                                        name: "", statureMetres: 1.78)
        return analysis.map { $0.kinematics.time($0.moments.release) }
    }

    private static func poseFrame(for item: ClipItem, at time: Double) async -> PoseFrame? {
        guard let archive = item.archiveName.flatMap(ClipArchive.bundled) else { return nil }
        return archive.clip.frames.min { a, b in
            abs(a.time - time) < abs(b.time - time)
        }
    }
}

private struct StoryCardView: View {
    let item: ClipItem
    let rank: Int?
    let still: Image
    let pose: PoseFrame?

    var body: some View {
        ZStack {
            Color.backdrop

            // The frame, filling the top two thirds.
            ZStack {
                still
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                if let pose {
                    GeometryReader { proxy in
                        Canvas { context, size in
                            PoseTelestration.draw(frame: pose, arm: .right, in: &context,
                                                  size: size, lineWidth: 10, trail: [])
                        }
                        .frame(width: proxy.size.width, height: proxy.size.height)
                    }
                }
            }
            .frame(width: 1080, height: 1240)
            .clipped()
            .frame(maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 0) {
                Spacer()

                HStack(alignment: .lastTextBaseline, spacing: 18) {
                    Text("\(item.speedMPH)")
                        .font(.condensed(ExportSize.hero).monospacedDigit())
                        .foregroundStyle(Color.flame)
                    Text("mph")
                        .font(.condensed(ExportSize.unit))
                        .foregroundStyle(Color.flame.opacity(0.85))
                    Spacer(minLength: 0)
                }

                Text("Can you beat \(item.speedMPH) mph?")
                    .font(.condensed(68))
                    .foregroundStyle(Color.textPrimary)
                    .padding(.top, 8)

                HStack(spacing: 16) {
                    if let rank {
                        Text("#\(rank) in London")
                            .font(.system(size: ExportSize.body, weight: .bold))
                            .foregroundStyle(Color.backdrop)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(Color.flame, in: Capsule())
                    }
                    Text(item.club)
                        .font(.system(size: ExportSize.body, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                    Spacer(minLength: 0)
                }
                .padding(.top, 28)

                HStack(spacing: 14) {
                    Circle().fill(Color.seam).frame(width: 26, height: 26)
                    Text("BowlIQ")
                        .font(.condensed(ExportSize.wordmark))
                        .foregroundStyle(Color.textPrimary)
                    Spacer(minLength: 0)
                    Text("Get BowlIQ")
                        .font(.system(size: ExportSize.caption, weight: .semibold))
                        .foregroundStyle(Color.backdrop)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 12)
                        .background(Color.textPrimary, in: Capsule())
                }
                .padding(.top, 44)
            }
            .padding(.horizontal, 64)
            .padding(.bottom, 110)
            .background(alignment: .bottom) {
                LinearGradient(colors: [.clear, Color.backdrop.opacity(0.9), Color.backdrop],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: 900)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
        }
        .frame(width: 1080, height: 1920)
    }
}
