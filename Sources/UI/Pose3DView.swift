import SwiftUI

/// The release pose, turned.
///
/// Drag it. The one thing a single camera cannot show you is how far the
/// shoulders have come round, and that is exactly what a coach watches for —
/// so the app lets you walk round the bowler and look from square, from
/// behind, from anywhere the camera never was.
///
/// Projected by hand rather than handed to a 3D engine: the whole figure is
/// fourteen points and a dozen bones, and drawing it directly keeps it in the
/// same telestration language as the overlay on the clip.
struct Pose3DView: View {
    let pose: Pose3D
    let bowlingSide: Side

    @State private var yaw: Double = 0.45
    @State private var pitch: Double = 0.12
    @State private var dragStart: CGSize = .zero
    @State private var spinning = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionLabel(text: "Release, in 3D")
                Spacer()
                Text(spinning ? "Drag to look round" : "\(Int(yaw * 180 / .pi))°")
                    .font(.figure(TypeSize.caption))
                    .foregroundStyle(Color.textSecondary)
            }

            Canvas { context, size in
                draw(in: &context, size: size)
            }
            .frame(height: 260)
            .background(Color.surface,
                        in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color.separator, lineWidth: 1)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        spinning = false
                        yaw += Double(value.translation.width - dragStart.width) * 0.011
                        pitch = min(max(pitch - Double(value.translation.height - dragStart.height) * 0.006,
                                        -0.6), 0.6)
                        dragStart = value.translation
                    }
                    .onEnded { _ in dragStart = .zero })

            HStack(spacing: 8) {
                ForEach([("Side on", 0.0), ("Front on", 1.5708), ("From behind", 3.1416)],
                        id: \.0) { label, angle in
                    Button {
                        spinning = false
                        withAnimation(.smooth(duration: 0.5)) { yaw = angle }
                    } label: {
                        Text(label)
                            .font(.caption)
                            .foregroundStyle(Color.textPrimary)
                            .padding(.horizontal, Space.md).padding(.vertical, Space.sm)
                            .background(Color.elevated, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
        }
        .task {
            // Turn slowly until the first touch, so it reads as grabbable.
            while spinning && !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(33))
                if spinning { yaw += 0.006 }
            }
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        Pose3DFigure.draw(pose: pose, bowlingSide: bowlingSide, yaw: yaw, pitch: pitch,
                          in: &context, size: size,
                          scale: Double(size.height) * 0.38, showsGround: true)
    }
}

/// One figure, drawn the same way wherever it appears.
enum Pose3DFigure {

    static func project(_ p: SIMD3<Double>, yaw: Double, pitch: Double,
                        size: CGSize, scale: Double) -> CGPoint {
        // Turn about the vertical axis, then tilt, then drop the depth with a
        // touch of perspective so the near side reads as nearer.
        let cy = cos(yaw), sy = sin(yaw)
        let x1 = p.x * cy + p.z * sy
        let z1 = -p.x * sy + p.z * cy
        let cp = cos(pitch), sp = sin(pitch)
        let y2 = p.y * cp - z1 * sp
        let z2 = p.y * sp + z1 * cp

        let perspective = 1.0 / (1.0 + z2 * 0.22)
        return CGPoint(x: size.width / 2 + x1 * scale * perspective,
                       y: size.height / 2 - y2 * scale * perspective)
    }

    static func depth(_ p: SIMD3<Double>, yaw: Double) -> Double {
        -p.x * sin(yaw) + p.z * cos(yaw)
    }

