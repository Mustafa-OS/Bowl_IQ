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
                Text("Profile")
                    .font(.hero)
                    .foregroundStyle(Color.textPrimary)

                summary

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

    private var summary: some View {
        HStack(spacing: Space.xl) {
            stat(value: model.history.count, label: "deliveries")
            stat(value: model.fastestMPH ?? 0, label: "best mph", flame: true)
            Spacer(minLength: 0)
        }
        .card()
    }

    private func stat(value: Int, label: String, flame: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text("\(value)")
                .font(.figure(TypeSize.title))
                .foregroundStyle(flame ? Color.gold : Color.textPrimary)
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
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
