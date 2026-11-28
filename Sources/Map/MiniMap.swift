import SwiftUI

/// The coastline, loaded once for the whole app.
///
/// A feed card carries a small map each, and a feed is a dozen cards. Eleven
/// thousand points parsed per card would be a stutter you could feel, so the
/// geometry is parsed on first use and shared from then on.
@MainActor
final class MapAtlas {
    static let shared = MapAtlas()
    private(set) var paths: MapPaths?

    private init() {}

    func load() {
        guard paths == nil, let shapes = try? MapShapes.bundled() else { return }
        paths = MapPaths(shapes)
    }
}

/// Where a delivery was bowled, small.
///
/// Not a screenshot of the big map and not a tile from a server: the same
/// bundled coastline, drawn at close range around one club. It is the
/// cheapest honest way to say "this happened somewhere real", and it works
/// on a ground with no signal.
struct MiniMap: View {
    let lat: Double
    let lon: Double
    /// How much ground the map covers, left to right.
    ///
    /// Wide enough to show a coast or a county line. A run has a route to
    /// draw, so Strava can sit at street level; a delivery has only a point,
    /// and a point on a blank field says nothing. Pulled back, the same point
    /// says "the far side of Essex" at a glance.
    var milesAcross: Double = 70
    var label: String?

    private var camera: MapCamera {
        MapCamera(lat: lat, lon: lon, milesAcross: milesAcross)
    }

    var body: some View {
        Canvas(opaque: true) { context, size in
            draw(in: &context, size: size)
        }
        .overlay(alignment: .bottomLeading) {
            if let label {
                Text(label)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .padding(.horizontal, Space.sm)
                    .padding(.vertical, 3)
                    .background(Color.backdrop.opacity(0.65), in: Capsule())
                    .padding(Space.sm)
            }
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .color(Color.backdrop))
        // Asked for here rather than in a task, because a Canvas that drew
        // once with nothing is not reliably asked to draw again when the
        // geometry turns up. After the first call this is a dictionary
        // lookup, and the shell has usually loaded it before the feed exists.
        MapAtlas.shared.load()
        guard let paths = MapAtlas.shared.paths else { return }
        let projector = MapProjector(camera: camera, size: size)

        var land = context
        land.translateBy(x: size.width / 2, y: size.height / 2)
        land.scaleBy(x: projector.scale, y: -projector.scale)
        land.translateBy(x: -camera.centre.x, y: -camera.centre.y)
        let hair = 1.0 / projector.scale

        land.fill(paths.context, with: .color(Terrain.neighbour))
        land.fill(paths.england, with: .color(Color.elevated))
        // Brighter than the full-screen map on purpose: at 250 points wide a
        // 7%-opacity hairline is invisible, and an invisible county line is
        // the difference between a map and a dark rectangle.
        land.stroke(paths.divisions,
                    with: .color(Color.tan.opacity(0.22)), lineWidth: hair)
        land.stroke(paths.england,
                    with: .color(Color.tan.opacity(0.5)), lineWidth: hair * 1.6)

        // The club. A ring rather than a pin: the point is the place, and a
        // pin at this scale would cover the thing it is pointing at.
        let here = projector.point(lat: lat, lon: lon)
        var glow = context
        glow.addFilter(.blur(radius: 10))
        glow.fill(Path(ellipseIn: CGRect(x: here.x - 18, y: here.y - 18,
                                         width: 36, height: 36)),
                  with: .color(Color.gold.opacity(0.45)))
        context.stroke(Path(ellipseIn: CGRect(x: here.x - 9, y: here.y - 9,
                                              width: 18, height: 18)),
                       with: .color(Color.gold.opacity(0.75)), lineWidth: 1.5)
        context.fill(Path(ellipseIn: CGRect(x: here.x - 4, y: here.y - 4,
                                            width: 8, height: 8)),
                     with: .color(Color.gold))
    }
}
