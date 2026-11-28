import AVKit
import SwiftUI

/// The BowlIQ bar: the ball, the name, nothing else. The same mark the web app
/// uses, so the two read as one product.
struct MastheadBar: View {
    var subtitle: String?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
            Circle().fill(Color.ballRed)
                .frame(width: 12, height: 12)
                .alignmentGuide(.firstTextBaseline) { $0.height * 0.85 }
            Text("BowlIQ")
                .font(.condensed(TypeSize.body + 5))
                .foregroundStyle(Color.textPrimary)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .screenPadding()
        .padding(.vertical, Space.md)
        .floatingGlass(in: Rectangle())
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.separator).frame(height: 1)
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
            VStack(alignment: .leading, spacing: Space.lg) {
                header
                if posts.isEmpty {
                    empty
                } else {
                    ForEach(posts) { post in
                        PostCard(post: post)
                    }
                }
            }
            .screenPadding()
            .padding(.top, Space.lg)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .pitchBackground()
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(club.name)
                .font(.title)
                .foregroundStyle(Color.textPrimary)
            Text(club.where_)
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Text("No deliveries from here yet.")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.textPrimary)
            Text("Film one at this club and it lands on the map with your speed on it. "
                 + "Nobody is the first from \(club.name) twice.")
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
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
                ZStack {
                    // A still of this clip, under the player at all times.
                    // The player shows nothing until it has decoded a frame,
                    // and nothing on a black page is a black rectangle where
                    // the cricket should be.
                    if let url = post.videoURL {
                        ClipThumbnail(url: url, seconds: post.releaseTime ?? 0.8)
                    }
                    LoopingPlayer(player: player)
                }
                // Four by five, the shape a feed gives a portrait post.
                // Nine by sixteen at full width is taller than the screen
                // and pushes the controls off the bottom. Width first, then
                // the ratio: ask for the ratio of content that has no size
                // of its own and it has nothing to be a ratio of.
                .frame(maxWidth: .infinity)
                .aspectRatio(4.0 / 5.0, contentMode: .fit)
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: Radius.card,
                                                  topTrailingRadius: Radius.card,
                                                  style: .continuous))

                SpeedLabel(mph: Double(post.speedMPH), size: TypeSize.title)
                    .padding(.horizontal, Space.md)
                    .padding(.vertical, Space.sm)
                    .background(Color.backdrop.opacity(0.55), in: Capsule())
                    .padding(Space.md)
            }

            VStack(alignment: .leading, spacing: Space.md) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(post.bowler)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.textPrimary)
                    Text(post.note)
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                }

                HStack(spacing: Space.sm) {
                    Button {
                        model.toggleLike(post.id)
                    } label: {
                        Label(liked ? "Liked" : "Like",
                              systemImage: liked ? "heart.fill" : "heart")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(liked ? Color.textPrimary : Color.textSecondary)
                            .padding(.horizontal, Space.md)
                            .padding(.vertical, Space.sm)
                            .background(liked ? Color.ballRed : Color.elevated, in: Capsule())
                            .scaleEffect(liked ? 1.04 : 1)
                            .animation(.spring(response: 0.3, dampingFraction: 0.55),
                                       value: liked)
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.impact(weight: .light), trigger: liked)

                    Button { share() } label: {
                        Label(exporting ? "Making clip" : "Share",
                              systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.textPrimary)
                            .padding(.horizontal, Space.md)
                            .padding(.vertical, Space.sm)
                            .background(Color.elevated, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(exporting)

                    Spacer(minLength: 0)
                }
            }
            .padding(Space.lg)
        }
        .background(Color.surface,
                    in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .stroke(Color.separator, lineWidth: 1)
        }
        .sensoryFeedback(.success, trigger: exporting) { was, now in was && !now }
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
            item.videoComposition = await VideoTone.composition(for: url)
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
        // Clear, not black. Whatever is behind this — a poster frame of the
        // same clip — should show until there is a real video frame to put
        // over it.
        view.backgroundColor = .clear
        view.playerLayer.backgroundColor = UIColor.clear.cgColor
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
        HStack(spacing: Space.md) {
            ZStack {
                Color.elevated
                if let thumbnail {
                    thumbnail.resizable().aspectRatio(contentMode: .fill)
                }
            }
            .frame(width: 44, height: 56)
            .clipShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(Clubs.club(post.clubID)?.name ?? "")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                SpeedLabel(mph: Double(post.speedMPH), size: TypeSize.body)
            }
            .frame(maxWidth: 140, alignment: .leading)
        }
        .padding(Space.sm)
        .floatingGlass(in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .stroke(Color.separator, lineWidth: 1)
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
        await frame(of: url, at: 0.4)
    }

    static func frame(of url: URL, at seconds: Double,
                      maxSize: CGFloat = 600) async -> Image? {
        await uiFrame(of: url, at: seconds, maxSize: maxSize).map(Image.init(uiImage:))
    }

    static func uiFrame(of url: URL, at seconds: Double,
                        maxSize: CGFloat = 600) async -> UIImage? {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxSize, height: maxSize)
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.2, preferredTimescale: 600)
        guard let cg = try? await generator.image(
            at: CMTime(seconds: seconds, preferredTimescale: 600)).image else { return nil }
        return UIImage(cgImage: cg)
    }
}
