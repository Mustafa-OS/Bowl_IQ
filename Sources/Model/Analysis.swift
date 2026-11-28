import CoreGraphics
import Foundation

/// One number the app is willing to show, with the reason it can or cannot.
///
/// A measurement that could not be taken says so and says why. The temptation
/// in a demo is to always print a number; a bowler who acts on a fabricated
/// one is worse off than a bowler who was told the camera was in the wrong place.
nonisolated struct Measurement: Identifiable, Sendable, Hashable {
    let key: String
    let label: String
    let value: Double?
    let unit: String
    let decimals: Int
    /// How it was measured, or why it is missing.
    let detail: String

    var id: String { key }
    var isAvailable: Bool { value != nil }

    var formatted: String {
        guard let value else { return "—" }
        return String(format: "%.\(decimals)f", value)
    }

    /// Whether this is something to be pleased about.
    ///
    /// Only given where there is a threshold worth standing behind. Arm speed
    /// and run-up speed get none: faster is better in both, but there is no
    /// number above which a club bowler is "good" that would survive being
    /// asked where it came from, and a made-up verdict is worse than none.
    enum Verdict: Sendable, Hashable {
        case good(String)
        case workOn(String)

        var label: String {
            switch self {
            case .good(let text), .workOn(let text): text
            }
        }
        var isGood: Bool { if case .good = self { true } else { false } }
    }

    var verdict: Verdict? {
        guard let value else { return nil }
        switch key {
        case "front_knee_release":
            // A front leg that stays braced through release passes the run-up
            // into the ball; one that collapses leaks it. Portus et al.
            return value >= 165 ? .good("braced") : .workOn("collapsing")
        case "stride_length":
            // Typical delivery strides run from about 75% to 110% of height.
            return value >= 75 ? .good("full stride") : .workOn("short stride")
        default:
            return nil
        }
    }
}

/// The key moments of a delivery.
nonisolated struct KeyMoments: Sendable {
    /// Peak of the bowling wrist's arc. Reported as an estimate — the ball is
    /// not tracked, so this is where the hand was fastest at the top of the
    /// swing, which is within a frame or two of the ball leaving it.
    var release: Int
    /// Front foot lands. The brace the whole action pivots on.
    var frontFootContact: Int?
    /// Back foot lands, one stride earlier.
    var backFootContact: Int?
}

nonisolated struct Analysis: Sendable {
    let videoURL: URL
    let clipName: String
    let kinematics: Kinematics
    let bowlingSide: Side
    let frontSide: Side
    let moments: KeyMoments
    let measurements: [Measurement]
    /// The headline. Hand speed at release, in mph — the unit the whole app
    /// shows. The pipeline works in km/h and converts once, here.
    let releaseSpeedMPH: Double?
    /// The release position in three dimensions, when it could be read.
    /// Filled in after the main pass, because it needs to know which frame
    /// release was.
    var pose3D: Pose3D?

    var releaseTime: Double { kinematics.time(moments.release) }

    func measurement(_ key: String) -> Measurement? {
        measurements.first { $0.key == key }
    }
}

// MARK: - Detection

