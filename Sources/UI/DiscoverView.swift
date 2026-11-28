import SwiftUI

/// The feed. Phase 6 gives this its carousel, segments and refresh; for now it
/// is the deliveries that exist, newest first.
struct DiscoverView: View {
    @Environment(AppModel.self) private var model
    @State private var selected: Club?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                Text("Discover")
                    .font(.hero)
                    .foregroundStyle(Color.textPrimary)

                ForEach(model.feedItems()) { item in
                    ClipCard(item: item)
                }
            }
            .screenPadding()
            .padding(.top, Space.sm)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .background(Color.backdrop.ignoresSafeArea())
        .task {
            // Verification hook: render the share card and write it out.
            guard ProcessInfo.processInfo.arguments.contains("-story"),
                  let item = model.feedItems().first else { return }
            guard let image = await StoryCard.render(item: item,
                                                     rank: model.rank(of: item)) else { return }
            let renderer = ImageRenderer(content: image)
            renderer.scale = 1
            if let data = renderer.uiImage?.pngData() {
                try? data.write(to: FileManager.default.temporaryDirectory
                    .appendingPathComponent("story.png"))
            }
        }
    }
}
