import AVKit
import PhotosUI
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @State private var photoItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var showingHeight = false
    @State private var importing = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                masthead
                actions
                samples
                heightRow
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 40)
        }
        .background(Color.ground.ignoresSafeArea())
        .scrollIndicators(.hidden)
        .fullScreenCover(isPresented: $showingCamera) {
            CaptureView { url in
                showingCamera = false
                model.analyse(url: url, name: "Your delivery")
            } onCancel: {
                showingCamera = false
            }
        }
        .sheet(isPresented: $showingHeight) { HeightSheet() }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            importing = true
            Task { await load(item) }
        }
    }

    // MARK: - Pieces

    private var masthead: some View {
        VStack(alignment: .leading, spacing: 10) {
            ReleaseMark(pose: model.heroPose)
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)

            Text("BowlIQ")
                .font(.display(34))
                .foregroundStyle(Color.bone)

            Text("Film a delivery. Get your speed, your action and a clip worth posting.")
                .font(.system(size: 15))
                .foregroundStyle(Color.bone.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actions: some View {
        VStack(spacing: 10) {
            Button { showingCamera = true } label: {
                Label("Film a delivery", systemImage: "video.fill")
            }
            .buttonStyle(PitchButtonStyle())

            PhotosPicker(selection: $photoItem, matching: .videos, photoLibrary: .shared()) {
                Label(importing ? "Loading clip…" : "Analyse a clip",
                      systemImage: "square.and.arrow.down")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color.bone)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Color.elevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.hairline, lineWidth: 1)
                    }
            }
            .disabled(importing)
        }
    }

    private var samples: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionLabel(text: "Or try one of these")
            ForEach(AppModel.samples) { sample in
                Button {
                    guard let url = sample.url else { return }
                    model.analyse(url: url, name: sample.title, archiveName: sample.id)
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(sample.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Color.bone)
                            Text(sample.subtitle)
                                .font(.system(size: 12.5))
                                .foregroundStyle(Color.bone.opacity(0.5))
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 22))
                            .foregroundStyle(Color.pitch)
                    }
                    .panel(14)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var heightRow: some View {
        Button { showingHeight = true } label: {
            HStack(spacing: 8) {
                Image(systemName: "ruler")
                Text("Your height: \(Int(model.statureCM)) cm")
                Spacer(minLength: 4)
                Text("Change")
                    .foregroundStyle(Color.pitchLight)
            }
            .font(.system(size: 13))
            .foregroundStyle(Color.bone.opacity(0.55))
            .panel(13)
        }
        .buttonStyle(.plain)
    }

    /// Photo-library videos live in a container the app cannot read directly,
    /// so copy the bytes out before handing a URL to the analyser.
    private func load(_ item: PhotosPickerItem) async {
        defer { importing = false; photoItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("import-\(UUID().uuidString).mov")
        guard (try? data.write(to: url)) != nil else { return }
        model.analyse(url: url, name: "Your clip")
    }
}

/// The mark: the release position, turning.
///
/// Not an illustration of a cricket ball — the house rules rule out clip-art,
/// and this is better than an illustration anyway. It is a real bowler's real
/// release, read off a real clip in three dimensions, turning slowly so the
/// first thing anyone sees is the thing the app does.
struct ReleaseMark: View {
    let pose: Pose3D?
    @State private var yaw: Double = 0.3

    var body: some View {
        Canvas { context, size in
            guard let pose else { return }
            Pose3DFigure.draw(pose: pose, bowlingSide: .right, yaw: yaw, pitch: 0.1,
                              in: &context, size: size, scale: Double(size.height) * 0.34,
                              showsGround: false)
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                yaw += 0.007
            }
        }
    }
}

struct HeightSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text("Every distance here is measured against you.")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Color.bone)
                Text("There is no radar and no calibration card. The app works out how "
                     + "far things moved by comparing them to your height in the frame, "
                     + "so this is the one number it needs from you.")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.bone.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Text("\(Int(model.statureCM))")
                        .font(.readout(40, .bold))
                        .foregroundStyle(Color.pitchLight)
                    Text("cm")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Color.bone.opacity(0.5))
                }
                Slider(value: $model.statureCM, in: 140...215, step: 1)
                    .tint(Color.pitch)

                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(PitchButtonStyle())
            }
            .padding(20)
            .background(Color.ground.ignoresSafeArea())
            .navigationTitle("Your height")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.height(420)])
        .preferredColorScheme(.dark)
    }
}
