import ActivityKit
import SwiftUI
import WidgetKit

/// The nets session, on the Lock Screen and in the Dynamic Island.
///
/// The bowler has put the phone down at the side of the net and walked to
/// their mark. This is the only thing they can see from there, so it carries
/// the three numbers that matter and nothing else.
struct NetsLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NetsAttributes.self) { context in
            LockScreenView(context: context)
                .activityBackgroundTint(Color.backdrop)
                .activitySystemActionForegroundColor(Color.textPrimary)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    islandStat(label: "Ball", value: "\(context.state.balls)",
                               tint: .textPrimary)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    islandStat(label: "Fastest",
                               value: context.state.fastestMPH.map(String.init) ?? "—",
                               tint: .gold)
                }
                DynamicIslandExpandedRegion(.center) {
                    islandStat(label: context.state.finished ? "Over done" : "Last",
                               value: context.state.lastMPH.map(String.init) ?? "—",
                               tint: .gold)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.state.finished
                         ? "\(context.state.balls) deliveries at \(context.attributes.club)"
                         : "Nets session · \(context.attributes.club)")
                        .font(.caption)
                        .foregroundStyle(Color.textSecondary)
                }
            } compactLeading: {
                Image(systemName: "figure.cricket")
                    .foregroundStyle(Color.ballRed)
            } compactTrailing: {
                Text(context.state.lastMPH.map { "\($0)" } ?? "\(context.state.balls)")
                    .font(.figure(TypeSize.caption))
                    .foregroundStyle(Color.gold)
            } minimal: {
                Text("\(context.state.balls)")
                    .font(.figure(TypeSize.caption))
                    .foregroundStyle(Color.gold)
            }
            .keylineTint(Color.ballRed)
        }
    }

    private func islandStat(label: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(1)
                .foregroundStyle(Color.textSecondary)
            Text(value)
                .font(.figure(TypeSize.title))
                .foregroundStyle(tint)
        }
    }
}

private struct LockScreenView: View {
    let context: ActivityViewContext<NetsAttributes>

    var body: some View {
        HStack(alignment: .center, spacing: Space.lg) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(context.state.finished ? "Over complete" : "Nets session")
                    .font(.condensed(TypeSize.body))
                    .foregroundStyle(Color.textPrimary)
                Text(context.attributes.club)
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
                Text("Ball \(context.state.balls)")
                    .font(.caption)
                    .foregroundStyle(Color.tan)
                    .padding(.top, Space.xs)
            }

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: Space.xs) {
                Text(context.state.lastMPH.map { "\($0)" } ?? "—")
                    .font(.figure(46))
                    .foregroundStyle(Color.gold)
                Text(context.state.finished ? "fastest \(context.state.fastestMPH ?? 0) mph"
                                            : "mph")
                    .font(.caption)
                    .foregroundStyle(Color.textSecondary)
            }
        }
        .padding(Space.lg)
    }
}
