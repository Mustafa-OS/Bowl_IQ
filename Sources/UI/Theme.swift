import SwiftUI

// BowlIQ's own tokens, carried over from the web app so the two look like one
// product. Floodlit theme: near-black ground, one pitch green for what the
// system found, ball-red reserved for the decisive moment, telestration
// yellow for broadcast graphics only.

extension Color {
    static let ground     = Color(red: 0.035, green: 0.043, blue: 0.039)  // #090b0a
    static let elevated   = Color(red: 0.067, green: 0.078, blue: 0.075)  // #111413
    static let sunken     = Color(red: 0.020, green: 0.027, blue: 0.024)  // #050706
    static let bone       = Color(red: 0.945, green: 0.945, blue: 0.925)  // #f1f1ec

    /// Pitch green. What the system found, and the main action.
    static let pitch      = Color(red: 0.204, green: 0.710, blue: 0.443)  // #34b571
    static let pitchLight = Color(red: 0.345, green: 0.796, blue: 0.553)  // #58cb8d
    /// Ball red. The decisive moment — release, and nothing else.
    static let ball       = Color(red: 0.937, green: 0.294, blue: 0.318)  // #ef4b51
    /// Telestration yellow. Broadcast graphics: joints, trails, angle arcs.
    static let tele       = Color(red: 1.000, green: 0.847, blue: 0.290)  // #ffd84a

    static let hairline   = Color(red: 0.925, green: 0.941, blue: 0.918).opacity(0.10)
}

extension Font {
    /// Measured values, timecodes and frame counts only. Never for prose, and
    /// never as a widely-tracked uppercase label — that is the look the design
    /// rules specifically call out.
    static func readout(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    static func display(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight)
    }
}

/// A card. One radius, one border, no gradient — the design rules call out
/// oversized curves and two-tone fills as the thing that reads as generated.
struct Panel: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Color.elevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.hairline, lineWidth: 1)
            }
    }
}

extension View {
    func panel(_ padding: CGFloat = 16) -> some View { modifier(Panel(padding: padding)) }
}

/// A small caps label. Sentence case, normal tracking — the house style
/// explicitly rejects mono, widely-tracked uppercase eyebrows.
struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color.bone.opacity(0.5))
    }
}

/// The primary action. Flat fill, tight radius, no shadow.
struct PitchButtonStyle: ButtonStyle {
    var prominent = true
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(prominent ? Color.sunken : Color.bone)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(prominent ? Color.pitch : Color.elevated,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(prominent ? .clear : Color.hairline, lineWidth: 1)
            }
            .opacity(configuration.isPressed ? 0.82 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}
