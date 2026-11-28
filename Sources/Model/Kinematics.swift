import CoreGraphics
import Foundation

/// Landmarks turned into motion.
///
/// Two things matter here and both are about scale. Vision normalises x and y
/// independently, so on a 16:9 clip a step sideways and a step upwards of the
/// same real size come back as different numbers; everything is therefore
/// converted into a square space where one unit of x is one unit of y.
///
/// And distances in that space are still only fractions of a frame. The thing
/// that turns them into metres is the bowler: their height in frame is a ruler
/// of known length, as long as they tell us how tall they are. That is why the
/// app asks for a height and why no LiDAR, pitch markings or calibration card
/// are needed. The bowler is the calibration card.
nonisolated struct Kinematics: Sendable {
    let frames: [PoseFrame]
    let fps: Double
    /// Width of the video divided by its height. Used to square up x.
    let aspect: Double
    /// The bowler's height along the skeleton, per frame, in square-space
    /// units — their *apparent* height, which shrinks as they run away from
    /// the camera and grows as they come towards it.
    ///
    /// This has to be per frame. A bowler running in from the boundary can
    /// change size twelve-fold across one clip, so a single height for the
    /// whole thing makes the run-up look slow and release look wrong by
    /// whatever factor the bowler happened to grow by. The apparent height at
    /// a moment is the ruler for that moment.
    let apparentHeight: [Double]
    /// Median apparent height, for the few things that genuinely want one
    /// number for the clip.
    let bodyHeight: Double
    /// What the user says they are, in metres.
    let statureMetres: Double

    var frameCount: Int { frames.count }
    var dt: Double { 1 / fps }

    /// Metres per unit of the square space.
    var metresPerUnit: Double { statureMetres / max(bodyHeight, 1e-6) }

    init?(frames: [PoseFrame], fps: Double, size: CGSize, statureMetres: Double) {
        guard !frames.isEmpty, size.height > 0 else { return nil }
        self.frames = frames
        self.fps = fps
        self.aspect = Double(size.width / size.height)
        self.statureMetres = statureMetres

        guard let heights = Self.apparentHeights(frames: frames,
                                                  aspect: Double(size.width / size.height))
        else { return nil }
        self.apparentHeight = heights
        let sorted = heights.sorted()
        self.bodyHeight = sorted[sorted.count / 2]
    }

    /// Metres per unit at a given frame. The only correct way to turn a
    /// distance on screen into a distance on the ground.
    func metresPerUnit(at index: Int) -> Double {
        guard apparentHeight.indices.contains(index) else { return metresPerUnit }
        return statureMetres / max(apparentHeight[index], 1e-6)
    }

    // MARK: - Geometry

    /// A joint in square space: x stretched by the aspect ratio so that a unit
    /// means the same thing on both axes. y still points up, as Vision reports it.
    func position(_ index: Int, _ joint: Joint, minConfidence: Float = 0.2) -> CGPoint? {
        guard frames.indices.contains(index),
              let p = frames[index].point(joint, minConfidence: minConfidence) else { return nil }
        return CGPoint(x: p.x * aspect, y: p.y)
    }

    func midpoint(_ index: Int, _ a: Joint, _ b: Joint, minConfidence: Float = 0.2) -> CGPoint? {
        guard let p = position(index, a, minConfidence: minConfidence),
              let q = position(index, b, minConfidence: minConfidence) else { return nil }
        return CGPoint(x: (p.x + q.x) / 2, y: (p.y + q.y) / 2)
    }

    func pelvis(_ index: Int) -> CGPoint? {
        midpoint(index, .leftHip, .rightHip) ?? position(index, .root)
    }

    /// Height measured up the skeleton rather than as a bounding box, so a
    /// bowler bent into their delivery stride does not briefly "shrink".
    /// The head above the eyes is not a landmark, hence the small allowance.
    ///
    /// Gaps are filled from the nearest frames that could be measured, then
    /// the whole series is smoothed: apparent height should drift as the
    /// bowler runs, never jump because one ankle went missing for a frame.
    private static func apparentHeights(frames: [PoseFrame], aspect: Double) -> [Double]? {
        func dist(_ f: PoseFrame, _ a: Joint, _ b: Joint) -> Double? {
            guard let p = f.point(a, minConfidence: 0.3), let q = f.point(b, minConfidence: 0.3)
            else { return nil }
            return hypot((p.x - q.x) * aspect, p.y - q.y)
        }

        var raw: [Double?] = frames.map { f in
            var best: Double?
            for side in [Side.left, Side.right] {
                guard let shin = dist(f, side.ankle(), side.knee()),
                      let thigh = dist(f, side.knee(), side.hip()),
                      let trunk = dist(f, side.hip(), side.shoulder()),
                      let neck = dist(f, side.shoulder(), .nose) else { continue }
                let h = (shin + thigh + trunk + neck) * 1.08
                best = max(best ?? 0, h)
            }
            return best
        }
        guard raw.contains(where: { $0 != nil }) else { return nil }

        // Carry the last known height forward, then the first known backward.
        var last: Double?
        for i in raw.indices {
            if let v = raw[i] { last = v } else { raw[i] = last }
        }
        last = nil
        for i in raw.indices.reversed() {
            if let v = raw[i] { last = v } else { raw[i] = last }
        }
        let filled = raw.compactMap { $0 }
        guard filled.count == raw.count else { return nil }

        // Five-frame moving average.
        return filled.indices.map { i in
            let lo = max(0, i - 2), hi = min(filled.count - 1, i + 2)
            let slice = filled[lo...hi]
            return slice.reduce(0, +) / Double(slice.count)
        }
    }

    // MARK: - Series

    /// A joint's path through the clip, with gaps left as nil rather than
    /// interpolated away — a measurement taken across a gap is not a
    /// measurement, and downstream code needs to be able to tell.
    func track(_ joint: Joint, minConfidence: Float = 0.2) -> [CGPoint?] {
        frames.indices.map { position($0, joint, minConfidence: minConfidence) }
    }

    /// Speed in body heights per second, smoothed over a three-frame window so
    /// that a single jittery landmark cannot become a peak.
    func speedBH(_ joint: Joint) -> [Double?] {
        let path = smoothed(track(joint))
        return path.indices.map { i -> Double? in
            guard i > 0, i < path.count - 1,
                  let a = path[i - 1], let b = path[i + 1] else { return nil }
            let d = hypot(b.x - a.x, b.y - a.y)
            return (d / (2 * dt)) / max(apparentHeight[i], 1e-6)
        }
    }

    /// Speed in km/h, which is the only unit anyone outside a lab thinks in.
    func speedKMH(_ joint: Joint) -> [Double?] {
        speedBH(joint).map { $0.map { $0 * statureMetres * 3.6 } }
    }

    /// Three-point moving average over the gaps-preserved path.
    func smoothed(_ path: [CGPoint?]) -> [CGPoint?] {
        path.indices.map { i -> CGPoint? in
            let window = (max(0, i - 1)...min(path.count - 1, i + 1)).compactMap { path[$0] }
            guard !window.isEmpty, path[i] != nil else { return nil }
            let x = window.reduce(0) { $0 + $1.x } / CGFloat(window.count)
            let y = window.reduce(0) { $0 + $1.y } / CGFloat(window.count)
            return CGPoint(x: x, y: y)
        }
    }

    /// Interior angle at `b`, in degrees.
    static func angle(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Double {
        let u = CGVector(dx: a.x - b.x, dy: a.y - b.y)
        let v = CGVector(dx: c.x - b.x, dy: c.y - b.y)
        let dot = Double(u.dx * v.dx + u.dy * v.dy)
        let mag = Double(hypot(u.dx, u.dy) * hypot(v.dx, v.dy))
        guard mag > 1e-9 else { return .nan }
        return acos(min(max(dot / mag, -1), 1)) * 180 / .pi
    }

    /// Angular speed of the shoulder→wrist line, in degrees per second.
    ///
    /// This is the robust way to measure a bowling arm. Frame-to-frame wrist
    /// *position* is the fragile thing: at 25 fps the hand covers most of a
    /// body height between frames and the pose model simply loses it through
    /// the blur, so the frames you do get are not the fastest ones and linear
    /// speed comes out low. The *direction* from shoulder to wrist survives
    /// that much better — it is a whole-limb property, not a four-pixel one.
    func armAngularSpeed(_ side: Side) -> [Double?] {
        let wrist = smoothed(track(side.wrist()))
        let shoulder = smoothed(track(side.shoulder()))
        // Measured across two frames either side rather than one. A wider
        // time base trades a little peak sharpness for a lot less noise, and
        // on 25 fps phone footage noise is the thing that ruins this number.
        let span = 1
        return frames.indices.map { i -> Double? in
            let lo = i - span, hi = i + span
            guard lo >= 0, hi < frames.count,
                  let w0 = wrist[lo], let s0 = shoulder[lo],
                  let w1 = wrist[hi], let s1 = shoulder[hi] else { return nil }
            // A wrist close to its own shoulder makes the angle meaningless.
            let r0 = hypot(w0.x - s0.x, w0.y - s0.y)
            let r1 = hypot(w1.x - s1.x, w1.y - s1.y)
            guard min(r0, r1) > 0.18 * apparentHeight[i] else { return nil }
            let a0 = atan2(Double(w0.y - s0.y), Double(w0.x - s0.x))
            let a1 = atan2(Double(w1.y - s1.y), Double(w1.x - s1.x))
            var delta = a1 - a0
            while delta > .pi { delta -= 2 * .pi }
            while delta < -.pi { delta += 2 * .pi }
            return abs(delta) / (Double(2 * span) * dt) * 180 / .pi
        }
    }

    /// Length of the bowling arm's lever — shoulder to wrist — in metres.
    /// A slowly varying quantity, so it survives noisy frames far better than
    /// the wrist position does.
    func leverMetres(_ side: Side, around index: Int, span: Int = 4) -> Double? {
        var samples: [Double] = []
        for i in max(0, index - span)...min(frameCount - 1, index + span) {
            guard let w = position(i, side.wrist()), let sh = position(i, side.shoulder())
            else { continue }
            samples.append(Double(hypot(w.x - sh.x, w.y - sh.y)) * metresPerUnit(at: i))
        }
        guard !samples.isEmpty else { return nil }
        samples.sort()
        return samples[samples.count / 2]
    }

    func time(_ index: Int) -> Double {
        frames.indices.contains(index) ? frames[index].time : Double(index) * dt
    }
}
