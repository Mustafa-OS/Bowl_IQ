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

    static func render(item: ClipItem, rank: Int?, field: Int = 0) async -> Image? {
        // The same reading of the clip the feed card uses, so the card that
        // leaves the app and the card inside it agree about which arm bowls
        // and which frame the ball left.
        let insight = ClipInsights.shared.insight(for: item)
        let frameTime = insight?.releaseTime ?? item.releaseTime ?? 0.8
        guard let still = await Thumbnails.uiFrame(of: item.videoURL, at: frameTime,
                                                   maxSize: 1600) else { return nil }

        let card = StoryCardView(item: item, rank: rank, field: field,
                                 still: Image(uiImage: still), insight: insight)
            .frame(width: 1080, height: 1920)

        let renderer = ImageRenderer(content: card)
        renderer.scale = 1
        renderer.isOpaque = true
        guard let image = renderer.uiImage else { return nil }
        return Image(uiImage: image)
    }
}

private struct StoryCardView: View {
    let item: ClipItem
    let rank: Int?
    let field: Int
    let still: Image
    let insight: ClipInsight?

    var body: some View {
        ZStack {
            Color.backdrop

            // The frame, across the top two thirds — fitted, not filled.
            // The landmarks are in the clip's own normalised space, so a
            // cropped picture puts the skeleton beside the bowler instead of
            // on them, and the one thing this card has to prove is that a
            // machine looked at the body.
            ZStack {
                still
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .overlay {
                        if let insight {
                            Canvas { context, size in
                                PoseTelestration.draw(frame: insight.releaseFrame,
                                                      arm: insight.arm,
                                                      in: &context, size: size,
                                                      lineWidth: 10, trail: [],
                                                      frontLeg: insight.frontLeg)
                            }
                        }
                    }
                    .aspectRatio(insight?.aspect ?? 0.8, contentMode: .fit)
            }
            .frame(width: 1080, height: 1240)
            .clipped()
            .frame(maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 0) {
                Spacer()

                HStack(alignment: .lastTextBaseline, spacing: 18) {
                    Text("\(item.speedMPH)")
                        .font(.condensed(ExportSize.hero).monospacedDigit())
                        .foregroundStyle(Color.gold)
                    Text("mph")
                        .font(.condensed(ExportSize.unit))
                        .foregroundStyle(Color.gold.opacity(0.85))
                    Spacer(minLength: 0)
                }

                Text("Can you beat \(item.speedMPH) mph?")
                    .font(.condensed(68))
                    .foregroundStyle(Color.textPrimary)
                    .padding(.top, 8)

                HStack(spacing: 16) {
                    if let rank {
                        // Rank among what this app has actually measured and
                        // what it ships with. Saying so is the difference
                        // between a boast and a number.
                        Text(field > 0 ? "#\(rank) of \(field)" : "#\(rank) on BowlIQ")
                            .font(.system(size: ExportSize.body, weight: .bold))
                            .foregroundStyle(Color.backdrop)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(Color.gold, in: Capsule())
                    }
                    Text(item.club)
                        .font(.system(size: ExportSize.body, weight: .medium))
                        .foregroundStyle(Color.textSecondary)
                    Spacer(minLength: 0)
                }
                .padding(.top, 28)

                HStack(spacing: 14) {
                    Circle().fill(Color.ballRed).frame(width: 26, height: 26)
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
