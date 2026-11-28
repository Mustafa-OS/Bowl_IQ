import SwiftUI

/// One delivery, as a post.
///
/// The shape is the one every activity feed has settled on, because it
/// works: who and when, what they did, the numbers, then the evidence. The
/// evidence here is a strip you can push sideways — where it was bowled, the
/// clip itself, and the moment the ball left the hand with the action drawn
/// on it. A run has a route to show; a delivery has a place, a video and a
/// skeleton.
struct ActivityCard: View {
    let item: ClipItem
    var rank: Int?

    @Environment(AppModel.self) private var model
    @State private var showingClip = false
    @State private var burst: BurstPoint?

    private var club: Club? { Clubs.all.first { $0.name == item.club } }
    private var insight: ClipInsight? { ClipInsights.shared.insight(for: item) }
    private var liked: Bool { model.isLiked(item.id) }
    private var likes: Int { model.likeCount(for: item) }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            who
            headline
            numbers
            evidence
            actions
        }
        .padding(.vertical, Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: Radius.card,
                                                        style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .strokeBorder(edgeLight, lineWidth: 1)
        }
        .sheet(isPresented: $showingClip) {
            ClipSheet(item: item)
        }
    }

    // MARK: - Who

    private var who: some View {
        HStack(spacing: Space.md) {
            Avatar(name: item.bowler, size: 38, isYou: item.bowler == "You")

            VStack(alignment: .leading, spacing: 1) {
                Text(item.bowler)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                Text(item.date.formatted(.dateTime.weekday(.wide).day()
                                         .month(.abbreviated).hour().minute()))
                    .font(.caption2)
                    .foregroundStyle(Color.textSecondary)
            }
            Spacer(minLength: 0)

            Menu {
                Button("Open clip") { showingClip = true }
                Button(liked ? "Remove like" : "Like") { model.toggleLike(item.id) }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textSecondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
        }
        .screenPadding()
    }

    // MARK: - Headline

    private var headline: some View {
        HStack(spacing: Space.sm) {
            Image(systemName: "figure.cricket")
                .font(.title3.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.ballRed)
            Text(item.club.isEmpty ? "Delivery" : item.club)
                .font(.title3.weight(.bold))
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)
            Spacer(minLength: Space.sm)
            if let rank, rank <= 10 {
                Badge(text: "#\(rank)")
            }
        }
        .screenPadding()
    }

    // MARK: - Numbers

    /// Speed first and biggest, because speed is the thing. The other two are
    /// only there when the clip supports them.
    private var numbers: some View {
        HStack(alignment: .top, spacing: Space.xxl) {
            figure(label: "Speed", value: "\(item.speedMPH)", unit: "mph", gold: true)
            if let knee = insight?.frontKnee {
                figure(label: "Front knee", value: "\(Int(knee.rounded()))°", unit: "")
            }
            if let release = insight?.releaseTime ?? item.releaseTime {
                figure(label: "Release", value: String(format: "%.2f", release), unit: "s")
            }
            Spacer(minLength: 0)
        }
        .screenPadding()
    }

    private func figure(label: String, value: String, unit: String,
                        gold: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(Color.textSecondary)
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text(value)
                    .font(.figure(gold ? TypeSize.title : TypeSize.body))
                    .foregroundStyle(gold ? Color.gold : Color.textPrimary)
                if !unit.isEmpty {
                    Text(unit)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(gold ? Color.gold.opacity(0.8)
                                              : Color.textSecondary)
                }
            }
        }
    }

    // MARK: - Evidence

    private var evidence: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.sm) {
                if let club {
                    MiniMap(lat: club.lat, lon: club.lon, label: club.where_)
                        .frame(width: 250, height: 190)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                ZStack(alignment: .bottomTrailing) {
                    ClipThumbnail(url: item.videoURL, seconds: item.releaseTime ?? 0.8)
                        .frame(width: 152, height: 190)
                    Image(systemName: "play.circle.fill")
                        .font(.title2)
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Color.textPrimary, Color.backdrop.opacity(0.5))
                        .padding(Space.sm)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(Rectangle())
                // Double tap to like, single tap to open — and said as one
                // exclusive gesture rather than two stacked modifiers, so
                // which one wins is decided here rather than by the order
                // they happen to be written in.
                .gesture(
                    SpatialTapGesture(count: 2)
                        .onEnded { event in
                            if !liked { model.toggleLike(item.id) }
                            burst = BurstPoint(at: event.location)
                        }
                        .exclusively(before: TapGesture().onEnded {
                            showingClip = true
                        })
                )
                .sensoryFeedback(.impact(weight: .light), trigger: liked)
                .overlay {
                    if let burst {
                        HeartBurst(at: burst.location) { self.burst = nil }
                            .allowsHitTesting(false)
                    }
                }

                if let insight {
                    ZStack {
                        Color.backdrop
                        ClipThumbnail(url: item.videoURL, seconds: insight.releaseTime,
                                      fit: true)
                            .overlay {
                                LivePoseOverlay(frame: insight.releaseFrame,
                                                arm: insight.arm,
                                                frontLeg: insight.frontLeg,
                                                lineWidth: 3)
                            }
                            .aspectRatio(insight.aspect, contentMode: .fit)
                    }
                    .frame(width: 152, height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(alignment: .topLeading) {
                        Text("ACTION")
                            .font(.caption2.weight(.bold))
                            .tracking(1)
                            .foregroundStyle(Color.gold)
                            .padding(Space.sm)
                    }
                }
            }
            .screenPadding()
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Actions

    private var actions: some View {
        HStack(spacing: Space.xl) {
            Button { model.toggleLike(item.id) } label: {
                HStack(spacing: Space.xs) {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(liked ? Color.ballRed : Color.textSecondary)
                        .symbolEffect(.bounce, value: liked)
                    Text("\(likes)")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color.textSecondary)
                        .contentTransition(.numericText())
                }
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(weight: .light), trigger: liked)

            Button { showingClip = true } label: {
                HStack(spacing: Space.xs) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.body.weight(.semibold))
                    Text("Share")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(Color.textSecondary)
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
        .screenPadding()
        .animation(.spring(response: 0.35, dampingFraction: 0.6), value: likes)
    }
}

/// The full clip, opened from a post.
struct ClipSheet: View {
    let item: ClipItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: Space.lg) {
            ClipCard(item: item)
            Button("Done") { dismiss() }
                .buttonStyle(SecondaryButtonStyle())
            Spacer(minLength: 0)
        }
        .screenPadding()
        .padding(.top, Space.xl)
        .pitchBackground()
        .presentationBackground(Color.backdrop)
        .presentationDragIndicator(.visible)
    }
}
