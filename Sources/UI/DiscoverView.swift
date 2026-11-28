import SwiftUI

/// The feed.
struct DiscoverView: View {
    @Environment(AppModel.self) private var model
    @State private var sort: Sort = .trending
    @State private var loading = true
    /// The clip a ring opened.
    @State private var opened: ClipItem?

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
        ScrollViewReader { scroller in
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Discover")
                        .font(.hero)
                        .foregroundStyle(Color.textPrimary)
                    Spacer(minLength: 0)
                    Text("\(model.feedItems().count) deliveries")
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
                .screenPadding()

                statBar
                bowlers
                picker

                LazyVStack(spacing: Space.lg) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                        ActivityCard(item: item, rank: model.rank(of: item))
                            .id(item.id)
                            .arrives(i)
                    }
                }
            }
            .padding(.top, Space.sm)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .pitchBackground()
        // Placeholders rather than a spinner: the shape of what is coming is
        // more use than a circle going round.
        .redacted(reason: loading ? .placeholder : [])
        .refreshable { await refresh() }
        .sheet(item: $opened) { ClipSheet(item: $0) }
        .task {
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(.easeOut(duration: 0.25)) { loading = false }
            await renderStoryIfAsked()
        }
        }
    }

    // MARK: - Pieces

    /// A ring of the people who bowled most recently. Tap one and their
    /// delivery opens, the way a story does.
    private var stories: [ClipItem] {
        // One ring per bowler, their most recent delivery. Without the
        // dedupe a five-ball net session fills the whole row with your own
        // face and the row stops being a row of people.
        var seen = Set<String>()
        return model.feedItems()
            .sorted { $0.date > $1.date }
            .filter { seen.insert($0.bowler).inserted }
            .prefix(18)
            .map { $0 }
    }

    /// The ring itself: a frame of each bowler's own clip, newest first.
    /// The numbers across the top, the way every activity feed opens.
    private var statBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.md) {
                statCard(label: "Deliveries", value: "\(model.feedItems().count)",
                         delta: "\(SampleClip.all.count) clips")
                statCard(label: "Fastest", value: "\(fastestMPH)", unit: "mph",
                         delta: fastestBowler, gold: true)
                statCard(label: "Clubs", value: "\(Clubs.all.count)",
                         delta: "\(clubsWithClips) posting")
            }
            .screenPadding()
            .padding(.bottom, Space.xs)
        }
        .scrollIndicators(.hidden)
    }

    private var fastestMPH: Int { model.feedItems().map(\.speedMPH).max() ?? 0 }

    private var fastestBowler: String {
        model.feedItems().max { $0.speedMPH < $1.speedMPH }?.bowler ?? ""
    }

    private var clubsWithClips: Int {
        Set(Clubs.posts.map(\.clubID)).count
    }

    private func statCard(label: String, value: String, unit: String = "",
                          delta: String, gold: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
            HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                Text(value)
                    .font(.figure(TypeSize.title))
                    .foregroundStyle(gold ? Color.gold : Color.textPrimary)
                    .shadow(color: gold ? Color.gold.opacity(0.45) : .clear, radius: 12)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(gold ? Color.gold.opacity(0.8)
                                              : Color.textSecondary)
                }
            }
            Text(delta)
                .font(.caption2)
                .foregroundStyle(Color.textSecondary)
                .lineLimit(1)
                .padding(.horizontal, Space.sm)
                .padding(.vertical, 3)
                .background(Color.elevated, in: Capsule())
        }
        .frame(width: 150, alignment: .leading)
        .padding(Space.lg)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.card,
                                                        style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .strokeBorder(edgeLight, lineWidth: 1)
        }
    }

    private var bowlers: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.md) {
                ForEach(stories) { item in
                    Button { opened = item } label: {
                        VStack(spacing: Space.xs) {
                            ZStack {
                                Circle()
                                    .strokeBorder(
                                        AngularGradient(
                                            colors: [Color.gold, Color.ballRed,
                                                     Color.gold],
                                            center: .center),
                                        lineWidth: 2)
                                ClipThumbnail(url: item.videoURL,
                                              seconds: item.releaseTime ?? 0.8)
                                    .clipShape(Circle())
                                    .padding(4)
                                // Who it is, bottom-right, the way every
                                // story row marks its author.
                                Avatar(name: item.bowler, size: 22,
                                       isYou: item.bowler == "You")
                                    .offset(x: 20, y: 20)
                            }
                            .frame(width: 62, height: 62)

                            Text(item.bowler)
                                .font(.caption2)
                                .foregroundStyle(Color.textSecondary)
                                .lineLimit(1)
                                .frame(width: 66)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .screenPadding()
            .padding(.bottom, Space.xs)
        }
        .scrollIndicators(.hidden)
    }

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
                        .background(active ? Color.textPrimary : Color.elevated, in: Capsule())
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.selection, trigger: sort)
            }
            Spacer(minLength: 0)
        }
        .screenPadding()
    }

    private func refresh() async {
        loading = true
        try? await Task.sleep(for: .milliseconds(600))
        withAnimation(.easeOut(duration: 0.25)) { loading = false }
    }

    /// Verification hook: render the share card and write it out.
    private func renderStoryIfAsked() async {
        guard ProcessInfo.processInfo.arguments.contains("-story"),
              // The measured one, so what this writes out is a card about a
              // delivery the app actually read rather than a demo entry.
              let item = Clubs.measured.first.flatMap({ $0.item() })
                  ?? model.feedItems().first,
              let image = await StoryCard.render(item: item, rank: model.rank(of: item),
                                                 field: model.knownSpeeds.count)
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
                .background(Color.gold, in: Capsule())
                .padding(Space.md)
        }
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .stroke(Color.separator, lineWidth: 1)
        }
    }
}
