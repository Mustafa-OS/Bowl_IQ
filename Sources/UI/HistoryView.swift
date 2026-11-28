import AVKit
import SwiftUI

/// Everything you have measured, newest first.
struct HistoryView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                Text("History")
                    .font(.hero)
                    .foregroundStyle(Color.textPrimary)

                if model.history.isEmpty {
                    empty
                } else {
                    ForEach(model.history) { entry in
                        ClipCard(item: entry.item(bowler: "You", club: "Your clips"))
                            .contextMenu {
                                Button(role: .destructive) {
                                    model.deleteHistory(entry)
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                }
                            }
                    }
                }
            }
            .screenPadding()
            .padding(.top, Space.sm)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .pitchBackground()
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            Text("Nothing measured yet.")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.textPrimary)
            Text("Every delivery you film or upload lands here, with the clip it was "
                 + "measured from.")
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func row(_ entry: HistoryEntry) -> some View {
        HStack(spacing: Space.lg) {
            ClipThumbnail(url: entry.url)
                .frame(width: 56, height: 70)
                .clipShape(RoundedRectangle(cornerRadius: Radius.button, style: .continuous))

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(entry.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text(entry.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }

            Spacer(minLength: Space.sm)
            SpeedLabel(mph: Double(entry.speedMPH), size: TypeSize.title)
        }
        .card()
        .contextMenu {
            Button(role: .destructive) { model.deleteHistory(entry) } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }
}

/// One frame out of a clip, for lists. Cheap enough to do on the fly.
struct ClipThumbnail: View {
    let url: URL
    var seconds: Double = 0.4
    /// Fitted rather than filled. Anything drawing landmarks over the still
    /// needs the whole frame, uncropped, or the drawing lands in the wrong
    /// place.
    var fit = false
    @State private var image: Image?

    var body: some View {
        // The picture is an overlay, not a sibling in a stack: a fill-scaled
        // image is larger than the box it is shown in, and as a sibling it
        // grows the layout, which quietly pushes whatever is aligned to the
        // bottom of the card off the bottom of the card.
        Color.elevated
            .overlay {
                if let image {
                    image.resizable().aspectRatio(contentMode: fit ? .fit : .fill)
                }
            }
            .clipped()
        .task(id: url) {
            guard image == nil else { return }
            image = await Thumbnails.frame(of: url, at: seconds)
        }
    }
}
