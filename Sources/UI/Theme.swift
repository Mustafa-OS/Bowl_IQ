import SwiftUI
import UIKit

// The whole visual system, in one file. Nothing in the app sets a colour, a
// font size or a padding of its own — if a value is needed and it is not here,
// it goes here first.
//
// The palette is a cricket ground at night. Deep pitch green under floodlight,
// cricket-whites cream for everything you read — never pure white, because
// nothing on a cricket field is pure white — and two colours allowed to shout:
// ball red for what you do, honours gold for what you got. Pitch tan handles
// the small print. Nine tenths of any screen is green and cream, and the two
// loud colours earn their volume by appearing almost nowhere.

// MARK: - Colour

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }

    /// The page. Named `backdrop` rather than `background` because SwiftUI
    /// already has a `background` shape style and the two shadow each other.
    ///
    /// Black. On an OLED phone the page switches off rather than glows, and
    /// everything the app actually wants you to look at — a clip, a gold
    /// number, a green card — is the only thing emitting light. The green is
    /// still here; it has moved into the cards, where it reads as a surface
    /// rather than as a wash over the whole screen.
    static let backdrop = Color(hex: 0x000000)
    /// Cards and sheets. The green lives here now.
    static let surface = Color(hex: 0x0C1811)
    /// Controls and anything sitting on a card.
    static let elevated = Color(hex: 0x15261D)

    /// Cricket whites, which are not white.
    static let textPrimary = Color(hex: 0xF4EFE3)
    static let textSecondary = Color(hex: 0xF4EFE3).opacity(0.60)
    /// Pitch tan: separators, tags, metric labels. Small print only.
    static let tan = Color(hex: 0xC9B48A)
    static let separator = Color(hex: 0xF4EFE3).opacity(0.10)

    /// Ball red: what you do. The Film button, primary actions, a liked
    /// heart — and the ball itself, which is what the colour is named for:
    /// the release ring on the telestration, the release marker on the
    /// scrubber, the dot in the wordmark. Nothing else.
    static let ballRed = Color(hex: 0xD7372F)
    static let ballRedLight = Color(hex: 0xE04A41)
    static let ballRedDark = Color(hex: 0xB82B24)

    /// Honours gold: what you got. Speeds, rank badges, the glow behind a
    /// speed. Nothing else.
    static let gold = Color(hex: 0xE8B647)

    /// The floodlight washing the top of every screen.
    static let floodlight = Color(hex: 0x1F6B45)

    /// Status, and only status. Never without the word that says what it means.
    static let good = Color(hex: 0x4FBE7B)
    static let workOn = Color.gold
}

/// The same values under the names the design is written in.
enum Theme {
    static let background = Color.backdrop
    static let surface = Color.surface
    static let elevated = Color.elevated
    static let ballRed = Color.ballRed
    static let gold = Color.gold
    static let tan = Color.tan
    static let cream = Color.textPrimary
}

// MARK: - Space

/// One scale, used everywhere. A padding that is not on it is a bug.
enum Space {
    static let xs: CGFloat = 4
    static let sm: CGFloat = 8
    static let md: CGFloat = 12
    static let lg: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32

    static let screen: CGFloat = 16
}

enum Radius {
    static let card: CGFloat = 20
    static let button: CGFloat = 14
}

// MARK: - Type

enum TypeSize {
    static let hero: CGFloat = 44
    static let title: CGFloat = 28
    static let body: CGFloat = 17
    static let caption: CGFloat = 13
}

extension Font {
    /// Condensed black italic — the wordmark's own voice, leaning the way a
    /// bowler does. Headings, numbers and badges only.
    ///
    /// Built from a `UIFont` rather than
    /// `.system(size:weight:).width(.condensed).italic()`, because that chain
    /// silently drops both the width and the slant and renders as plain black.
    static func condensed(_ size: CGFloat) -> Font {
        Font(UIFont.condensed(size))
    }

    static var hero: Font { condensed(TypeSize.hero) }
    static var title: Font { condensed(TypeSize.title) }

    /// Speeds and counts. Monospaced digits so a number that is changing does
    /// not jiggle the layout around it.
    static func figure(_ size: CGFloat) -> Font {
        condensed(size).monospacedDigit()
    }
}

// MARK: - The same system, in UIKit

/// Core Graphics burns the overlay into exported clips, and Core Graphics
/// speaks UIColor and UIFont. Same values as above, not a second set.
enum Ink {
    static let backdrop = UIColor(Color.backdrop)
    static let surface = UIColor(Color.surface)
    static let elevated = UIColor(Color.elevated)
    static let textPrimary = UIColor(Color.textPrimary)
    static let textSecondary = UIColor(Color.textSecondary)
    static let ballRed = UIColor(Color.ballRed)
    static let gold = UIColor(Color.gold)
    static let tan = UIColor(Color.tan)
}

