import SwiftUI

/// Prop the phone up, bowl an over, never touch it again.
///
/// Phase 1 scaffolding: the screen exists and the Film sheet can reach it.
/// The session itself — continuous capture, on-device delivery detection,
/// per-ball clips and the spoken speed — is built in the next phase.
struct NetsModeView: View {
    var onClose: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.backdrop.ignoresSafeArea()

            VStack(spacing: Space.lg) {
                Spacer()
                Image(systemName: "sportscourt.fill")
                    .font(.largeTitle)
                    .foregroundStyle(Color.seam)
                Text("Nets Mode")
                    .font(.hero)
                    .foregroundStyle(Color.textPrimary)
                Text("Prop the phone side-on, tap Start, and bowl your over.")
                    .font(.body)
                    .foregroundStyle(Color.textSecondary)
                    .multilineTextAlignment(.center)
                Spacer()
                Button("Close") { dismiss(); onClose() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .screenPadding()
            .padding(.bottom, Space.xl)
        }
    }
}
