import MapKit
import SwiftUI

/// Where everyone bowls, and how fast.
///
/// MapKit rather than the bundled vector map this replaced: real tiles, real
/// place names, and a pin you can put a number on. The trade is that it needs
/// a network — the old map drew from 390 KB of geometry in the app and worked
/// in flight mode. Everything that measures a delivery still does.
struct BowlerMapView: View {
    @Environment(AppModel.self) private var model
    @State private var camera: MapCameraPosition = .region(Self.london)
    @State private var selected: ClubPin?

    private static let london = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 51.505, longitude: -0.12),
        span: MKCoordinateSpan(latitudeDelta: 0.45, longitudeDelta: 0.45))

    /// One pin per club that has something on it, carrying its best delivery.
    struct ClubPin: Identifiable, Hashable {
        let club: Club
        let best: Post
        var id: String { club.id }
        var coordinate: CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: club.lat, longitude: club.lon)
        }
    }

    private var pins: [ClubPin] {
        Clubs.all.compactMap { club in
            guard let best = Clubs.posts(at: club.id).max(by: { $0.speedMPH < $1.speedMPH })
            else { return nil }
            return ClubPin(club: club, best: best)
        }
    }

    private var leaderboard: [ClubPin] {
        pins.sorted { $0.best.speedMPH > $1.best.speedMPH }
    }

    var body: some View {
        Map(position: $camera) {
            ForEach(pins) { pin in
                Annotation(pin.club.name, coordinate: pin.coordinate) {
                    SpeedPin(mph: pin.best.speedMPH,
                             isTop: pin.id == leaderboard.first?.id)
                        .onTapGesture {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
                                selected = pin
                            }
                        }
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .preferredColorScheme(.dark)
        .ignoresSafeArea(edges: .top)
        .overlay(alignment: .top) {
            MastheadBar(subtitle: "\(pins.count) clubs bowling")
        }
        .sheet(item: $selected) { pin in
            ClubPinSheet(pin: pin)
        }
        .safeAreaInset(edge: .bottom) {
            LeaderboardSheet(entries: leaderboard) { pin in
                withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                    camera = .region(MKCoordinateRegion(
                        center: pin.coordinate,
                        span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)))
                }
                selected = pin
            }
        }
    }
}

/// A pin that says the number rather than making you tap for it.
struct SpeedPin: View {
    let mph: Int
    var isTop = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .lastTextBaseline, spacing: 2) {
                Text("\(mph)")
                    .font(.figure(TypeSize.body))
                Text("mph")
                    .font(.caption2.weight(.bold))
                    .opacity(0.8)
            }
            .foregroundStyle(Color.backdrop)
            .padding(.horizontal, Space.sm)
            .padding(.vertical, Space.xs)
            .background(Color.gold, in: Capsule())
            .overlay {
                Capsule().stroke(isTop ? Color.textPrimary : Color.backdrop.opacity(0.4),
                                 lineWidth: isTop ? 2 : 1)
            }

            Triangle()
                .fill(Color.gold)
                .frame(width: 10, height: 6)
        }
        .shadow(color: .black.opacity(0.5), radius: 4, y: 2)
    }
}

nonisolated private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

/// Fastest near you, ranked.
struct LeaderboardSheet: View {
    let entries: [BowlerMapView.ClubPin]
    var onPick: (BowlerMapView.ClubPin) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.md) {
            SectionLabel(text: "Fastest near you")
            ScrollView(.horizontal) {
                HStack(spacing: Space.md) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, pin in
                        Button { onPick(pin) } label: {
                            HStack(spacing: Space.md) {
                                Text("#\(index + 1)")
                                    .font(.figure(TypeSize.body))
                                    .foregroundStyle(index == 0 ? Color.gold
                                                                : Color.textSecondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(pin.best.bowler)
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color.textPrimary)
                                        .lineLimit(1)
                                    Text(pin.club.name)
                                        .font(.caption2)
                                        .foregroundStyle(Color.textSecondary)
                                        .lineLimit(1)
                                }
                                SpeedLabel(mph: Double(pin.best.speedMPH),
                                           size: TypeSize.body, showsUnit: false)
                            }
                            .padding(.horizontal, Space.md)
                            .padding(.vertical, Space.sm)
                            .background(Color.elevated,
                                        in: RoundedRectangle(cornerRadius: Radius.button,
                                                             style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .screenPadding()
            }
            .scrollIndicators(.hidden)
        }
        .padding(.vertical, Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .floatingGlass(in: Rectangle())
    }
}

/// The club's best delivery, as the one card.
struct ClubPinSheet: View {
    let pin: BowlerMapView.ClubPin
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.lg) {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(pin.club.name)
                        .font(.title)
                        .foregroundStyle(Color.textPrimary)
                    Text(pin.club.where_)
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                }
                if let item = pin.best.item(seedLikes: 0) {
                    ClipCard(item: item)
                }
            }
            .screenPadding()
            .padding(.vertical, Space.xl)
        }
        .scrollIndicators(.hidden)
        .pitchBackground()
        .presentationDetents([.large])
        .presentationBackground(Color.backdrop)
        .presentationDragIndicator(.visible)
    }
}
