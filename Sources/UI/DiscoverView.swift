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

                ForEach(Clubs.posts) { post in
                    PostCard(post: post)
                }
            }
            .screenPadding()
            .padding(.top, Space.sm)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .background(Color.backdrop.ignoresSafeArea())
    }
}
