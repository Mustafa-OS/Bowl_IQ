import AVFoundation
import SwiftUI

/// The clip with the skeleton locked to it.
///
/// The overlay is drawn from the frame the player is actually showing, not
/// from a timer running alongside it. A skeleton that drifts half a frame
/// from the body underneath is worse than no skeleton: it makes the whole
/// measurement look like decoration.
struct ReplayView: View {
    let analysis: Analysis
    @Binding var frameIndex: Int
    var showsSkeleton = true
    var showsTrail = true
    /// Set by the results screen's slow-motion toggle; nil leaves the
    /// transport's own speed buttons in charge.
    var forcedRate: Float?
    var maxHeight: CGFloat = 420

    @State private var player: AVPlayer?
    @State private var observer: Any?
    @State private var playing = false
    @State private var rate: Float = 0.5

    private var kin: Kinematics { analysis.kinematics }
    private var aspect: CGFloat { CGFloat(kin.aspect) }

    var body: some View {
        VStack(spacing: Space.md) {
            GeometryReader { proxy in
                let rect = videoRect(in: proxy.size)
                ZStack {
                    Color.backdrop
                    PlayerLayer(player: player)
                        .frame(width: rect.width, height: rect.height)
                        .overlay {
                            Color.backdrop.opacity(showsSkeleton
                                                   ? PoseTelestration.videoDim : 0)
                        }
                    SkeletonOverlay(analysis: analysis, frameIndex: frameIndex,
                                    showsSkeleton: showsSkeleton, showsTrail: showsTrail)
                        .frame(width: rect.width, height: rect.height)
                        .allowsHitTesting(false)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                .contentShape(Rectangle())
                .onTapGesture { togglePlay() }
            }
            // A fixed box the clip letterboxes inside, rather than an aspect
            // ratio it dictates: a portrait clip at full width is taller than
            // the screen and pushes everything measured off the bottom of it.
            // The GeometryReader is greedy, so capping its height is the only
            // thing it listens to.
            .frame(height: maxHeight)

            transport
        }
        .onAppear(perform: start)
        .onChange(of: forcedRate) { _, value in
            guard let value else { return }
            rate = value
            if playing { player?.rate = value }
        }
        .onDisappear {
            if let observer { player?.removeTimeObserver(observer) }
            player?.pause()
        }
    }

    // MARK: - Transport

    private var transport: some View {
        VStack(spacing: Space.md) {
            Scrubber(analysis: analysis, frameIndex: $frameIndex) { pause() }

            HStack(spacing: Space.sm) {
                Button { togglePlay() } label: {
                    Image(systemName: playing ? "pause.fill" : "play.fill")
                        .font(.subheadline.weight(.bold))
                        .frame(width: 44, height: 36)
                        .background(Color.elevated,
                                    in: RoundedRectangle(cornerRadius: Radius.button,
                                                         style: .continuous))
                        .foregroundStyle(Color.textPrimary)
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.selection, trigger: playing)

                step(-1, icon: "backward.frame.fill")
                step(1, icon: "forward.frame.fill")

                Spacer(minLength: Space.xs)

                ForEach([0.25, 0.5, 1.0], id: \.self) { value in
                    let active = rate == Float(value)
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                            rate = Float(value)
                        }
                        if playing { player?.rate = rate }
                    } label: {
                        Text(value == 1.0 ? "1×" : "\(value == 0.25 ? "¼" : "½")×")
                            .font(.figure(TypeSize.caption))
                            .foregroundStyle(active ? Color.backdrop : Color.textSecondary)
                            .frame(width: 40, height: 36)
                            .background(active ? Color.textPrimary : Color.elevated,
                                        in: RoundedRectangle(cornerRadius: Radius.button,
                                                             style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                Text(String(format: "%.2fs", kin.time(frameIndex)))
                    .font(.figure(TypeSize.caption))
                    .foregroundStyle(Color.textSecondary)
                    .frame(width: 56, alignment: .trailing)
            }
        }
    }

    private func step(_ delta: Int, icon: String) -> some View {
        Button {
            pause()
            frameIndex = min(max(frameIndex + delta, 0), kin.frameCount - 1)
            seek(to: frameIndex)
        } label: {
            Image(systemName: icon)
                .font(.caption.weight(.bold))
                .frame(width: 44, height: 36)
                .background(Color.elevated,
                            in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                .foregroundStyle(Color.textSecondary)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Playback

    private func start() {
        guard player == nil else { return }
        let item = AVPlayerItem(url: analysis.videoURL)
        // Phone clips are HLG HDR. Left alone the player renders them blown
        // out against a dark interface, so pin playback to Rec. 709.
        Task {
            let asset = AVURLAsset(url: analysis.videoURL)
            if let composition = try? await AVMutableVideoComposition.videoComposition(
                withPropertiesOf: asset) {
                composition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
                composition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
                composition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
                item.videoComposition = composition
            }
        }
        let new = AVPlayer(playerItem: item)
        new.actionAtItemEnd = .pause
        player = new

        // Fine-grained, because at quarter speed a coarse observer makes the
        // skeleton visibly lag the body.
        let interval = CMTime(seconds: 1 / (kin.fps * 2), preferredTimescale: 600)
        observer = new.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
            let index = Int((time.seconds * kin.fps).rounded())
            let clamped = min(max(index, 0), kin.frameCount - 1)
            if clamped != frameIndex { frameIndex = clamped }
            if new.rate == 0 { playing = false }
        }

        // A seek issued before the item is ready is dropped on the floor, and
        // the layer then shows nothing at all until something forces a decode.
        // Wait for readiness, then land on the frame we actually want.
        Task {
            for _ in 0..<60 {
                if item.status == .readyToPlay { break }
                try? await Task.sleep(for: .milliseconds(50))
            }
            seek(to: frameIndex)
        }
    }

    private func togglePlay() {
        guard let player else { return }
        if playing {
            player.pause()
            playing = false
        } else {
            if frameIndex >= kin.frameCount - 2 { seek(to: 0) }
            player.playImmediately(atRate: rate)
            playing = true
        }
    }

    private func pause() {
        player?.pause()
        playing = false
    }

    private func seek(to index: Int) {
        let time = CMTime(seconds: kin.time(index), preferredTimescale: 600)
        player?.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func videoRect(in size: CGSize) -> CGRect {
        let fitted = AVMakeRect(aspectRatio: CGSize(width: aspect, height: 1),
                                insideRect: CGRect(origin: .zero, size: size))
        return fitted
    }
}

/// AVPlayerLayer, because SwiftUI's VideoPlayer insists on its own controls
/// and we need the frame to be exactly the rect the overlay is drawn in.
private struct PlayerLayer: UIViewRepresentable {
    let player: AVPlayer?

    func makeUIView(context: Context) -> PlayerHostView {
        let view = PlayerHostView()
        view.playerLayer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ view: PlayerHostView, context: Context) {
        view.playerLayer.player = player
    }
}

final class PlayerHostView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

/// The skeleton over the replay. The drawing itself lives in
/// `PoseTelestration`, shared with the live camera and the exported clip.
struct SkeletonOverlay: View {
    let analysis: Analysis
    let frameIndex: Int
    var showsSkeleton = true
    var showsTrail = true

    var body: some View {
        Canvas { context, size in
            let kin = analysis.kinematics
            guard kin.frames.indices.contains(frameIndex) else { return }
            let trail = showsTrail
                ? PoseTelestration.trail(from: kin.frames, upTo: frameIndex,
                                         arm: analysis.bowlingSide)
                : []
            if showsSkeleton || !trail.isEmpty {
                PoseTelestration.draw(frame: kin.frames[frameIndex],
                                      arm: analysis.bowlingSide,
                                      in: &context, size: size,
                                      lineWidth: showsSkeleton ? PoseTelestration.lineWidth : 0,
                                      trail: trail,
                                      frontLeg: analysis.frontSide)
            }

            // The one frame the ball leaves the hand.
            if frameIndex == analysis.moments.release,
               let wrist = kin.frames[frameIndex].point(analysis.bowlingSide.wrist(),
                                                        minConfidence: 0.2) {
                let point = CGPoint(x: wrist.x * size.width, y: (1 - wrist.y) * size.height)
                context.stroke(Path(ellipseIn: CGRect(x: point.x - 18, y: point.y - 18,
                                                      width: 36, height: 36)),
                               with: .color(Color.ballRed), lineWidth: 3)
            }
        }
    }
}

/// The timeline, with the key moments marked on it.
struct Scrubber: View {
    let analysis: Analysis
    @Binding var frameIndex: Int
    var onScrub: () -> Void

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let count = max(analysis.kinematics.frameCount - 1, 1)

            ZStack(alignment: .leading) {
                Capsule().fill(Color.elevated).frame(height: 4)

                Capsule()
                    .fill(Color.textSecondary)
                    .frame(width: width * CGFloat(frameIndex) / CGFloat(count), height: 4)

                marker(analysis.moments.backFootContact, count: count, width: width,
                       colour: Color.textSecondary)
                marker(analysis.moments.frontFootContact, count: count, width: width,
                       colour: Color.gold)
                marker(analysis.moments.release, count: count, width: width, colour: Color.ballRed)

                Circle()
                    .fill(Color.textPrimary)
                    .frame(width: 14, height: 14)
                    .offset(x: width * CGFloat(frameIndex) / CGFloat(count) - 6.5)
            }
            .frame(height: 22)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        onScrub()
                        let ratio = min(max(value.location.x / width, 0), 1)
                        frameIndex = Int((ratio * CGFloat(count)).rounded())
                    })
        }
        .frame(height: 22)
    }

    private func marker(_ index: Int?, count: Int, width: CGFloat, colour: Color) -> some View {
        Group {
            if let index {
                Rectangle()
                    .fill(colour)
                    .frame(width: 2, height: 13)
                    .offset(x: width * CGFloat(index) / CGFloat(count) - 1)
            }
        }
    }
}
