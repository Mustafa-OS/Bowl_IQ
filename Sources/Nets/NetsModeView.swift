import AVFoundation
import SwiftUI

/// Prop the phone side-on at the nets, tap Start, bowl your over.
struct NetsModeView: View {
    var onClose: () -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var session: NetsSession?
    @State private var showingDebug = false

    var body: some View {
        ZStack {
            PitchBackground()

            if let session {
                switch session.stage {
                case .ready, .running:
                    live(session)
                case .finishing:
                    working
                case .done:
                    NetsSummaryView(session: session, onClose: close)
                }
            }
        }
        .task {
            let new = NetsSession(arm: model.bowlingArm, statureCM: model.statureCM)
            session = new

            // Deep link for testing without bowling, and for the Simulator,
            // where neither the camera nor Vision exists. Checked before the
            // camera is touched: replaying a clip does not need one, and
            // asking for permission first leaves the run stuck behind a
            // dialog nothing is going to answer.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-nets"), i + 1 < args.count,
               let sample = AppModel.samples.first(where: { $0.id == args[i + 1] }),
               let url = sample.url {
                await new.replay(url: url, archiveName: sample.id)
                return
            }
            await new.prepareCamera()
        }
        .onDisappear { session?.teardown() }
        .statusBarHidden()
    }

    private func close() {
        session?.teardown()
        dismiss()
        onClose()
    }

    // MARK: - Live

    private func live(_ session: NetsSession) -> some View {
        ZStack {
            if session.cameraReady {
                NetsPreview(session: session.session).ignoresSafeArea()
            }
            // The clip darkens so the telestration and the number read against
            // whatever the nets happen to look like.
            Color.backdrop.opacity(0.35).ignoresSafeArea()

            if let pose = session.livePose {
                LivePoseOverlay(frame: pose, arm: model.bowlingArm,
                                trail: session.handTrail)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }

            VStack(spacing: 0) {
                topBar(session)
                Spacer(minLength: 0)
                readout(session)
                Spacer(minLength: 0)
                controls(session)
            }
            .screenPadding()
            .padding(.vertical, Space.xl)
        }
        .sheet(isPresented: $showingDebug) {
            NetsDebugSheet { sample in
                showingDebug = false
                guard let url = sample.url else { return }
                Task { await session.replay(url: url, archiveName: sample.id) }
            }
        }
    }

    private func topBar(_ session: NetsSession) -> some View {
        HStack(spacing: Space.md) {
            Button { close() } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .frame(width: 40, height: 40)
                    .floatingGlass(in: Circle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            if session.justDetected {
                HStack(spacing: Space.sm) {
                    Circle().fill(Color.ballRed).frame(width: 10, height: 10)
                    Text("Ball")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.textPrimary)
                }
                .padding(.horizontal, Space.md)
                .padding(.vertical, Space.sm)
                .floatingGlass()
                .transition(.scale.combined(with: .opacity))
            }

            Button { showingDebug = true } label: {
                Image(systemName: "ladybug")
                    .font(.body)
                    .foregroundStyle(Color.textSecondary)
                    .frame(width: 40, height: 40)
                    .floatingGlass(in: Circle())
            }
            .buttonStyle(.plain)
        }
    }

    /// Big enough to read from the bowler's mark, twenty metres away.
    private func readout(_ session: NetsSession) -> some View {
        VStack(spacing: Space.sm) {
            if let mph = session.lastSpeedMPH {
                Text("\(mph)")
                    .font(.figure(132))
                    .foregroundStyle(Color.gold)
                    .shadow(color: Color.gold.opacity(0.5), radius: 30)
                    .contentTransition(.numericText())
                Text("mph")
                    .font(.title)
                    .foregroundStyle(Color.gold.opacity(0.8))
            } else if session.stage == .running {
                Text("Bowling")
                    .font(.title)
                    .foregroundStyle(Color.textSecondary)
            }

            if !session.balls.isEmpty {
                Text("Ball \(session.balls.count) of \(session.ballsInOver)")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .padding(.top, Space.sm)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: session.lastSpeedMPH)
        .sensoryFeedback(.impact(weight: .heavy), trigger: session.balls.count)
    }

    private func controls(_ session: NetsSession) -> some View {
        VStack(spacing: Space.md) {
            if let note = session.activityNote {
                Label(note, systemImage: "lock.iphone")
                    .font(.caption)
                    .foregroundStyle(Color.tan)
            }
            if let problem = session.problem {
                Text(problem)
                    .font(.caption)
                    .foregroundStyle(Color.gold)
                    .multilineTextAlignment(.center)
            }

            switch session.stage {
            case .ready:
                // The ball, turning slowly, above the only button. A screen
                // that is otherwise a camera preview and one control has
                // room for exactly one piece of furniture.
                CricketBall(size: 92, rolling: true)
                    .padding(.bottom, Space.md)
                Button("Start the over") { session.start() }
                    .buttonStyle(PrimaryButtonStyle())
                    .disabled(!session.cameraReady)
                Text("Prop the phone side-on, whole body in frame.")
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            case .running:
                Button("End the over") { session.stop() }
                    .buttonStyle(SecondaryButtonStyle())
            default:
                EmptyView()
            }
        }
    }

    private var working: some View {
        VStack(spacing: Space.lg) {
            ProgressView().tint(Color.textPrimary)
            Text("Measuring the over")
                .font(.title)
                .foregroundStyle(Color.textPrimary)
            Text("Cutting each delivery out of the recording.")
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
        }
    }
}

/// The over, once it is over.
struct NetsSummaryView: View {
    let session: NetsSession
    var onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Your over")
                        .font(.hero)
                        .foregroundStyle(Color.textPrimary)
                    Text("^[\(session.balls.count) delivery](inflect: true)"
                         + (session.fastestMPH.map { ", fastest \($0) mph" } ?? ""))
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                }

