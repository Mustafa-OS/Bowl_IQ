import SwiftUI

/// The footage that ships with the app, offered as something to measure.
///
/// A phone with an empty camera roll should still be able to run the whole
/// pipeline — on a borrowed phone, at a stand, five minutes after install.
/// Every clip here is real cricket, and the one without an archive is marked
/// so, because a clip the app cannot read is a fact about the app worth
/// admitting rather than hiding.
struct SampleClipSheet: View {
    var onPick: (SampleClip) -> Void
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible(), spacing: Space.md),
                           GridItem(.flexible(), spacing: Space.md)]

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: Space.md) {
                ForEach(SampleClip.all) { clip in
                    Button { onPick(clip) } label: { tile(clip) }
                        .buttonStyle(.plain)
                }
            }
            .screenPadding()
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .top) {
            HStack {
                Text("Sample clips")
                    .font(.title)
                    .foregroundStyle(Color.textPrimary)
                Spacer()
                Button("Close") { dismiss() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.textSecondary)
            }
            .screenPadding()
            .padding(.vertical, Space.md)
            .background(.ultraThinMaterial)
        }
        .pitchBackground()
        .presentationBackground(Color.backdrop)
        .presentationDragIndicator(.visible)
    }

    private func tile(_ clip: SampleClip) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Group {
                if let url = clip.url {
                    ClipThumbnail(url: url, seconds: 0.6)
                } else {
                    Color.elevated
                }
            }
                .frame(height: 150)
                .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                .overlay(alignment: .topLeading) {
                    if !clip.hasArchive {
                        Badge(text: "no skeleton", tint: Color.tan)
                            .padding(Space.sm)
                    }
                }

            Text(clip.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.textPrimary)
            Text(clip.detail)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
                .lineLimit(2, reservesSpace: true)
        }
    }
}