extension UIFont {
    static func condensed(_ size: CGFloat) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: .black, width: .condensed)
        // The system family has no condensed-black-italic face, so asking for
        // the italic trait matches the nearest thing it does have and hands
        // back either an upright condensed black or a regular italic — never
        // both. Shearing the glyphs keeps the weight and the width and leans.
        let shear = CGAffineTransform(a: 1, b: 0, c: CGFloat(tan(11 * Double.pi / 180)),
                                      d: 1, tx: 0, ty: 0)
        return UIFont(descriptor: base.fontDescriptor.withMatrix(shear), size: 0)
    }
}

/// The exported clip is a fixed 1080 x 1920 canvas and needs absolute sizes of
/// its own — a 44pt heading would be a speck on it.
enum ExportSize {
    static let hero: CGFloat = 210
    static let unit: CGFloat = 60
    static let title: CGFloat = 46
    static let body: CGFloat = 30
    static let caption: CGFloat = 25
    static let wordmark: CGFloat = 40
}

/// The map's own surfaces, from the same palette.
enum Terrain {
    static let land = Color.surface
    static let neighbour = Color.surface.opacity(0.45)
    static let coast = Color.textSecondary.opacity(0.28)
    static let neighbourCoast = Color.textPrimary.opacity(0.06)
    static let division = Color.textPrimary.opacity(0.07)
}

// MARK: - The ground every screen stands on

/// Background, floodlight, mown stripes and grain.
///
/// No screen in the app is a flat fill. A ground at night is lit from above
/// and mown in bands, and film has grain. All three are here at the volume
/// where nobody would name them if asked, but would notice them gone.
struct PitchBackground: View {
    var body: some View {
        ZStack {
            Color.backdrop

            // The floodlight, washing down from the top. All that is left of
            // the green on the page itself — enough that black does not read
            // as a dead screen, faint enough that the cards are the subject.
            RadialGradient(
                colors: [Color.floodlight.opacity(0.22),
                         Color.floodlight.opacity(0.05), .clear],
                center: .init(x: 0.5, y: -0.12),
                startRadius: 10, endRadius: 620)
            .blur(radius: 40)

            // Mown outfield: vertical bands, barely there.
            GeometryReader { proxy in
                let band: CGFloat = 60
                let count = Int(proxy.size.width / band) + 2
                HStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { index in
                        Rectangle()
                            .fill(index.isMultiple(of: 2)
                                  ? Color.clear
                                  : Color.floodlight.opacity(0.05))
                            .frame(width: band)
                    }
                }
                .blendMode(.screen)
            }

            FilmGrain()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

/// A tiled noise wash. Generated once at run time rather than shipped as an
/// asset, so there is no image file to keep in step with the palette.
struct FilmGrain: View {
    var body: some View {
        Image(uiImage: FilmGrain.tile)
            .resizable(resizingMode: .tile)
            .opacity(0.035)
            .blendMode(.overlay)
            .allowsHitTesting(false)
    }

    nonisolated(unsafe) static let tile: UIImage = {
        let side = 96
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        return renderer.image { context in
            for y in 0..<side {
                for x in 0..<side {
                    let v = CGFloat.random(in: 0.38...0.62)
                    UIColor(white: v, alpha: 1).setFill()
                    context.fill(CGRect(x: x, y: y, width: 1, height: 1))
                }
            }
        }
    }()
}

extension View {
    /// Every screen's ground.
    func pitchBackground() -> some View {
        background { PitchBackground() }
    }

    /// The standard screen gutter.
    func screenPadding() -> some View { padding(.horizontal, Space.screen) }

    /// Liquid glass, for controls floating over content. Never on a card or a
    /// list — glass is for things that hover, and a card does not hover.
    @ViewBuilder
    func floatingGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.ultraThinMaterial, in: shape)
        }
    }

    func floatingGlass() -> some View { floatingGlass(in: Capsule()) }
}

/// Wraps floating glass controls so they blend into one another.
struct FloatingGlass<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer { content }
        } else {
            content
        }
    }
}

// MARK: - Surfaces

/// The edge light every card and secondary control catches.
let edgeLight = LinearGradient(colors: [Color.textPrimary.opacity(0.14),
                                        Color.textPrimary.opacity(0.02)],
                               startPoint: .top, endPoint: .bottom)

/// A card. Surface fill, an edge that catches the floodlight, no shadow —
/// a drop shadow on a dark ground is just a smudge.
struct CardBackground: ViewModifier {
    var padding: CGFloat = Space.lg
    var fill: Color = .surface

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(fill, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .strokeBorder(edgeLight, lineWidth: 1)
            }
    }
}

extension View {
    func card(_ padding: CGFloat = Space.lg, fill: Color = .surface) -> some View {
        modifier(CardBackground(padding: padding, fill: fill))
    }
}

// MARK: - Type components

/// A quiet header above a group.
struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 13, weight: .semibold))
            .tracking(1.5)
            .foregroundStyle(Color.textPrimary.opacity(0.5))
    }
}

/// A rank or a status, as a small capsule.
struct Badge: View {
    let text: String
    var tint: Color = .gold
    var filled = true