    static func draw(pose: Pose3D, bowlingSide: Side, yaw: Double, pitch: Double,
                     in context: inout GraphicsContext, size: CGSize,
                     scale: Double, showsGround: Bool) {
        var points: [Joint: CGPoint] = [:]
        var depths: [Joint: Double] = [:]
        for joint in Joint.allCases {
            guard let p = pose.point(joint) else { continue }
            points[joint] = project(p, yaw: yaw, pitch: pitch, size: size, scale: scale)
            depths[joint] = depth(p, yaw: yaw)
        }
        guard !points.isEmpty else { return }

        // Centre on the figure, not on the pelvis. A bowler at release is bent
        // over and reaching up, so the root sits well below the middle of what
        // you actually see, and centring on it hangs the whole figure off the
        // top of its box.
        let xs = points.values.map(\.x), ys = points.values.map(\.y)
        let shift = CGPoint(x: size.width / 2 - (xs.min()! + xs.max()!) / 2,
                            y: size.height / 2 - (ys.min()! + ys.max()!) / 2)
        points = points.mapValues { CGPoint(x: $0.x + shift.x, y: $0.y + shift.y) }

        // The ground the bowler is standing on, so the figure is not floating.
        if showsGround,
           let ankle = [Joint.leftAnkle, .rightAnkle].compactMap({ pose.point($0) })
            .min(by: { $0.y < $1.y }) {
            var grid = Path()
            let step = 0.35
            func ground(_ v: SIMD3<Double>) -> CGPoint {
                let p = project(v, yaw: yaw, pitch: pitch, size: size, scale: scale)
                return CGPoint(x: p.x + shift.x, y: p.y + shift.y)
            }
            for i in -3...3 {
                let d = Double(i) * step
                grid.move(to: ground(SIMD3(-1.1, ankle.y, d)))
                grid.addLine(to: ground(SIMD3(1.1, ankle.y, d)))
                grid.move(to: ground(SIMD3(d * 3, ankle.y, -1.05)))
                grid.addLine(to: ground(SIMD3(d * 3, ankle.y, 1.05)))
            }
            context.stroke(grid, with: .color(Color.textPrimary.opacity(0.07)), lineWidth: 1)
        }

        // Bones back to front, so the far arm passes behind the chest.
        let arm: Set<Joint> = [bowlingSide.shoulder(), bowlingSide.elbow(), bowlingSide.wrist()]
        let ordered = Pose3D.bones.sorted { a, b in
            ((depths[a.0] ?? 0) + (depths[a.1] ?? 0)) < ((depths[b.0] ?? 0) + (depths[b.1] ?? 0))
        }
        for (a, b) in ordered {
            guard let p = points[a], let q = points[b] else { continue }
            let d = ((depths[a] ?? 0) + (depths[b] ?? 0)) / 2
            let near = min(max((d + 0.4) / 0.8, 0), 1)
            let isBowlingArm = arm.contains(a) && arm.contains(b)
            var path = Path()
            path.move(to: p); path.addLine(to: q)
            context.stroke(path,
                           with: .color(isBowlingArm
                                        ? Color.gold.opacity(0.6 + near * 0.4)
                                        : Color.textPrimary.opacity(0.45 + near * 0.5)),
                           style: StrokeStyle(lineWidth: isBowlingArm ? 3.5 : 2.5, lineCap: .round))
        }

        for (joint, point) in points where joint != .nose && joint != .root {
            let near = min(max(((depths[joint] ?? 0) + 0.4) / 0.8, 0), 1)
            let r: CGFloat = joint == bowlingSide.wrist() ? 5 : 3
            context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r,
                                                width: r * 2, height: r * 2)),
                         with: .color(joint == bowlingSide.wrist()
                                      ? Color.ballRed
                                      : Color.gold.opacity(0.5 + near * 0.5)))
        }

        // The head, which has no bone of its own.
        if let head = points[.nose], let a = points[.leftShoulder], let b = points[.rightShoulder] {
            let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            var path = Path()
            path.move(to: mid); path.addLine(to: head)
            context.stroke(path, with: .color(Color.textPrimary.opacity(0.7)), lineWidth: 2.5)
            context.stroke(Path(ellipseIn: CGRect(x: head.x - 9, y: head.y - 9,
                                                  width: 18, height: 18)),
                           with: .color(Color.textPrimary.opacity(0.75)), lineWidth: 2)
        }
    }
}
