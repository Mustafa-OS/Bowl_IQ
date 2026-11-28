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
            VStack(alignment: .leading, spacing: Space.xl) {
                masthead
                actions
                heightRow
                note
            }
            .screenPadding()
            .padding(.top, Space.sm)
            .padding(.bottom, Space.xxl)
        }
        .background(Color.backdrop.ignoresSafeArea())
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
        .sensoryFeedback(.impact(weight: .medium), trigger: showingCamera)
        .sensoryFeedback(.success, trigger: importing) { was, now in was && !now }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            importing = true
            Task { await load(item) }
        }
    }

    // MARK: - Pieces

    private var masthead: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            ReleaseMark(pose: model.heroPose)
                .frame(height: 250)
                .frame(maxWidth: .infinity)
                .padding(.top, Space.md)

            Text("BowlIQ")
                .font(.hero)
                .foregroundStyle(Color.textPrimary)

            Text("Film a delivery. Get your speed, your action and a clip worth posting.")
                .font(.body)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var actions: some View {
        VStack(spacing: Space.md) {
            Button { showingCamera = true } label: {
                Label("Film a delivery", systemImage: "video.fill")
            }
            .buttonStyle(FilmButtonStyle())

            PhotosPicker(selection: $photoItem, matching: .videos, photoLibrary: .shared()) {
                Label(importing ? "Loading clip" : "Analyse a clip",
                      systemImage: "square.and.arrow.down")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Space.lg)
                    .background(Color.elevated,
                                in: RoundedRectangle(cornerRadius: Radius.button,
                                                     style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                            .stroke(Color.separator, lineWidth: 1)
                    }
            }
            .disabled(importing)
        }
    }

    private var note: some View {
        Text("Everything runs on this phone. Nothing is uploaded, and it works "
             + "with no signal at all.")
            .font(.caption)
            .foregroundStyle(Color.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var heightRow: some View {
        Button { showingHeight = true } label: {
            HStack(spacing: Space.md) {
                Image(systemName: "ruler")
                Text("Your height: \(Int(model.statureCM)) cm")
                Spacer(minLength: Space.xs)
                Text("Change")
                    .foregroundStyle(Color.seam)
            }
            .font(.subheadline)
            .foregroundStyle(Color.textSecondary)
            .card(Space.lg)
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
/// Not an illustration of a cricket ball — a real bowler's real release, read
/// off a real clip in three dimensions, turning slowly so the first thing
/// anyone sees is the thing the app does.
struct ReleaseMark: View {
    let pose: Pose3D?
    @State private var yaw: Double = 0.3

    var body: some View {
        Canvas { context, size in
            guard let pose else { return }
            Pose3DFigure.draw(pose: pose, bowlingSide: .right, yaw: yaw, pitch: 0.1,
                              in: &context, size: size, scale: Double(size.height) * 0.40,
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
            VStack(alignment: .leading, spacing: Space.lg) {
                Text("Every distance here is measured against you.")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                Text("There is no radar and no calibration card. The app works out how "
                     + "far things moved by comparing them to your height in the frame, "
                     + "so this is the one number it needs from you.")
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(alignment: .firstTextBaseline, spacing: Space.sm) {
                    Text("\(Int(model.statureCM))")
                        .font(.hero)
                        .foregroundStyle(Color.flame)
                    Text("cm")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.textSecondary)
                }
                Slider(value: $model.statureCM, in: 140...215, step: 1)
                    .tint(Color.seam)

                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .padding(Space.xl)
            .background(Color.backdrop.ignoresSafeArea())
            .navigationTitle("Your height")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.height(420)])
        .preferredColorScheme(.dark)
    }
}
