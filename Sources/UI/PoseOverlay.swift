import SwiftUI

/// The skeleton, drawn on whatever is underneath.
///
/// One renderer, used by the live camera in Nets Mode and by the replay on the
/// results screen, so the telestration cannot drift apart between them.
struct LivePoseOverlay: View {
    let frame: PoseFrame
    let arm: Side
    var lineWidth: CGFloat = 3

    var body: some View {
        Canvas { context, size in
            PoseTelestration.draw(frame: frame, arm: arm, in: &context,
                                  size: size, lineWidth: lineWidth, trail: [])
        }
    }
}

enum PoseTelestration {

    /// Which limb a bone belongs to, because the colour says it.
    static func colour(_ a: Joint, _ b: Joint, arm: Side, frontLeg: Side) -> Color {
        let bowling: Set<Joint> = [arm.shoulder(), arm.elbow(), arm.wrist()]
        let front: Set<Joint> = [frontLeg.hip(), frontLeg.knee(), frontLeg.ankle()]
        if bowling.contains(a) && bowling.contains(b) { return .flame }
        if front.contains(a) && front.contains(b) { return .seam }
        return .textPrimary
    }

    static func draw(frame: PoseFrame, arm: Side, in context: inout GraphicsContext,
                     size: CGSize, lineWidth: CGFloat, trail: [CGPoint],
                     frontLeg: Side? = nil) {
        let front = frontLeg ?? arm.other

        func screen(_ p: CGPoint) -> CGPoint {
            CGPoint(x: p.x * size.width, y: (1 - p.y) * size.height)
        }

        // Where the bowling hand has been.
        if trail.count > 1 {
            var path = Path()
            path.move(to: screen(trail[0]))
            for p in trail.dropFirst() { path.addLine(to: screen(p)) }
            context.stroke(path, with: .color(Color.flame.opacity(0.5)),
                           style: StrokeStyle(lineWidth: lineWidth * 0.8,
                                              lineCap: .round, lineJoin: .round))
        }

        for (a, b) in Skeleton.bones {
            guard let p = frame.point(a, minConfidence: 0.25),
                  let q = frame.point(b, minConfidence: 0.25) else { continue }
            var path = Path()
            path.move(to: screen(p))
            path.addLine(to: screen(q))
            context.stroke(path, with: .color(colour(a, b, arm: arm, frontLeg: front)),
                           style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        }

        for joint in Joint.allCases where joint != .nose && joint != .root {
            guard let p = frame.point(joint, minConfidence: 0.25) else { continue }
            let point = screen(p)
            let r = lineWidth * 0.75
            context.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r,
                                                width: r * 2, height: r * 2)),
                         with: .color(Color.flame))
        }
    }
}
