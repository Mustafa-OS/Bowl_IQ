import AVKit
import SwiftUI

/// Every club on BowlIQ, and the deliveries posted from them.
///
/// The map is the feed. A list of clips is just a list; four hundred miles of
/// coastline with three glowing dots on it tells you immediately that this is
/// a thing people do at their own club, and that almost nobody has done it
/// from yours yet.
struct ClubMapView: View {
    @Environment(AppModel.self) private var model

    @State private var camera = MapCamera.uk
    @State private var canvasSize: CGSize = .zero
    @State private var lastDrag: CGSize = .zero
    @State private var zoomAnchor: Double?
    @State private var selected: Club?
    @State private var reveal: Double = 0
    @State private var hasFramed = false

    var body: some View {
        ZStack(alignment: .top) {
            Color.backdrop.ignoresSafeArea()

            MapCanvas(camera: camera, reveal: reveal,
                      selectedID: selected?.id)
            .ignoresSafeArea()
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { adopt(proxy.size) }
                        .onChange(of: proxy.size) { _, new in adopt(new) }
                }
            }
            .gesture(pan.simultaneously(with: zoom))
            .onTapGesture { select(at: $0) }

            VStack(spacing: 0) {
                MastheadBar(subtitle: "\(Clubs.posts.count) deliveries · \(Clubs.all.count) clubs")
                Spacer(minLength: 0)
                legend
                // The country is wider than it is tall relative to a phone
                // screen, so framing all of it always leaves a band of empty
                // sea at the bottom. Put the feed there: the latest
                // deliveries, tappable, which is what the map is for anyway.
                latest
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.3).delay(0.1)) { reveal = 1 }
            // Demo and screenshot deep link: -club <id> opens that club.
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-club"), i + 1 < args.count,
               let club = Clubs.club(args[i + 1]) {
                Task {
                    try? await Task.sleep(for: .milliseconds(600))
                    flyTo(club)
                    selected = club
                }
            }
        }
        .sheet(item: $selected) { club in
            ClubSheet(club: club)
                .presentationDetents(Clubs.hasPosts(club.id) ? [.large] : [.height(280)])
                .presentationBackground(Color.backdrop)
                .presentationDragIndicator(.visible)
        }
    }

    /// Fastest near you, ranked. The country is wider than it is tall
    /// relative to a phone, so framing all of it always leaves a band of empty
    /// sea at the bottom; the leaderboard goes there.
    private var latest: some View {
        VStack(alignment: .leading, spacing: Space.sm) {
            SectionLabel(text: "Fastest near you")
                .screenPadding()
            ScrollView(.horizontal) {
                HStack(spacing: Space.md) {
                    ForEach(Array(ranked.enumerated()), id: \.element.id) { index, post in
                        Button {
                            guard let club = Clubs.club(post.clubID) else { return }
                            flyTo(club)
                            selected = club
                        } label: {
                            LeaderRow(post: post, rank: index + 1)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Space.screen)
                .padding(.bottom, Space.md)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var ranked: [Post] {
        Clubs.posts.sorted { $0.speedMPH > $1.speedMPH }
    }

    private func flyTo(_ club: Club) {
        var target = MapCamera(lat: club.lat, lon: club.lon, milesAcross: 26)
        if canvasSize.width > 0 {
            let scale = Double(canvasSize.width) / target.width
            target.centre.y -= Double(canvasSize.height) * 0.14 / scale
        }
        withAnimation(.smooth(duration: 0.9)) { camera = target }
    }

    private var legend: some View {
        HStack(spacing: Space.lg) {
            key(Color.gold, "has a delivery")
            key(Color.textSecondary, "no clips yet")
            Spacer(minLength: 0)
            Text("pinch to zoom")
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
        .padding(.horizontal, Space.lg)
        .padding(.vertical, Space.md)
        .floatingGlass(in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .strokeBorder(edgeLight, lineWidth: 1)
        }
        .padding(.horizontal, Space.screen)
        .padding(.bottom, Space.md)
    }

    private func key(_ colour: Color, _ label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(colour).frame(width: 7, height: 7)
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.textSecondary)
        }
    }

    // MARK: - Camera

    private func adopt(_ size: CGSize) {
        canvasSize = size
        guard !hasFramed, size.width > 0, size.height > 0 else { return }
        hasFramed = true
        // Padded, because the map is not the whole screen: a masthead sits
        // over the top of it and a legend and a leaderboard over the bottom.
        // Framed edge to edge, Cornwall ends up behind the leaderboard.
        if var framed = MapCamera.framing(MapCamera.ukBounds,
                                          aspect: Double(size.width / size.height),
                                          padding: 1.22) {
            // And nudged up, so what is covered is sea rather than Devon.
            let scale = Double(size.width) / framed.width
            framed.centre.y -= Double(size.height) * 0.085 / scale
            camera = framed
        }
    }

    private var pan: some Gesture {
        DragGesture()
            .onChanged { value in
                guard canvasSize.width > 0 else { return }
                let scale = Double(canvasSize.width) / camera.width
                camera.centre.x -= Double(value.translation.width - lastDrag.width) / scale
                camera.centre.y += Double(value.translation.height - lastDrag.height) / scale
                lastDrag = value.translation
            }
            .onEnded { _ in lastDrag = .zero }
    }

    private var zoom: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let anchor = zoomAnchor ?? camera.logWidth
                zoomAnchor = anchor
                camera.logWidth = min(max(anchor - log(value.magnification),
                                          log(MapCamera.closestWidth)),
                                      log(MapCamera.widestWidth))
            }
            .onEnded { _ in zoomAnchor = nil }
    }

    private func select(at point: CGPoint) {
        guard canvasSize.width > 0 else { return }
        let projector = MapProjector(camera: camera, size: canvasSize)
        var best: (club: Club, distance: CGFloat)?
        for club in Clubs.all {
            let p = projector.point(lat: club.lat, lon: club.lon)
            let d = hypot(p.x - point.x, p.y - point.y)
            // Clubs with something to show get a bigger target: they are what
            // the map is for.
            let reach: CGFloat = Clubs.hasPosts(club.id) ? 40 : 26
            if d < reach, best == nil || d < best!.distance { best = (club, d) }
        }
        if let best { selected = best.club }
    }
}

// MARK: - The canvas

private struct MapCanvas: View, Animatable {
    var camera: MapCamera
    var reveal: Double
    let selectedID: String?

    @State private var paths: MapPaths?
    @State private var pulse: Double = 0

    var animatableData: AnimatablePair<AnimatablePair<Double, Double>,
                                       AnimatablePair<Double, Double>> {
        get { .init(.init(camera.centre.x, camera.centre.y),
                    .init(camera.logWidth, reveal)) }
        set {
            camera.centre.x = newValue.first.first
            camera.centre.y = newValue.first.second
            camera.logWidth = newValue.second.first
            reveal = newValue.second.second
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            Canvas(opaque: true) { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                draw(in: &context, size: size, time: t)
            }
        }
        .task {
            if paths == nil, let shapes = try? MapShapes.bundled() {
                paths = MapPaths(shapes)
            }
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize, time: Double) {
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.backdrop))
        guard let paths else { return }
        let projector = MapProjector(camera: camera, size: size)

        var land = context
        land.translateBy(x: size.width / 2, y: size.height / 2)
        land.scaleBy(x: projector.scale, y: -projector.scale)
        land.translateBy(x: -camera.centre.x, y: -camera.centre.y)
        let hair = 1.0 / projector.scale

        land.fill(paths.context, with: .color(Terrain.neighbour))
        land.fill(paths.england, with: .color(Terrain.land))
        let detail = 1 - min(max((projector.milesPerPoint - 0.18) / 0.55, 0), 1)
        if detail > 0.01 {
            land.stroke(paths.divisions,
                        with: .color(Terrain.division.opacity(detail)),
                        lineWidth: hair)
        }
        land.stroke(paths.england,
                    with: .color(Terrain.coast), lineWidth: hair * 1.2)
        land.stroke(paths.context,
                    with: .color(Terrain.neighbourCoast), lineWidth: hair)

        // Clubs, quiet ones first so a club with a delivery is never hidden
        // behind one without.
        let quiet = Clubs.all.filter { !Clubs.hasPosts($0.id) }
        let loud = Clubs.all.filter { Clubs.hasPosts($0.id) }

        for (i, club) in quiet.enumerated() {
            let point = projector.point(lat: club.lat, lon: club.lon)
            guard projector.isVisible(point) else { continue }
            let progress = entrance(share: Double(i) / Double(max(quiet.count - 1, 1)))
            guard progress > 0.01 else { continue }
            let r = 3.0 * progress
            context.fill(circle(point, r + 1.2), with: .color(.backdrop.opacity(0.9 * progress)))
            context.fill(circle(point, r), with: .color(.textPrimary.opacity(0.34 * progress)))
        }

        for club in loud {
            let point = projector.point(lat: club.lat, lon: club.lon)
            guard projector.isVisible(point) else { continue }
            let progress = entrance(share: 1)
            guard progress > 0.01 else { continue }

            // A slow breath, so the live ones read as live.
            let phase = sin(time * 1.7 + Double(club.id.hashValue % 100) * 0.07)
            let halo = 13.0 + phase * 2.6
            let isSelected = club.id == selectedID

            context.fill(circle(point, halo), with: .color(.gold.opacity(0.12 * progress)))
            context.fill(circle(point, 8.4), with: .color(.gold.opacity(0.26 * progress)))
            context.fill(circle(point, 5.6 + 1.2), with: .color(.backdrop.opacity(progress)))
            context.fill(circle(point, 5.6), with: .color(.gold.opacity(progress)))

            // Put the number on the map once there is room for it, rather
            // than making every speed a tap away.
            if projector.milesPerPoint < 0.6,
               let post = Clubs.posts(at: club.id).max(by: { $0.speedMPH < $1.speedMPH }) {
                var label = context.resolve(
                    Text("\(post.speedMPH)")
                        .font(.figure(TypeSize.caption))
                        .foregroundStyle(Color.gold))
                label.shading = .color(Color.gold.opacity(progress))
                context.draw(label, at: CGPoint(x: point.x, y: point.y - 20), anchor: .center)
            }
            if isSelected {
                context.stroke(circle(point, 15), with: .color(.textPrimary.opacity(0.85)), lineWidth: 2)
            }
        }
    }

    private func entrance(share: Double) -> Double {
        let window = 0.5
        let start = share * (1 - window)
        return min(max((reveal - start) / window, 0), 1)
    }

    private func circle(_ p: CGPoint, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
    }
}

