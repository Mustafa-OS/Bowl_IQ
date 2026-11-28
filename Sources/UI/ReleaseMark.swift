import SwiftUI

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
