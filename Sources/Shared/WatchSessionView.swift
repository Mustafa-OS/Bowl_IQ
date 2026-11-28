import SwiftUI

/// The ground, cream and gold again, at watch scale.
///
/// The watch cannot share the phone's Theme — that file is built against
/// iOS's UIKit — so the three values it needs live here, and only here.
nonisolated enum WatchPalette {
    static let backdrop = Color(red: 0.027, green: 0.078, blue: 0.055)
    static let cream = Color(red: 0.957, green: 0.937, blue: 0.890)
    static let gold = Color(red: 0.910, green: 0.714, blue: 0.278)
}

/// What the bowler sees on their wrist between deliveries.
///
/// One number, as big as the screen allows. They are looking at it from the
/// bowler's mark with a ball in their hand, so there is nothing to tap and
/// nothing to read twice: the ball count above, the speed, the fastest so
/// far below. This view is in the shared sources so the phone can render it
/// too — a watch simulator runtime is a separate multi-gigabyte download,
/// and the layout should not go unchecked for want of it.
struct WatchSessionView: View {
    let state: NetsSnapshot

    /// Before the first ball there is no ball to number.
    private var heading: String {
        if state.finished { return "OVER DONE" }
        return state.balls == 0 ? "READY" : "BALL \(state.balls)"
    }

    var body: some View {
        ZStack {
            WatchPalette.backdrop.ignoresSafeArea()

            VStack(spacing: 0) {
                Text(heading)
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(1.4)
                    .foregroundStyle(WatchPalette.cream.opacity(0.6))

                Text(state.lastMPH.map(String.init) ?? "—")
                    .font(.system(size: 64, weight: .black).monospacedDigit())
                    .foregroundStyle(WatchPalette.gold)
                    .shadow(color: WatchPalette.gold.opacity(0.5), radius: 12)
                    .contentTransition(.numericText())

                Text("MPH")
                    .font(.system(size: 13, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(WatchPalette.gold.opacity(0.85))

                if let fastest = state.fastestMPH {
                    Text("FASTEST \(fastest)")
                        .font(.system(size: 12, weight: .semibold))
                        .tracking(1.0)
                        .foregroundStyle(WatchPalette.cream.opacity(0.55))
                        .padding(.top, 10)
                } else if state.balls == 0 {
                    Text("Start a session\non your phone")
                        .font(.system(size: 12))
                        .foregroundStyle(WatchPalette.cream.opacity(0.5))
                        .multilineTextAlignment(.center)
                        .padding(.top, 10)
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: state)
        }
    }
}
