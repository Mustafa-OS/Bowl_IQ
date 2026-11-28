import AVKit
import SwiftUI

/// The one card. Discover, History, Profile, the Map and the Nets Mode
/// summary all use it, so a clip looks the same wherever you meet it.
struct ClipCard: View {
    let item: ClipItem
    /// Plays by itself when it is the thing you are looking at.
    var autoplay = true

    @Environment(AppModel.self) private var model
    @State private var player: AVPlayer?
    @State private var burst: BurstPoint?
    @State private var shareImage: Image?
    @State private var preparingShare = false
    @State private var showingPose = false

    private var liked: Bool { model.isLiked(item.id) }
    private var likes: Int { item.seedLikes + (liked ? 1 : 0) }

    var body: some View {
        ZStack(alignment: .bottom) {
            video
            scrim
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(4.0 / 5.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .stroke(Color.separator, lineWidth: 1)
        }
        .overlay(alignment: .trailing) { actions }
        .overlay { burstLayer }
        .task { await start() }
        .onDisappear { player?.pause() }
    }

    // MARK: - Pieces

    private var insight: ClipInsight? { ClipInsights.shared.insight(for: item) }

    private var video: some View {
        ZStack {
            // The still sits under the player at all times, not instead of
            // it. A player takes a moment to produce its first frame, and
            // for that moment a card with nothing behind it is a black box
            // where a clip should be.
            ClipThumbnail(url: item.videoURL, seconds: item.releaseTime ?? 0.6)

            if showingPose, let insight {
                pose(insight)
            } else if let player {
                LoopingPlayer(player: player)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { location in
            if !liked { model.toggleLike(item.id) }
            burst = BurstPoint(at: location)
        }
    }

    /// The release frame with the action drawn on it.
    ///
    /// Fitted rather than filled, because the landmarks are in the clip's own
    /// normalised space: crop the picture and the skeleton lands beside the
    /// body instead of on it. A letterboxed still that is right beats a
    /// full-bleed one that is a lie.
    private func pose(_ insight: ClipInsight) -> some View {
        ZStack {
            ClipThumbnail(url: item.videoURL, seconds: insight.releaseTime, fit: true)
                .overlay {
                    LivePoseOverlay(frame: insight.releaseFrame,
                                    arm: insight.arm,
                                    frontLeg: insight.frontLeg,
                                    lineWidth: 4)
                }
                .aspectRatio(insight.aspect, contentMode: .fit)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.backdrop)
        .transition(.opacity)
    }

    /// The scrim exists so white text survives whatever the clip looks like.
    private var scrim: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(item.bowler)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                Text(item.club)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                    Text("\(item.speedMPH)")
                        .font(.figure(TypeSize.hero))
                        .foregroundStyle(Color.gold)
                    Text("mph")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.gold.opacity(0.8))
                }

                if showingPose, let insight, let knee = insight.frontKnee {
                    HStack(spacing: Space.sm) {
                        Chip(text: "Front knee \(Int(knee.rounded()))°")
                        if let verdict = insight.frontKneeVerdict {
                            Chip(text: verdict)
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            Spacer(minLength: 72)
        }
        .padding(Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .bottom) {
            LinearGradient(colors: [.clear, Color.backdrop.opacity(0.75), Color.backdrop],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 220)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .allowsHitTesting(false)
        }
    }

    /// The right-hand rail, the way every feed does it.
    private var actions: some View {
        VStack(spacing: Space.lg) {
            Spacer()

            if insight != nil { poseButton }

            Button {
                model.toggleLike(item.id)
            } label: {
                VStack(spacing: Space.xs) {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.system(size: 30))
                        .foregroundStyle(liked ? Color.ballRed : Color.textPrimary)
                        .symbolEffect(.bounce, value: liked)
                    Text("\(likes)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.textPrimary)
                        .contentTransition(.numericText())
                }
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(weight: .light), trigger: liked)

            shareButton
        }
        .padding(.trailing, Space.lg)
        .padding(.bottom, Space.xxl)
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: likes)
    }

    /// Turns the clip into the moment the ball left the hand, with the action
    /// drawn on it. Speed is the headline; this is the sentence under it.
    private var poseButton: some View {
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                showingPose.toggle()
            }
            if showingPose { player?.pause() } else { player?.play() }
        } label: {
            VStack(spacing: Space.xs) {
                Image(systemName: "figure.cricket")
                    .font(.system(size: 26, weight: .semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(showingPose ? Color.gold : Color.textPrimary)
                Text("Action")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(showingPose ? Color.gold : Color.textPrimary)
            }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: showingPose)
    }

    @ViewBuilder
    private var shareButton: some View {
        if let shareImage {
            ShareLink(item: shareImage,
                      preview: SharePreview("\(item.speedMPH) mph on BowlIQ",
                                            image: shareImage)) {
                shareIcon
            }
            .buttonStyle(.plain)
        } else {
            Button {
                Task { await makeShareImage() }
            } label: {
                shareIcon.opacity(preparingShare ? 0.5 : 1)
            }
            .buttonStyle(.plain)
            .disabled(preparingShare)
        }
    }

    private var shareIcon: some View {
        VStack(spacing: Space.xs) {
            Image(systemName: "square.and.arrow.up")
                .font(.system(size: 28))
                .foregroundStyle(Color.textPrimary)
            Text("Share")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.textPrimary)
        }
    }

    @ViewBuilder
    private var burstLayer: some View {
        if let burst {
            HeartBurst(at: burst.location) {
                self.burst = nil
            }
            .allowsHitTesting(false)
        }
    }

    // MARK: - Work

    private func start() async {
        guard autoplay, player == nil else { return }
        let item = AVPlayerItem(url: self.item.videoURL)
        let new = AVPlayer(playerItem: item)
        new.isMuted = true
        new.actionAtItemEnd = .none
        // HDR phone clips render blown out against a dark interface.
        let asset = AVURLAsset(url: self.item.videoURL)
        if let composition = try? await AVMutableVideoComposition
            .videoComposition(withPropertiesOf: asset) {
            composition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
            composition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
            composition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
            item.videoComposition = composition
        }
        player = new
        for _ in 0..<80 {
            if item.status == .readyToPlay { break }
            try? await Task.sleep(for: .milliseconds(40))
        }
        new.play()
    }

    private func makeShareImage() async {
        preparingShare = true
        defer { preparingShare = false }
        shareImage = await StoryCard.render(item: item, rank: model.rank(of: item))
    }
}

private struct BurstPoint: Equatable {
    let location: CGPoint
    init(at location: CGPoint) { self.location = location }
}

/// The heart that jumps out when you double-tap, where you tapped.
struct HeartBurst: View {
    let at: CGPoint
    var onEnd: () -> Void

    @State private var scale: CGFloat = 0.2
    @State private var opacity: Double = 0.9
    @State private var lift: CGFloat = 0

    var body: some View {
        GeometryReader { _ in
            Image(systemName: "heart.fill")
                .font(.system(size: 96))
                .foregroundStyle(Color.ballRed)
                .scaleEffect(scale)
                .opacity(opacity)
                .offset(x: at.x - 48, y: at.y - 48 + lift)
                .shadow(color: Color.ballRed.opacity(0.5), radius: 20)
        }
        .onAppear {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.5)) { scale = 1.1 }
            withAnimation(.easeOut(duration: 0.75)) {
                opacity = 0
                lift = -70
            }
            Task {
                try? await Task.sleep(for: .milliseconds(800))
                onEnd()
            }
        }
    }
}
