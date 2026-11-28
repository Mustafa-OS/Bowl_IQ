import AVKit
import SwiftUI

/// The BowlIQ bar: the ball, the name, nothing else. The same mark the web app
/// uses, so the two read as one product.
struct MastheadBar: View {
    var subtitle: String?

    var body: some View {
        HStack(spacing: 9) {
            Circle().fill(Color.ball).frame(width: 13, height: 13)
            Text("BowlIQ")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color.bone)
            if let subtitle {
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.bone.opacity(0.4))
                    .padding(.leading, 2)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.hairline).frame(height: 1)
        }
    }
}

/// What a club looks like when you tap it.
struct ClubSheet: View {
    let club: Club
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var posts: [Post] { Clubs.posts(at: club.id) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if posts.isEmpty {
                    empty
                } else {
                    ForEach(posts) { post in
                        PostCard(post: post)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)
            .padding(.bottom, 36)
        }
        .scrollIndicators(.hidden)
        .background(Color.ground)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(club.name)
                .font(.display(23))
                .foregroundStyle(Color.bone)
            Text(club.where_)
                .font(.system(size: 13.5))
                .foregroundStyle(Color.bone.opacity(0.5))
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("No deliveries from here yet.")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.bone.opacity(0.85))
            Text("Film one at this club and it lands on the map with your speed on it. "
                 + "Nobody is the first from \(club.name) twice.")
                .font(.system(size: 13))
                .foregroundStyle(Color.bone.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .panel(16)
    }
}

/// One posted delivery: the clip, the number, and the two things you can do
/// with it.
struct PostCard: View {
    let post: Post
    @Environment(AppModel.self) private var model
    @State private var player: AVPlayer?
    @State private var sharing: SharePayload?
    @State private var exporting = false

    private var liked: Bool { model.isLiked(post.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                LoopingPlayer(player: player)
                    // Four by five, the shape a feed gives a portrait post.
                    // Nine by sixteen at full width is taller than the screen
                    // and pushes the controls off the bottom.
                    .aspectRatio(4.0 / 5.0, contentMode: .fit)
                    .frame(maxWidth: .infinity)
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: 10,
                                                      topTrailingRadius: 10,
                                                      style: .continuous))

                HStack(alignment: .lastTextBaseline, spacing: 5) {
                    Text("\(post.speedKMH)")
                        .font(.readout(34, .bold))
                        .foregroundStyle(.white)
                    Text("km/h")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.pitchLight)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.black.opacity(0.35), in: Capsule())
                .padding(14)
            }

            VStack(alignment: .leading, spacing: 11) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(post.bowler)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.bone)
                    Text(post.note)
                        .font(.system(size: 12.5))
                        .foregroundStyle(Color.bone.opacity(0.48))
                }

                HStack(spacing: 9) {
                    Button {
                        model.toggleLike(post.id)
                    } label: {
                        Label(liked ? "Liked" : "Like",
                              systemImage: liked ? "heart.fill" : "heart")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(liked ? Color.ball : Color.bone.opacity(0.75))
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(liked ? Color.ball.opacity(0.13) : Color.elevated,
                                        in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.impact(weight: .light), trigger: liked)

                    Button { share() } label: {
                        Label(exporting ? "Making clip…" : "Share",
                              systemImage: "square.and.arrow.up")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color.sunken)
                            .padding(.horizontal, 14).padding(.vertical, 9)
                            .background(Color.pitch, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(exporting)

                    Spacer(minLength: 0)
                }
            }
            .padding(14)
        }
        .background(Color.elevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.hairline, lineWidth: 1)
        }
        .task {
            start()
            if ProcessInfo.processInfo.arguments.contains("-share") {
                try? await Task.sleep(for: .milliseconds(500))
                share()
            }
        }
        .onDisappear { player?.pause() }
        .sheet(item: $sharing) { ShareSheet(items: [$0.url]) }
    }

    private func start() {
        guard player == nil, let url = post.videoURL else { return }
        let item = AVPlayerItem(url: url)
        let new = AVPlayer(playerItem: item)
        new.isMuted = true
        new.actionAtItemEnd = .none
        player = new
        Task {
            // HDR phone clips render blown out without this.
            let asset = AVURLAsset(url: url)
            if let composition = try? await AVMutableVideoComposition
                .videoComposition(withPropertiesOf: asset) {
                composition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
                composition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
                composition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
                item.videoComposition = composition
            }
            // Playing before the item is ready leaves the layer blank.
            for _ in 0..<80 {
                if item.status == .readyToPlay { break }
                try? await Task.sleep(for: .milliseconds(40))
            }
            await new.seek(to: .zero)
            new.play()
        }
    }

    /// Share re-runs the clip through the analyser so the exported video is
    /// the real thing rather than a copy of the source.
    private func share() {
        guard let url = post.videoURL else { return }
        exporting = true
        Task {
            await model.exportShareClip(url: url, archiveName: post.clipID,
                                        credit: Clubs.club(post.clubID)?.name) { made in
                exporting = false
                if let made { sharing = SharePayload(url: made) }
            }
        }
    }
}

/// A muted clip that loops, the way every feed does it.
struct LoopingPlayer: UIViewRepresentable {
    let player: AVPlayer?

    func makeUIView(context: Context) -> PlayerHostView {
        let view = PlayerHostView()
        view.playerLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PlayerHostView, context: Context) {
        view.playerLayer.player = player
        guard let player, context.coordinator.observing !== player.currentItem else { return }
        context.coordinator.observing = player.currentItem
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem, queue: .main) { _ in
                player.seek(to: .zero)
                player.play()
            }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    /// Holds the item we have already hooked the loop up to, so repeated
    /// layout passes do not stack observers on the same clip.
    final class Coordinator {
        var observing: AVPlayerItem?
    }
}

/// A delivery as it appears in the strip under the map.
struct PostStrip: View {
    let post: Post
    @State private var thumbnail: Image?

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Color.sunken
                if let thumbnail {
                    thumbnail.resizable().aspectRatio(contentMode: .fill)
                }
            }
            .frame(width: 44, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(Clubs.club(post.clubID)?.name ?? "")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.bone)
                    .lineLimit(1)
                HStack(alignment: .lastTextBaseline, spacing: 3) {
                    Text("\(post.speedKMH)")
                        .font(.readout(16, .bold))
                        .foregroundStyle(Color.pitchLight)
                    Text("km/h")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.bone.opacity(0.45))
                }
            }
            .frame(maxWidth: 140, alignment: .leading)
        }
        .padding(8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.hairline, lineWidth: 1)
        }
        .task {
            guard thumbnail == nil, let url = post.videoURL else { return }
            thumbnail = await Thumbnails.first(of: url)
        }
    }
}

/// One frame out of a clip, for the strip. Cheap enough to do on the fly.
enum Thumbnails {
    static func first(of url: URL) async -> Image? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 220, height: 220)
        guard let cg = try? await generator.image(
            at: CMTime(seconds: 0.4, preferredTimescale: 600)).image else { return nil }
        return Image(uiImage: UIImage(cgImage: cg))
    }
}
