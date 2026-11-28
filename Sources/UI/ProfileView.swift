import SwiftUI

/// You, and the two things the measurement needs to know about you.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var showingHeight = false
    @State private var showingHelp = false

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                header

                progress

                if !model.history.isEmpty {
                    week
                    recent
                }

                VStack(alignment: .leading, spacing: Space.md) {
                    SectionLabel(text: "Your action")

                    VStack(alignment: .leading, spacing: Space.md) {
                        Text("Bowling arm")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Color.textPrimary)
                        Text("Nets Mode watches this arm to spot each delivery.")
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                        HStack(spacing: Space.sm) {
                            ForEach([Side.right, Side.left], id: \.self) { side in
                                let active = model.bowlingArm == side
                                Button {
                                    withAnimation(.spring(response: 0.3,
                                                          dampingFraction: 0.8)) {
                                        model.bowlingArm = side
                                    }
                                } label: {
                                    Text(side.label)
                                        .font(.condensed(TypeSize.body))
                                        .tracking(1)
                                        .textCase(.uppercase)
                                        .foregroundStyle(active ? Color.backdrop
                                                                : Color.textSecondary)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, Space.md)
                                        .background(active ? Color.textPrimary : Color.elevated,
                                                    in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .sensoryFeedback(.selection, trigger: model.bowlingArm)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()

                    Button { showingHeight = true } label: {
                        row(title: "Your height", value: "\(Int(model.statureCM)) cm",
                            symbol: "ruler")
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: Space.md) {
                        Image(systemName: "person.text.rectangle")
                            .font(.body.weight(.semibold))
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(Color.tan)
                        Text("Your name")
                            .font(.body)
                            .foregroundStyle(Color.textPrimary)
                        Spacer(minLength: Space.sm)
                        TextField("You", text: $model.displayName)
                            .font(.subheadline)
                            .foregroundStyle(Color.textSecondary)
                            .multilineTextAlignment(.trailing)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            .frame(maxWidth: 160)
                    }
                    .card()
                }

                VStack(alignment: .leading, spacing: Space.md) {
                    SectionLabel(text: "About")
                    Button { showingHelp = true } label: {
                        row(title: "How BowlIQ measures", value: "", symbol: "questionmark.circle")
                    }
                    .buttonStyle(.plain)
                }
            }
            .screenPadding()
            .padding(.top, Space.sm)
            .padding(.bottom, Space.xxl)
        }
        .scrollIndicators(.hidden)
        .pitchBackground()
        .sheet(isPresented: $showingHeight) { HeightSheet() }
        .sheet(isPresented: $showingHelp) { HelpSheet() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: Space.lg) {
            // Initials rather than a photo. There is no account and no
            // upload, so there is no avatar to fetch — and a ring of gold is
            // a better badge than a grey silhouette.
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: [Color.elevated, Color.surface],
                                         startPoint: .top, endPoint: .bottom))
                Circle()
                    .strokeBorder(Color.gold.opacity(0.7), lineWidth: 2)
                Text(initials)
                    .font(.condensed(TypeSize.title))
                    .foregroundStyle(Color.textPrimary)
            }
            .frame(width: 72, height: 72)

            VStack(alignment: .leading, spacing: 2) {
                Text(model.displayName)
                    .font(.title)
                    .foregroundStyle(Color.textPrimary)
                Text(homeClub)
                    .font(.subheadline)
                    .foregroundStyle(Color.textSecondary)
                if let best = model.fastestMPH {
                    Badge(text: "#\(rankAmongAll(best)) of \(model.knownSpeeds.count)")
                        .padding(.top, Space.xs)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var initials: String {
        let parts = model.displayName.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map(String.init)
        return letters.isEmpty ? "?" : letters.joined().uppercased()
    }

    private var homeClub: String {
        model.history.compactMap(\.club).first ?? "No club yet"
    }

    private func rankAmongAll(_ mph: Int) -> Int {
        Leaderboard.rank(of: mph, among: model.knownSpeeds)
    }

    // MARK: - Progress

    private var progress: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionLabel(text: "Your progress")
            HStack(spacing: Space.md) {
                tile(symbol: "bolt.fill", label: "Fastest",
                     value: model.fastestMPH.map(String.init) ?? "—", unit: "mph",
                     gold: true)
                tile(symbol: "figure.cricket", label: "Deliveries",
                     value: "\(model.history.count)", unit: "measured")
            }
            HStack(spacing: Space.md) {
                tile(symbol: "calendar", label: "This week",
                     value: "\(thisWeek.count)", unit: thisWeek.count == 1 ? "ball" : "balls")
                tile(symbol: "chart.line.uptrend.xyaxis", label: "Average",
                     value: averageMPH.map(String.init) ?? "—", unit: "mph")
            }
        }
    }

    private var thisWeek: [HistoryEntry] {
        let since = Date.now.addingTimeInterval(-7 * 24 * 3600)
        return model.history.filter { $0.date >= since }
    }

    private var averageMPH: Int? {
        guard !model.history.isEmpty else { return nil }
        return Int((Double(model.history.map(\.speedMPH).reduce(0, +))
                    / Double(model.history.count)).rounded())
    }

    private func tile(symbol: String, label: String, value: String, unit: String,
                      gold: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            HStack(spacing: Space.xs) {
                Image(systemName: symbol)
                    .font(.caption.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(Color.tan)
                Text(label.uppercased())
                    .font(.caption2.weight(.semibold))
                    .tracking(1)
                    .foregroundStyle(Color.textSecondary)
            }
            HStack(alignment: .lastTextBaseline, spacing: Space.xs) {
                Text(value)
                    .font(.figure(TypeSize.title))
                    .foregroundStyle(gold ? Color.gold : Color.textPrimary)
                    .shadow(color: gold ? Color.gold.opacity(0.45) : .clear, radius: 12)
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    // MARK: - The week

    /// Every delivery of the last seven days, newest on the right.
    ///
    /// A bar per ball rather than a line through an average: an over has six
    /// numbers in it and the interesting thing is the spread, not the mean.
    private var week: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionLabel(text: "Last ten balls")
            let balls = Array(model.history.prefix(10).reversed())
            let top = Double(balls.map(\.speedMPH).max() ?? 1)
            HStack(alignment: .bottom, spacing: Space.sm) {
                ForEach(balls) { ball in
                    let share = top > 0 ? Double(ball.speedMPH) / top : 0
                    VStack(spacing: Space.xs) {
                        Text("\(ball.speedMPH)")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Color.textSecondary)
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(LinearGradient(
                                colors: [Color.gold, Color.gold.opacity(0.35)],
                                startPoint: .top, endPoint: .bottom))
                            .frame(height: max(12, 90 * share))
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 120, alignment: .bottom)
            .card()
        }
    }

    // MARK: - Recent

    private var recent: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionLabel(text: "Recent activity")
            VStack(spacing: Space.sm) {
                ForEach(model.history.prefix(4)) { entry in
                    HStack(spacing: Space.md) {
                        ZStack {
                            Circle().fill(Color.ballRed.opacity(0.18))
                            Image(systemName: "figure.cricket")
                                .font(.body.weight(.semibold))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(Color.ballRed)
                        }
                        .frame(width: 40, height: 40)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.textPrimary)
                                .lineLimit(1)
                            Text(entry.date.formatted(.dateTime.weekday(.wide)
                                                      .day().month(.abbreviated)))
                                .font(.caption)
                                .foregroundStyle(Color.textSecondary)
                        }
                        Spacer(minLength: Space.sm)
                        SpeedLabel(mph: Double(entry.speedMPH), size: TypeSize.body)
                    }
                    .card()
                }
            }
        }
    }

    private func row(title: String, value: String, symbol: String) -> some View {
        HStack(spacing: Space.md) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.tan)
            Text(title)
                .font(.body)
                .foregroundStyle(Color.textPrimary)
            Spacer(minLength: Space.sm)
            Text(value)
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .card()
    }
}

struct HelpSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let points: [(String, String)] = [
        ("The bowler is the ruler",
         "There is no radar and no calibration card. BowlIQ finds your height in the "
         + "frame and works out how far everything moved by comparing it to you — which "
         + "is why it asks how tall you are, and why it measures that height on every "
         + "frame rather than once."),
        ("It measures the hand, not the ball",
         "The number is how fast the bowling hand is travelling as the ball leaves it. "
         + "It is an indication, not a radar gun, and phone footage at 30 frames a "
         + "second cannot support better. 60 frames is noticeably steadier."),
        ("Anything it cannot see, it says so",
         "A measurement that needs a camera angle you did not film from is left blank "
         + "with the reason, rather than guessed at."),
        ("It describes movement",
         "BowlIQ does not diagnose injury and never will."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    ForEach(points, id: \.0) { title, detail in
                        VStack(alignment: .leading, spacing: Space.sm) {
                            Text(title)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(Color.textPrimary)
                            Text(detail)
                                .font(.subheadline)
                                .foregroundStyle(Color.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .screenPadding()
                .padding(.vertical, Space.xl)
            }
            .pitchBackground()
            .navigationTitle("How it measures")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
