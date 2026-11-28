import SwiftUI

/// The skeleton, drawn on whatever is underneath.
///
/// One renderer for the live camera in Nets Mode, the replay on the results
/// screen and the burned-in share clip, so the telestration cannot drift apart
/// between them.
///
/// Colour carries meaning rather than decoration: the bowling arm is Flame
/// because it is the thing being measured, the front leg is Seam Red because
/// it is the thing being braced, and everything else is white because it is
/// context. A glance tells you which limbs the app is actually watching.
struct LivePoseOverlay: View {
    let frame: PoseFrame
    let arm: Side
    var frontLeg: Side?
    var trail: [CGPoint] = []
    var lineWidth: CGFloat = PoseTelestration.lineWidth

    var body: some View {
        Canvas { context, size in
            PoseTelestration.draw(frame: frame, arm: arm, in: &context,
                                  size: size, lineWidth: lineWidth, trail: trail,
                                  frontLeg: frontLeg)
        }
    }
}

enum PoseTelestration {
    /// Thick enough to read over a busy net, thin enough not to hide the body.
    static let lineWidth: CGFloat = 5
    /// How much of the clip's own brightness to take away so the lines stand
    /// off it. Enough to separate, not so much that the bowler disappears.
    static let videoDim = 0.22
    /// How many frames of the bowling hand's path to keep behind it.
    static let trailFrames = 10

    static func colour(_ a: Joint, _ b: Joint, arm: Side, frontLeg: Side) -> Color {
        let bowling: Set<Joint> = [arm.shoulder(), arm.elbow(), arm.wrist()]
        let front: Set<Joint> = [frontLeg.hip(), frontLeg.knee(), frontLeg.ankle()]
        if bowling.contains(a) && bowling.contains(b) { return .gold }
        if front.contains(a) && front.contains(b) { return .ballRed }
        return .textPrimary
    }

    static func jointColour(_ joint: Joint, arm: Side, frontLeg: Side) -> Color {
        if [arm.shoulder(), arm.elbow(), arm.wrist()].contains(joint) { return .gold }
        if [frontLeg.hip(), frontLeg.knee(), frontLeg.ankle()].contains(joint) { return .ballRed }
        return .textPrimary
    }

    /// The bowling hand's path over the last few frames, newest last.
    static func trail(from frames: [PoseFrame], upTo index: Int, arm: Side) -> [CGPoint] {
        let from = max(0, index - trailFrames)
        guard from <= index, frames.indices.contains(index) else { return [] }
        return (from...index).compactMap { frames[$0].point(arm.wrist(), minConfidence: 0.3) }
    }

    static func draw(frame: PoseFrame, arm: Side, in context: inout GraphicsContext,
                     size: CGSize, lineWidth: CGFloat, trail: [CGPoint],
                     frontLeg: Side? = nil) {
        let front = frontLeg ?? arm.other

        func screen(_ p: CGPoint) -> CGPoint {
            CGPoint(x: p.x * size.width, y: (1 - p.y) * size.height)
        }

        // The hand's path, fading out behind it.
        if trail.count > 1 {
            for i in 1..<trail.count {
                let age = Double(i) / Double(trail.count - 1)
                var path = Path()
                path.move(to: screen(trail[i - 1]))
                path.addLine(to: screen(trail[i]))
                context.stroke(path, with: .color(Color.gold.opacity(0.1 + age * 0.6)),
                               style: StrokeStyle(lineWidth: lineWidth * (0.3 + age * 0.7),
                                                  lineCap: .round))
            }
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

        // Joints last, each with its own glow, so they sit on top of the bones
        // rather than being cut by them.
        for joint in Joint.allCases where joint != .nose && joint != .root {
            guard let p = frame.point(joint, minConfidence: 0.25) else { continue }
            let point = screen(p)
            let tint = jointColour(joint, arm: arm, frontLeg: front)
            let r = lineWidth * 0.7
            var glow = context
            glow.addFilter(.shadow(color: tint.opacity(0.9), radius: 6))
            glow.fill(Path(ellipseIn: CGRect(x: point.x - r, y: point.y - r,
                                             width: r * 2, height: r * 2)),
                      with: .color(tint))
        }
    }
}
