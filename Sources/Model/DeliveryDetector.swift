import CoreGraphics
import Foundation

/// Spots a delivery as it happens, from a stream of landmarks.
///
/// The shape of a bowling action is unmistakable and nothing else on a cricket
/// field looks like it: the bowling wrist goes up over the head, and within
/// about half a second it is down past the shoulder. The top of that arc is
/// release, give or take a frame.
///
/// Deliberately a plain value type that eats one `PoseFrame` at a time, rather
/// than something wired into the camera. That is what makes it testable: the
/// same detector runs on a live capture stream, on an uploaded video, and on a
/// recorded set of landmarks in a test, and cannot tell the difference.
nonisolated struct DeliveryDetector: Sendable {

    struct Delivery: Sendable, Hashable, Identifiable {
        /// Seconds from the start of the session.
        let releaseTime: Double
        /// 1 for the first ball of the over, 2 for the second, and so on.
        let number: Int
        var id: Int { number }
    }

    let arm: Side

    /// How long the arm may take to come down before we stop believing it was
    /// a delivery. A real action is well inside this; an arm raised to appeal
    /// or signal stays up far longer.
    var maxFallSeconds = 0.75
    /// How long after a delivery before another can be counted. One action
    /// crossing the thresholds twice would otherwise be two balls.
    var cooldownSeconds = 5.0
    /// Landmarks below this are not worth reasoning about.
    var minConfidence: Float = 0.3
    /// How long to wait after a completed swing before calling it the ball.
    ///
    /// A bowler's arm goes over twice: once in the gather, then the delivery
    /// itself, a few tenths of a second later. Both look like a delivery on
    /// their own, and the first one is the wrong one. Neither speed nor height
    /// tells them apart — in one of the test clips the real ball is the
    /// *slower* of the two — but the delivery is always the later. So a
    /// completed swing is held briefly, and a swing that follows it replaces
    /// it. The bowler is walking back to their mark; they will not notice.
    var settleSeconds = 1.2
    /// The slowest swing still worth believing, in torso lengths per second.
    /// Measured: real deliveries come in around 10 to 45, an arm raised to
    /// appeal or wave is far below.
    var minSwingSpeed = 5.0

    private var raisedAt: Double?
    private var lastReleaseTime = -Double.infinity
    private var counted = 0
    /// A completed swing, waiting to see whether a later one supersedes it.
    private var pending: (release: Double, completedAt: Double)?
    /// The wrist's path since the arm went up. Small — a delivery swing is
    /// well under a second — and it is what lets release be the fastest point
    /// of the swing rather than the highest.
    private var swing: [(time: Double, point: CGPoint, torso: CGFloat)] = []

    init(arm: Side) { self.arm = arm }

    /// Feed frames in order. Returns a delivery on the frame that completes one.
    mutating func observe(_ frame: PoseFrame) -> Delivery? {
        // A pending swing becomes a ball once nothing has superseded it.
        if let ready = flush(at: frame.time) { return ready }

        guard let wrist = frame.point(arm.wrist(), minConfidence: minConfidence),
              let shoulder = frame.point(arm.shoulder(), minConfidence: minConfidence)
        else { return nil }

        // The head is the better ceiling, but it is also the landmark most
        // often lost; fall back to a shoulder's height above the shoulders.
        let ceiling: CGFloat
        if let nose = frame.point(.nose, minConfidence: minConfidence) {
            ceiling = nose.y
        } else {
            ceiling = shoulder.y + 0.08
        }

        let isUp = wrist.y > ceiling
        let isDown = wrist.y < shoulder.y

        if let start = raisedAt {
            swing.append((frame.time, wrist, torso(frame, shoulder: shoulder)))
            if isDown {
                let fall = frame.time - start
                let (release, speed) = releaseTimeAndSpeed()
                defer { reset() }
                guard fall <= maxFallSeconds, speed >= minSwingSpeed,
                      release - lastReleaseTime > cooldownSeconds else { return nil }
                // Hold it. A later swing within the settle window replaces it.
                pending = (release, frame.time)
                return nil
            }
            // Up for far too long: an appeal, a stretch, a wave. Forget it.
            if frame.time - start > maxFallSeconds * 2.5 { reset() }
        } else if isUp, frame.time - lastReleaseTime > cooldownSeconds {
            raisedAt = frame.time
            swing = [(frame.time, wrist, torso(frame, shoulder: shoulder))]
        }
        return nil
    }

    private mutating func flush(at time: Double) -> Delivery? {
        guard let held = pending, time - held.completedAt > settleSeconds else { return nil }
        pending = nil
        counted += 1
        lastReleaseTime = held.release
        return Delivery(releaseTime: held.release, number: counted)
    }

    /// The last ball of a session has nothing after it to flush it, so the
    /// caller says when the clip or the session has ended.
    mutating func finish() -> Delivery? {
        guard let held = pending else { return nil }
        pending = nil
        counted += 1
        lastReleaseTime = held.release
        return Delivery(releaseTime: held.release, number: counted)
    }

    /// Release is where the hand is travelling fastest, not where it is
    /// highest: the arm is still accelerating over the top, and the ball
    /// leaves on the way down. The speed comes back too, normalised by torso
    /// length so it means the same thing however far away the bowler is.
    private func releaseTimeAndSpeed() -> (time: Double, speed: Double) {
        guard swing.count >= 3 else { return (swing.last?.time ?? 0, 0) }
        var best = swing[1].time
        var fastest = -1.0
        for i in 1..<(swing.count - 1) {
            let a = swing[i - 1], b = swing[i + 1]
            let dt = b.time - a.time
            guard dt > 0, swing[i].torso > 0 else { continue }
            let d = hypot(b.point.x - a.point.x, b.point.y - a.point.y)
            let speed = Double(d / swing[i].torso) / dt
            if speed > fastest {
                fastest = speed
                best = swing[i].time
            }
        }
        return (best, max(fastest, 0))
    }

    /// Shoulder to hip, the one length on a body that barely changes through
    /// a delivery and is visible from any angle.
    private func torso(_ frame: PoseFrame, shoulder: CGPoint) -> CGFloat {
        guard let hip = frame.point(arm.hip(), minConfidence: minConfidence) else { return 0.12 }
        return max(abs(shoulder.y - hip.y), 0.02)
    }

    private mutating func reset() {
        raisedAt = nil
        swing.removeAll(keepingCapacity: true)
    }

    /// Every arm-raise the clip contains, with how fast the swing was, in
    /// torso lengths per second. Diagnostics — this is how the speed gate
    /// below was chosen rather than guessed.
    static func candidates(in frames: [PoseFrame], arm: Side)
        -> [(time: Double, speed: Double)] {
        var out: [(Double, Double)] = []
        var raised = false
        var swing: [(Double, CGPoint, CGFloat)] = []
        for f in frames {
            guard let w = f.point(arm.wrist(), minConfidence: 0.3),
                  let sh = f.point(arm.shoulder(), minConfidence: 0.3) else { continue }
            let torso: CGFloat
            if let hip = f.point(arm.hip(), minConfidence: 0.3) {
                torso = max(abs(sh.y - hip.y), 0.02)
            } else { torso = 0.12 }
            let ceiling = f.point(.nose, minConfidence: 0.3)?.y ?? (sh.y + 0.08)
            if raised {
                swing.append((f.time, w, torso))
                if w.y < sh.y {
                    var fastest = 0.0
                    for i in 1..<max(swing.count - 1, 2) where i + 1 < swing.count {
                        let dt = swing[i + 1].0 - swing[i - 1].0
                        guard dt > 0 else { continue }
                        let d = hypot(swing[i + 1].1.x - swing[i - 1].1.x,
                                      swing[i + 1].1.y - swing[i - 1].1.y)
                        fastest = max(fastest, Double(d / swing[i].2) / dt)
                    }
                    out.append((swing.first?.0 ?? f.time, fastest))
                    raised = false
                    swing = []
                }
            } else if w.y > ceiling {
                raised = true
                swing = [(f.time, w, torso)]
            }
        }
        return out
    }

    /// Replay a whole clip. Used by the upload path and by tests.
    static func deliveries(in frames: [PoseFrame], arm: Side) -> [Delivery] {
        var detector = DeliveryDetector(arm: arm)
        var found = frames.compactMap { detector.observe($0) }
        if let last = detector.finish() { found.append(last) }
        return found
    }
}