// MARK: - Default cameras

extension MapCamera {
    /// Far enough north for Aberdeen and far enough west for Cornwall.
    /// The clubs are spread over the whole country now, and a frame that
    /// stops at the border leaves four of them off the edge of the map.
    static let ukBounds = [
        Mercator.project(lat: 49.9, lon: -6.2),
        Mercator.project(lat: 57.6, lon: 1.9),
    ]
    static let uk = MapCamera(lat: 52.8, lon: -2.0, milesAcross: 340)
    static let widestWidth = MapCamera(lat: 54, lon: -2, milesAcross: 900).width
    static let closestWidth = MapCamera(lat: 54, lon: -2, milesAcross: 3).width
}

/// One row of the map's leaderboard.
struct LeaderRow: View {
    let post: Post
    let rank: Int

    var body: some View {
        HStack(spacing: Space.md) {
            Text("#\(rank)")
                .font(.figure(TypeSize.body))
                .foregroundStyle(rank == 1 ? Color.gold : Color.textSecondary)
            VStack(alignment: .leading, spacing: 2) {
                Text(post.bowler)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                Text(Clubs.club(post.clubID)?.name ?? "")
                    .font(.caption2)
                    .foregroundStyle(Color.textSecondary)
                    .lineLimit(1)
            }
            SpeedLabel(mph: Double(post.speedMPH), size: TypeSize.body, showsUnit: false)
        }
        .padding(.horizontal, Space.md)
        .padding(.vertical, Space.sm)
        .floatingGlass(in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                .strokeBorder(edgeLight, lineWidth: 1)
        }
    }
}