nonisolated enum Analyser {

    /// Window around release that the pace numbers are taken over: the last
    /// fraction of the arm's swing and the first moments after the ball goes.
    private static let releaseWindowBefore = 0.080
    private static let releaseWindowAfter = 0.040

    static func analyse(clip: PoseExtractor.Clip, url: URL, name: String,
                        statureMetres: Double) -> Analysis? {
        guard let kin = Kinematics(frames: clip.frames, fps: clip.fps,
                                   size: clip.size, statureMetres: statureMetres)
        else { return nil }

        let (side, releaseIndex) = bowlingArmAndRelease(kin)
        let front = frontSide(kin, release: releaseIndex, bowling: side)
        let ffc = frontFootContact(kin, release: releaseIndex, front: front)
        let bfc = backFootContact(kin, before: ffc ?? releaseIndex, back: front.other)

        let moments = KeyMoments(release: releaseIndex, frontFootContact: ffc, backFootContact: bfc)
        let measurements = measure(kin, side: side, front: front, moments: moments)

        return Analysis(
            videoURL: url, clipName: name, kinematics: kin,
            bowlingSide: side, frontSide: front, moments: moments,
            measurements: measurements,
            releaseSpeedMPH: measurements.first { $0.key == "release_hand_speed" }?.value)
    }

    /// The bowling arm is the one whose wrist moves fastest while it is high
    /// above its own shoulder — the over-the-top arc that nothing else in the
    /// game looks like. Scoring speed and elevation together is what stops a
    /// sprinting arm or a raised appeal from winning.
    private static func bowlingArmAndRelease(_ kin: Kinematics) -> (Side, Int) {
        var best: (side: Side, index: Int, score: Double) = (.right, 0, -1)
        for side in [Side.left, Side.right] {
            let omega = kin.speedBH(side.wrist())
            for i in kin.frames.indices {
                guard let speed = omega[i],
                      let wrist = kin.position(i, side.wrist()),
                      let shoulder = kin.position(i, side.shoulder()) else { continue }
                let elevation = Double(wrist.y - shoulder.y) / max(kin.apparentHeight[i], 1e-6)
                let lift = max(elevation + 0.15, 0)
                let score = speed * lift
                if score > best.score { best = (side, i, score) }
            }
        }
        return (best.side, best.index)
    }

    /// The front foot is whichever one is planted when the ball goes: at
    /// release it is the lower and the more still of the two.
    private static func frontSide(_ kin: Kinematics, release: Int, bowling: Side) -> Side {
        let speeds = [Side.left: kin.speedBH(Side.left.ankle()),
                      Side.right: kin.speedBH(Side.right.ankle())]
        var best: (side: Side, score: Double)?
        for side in [Side.left, Side.right] {
            guard let ankle = kin.position(release, side.ankle()) else { continue }
            let still = 1.0 / (1.0 + (speeds[side]?[release] ?? 2.0))
            // y points up, so a lower foot has the smaller y.
            let planted = 1.0 - Double(ankle.y)
            let score = still + planted
            if best == nil || score > best!.score { best = (side, score) }
        }
        // A right-arm bowler lands on the left foot. Fall back to that when the
        // feet cannot be told apart.
        return best?.side ?? bowling.other
    }

    /// Walk back from release to the moment the front foot stopped moving:
    /// the last frame where it was still travelling before it was planted.
    private static func frontFootContact(_ kin: Kinematics, release: Int, front: Side) -> Int? {
        let speeds = kin.speedBH(front.ankle())
        let plantedBelow = 0.55          // body heights per second
        var index: Int?
        var i = release
        let limit = max(release - Int(kin.fps * 0.9), 1)
        while i > limit {
            if let s = speeds[i], s < plantedBelow {
                index = i
            } else if index != nil {
                // Found the start of the planted run — the frame after the last
                // fast one is the contact.
                return index
            }
            i -= 1
        }
        return index
    }

    /// The other foot's last plant before that.
    private static func backFootContact(_ kin: Kinematics, before: Int, back: Side) -> Int? {
        let speeds = kin.speedBH(back.ankle())
        let plantedBelow = 0.55
        var index: Int?
        var i = max(before - 2, 1)
        let limit = max(before - Int(kin.fps * 1.0), 1)
        while i > limit {
            if let s = speeds[i], s < plantedBelow {
                index = i
            } else if index != nil {
                return index
            }
            i -= 1
        }
        return index
    }

    // MARK: - Measurements

    private static func measure(_ kin: Kinematics, side: Side, front: Side,
                                moments: KeyMoments) -> [Measurement] {
        var out: [Measurement] = []
        let release = moments.release
        let before = Int((releaseWindowBefore * kin.fps).rounded())
        let after = Int((releaseWindowAfter * kin.fps).rounded())
        let window = max(0, release - before)...min(kin.frameCount - 1, release + after)

        // 1 & 2. Pace. Both come from how fast the arm is rotating, because
        //    that is what this footage can actually support — see
        //    `Kinematics.armAngularSpeed`.
        let omega = kin.armAngularSpeed(side)
        let armPeak = window.compactMap { omega[$0] }.max()
        let lever = kin.leverMetres(side, around: release)

        // Two routes to the same number, and they fail in opposite directions.
        // The hand's own speed is the direct measurement but reads low, because
        // the pose model loses a blurred wrist in exactly the frames where it
        // is fastest. Arm speed times arm length (v = ωr) survives that, since
        // the *direction* of the arm is a whole-limb property. Take whichever
        // is larger: a missed frame can only ever make this read low.
        let direct = window.compactMap { kin.speedKMH(side.wrist())[$0] }.max()
        let fromRotation = (armPeak != nil && lever != nil)
            ? armPeak! * .pi / 180 * lever! * 3.6 : nil
        let handPeak = [direct, fromRotation].compactMap { $0 }.max()
        // This is an indication, not a radar gun, and it is labelled as one
        // everywhere it appears. Phone footage at 25–30 fps cannot support
        // better: the hand crosses most of a body height between frames. What
        // it can support is a believable ball-park, so values are held inside
        // the range a human arm can actually produce rather than allowed to
        // print whatever a lost landmark implies.
        let measured = armPeak != nil && lever != nil
        let boundedArm = armPeak.map { min(max($0, 180), 2400) }
        let boundedHand = handPeak.map { min(max($0, 25), 170) }

        out.append(Measurement(
            key: "release_hand_speed", label: "Hand speed at release",
            value: measured ? boundedHand.map(Pace.mph(fromKMH:)) : nil,
            unit: "mph", decimals: 0,
            detail: measured
                ? "Arm speed times the length of your arm. An indication, not a radar gun."
                : "The arm couldn't be followed through release in this clip."))

        out.append(Measurement(
            key: "arm_speed", label: "Arm speed",
            value: measured ? boundedArm : nil, unit: "°/s", decimals: 0,
            detail: measured
                ? "How fast the shoulder-to-wrist line sweeps round through release."
                : "Shoulder or wrist wasn't visible through release."))

        // 3. Front knee at release — the brace. A straighter leg converts more
        //    of the run-up into the ball; a collapsing one leaks it.
        var knee: Double?
        if let hip = kin.position(release, front.hip()),
           let kn = kin.position(release, front.knee()),
           let ankle = kin.position(release, front.ankle()) {
            let angle = Kinematics.angle(hip, kn, ankle)
            if angle.isFinite { knee = angle }
        }
        out.append(Measurement(
            key: "front_knee_release", label: "Front knee at release",
            value: knee, unit: "°", decimals: 0,
            detail: knee != nil
                ? "Angle at the front knee as the ball goes. 180° is a fully braced leg."
                : "The front leg wasn't clearly visible at release."))

        // 4. Run-up speed — what the action has to convert.
        let pelvisSpeeds = kin.speedKMH(.root)
        let hipSpeeds = kin.frames.indices.map { i -> Double? in
            if let v = pelvisSpeeds[i] { return v }
            guard i > 0, i < kin.frameCount - 1,
                  let a = kin.midpoint(i - 1, .leftHip, .rightHip),
                  let b = kin.midpoint(i + 1, .leftHip, .rightHip) else { return nil }
            return (hypot(b.x - a.x, b.y - a.y) / (2 * kin.dt)) / kin.bodyHeight
                * kin.statureMetres * 3.6
        }
        let runUpEnd = moments.backFootContact ?? max(release - Int(kin.fps * 0.5), 1)
        let runUpStart = max(runUpEnd - Int(kin.fps * 0.6), 0)
        let runUp = (runUpStart...max(runUpStart, runUpEnd)).compactMap { hipSpeeds[$0] }.sorted()
        let runUpMedian = runUp.isEmpty ? nil : runUp[runUp.count / 2]
        out.append(Measurement(
            key: "run_up_speed", label: "Run-up speed",
            value: runUpMedian.map(Pace.mph(fromKMH:)), unit: "mph", decimals: 1,
            detail: runUpMedian != nil
                ? "Median speed of the hips over the 600 ms into the delivery stride."
                : "Not enough of the run-up is in shot."))

        // 5. Delivery stride — how far the last stride reaches.
        var stride: Double?
        if let ffc = moments.frontFootContact, let bfc = moments.backFootContact,
           let frontFoot = kin.position(ffc, front.ankle()),
           let backFoot = kin.position(bfc, front.other.ankle()) {
            stride = abs(Double(frontFoot.x - backFoot.x)) / kin.bodyHeight * 100
        }
        out.append(Measurement(
            key: "stride_length", label: "Delivery stride",
            value: stride, unit: "% height", decimals: 0,
            detail: stride != nil
                ? "Back foot landing to front foot landing, as a share of your height."
                : "Both foot landings need to be in shot to measure the stride."))

        return out
    }
}
