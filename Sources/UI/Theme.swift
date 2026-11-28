import SwiftUI
import UIKit

// The whole visual system, in one file. Nothing in the app sets a colour, a
// font size or a padding of its own — if a value is needed and it is not here,
// it goes here first. That is what keeps a dozen screens looking like one app
// rather than a dozen.
//
// Dark first, the way Strava and Whoop are: a near-black page, two lifted
// greys for things that sit on it, and exactly two accents. Seam red is for
// what you do — the primary action, the Film button, a like. Flame is for what
// you achieved — speeds, rankings, anything that is a number worth looking at.
// Nothing else gets a colour, which is why the two that do carry so much.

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
    static let backdrop = Color(hex: 0x0B0D12)
    /// Cards and sheets.
    static let surface = Color(hex: 0x161A22)
    /// Controls and anything sitting on a card.
    static let elevated = Color(hex: 0x1F2430)
    /// Hairlines. Never a solid grey — a border should be felt, not read.
    static let separator = Color.white.opacity(0.08)

    static let textPrimary = Color.white
    static let textSecondary = Color.white.opacity(0.60)

    /// Seam red: what you do. Primary actions, the Film button, likes.
    static let seam = Color(hex: 0xE0483E)
    /// Flame: what you got. Speeds, rankings, anything ranked or beaten.
    static let flame = Color(hex: 0xF5A524)

    /// Status, and only status. Not a third accent: these appear on a
    /// verdict label and never without the word that says what they mean, so
    /// nobody has to know the colour code to read the screen.
    static let good = Color(hex: 0x3DBE6B)
    static let workOn = Color.flame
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

    /// Every screen's left and right margin.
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
    /// bowler does. Headings and big numbers only; it is far too loud for
    /// anything you actually have to read a paragraph of.
    ///
    /// Built from a `UIFont` rather than
    /// `.system(size:weight:).width(.condensed).italic()`, because that chain
    /// silently drops both the width and the slant and renders as plain black.
    /// Going through the font descriptor also means the app and the clip it
    /// exports draw the wordmark from one definition instead of two.
    static func condensed(_ size: CGFloat) -> Font {
        Font(UIFont.condensed(size))
    }

    /// The number a screen is built around.
    static var hero: Font { condensed(TypeSize.hero) }
    static var title: Font { condensed(TypeSize.title) }

    /// Speeds and counts. Monospaced digits so a number that is counting or
    /// changing does not jiggle the layout around it.
    static func figure(_ size: CGFloat) -> Font {
        condensed(size).monospacedDigit()
    }
}

/// The exported clip is a fixed 1080 x 1920 canvas, so it needs absolute
/// sizes of its own — a 44pt heading would be a speck on it. Same roles as
/// the screen scale, different numbers.
enum ExportSize {
    static let hero: CGFloat = 210
    static let unit: CGFloat = 60
    static let title: CGFloat = 46
    static let body: CGFloat = 30
    static let caption: CGFloat = 25
    static let wordmark: CGFloat = 40
}

/// The map's own surfaces. Terrain is not chrome, but it comes from the same
/// palette — everything is the page colour or a token laid over it.
enum Terrain {
    /// England: the country the clubs are in.
    static let land = Color.surface
    /// Scotland, Wales, Ireland — context, so one step quieter.
    static let neighbour = Color.surface.opacity(0.45)
    static let coast = Color.textSecondary.opacity(0.28)
    static let neighbourCoast = Color.textPrimary.opacity(0.06)
    static let division = Color.textPrimary.opacity(0.07)
}

// MARK: - The same system, in UIKit

/// Core Graphics burns the overlay into exported clips, and Core Graphics
/// speaks UIColor and UIFont. These are the same values as above rather than a
/// second set that can drift away from them.
enum Ink {
    static let backdrop = UIColor(Color.backdrop)
    static let surface = UIColor(Color.surface)
    static let elevated = UIColor(Color.elevated)
    static let textPrimary = UIColor(Color.textPrimary)
    static let textSecondary = UIColor(Color.textSecondary)
    static let seam = UIColor(Color.seam)
    static let flame = UIColor(Color.flame)
}

extension UIFont {
    /// The wordmark's voice, for the exported clip. Same condensed black
    /// italic as `Font.condensed`.
    static func condensed(_ size: CGFloat) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: .black, width: .condensed)
        // The slant is applied as a shear rather than by asking for the italic
        // trait. The system family has no condensed-black-italic face, so the
        // trait request quietly matches the nearest thing it does have and
        // hands back either an upright condensed black or a regular italic —
        // never both. Shearing the glyphs keeps the weight and the width and
        // always leans.
        let shear = CGAffineTransform(a: 1, b: 0, c: CGFloat(tan(11 * Double.pi / 180)),
                                      d: 1, tx: 0, ty: 0)
        return UIFont(descriptor: base.fontDescriptor.withMatrix(shear), size: 0)
    }
}

// MARK: - Components

/// A card. One radius, one hairline, no gradient.
struct CardBackground: ViewModifier {
    var padding: CGFloat = Space.lg
    var fill: Color = .surface

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(fill, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .stroke(Color.separator, lineWidth: 1)
            }
    }
}

extension View {
    func card(_ padding: CGFloat = Space.lg, fill: Color = .surface) -> some View {
        modifier(CardBackground(padding: padding, fill: fill))
    }

    /// The standard screen gutter.
    func screenPadding() -> some View { padding(.horizontal, Space.screen) }
}

/// A quiet label above a group. Sentence case, no tracking games.
struct SectionLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(Color.textSecondary)
    }
}

/// The main action on a screen. Seam red, flat.
struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Space.lg)
            .background(Color.seam,
                        in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}

/// Everything that is not the main action.
struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Space.lg)
            .background(Color.elevated,
                        in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .stroke(Color.separator, lineWidth: 1)
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7),
                       value: configuration.isPressed)
    }
}

/// The Film button, and the only gradient in the app besides the skeleton.
/// It earns it: it is the one thing the whole app exists to get you to press.
struct FilmButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.textPrimary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, Space.lg)
            .background {
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .fill(LinearGradient(colors: [Color.seam, Color.flame],
                                         startPoint: .leading, endPoint: .trailing))
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7),
                       value: configuration.isPressed)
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
                Image(systemName: systemImage).font(.caption)
            }
            Text(text).font(.caption)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
        .background(Color.elevated, in: Capsule())
    }
}

/// A speed, in the one place the app formats one. Flame, condensed, mph.
struct SpeedLabel: View {
    let mph: Double
    var size: CGFloat = TypeSize.hero
    var showsUnit = true

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
            Text("\(Int(mph.rounded()))")
                .font(.figure(size))
                .foregroundStyle(Color.flame)
            if showsUnit {
                Text("mph")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.flame.opacity(0.75))
            }
        }
    }
}
