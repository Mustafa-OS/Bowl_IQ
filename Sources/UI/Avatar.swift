import SwiftUI

/// A bowler's picture.
///
/// There are no photographs to show. BowlIQ has no account, no server and
/// nothing is uploaded, so there is no avatar to fetch and a grey silhouette
/// in every row would be worse than nothing. Instead each name gets its own
/// disc, coloured from the name itself: the same person is the same colour
/// on every screen and on every device, because the colour is a hash and not
/// a guess.
///
/// The palette is the app's own — pitch greens, tan, gold and ball red — so
/// a column of these reads as part of the design rather than as a row of
/// random circles.
struct Avatar: View {
    let name: String
    var size: CGFloat = 38
    /// A gold ring marks you, wherever you appear.
    var isYou = false

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap(\.first).map(String.init)
        return letters.isEmpty ? "?" : letters.joined().uppercased()
    }

    /// Stable across launches and devices: the same eight bytes of the name
    /// every time, not `hashValue`, which Swift seeds per process.
    private var hash: UInt64 {
        var h: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in name.utf8 {
            h ^= UInt64(byte)
            h &*= 0x100_0000_01B3
        }
        return h
    }

    private var tones: (Color, Color) {
        let palette: [(Color, Color)] = [
            (Color(hex: 0x1F6B45), Color(hex: 0x0C1811)),
            (Color(hex: 0x2E5E4E), Color(hex: 0x0C1811)),
            (Color(hex: 0x8A6E3C), Color(hex: 0x1A1309)),
            (Color(hex: 0x4B6B2F), Color(hex: 0x10180B)),
            (Color(hex: 0x7A3B33), Color(hex: 0x1C0E0C)),
            (Color(hex: 0x2B4C63), Color(hex: 0x0B1319)),
            (Color(hex: 0x5C4A7A), Color(hex: 0x130F1A)),
            (Color(hex: 0x3F6F63), Color(hex: 0x0D1715)),
        ]
        return palette[Int(hash % UInt64(palette.count))]
    }

    var body: some View {
        let (top, bottom) = tones
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [top, bottom],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
            // The same seam the Film button carries, as a watermark. It is
            // what stops these reading as generic initial bubbles.
            Circle()
                .trim(from: 0.60, to: 0.78)
                .stroke(Color.textPrimary.opacity(0.14),
                        style: StrokeStyle(lineWidth: max(size * 0.045, 1), lineCap: .round))
                .rotationEffect(.degrees(-12))
                .padding(size * 0.14)
            Text(initials)
                .font(.condensed(max(size * 0.38, 10)))
                .foregroundStyle(Color.textPrimary.opacity(0.95))
            Circle()
                .strokeBorder(isYou ? Color.gold.opacity(0.85)
                                    : Color.textPrimary.opacity(0.18),
                              lineWidth: isYou ? 2 : 1)
        }
        .frame(width: size, height: size)
        .accessibilityLabel(name)
    }
}
