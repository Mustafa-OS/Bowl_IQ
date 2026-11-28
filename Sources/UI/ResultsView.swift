import Photos
import SwiftUI

struct ResultsView: View {
    let analysis: Analysis
    @Environment(AppModel.self) private var model

    @State private var frameIndex = 0
    @State private var showsSkeleton = true
    @State private var slowMo = false
    @State private var sharing: SharePayload?
    @State private var exporting = false
    @State private var exportProgress: Double = 0
    @State private var shownSpeed: Double = 0
    @State private var saved = false

    private var speed: Measurement? { analysis.measurement("release_hand_speed") }

    /// The four that go in the grid. The headline is already the hero, so it
    /// is not repeated here.
    private var tiles: [Measurement] {
        analysis.measurements.filter { $0.key != "release_hand_speed" }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                header
                ReplayView(analysis: analysis, frameIndex: $frameIndex,
                           showsSkeleton: showsSkeleton, forcedRate: slowMo ? 0.25 : nil)
                controls
                hero
                grid
                actions
                if let pose = analysis.pose3D, pose.isUsable {
                    Pose3DView(pose: pose, bowlingSide: analysis.bowlingSide)
                }
                footnote
            }
            .screenPadding()
            .padding(.bottom, Space.xxl)
        }
        .pitchBackground()
        .scrollIndicators(.hidden)
        .onAppear {
            frameIndex = analysis.moments.release
            // The number climbs to what it is, because a speed appearing out
            // of nowhere is just a label and a speed arriving is a result.
            shownSpeed = 0
            withAnimation(.easeOut(duration: 1.0)) {
                shownSpeed = speed?.value ?? 0
            }
            if ProcessInfo.processInfo.arguments.contains("-export") { export() }
        }
        .sheet(item: $sharing) { ShareSheet(items: [$0.url]) }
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
            Color.clear.frame(width: 40, height: 40)
        }
        .padding(.top, Space.sm)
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
                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) { slowMo.toggle() }
            } label: {
                Chip(text: "0.25×", systemImage: "tortoise",
                     tint: slowMo ? Color.backdrop : Color.textSecondary)
                    .background(slowMo ? Color.gold : .clear, in: Capsule())
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.selection, trigger: slowMo)

            Button { frameIndex = analysis.moments.release } label: {
                Chip(text: "Release", systemImage: "smallcircle.filled.circle",
                     tint: Color.ballRed)
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
    }

    private var hero: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .lastTextBaseline, spacing: Space.sm) {
                Text("\(Int(shownSpeed.rounded()))")
                    .font(.figure(TypeSize.hero + 20))
                    .foregroundStyle(Color.gold)
                    .shadow(color: Color.gold.opacity(0.5), radius: 24)
                    .contentTransition(.numericText())
                Text("mph")
                    .font(.title)
                    .foregroundStyle(Color.gold.opacity(0.8))
                Spacer()
            }
            Text(speed?.isAvailable == true
                 ? "Hand speed at release, \(analysis.bowlingSide.label.lowercased())-arm. "
                   + "An indication, not a radar gun."
                 : speed?.detail ?? "")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var grid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: Space.md),
                            GridItem(.flexible(), spacing: Space.md)],
                  spacing: Space.md) {
            ForEach(tiles) { MetricTile(measurement: $0) }
        }
    }

    private var actions: some View {
        HStack(spacing: Space.md) {
            Button {
                model.toggleLike(analysis.videoURL.lastPathComponent)
            } label: {
                let liked = model.isLiked(analysis.videoURL.lastPathComponent)
                actionLabel(liked ? "Liked" : "Like",
                            symbol: liked ? "heart.fill" : "heart",
                            tint: liked ? Color.ballRed : Color.textPrimary)
            }
            .buttonStyle(.plain)

            Button { export() } label: {
                actionLabel(exporting ? "\(Int(exportProgress * 100))%" : "Share",
                            symbol: "square.and.arrow.up", tint: Color.textPrimary,
                            fill: Color.ballRed)
            }
            .buttonStyle(.plain)
            .disabled(exporting)

            Button { save() } label: {
                actionLabel(saved ? "Saved" : "Save",
                            symbol: saved ? "checkmark" : "square.and.arrow.down",
                            tint: Color.textPrimary)
            }
            .buttonStyle(.plain)
            .disabled(saved)
        }
        .sensoryFeedback(.success, trigger: saved)
        .sensoryFeedback(.success, trigger: exporting) { was, now in was && !now }
    }

    private func actionLabel(_ text: String, symbol: String, tint: Color,
                             fill: Color = .elevated) -> some View {
        Label(text, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Space.md)
            .background(fill, in: RoundedRectangle(cornerRadius: Radius.button,
                                                   style: .continuous))
    }

    private var footnote: some View {
        Text("Measured on this phone from \(analysis.kinematics.frameCount) frames. "
             + "Distances are scaled by your height (\(Int(model.statureCM)) cm). "
             + "BowlIQ describes movement; it does not diagnose injury.")
            .font(.caption)
            .foregroundStyle(Color.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Work

    private func export() {
        exporting = true
        exportProgress = 0
        Task {
            let video = await VideoExport.render(analysis: analysis) { exportProgress = $0 }
            var url = video
            if url == nil {
                url = await ShareCard.render(analysis: analysis, frameIndex: frameIndex)
            }
            exporting = false
            if let url { sharing = SharePayload(url: url) }
        }
    }

    private func save() {
        Task {
            let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            guard status == .authorized || status == .limited else { return }
            let url = analysis.videoURL
            try? await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }
            saved = true
        }
    }
}

/// One metric, as a tile. Value, unit, and a verdict where there is one worth
/// giving.
struct MetricTile: View {
    let measurement: Measurement

    var body: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text(measurement.label)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
                .lineLimit(2, reservesSpace: true)

            HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                Text(measurement.formatted)
                    .font(.figure(TypeSize.title))
                    .foregroundStyle(measurement.isAvailable ? Color.textPrimary
                                                             : Color.textSecondary)
                Text(measurement.unit)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }

            if let verdict = measurement.verdict {
                Label(verdict.label, systemImage: verdict.isGood
                      ? "checkmark.circle.fill" : "arrow.up.circle.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(verdict.isGood ? Color.good : Color.workOn)
            } else {
                Text(measurement.isAvailable ? "for context" : "not measured")
                    .font(.caption2)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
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