                if session.balls.isEmpty {
                    Text("No deliveries spotted. Make sure the whole body is in frame "
                         + "and the bowling arm goes above the head.")
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card()
                }

                ForEach(session.balls) { ball in
                    if let url = ball.clipURL, let mph = ball.speedMPH {
                        VStack(alignment: .leading, spacing: Space.sm) {
                            HStack(spacing: Space.sm) {
                                Text("Ball \(ball.number)")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(Color.textPrimary)
                                if mph == session.fastestMPH {
                                    Text("FASTEST")
                                        .font(.caption2.weight(.black))
                                        .foregroundStyle(Color.backdrop)
                                        .padding(.horizontal, Space.sm)
                                        .padding(.vertical, 2)
                                        .background(Color.gold, in: Capsule())
                                }
                            }
                            ClipCard(item: ClipItem(
                                id: ball.id.uuidString, videoURL: url,
                                bowler: "You", club: "Nets session", speedMPH: mph,
                                releaseTime: Clipper.before))
                        }
                    } else {
                        NetsBallRow(ball: ball, isFastest: false)
                    }
                }

                Button("Done") { onClose() }
                    .buttonStyle(PrimaryButtonStyle())
                    .padding(.top, Space.sm)
            }
            .screenPadding()
            .padding(.top, Space.xl)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .pitchBackground()
    }
}

struct NetsBallRow: View {
    let ball: NetsBall
    let isFastest: Bool

    var body: some View {
        HStack(spacing: Space.lg) {
            if let url = ball.clipURL {
                ClipThumbnail(url: url, seconds: 1.6)
                    .frame(width: 60, height: 75)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            }

            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(spacing: Space.sm) {
                    Text("Ball \(ball.number)")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.textPrimary)
                    if isFastest {
                        Text("FASTEST")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(Color.backdrop)
                            .padding(.horizontal, Space.sm)
                            .padding(.vertical, 2)
                            .background(Color.gold, in: Capsule())
                    }
                }
                if let problem = ball.problem {
                    Text(problem)
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: Space.sm)
            if let mph = ball.speedMPH {
                SpeedLabel(mph: Double(mph), size: TypeSize.title)
            }
        }
        .card()
    }
}

/// Pick a bundled clip and run the whole thing over it. The camera and Vision
/// are both absent in the Simulator, so this is the only way to exercise any
/// of this without going to the nets.
struct NetsDebugSheet: View {
    var onPick: (AppModel.Sample) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            Text("Run on a clip")
                .font(.title)
                .foregroundStyle(Color.textPrimary)
            Text("Replays a clip's landmarks through the same detector the camera "
                 + "feeds, so the whole flow can be tested without bowling.")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            ForEach(AppModel.samples) { sample in
                Button { onPick(sample) } label: {
                    HStack(spacing: Space.md) {
                        Image(systemName: "play.circle.fill")
                            .font(.title3)
                            .foregroundStyle(Color.ballRed)
                        VStack(alignment: .leading, spacing: Space.xs) {
                            Text(sample.title)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.textPrimary)
                            Text(sample.subtitle)
                                .font(.caption)
                                .foregroundStyle(Color.textSecondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .card()
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .screenPadding()
        .padding(.vertical, Space.xl)
        .pitchBackground()
        .presentationDetents([.height(460)])
        .presentationBackground(Color.backdrop)
    }
}

/// The camera, behind everything.
struct NetsPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewHostView {
        let view = PreviewHostView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewHostView, context: Context) {}
}