    var body: some View {
        Text(text.uppercased())
            .font(.condensed(TypeSize.caption))
            .tracking(0.5)
            .foregroundStyle(filled ? Color.backdrop : tint)
            .padding(.horizontal, Space.md)
            .padding(.vertical, Space.xs)
            .background(filled ? tint : tint.opacity(0.15), in: Capsule())
    }
}

/// A speed. Gold, condensed, glowing, and always in mph.
struct SpeedLabel: View {
    let mph: Double
    var size: CGFloat = TypeSize.hero
    var showsUnit = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
            Text("\(Int(mph.rounded()))")
                .font(.figure(size))
                .foregroundStyle(Color.gold)
                .shadow(color: Color.gold.opacity(0.5), radius: 16)
            if showsUnit {
                Text("mph")
                    .font(.condensed(max(size * 0.34, TypeSize.caption)))
                    .foregroundStyle(Color.gold.opacity(0.8))
            }
        }
    }
}

// MARK: - Buttons

/// The main action. A 54pt capsule in ball red, lit along its top edge.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.condensed(TypeSize.body))
            .tracking(1)
            .textCase(.uppercase)
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background {
                Capsule().fill(LinearGradient(
                    colors: [Color.ballRedLight, Color.ballRedDark],
                    startPoint: .top, endPoint: .bottom))
            }
            .overlay {
                Capsule().strokeBorder(
                    LinearGradient(colors: [Color.textPrimary.opacity(0.2), .clear],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6),
                       value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .medium), trigger: configuration.isPressed)
    }
}

/// Everything that is not the main action.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.condensed(TypeSize.body))
            .tracking(1)
            .textCase(.uppercase)
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(Color.surface, in: Capsule())
            .overlay { Capsule().strokeBorder(edgeLight, lineWidth: 1) }
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.6),
                       value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed)
    }
}

/// A small pill, for chips and counts.
struct Chip: View {
    let text: String
    var systemImage: String?
    var tint: Color = .textSecondary

    var body: some View {
        HStack(spacing: Space.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption.weight(.semibold))
                    .symbolRenderingMode(.hierarchical)
            }
            Text(text).font(.caption)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
        .background(Color.elevated, in: Capsule())
    }
}

// MARK: - Motion

/// Arrives. A small lift and a fade, staggered by position in a list.
///
/// Used where a screen fills with cards. The point is not decoration: when
/// six things appear at once the eye has nowhere to start, and when they
/// arrive in order it reads them in that order. The stagger is capped so a
/// long feed does not keep the last card waiting.
struct ArrivesIn: ViewModifier {
    let index: Int
    var distance: CGFloat = 14
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : distance)
            .task {
                guard !shown else { return }
                let delay = min(Double(index), 6) * 0.055
                try? await Task.sleep(for: .seconds(delay))
                withAnimation(.spring(response: 0.55, dampingFraction: 0.85)) {
                    shown = true
                }
            }
    }
}

extension View {
    func arrives(_ index: Int, distance: CGFloat = 14) -> some View {
        modifier(ArrivesIn(index: index, distance: distance))
    }
}

/// A number that counts up to itself the first time it is seen.
///
/// Only for the headline speed. A figure that climbs reads as something that
/// was measured; one that is simply there reads as something that was typed.
struct CountingNumber: View {
    let value: Int
    var size: CGFloat = TypeSize.hero
    var tint: Color = .gold

    @State private var shown = 0

    var body: some View {
        Text("\(shown)")
            .font(.figure(size))
            .foregroundStyle(tint)
            .shadow(color: tint.opacity(0.5), radius: 16)
            .contentTransition(.numericText())
            .task(id: value) {
                shown = 0
                let steps = 18
                for step in 1...steps {
                    try? await Task.sleep(for: .milliseconds(22))
                    // Ease out, so it arrives rather than stopping dead.
                    let t = Double(step) / Double(steps)
                    let eased = 1 - pow(1 - t, 3)
                    withAnimation(.linear(duration: 0.02)) {
                        shown = Int((Double(value) * eased).rounded())
                    }
                }
                withAnimation { shown = value }
            }
    }
}

/// A slow breath of light. For the one control that is always the answer.
struct Pulsing: ViewModifier {
    var tint: Color = .ballRed
    @State private var wide = false

    func body(content: Content) -> some View {
        content
            .background {
                Circle()
                    .fill(tint.opacity(wide ? 0.0 : 0.35))
                    .scaleEffect(wide ? 1.45 : 1)
                    .blur(radius: 6)
            }
            .task {
                guard !UIAccessibility.isReduceMotionEnabled else { return }
                withAnimation(.easeOut(duration: 2.2).repeatForever(autoreverses: false)) {
                    wide = true
                }
            }
    }
}

extension View {
    /// The bar at the bottom, and anything else that is a surface the app
    /// floats on top of the content rather than a card inside it.
    ///
    /// Liquid glass where the system has it. Below that, the old material,
    /// darkened: plain `.ultraThinMaterial` over a black page goes grey and
    /// milky, and a grey bar under a black screen looks like a mistake.
    @ViewBuilder
    func barGlass() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: Rectangle())
        } else {
            self.background {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(Color.backdrop.opacity(0.45))
            }
        }
    }
}
