import SwiftUI

/// The feed.
struct DiscoverView: View {
    @Environment(AppModel.self) private var model
    @State private var sort: Sort = .trending
    @State private var loading = true

    enum Sort: String, CaseIterable, Hashable {
        case trending = "Trending"
        case new = "New"
        case near = "Near me"
    }

    private var items: [ClipItem] {
        let all = model.feedItems()
        switch sort {
        case .trending:
            // Most liked. With no server there is no seven-day window to
            // count over, so this is the like count the clip carries plus
            // whatever this phone has added — see the note in ClipItem.
            return all.sorted { model.likeCount(for: $0) > model.likeCount(for: $1) }
        case .new:
            return all.sorted { $0.date > $1.date }
        case .near:
            // Everything in the demo set is in or near London, so "near me"
            // is the London clubs first, then the rest.
            return all.sorted { a, b in
                let aNear = Clubs.all.first { $0.name == a.club }?.lat ?? 0
                let bNear = Clubs.all.first { $0.name == b.club }?.lat ?? 0
                return abs(aNear - 51.5) < abs(bNear - 51.5)
            }
        }
    }

    private var podium: [ClipItem] { model.feedItems().sorted { $0.speedMPH > $1.speedMPH }
        .prefix(3).map { $0 } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                Text("Discover")
                    .font(.hero)
                    .foregroundStyle(Color.textPrimary)

                fastest
                picker

                LazyVStack(spacing: Space.lg) {
                    ForEach(items) { item in
                        ClipCard(item: item)
                    }
                }
            }
            .screenPadding()
            .padding(.top, Space.sm)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .background(Color.backdrop.ignoresSafeArea())
        // Placeholders rather than a spinner: the shape of what is coming is
        // more use than a circle going round.
        .redacted(reason: loading ? .placeholder : [])
        .refreshable { await refresh() }
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(.easeOut(duration: 0.25)) { loading = false }
            await renderStoryIfAsked()
        }
    }

    // MARK: - Pieces

    private var fastest: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionLabel(text: "Fastest this week")
            ScrollView(.horizontal) {
                HStack(spacing: Space.md) {
                    ForEach(Array(podium.enumerated()), id: \.element.id) { index, item in
                        PodiumCard(item: item, rank: index + 1)
                    }
                }
                .padding(.bottom, Space.xs)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var picker: some View {
        HStack(spacing: Space.sm) {
            ForEach(Sort.allCases, id: \.self) { option in
                let active = sort == option
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        sort = option
                    }
                } label: {
                    Text(option.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(active ? Color.backdrop : Color.textSecondary)
                        .padding(.horizontal, Space.lg)
                        .padding(.vertical, Space.sm)
                        .background(active ? Color.seam : Color.elevated, in: Capsule())
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.selection, trigger: sort)
            }
            Spacer(minLength: 0)
        }
    }

    private func refresh() async {
        loading = true
        try? await Task.sleep(for: .milliseconds(600))
        withAnimation(.easeOut(duration: 0.25)) { loading = false }
    }

    /// Verification hook: render the share card and write it out.
    private func renderStoryIfAsked() async {
        guard ProcessInfo.processInfo.arguments.contains("-story"),
              let item = model.feedItems().first,
              let image = await StoryCard.render(item: item, rank: model.rank(of: item))
        else { return }
        let renderer = ImageRenderer(content: image)
        renderer.scale = 1
        if let data = renderer.uiImage?.pngData() {
            try? data.write(to: FileManager.default.temporaryDirectory
                .appendingPathComponent("story.png"))
        }
    }
}

/// A big card for the week's quickest, with its place on it.
struct PodiumCard: View {
    let item: ClipItem
    let rank: Int

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            ClipThumbnail(url: item.videoURL, seconds: item.releaseTime ?? 0.8)

            LinearGradient(colors: [.clear, Color.backdrop.opacity(0.85)],
                           startPoint: .center, endPoint: .bottom)

            VStack(alignment: .leading, spacing: Space.xs) {
                Text(item.bowler)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text(item.club)
                    .font(.caption2)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
                SpeedLabel(mph: Double(item.speedMPH), size: TypeSize.title)
            }
            .padding(Space.md)
        }
        .frame(width: 190, height: 250)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(alignment: .topLeading) {
            Text("#\(rank)")
                .font(.figure(TypeSize.body))
                .foregroundStyle(Color.backdrop)
                .padding(.horizontal, Space.md)
                .padding(.vertical, Space.xs)
                .background(Color.flame, in: Capsule())
                .padding(Space.md)
        }
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .stroke(Color.separator, lineWidth: 1)
        }
    }
}
