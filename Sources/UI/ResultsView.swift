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
            VStack(alignment: .leading, spacing: Space.lg) {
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
            .screenPadding()
            .padding(.bottom, Space.xxl)
        }
        .background(Color.backdrop.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .sensoryFeedback(.success, trigger: exporting) { was, now in was && !now }
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-3d") else { return }
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                scroller.scrollTo("pose3d", anchor: .center)
            }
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
        HStack(spacing: Space.md) {
            Button { model.reset() } label: {
                Image(systemName: "chevron.left")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(Color.elevated, in: Circle())
            }
            .buttonStyle(.plain)

            Spacer()

            Text(analysis.clipName)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.textSecondary)

            Spacer()

            Button { export() } label: {
                ZStack {
                    Circle().fill(Color.seam).frame(width: 40, height: 40)
                    if exporting {
                        Circle()
                            .trim(from: 0, to: exportProgress)
                            .stroke(Color.textPrimary,
                                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 28, height: 28)
                    } else {
                        Image(systemName: "square.and.arrow.up")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.textPrimary)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(exporting)
        }
        .padding(.top, Space.sm)
    }

    /// The number people came for.
    private var hero: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .lastTextBaseline, spacing: Space.sm) {
                Text(speed?.formatted ?? "—")
                    .font(.figure(TypeSize.hero))
                    .foregroundStyle(Color.flame)
                    .contentTransition(.numericText())
                VStack(alignment: .leading, spacing: 0) {
                    Text("mph")
                        .font(.body.weight(.bold))
                        .foregroundStyle(Color.flame.opacity(0.75))
                    Text("hand speed")
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
                Spacer()
            }
            Text(speed?.isAvailable == true
                 ? "At release, \(analysis.bowlingSide.label.lowercased())-arm. An indication, not a radar gun."
                 : speed?.detail ?? "")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var controls: some View {
        HStack(spacing: Space.sm) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                    showsSkeleton.toggle()
                }
            } label: {
                Chip(text: "Skeleton", systemImage: "figure.cricket",
                     tint: showsSkeleton ? Color.textPrimary : Color.textSecondary)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: showsSkeleton)

            Button {
                frameIndex = analysis.moments.release
            } label: {
                Chip(text: "Jump to release", systemImage: "smallcircle.filled.circle",
                     tint: Color.seam)
            }
            .buttonStyle(.plain)

            Spacer()
        }
    }

    private var moments: some View {
        HStack(spacing: Space.sm) {
            momentChip("Back foot", analysis.moments.backFootContact, Color.textSecondary)
            momentChip("Front foot", analysis.moments.frontFootContact, Color.flame)
            momentChip("Release", analysis.moments.release, Color.seam)
        }
    }

    private func momentChip(_ label: String, _ index: Int?, _ colour: Color) -> some View {
        Button {
            if let index { frameIndex = index }
        } label: {
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(spacing: Space.xs) {
                    Circle().fill(colour).frame(width: 6, height: 6)
                    Text(label)
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
                Text(index.map { String(format: "%.2fs", analysis.kinematics.time($0)) } ?? "—")
                    .font(.figure(TypeSize.body))
                    .foregroundStyle(index == nil ? Color.textSecondary : Color.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(Space.md)
        }
        .buttonStyle(.plain)
        .disabled(index == nil)
    }

    private var metrics: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionLabel(text: "The action")
            ForEach(analysis.measurements.filter { $0.key != "release_hand_speed" }) { m in
                HStack(alignment: .firstTextBaseline, spacing: Space.md) {
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text(m.label)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(m.isAvailable ? Color.textPrimary
                                                           : Color.textSecondary)
                        Text(m.detail)
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: Space.sm)
                    HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                        Text(m.formatted)
                            .font(.figure(TypeSize.title))
                            .foregroundStyle(m.isAvailable ? Color.flame : Color.textSecondary)
                        Text(m.unit)
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                    }
                }
                .card(Space.lg)
            }
        }
    }

    private var footnote: some View {
        Text("Measured on this phone from \(analysis.kinematics.frameCount) frames. "
             + "Distances are scaled by your height (\(Int(model.statureCM)) cm). "
             + "BowlIQ describes movement; it does not diagnose injury.")
            .font(.caption)
            .foregroundStyle(Color.textSecondary)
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
