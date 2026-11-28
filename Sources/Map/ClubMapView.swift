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
            Color.ground.ignoresSafeArea()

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
                .presentationDetents(Clubs.hasPosts(club.id) ? [.large] : [.height(260)])
                .presentationBackground(Color.ground)
                .presentationDragIndicator(.visible)
        }
    }

    private var latest: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(Clubs.posts) { post in
                    Button {
                        guard let club = Clubs.club(post.clubID) else { return }
                        flyTo(club)
                        selected = club
                    } label: {
                        PostStrip(post: post)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)
        }
        .scrollIndicators(.hidden)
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
        HStack(spacing: 14) {
            key(Color.pitch, "has a delivery")
            key(Color.bone.opacity(0.35), "no clips yet")
            Spacer(minLength: 0)
            Text("pinch to zoom")
                .font(.system(size: 10.5))
                .foregroundStyle(Color.bone.opacity(0.3))
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 11)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.hairline, lineWidth: 1)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }

    private func key(_ colour: Color, _ label: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(colour).frame(width: 7, height: 7)
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.bone.opacity(0.5))
        }
    }

    // MARK: - Camera

    private func adopt(_ size: CGSize) {
        canvasSize = size
        guard !hasFramed, size.width > 0, size.height > 0 else { return }
        hasFramed = true
        if var framed = MapCamera.framing(MapCamera.ukBounds,
                                          aspect: Double(size.width / size.height),
                                          padding: 1.0) {
            // Nudge the country up, out from behind the feed strip.
            let scale = Double(size.width) / framed.width
            framed.centre.y -= Double(size.height) * 0.07 / scale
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
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.ground))
        guard let paths else { return }
        let projector = MapProjector(camera: camera, size: size)

        var land = context
        land.translateBy(x: size.width / 2, y: size.height / 2)
        land.scaleBy(x: projector.scale, y: -projector.scale)
        land.translateBy(x: -camera.centre.x, y: -camera.centre.y)
        let hair = 1.0 / projector.scale

        land.fill(paths.context, with: .color(Color(red: 0.058, green: 0.068, blue: 0.063)))
        land.fill(paths.england, with: .color(Color(red: 0.090, green: 0.107, blue: 0.098)))
        let detail = 1 - min(max((projector.milesPerPoint - 0.18) / 0.55, 0), 1)
        if detail > 0.01 {
            land.stroke(paths.divisions,
                        with: .color(Color(red: 0.17, green: 0.21, blue: 0.19).opacity(detail)),
                        lineWidth: hair)
        }
        land.stroke(paths.england,
                    with: .color(Color(red: 0.26, green: 0.34, blue: 0.30)), lineWidth: hair * 1.2)
        land.stroke(paths.context,
                    with: .color(Color(red: 0.12, green: 0.15, blue: 0.14)), lineWidth: hair)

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
            context.fill(circle(point, r + 1.2), with: .color(.ground.opacity(0.9 * progress)))
            context.fill(circle(point, r), with: .color(.bone.opacity(0.34 * progress)))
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

            context.fill(circle(point, halo), with: .color(.pitch.opacity(0.10 * progress)))
            context.fill(circle(point, 8.4), with: .color(.pitch.opacity(0.22 * progress)))
            context.fill(circle(point, 5.6 + 1.2), with: .color(.ground.opacity(progress)))
            context.fill(circle(point, 5.6), with: .color(.pitch.opacity(progress)))
            if isSelected {
                context.stroke(circle(point, 15), with: .color(.bone.opacity(0.85)), lineWidth: 2)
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
    static let ukBounds = [
        Mercator.project(lat: 50.1, lon: -5.8),
        Mercator.project(lat: 55.4, lon: 1.9),
    ]
    static let uk = MapCamera(lat: 52.8, lon: -2.0, milesAcross: 340)
    static let widestWidth = MapCamera(lat: 54, lon: -2, milesAcross: 900).width
    static let closestWidth = MapCamera(lat: 54, lon: -2, milesAcross: 3).width
}
