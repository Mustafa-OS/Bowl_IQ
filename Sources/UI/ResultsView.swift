import SwiftUI

struct ResultsView: View {
    let analysis: Analysis
    @Environment(AppModel.self) private var model

    @State private var frameIndex = 0
    @State private var showsSkeleton = true
    @State private var sharing: SharePayload?
    @State private var exporting = false
    @State private var exportProgress: Double = 0

    private var speed: Measurement? { analysis.measurement("release_hand_speed") }

    var body: some View {
        ScrollViewReader { scroller in
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                hero
                ReplayView(analysis: analysis, frameIndex: $frameIndex,
                           showsSkeleton: showsSkeleton)
                controls
                moments
                if let pose = analysis.pose3D, pose.isUsable {
                    Pose3DView(pose: pose, bowlingSide: analysis.bowlingSide)
                        .id("pose3d")
                }
                metrics
                footnote
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
        }
        .background(Color.ground.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-3d") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation { scroller.scrollTo("pose3d", anchor: .center) }
        }
        .onAppear {
            frameIndex = analysis.moments.release
            // Screenshot/verification hook: render the share clip on open and
            // leave it where a test can find it.
            if ProcessInfo.processInfo.arguments.contains("-export") { export() }
        }
        .sheet(item: $sharing) { payload in
            ShareSheet(items: [payload.url])
        }
        }
    }

    // MARK: - Pieces

    private var header: some View {
        HStack {
            Button { model.reset() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.bone.opacity(0.7))
                    .frame(width: 36, height: 36)
                    .background(Color.elevated, in: Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            Text(analysis.clipName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.bone.opacity(0.75))

            Spacer()

            Button { export() } label: {
                ZStack {
                    Circle().fill(Color.pitch).frame(width: 36, height: 36)
                    if exporting {
                        Circle()
                            .trim(from: 0, to: exportProgress)
                            .stroke(Color.sunken, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 26, height: 26)
                    } else {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Color.sunken)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(exporting)
        }
        .padding(.top, 6)
    }

    /// The number people came for.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                Text(speed?.formatted ?? "—")
                    .font(.readout(68, .bold))
                    .foregroundStyle(Color.bone)
                    .contentTransition(.numericText())
                VStack(alignment: .leading, spacing: 0) {
                    Text("km/h")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.pitchLight)
                    Text("hand speed")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.bone.opacity(0.45))
                }
                Spacer()
            }
            Text(speed?.isAvailable == true
                 ? "At release, \(analysis.bowlingSide.label.lowercased())-arm. An indication, not a radar gun."
                 : speed?.detail ?? "")
                .font(.system(size: 12.5))
                .foregroundStyle(Color.bone.opacity(0.5))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Toggle(isOn: $showsSkeleton) {
                Label("Skeleton", systemImage: "figure.cricket")
                    .font(.system(size: 13, weight: .medium))
            }
            .toggleStyle(.button)
            .tint(Color.pitch)
            .foregroundStyle(Color.bone)

            Button {
                frameIndex = analysis.moments.release
            } label: {
                Label("Jump to release", systemImage: "smallcircle.filled.circle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.ball)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.ball.opacity(0.13), in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)

            Spacer()
        }
    }

    private var moments: some View {
        HStack(spacing: 8) {
            momentChip("Back foot", analysis.moments.backFootContact, Color.bone.opacity(0.45))
            momentChip("Front foot", analysis.moments.frontFootContact, Color.tele)
            momentChip("Release", analysis.moments.release, Color.ball)
        }
    }

    private func momentChip(_ label: String, _ index: Int?, _ colour: Color) -> some View {
        Button {
            if let index { frameIndex = index }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Circle().fill(colour).frame(width: 5, height: 5)
                    Text(label)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.bone.opacity(0.6))
                }
                Text(index.map { String(format: "%.2fs", analysis.kinematics.time($0)) } ?? "—")
                    .font(.readout(13, .semibold))
                    .foregroundStyle(index == nil ? Color.bone.opacity(0.3) : Color.bone)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .panel(11)
        }
        .buttonStyle(.plain)
        .disabled(index == nil)
    }

    private var metrics: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "The action")
            ForEach(analysis.measurements.filter { $0.key != "release_hand_speed" }) { m in
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(m.label)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Color.bone.opacity(m.isAvailable ? 0.95 : 0.45))
                        Text(m.detail)
                            .font(.system(size: 11.5))
                            .foregroundStyle(Color.bone.opacity(0.45))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 6)
                    HStack(alignment: .lastTextBaseline, spacing: 3) {
                        Text(m.formatted)
                            .font(.readout(20, .semibold))
                            .foregroundStyle(m.isAvailable ? Color.pitchLight : Color.bone.opacity(0.3))
                        Text(m.unit)
                            .font(.system(size: 11))
                            .foregroundStyle(Color.bone.opacity(0.4))
                    }
                }
                .panel(13)
            }
        }
    }

    private var footnote: some View {
        Text("Measured on this phone from \(analysis.kinematics.frameCount) frames. "
             + "Distances are scaled by your height (\(Int(model.statureCM)) cm). "
             + "BowlIQ describes movement; it does not diagnose injury.")
            .font(.system(size: 11))
            .foregroundStyle(Color.bone.opacity(0.35))
            .fixedSize(horizontal: false, vertical: true)
    }

    /// Build the clip people actually post: the delivery, slowed down, with
    /// the skeleton and the numbers burned in, sized for a vertical feed.
    private func export() {
        exporting = true
        exportProgress = 0
        Task {
            let video = await VideoExport.render(analysis: analysis) { value in
                exportProgress = value
            }
            // A still is better than nothing if the encoder refuses the clip.
            var url = video
            if url == nil {
                url = await ShareCard.render(analysis: analysis, frameIndex: frameIndex)
            }
            exporting = false
            if let url { sharing = SharePayload(url: url) }
        }
    }
}

struct SharePayload: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
