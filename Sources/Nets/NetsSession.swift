import ActivityKit
import AVFoundation
import Observation
import SwiftUI
import Vision

/// One ball of the over.
@Observable
final class NetsBall: Identifiable {
    let id = UUID()
    let number: Int
    let releaseTime: Double
    var clipURL: URL?
    var speedMPH: Int?
    var analysis: Analysis?
    /// Set when the clip came out but nothing could be measured from it.
    var problem: String?

    init(number: Int, releaseTime: Double) {
        self.number = number
        self.releaseTime = releaseTime
    }
}

/// A nets session: prop the phone up, bowl an over, never touch it again.
///
/// The whole session records to one continuous file. In parallel, every second
/// frame goes through Vision and into the delivery detector, so the phone
/// knows a ball has been bowled within a second or so of it happening — while
/// the recording carries on undisturbed. When the over ends, each delivery is
/// cut out of that one file and measured.
///
/// Doing it that way round matters: starting and stopping the recorder per
/// ball would drop the first frames of every delivery, which are exactly the
/// ones the measurement needs.
@Observable
@MainActor
final class NetsSession: NSObject {

    enum Stage: Equatable {
        case ready
        case running
        case finishing
        case done
    }

    private(set) var stage: Stage = .ready
    private(set) var balls: [NetsBall] = []
    /// The number the bowler should be able to read from their mark.
    private(set) var lastSpeedMPH: Int?
    /// Flashes when a delivery is spotted.
    private(set) var justDetected = false
    /// The most recent landmarks, for the live overlay.
    private(set) var livePose: PoseFrame?
    /// Where the bowling hand has just been, for the overlay's trail.
    private(set) var handTrail: [CGPoint] = []
    private(set) var cameraReady = false
    private(set) var problem: String?
    /// What ActivityKit said, so a session can show whether the Lock Screen
    /// is actually carrying it rather than failing silently.
    private(set) var activityNote: String?

    var ballsInOver = 6
    var fastestMPH: Int? { balls.compactMap(\.speedMPH).max() }

    /// Apple's own guidance is to start and stop a capture session off the
    /// main queue, so this is reached from a detached task. The session's own
    /// start/stop are thread-safe; nothing else here touches it.
    nonisolated(unsafe) let session = AVCaptureSession()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let frameOutput = AVCaptureVideoDataOutput()
    private let frameQueue = DispatchQueue(label: "uk.bowliq.nets.frames")

    private var detector: DeliveryDetector
    private var sessionURL: URL?
    private var startedAt: Date?
    private var frameIndex = 0
    /// Set on the replay path: the landmarks the whole clip was read from, so
    /// each cut-out delivery can be measured without running Vision again.
    private var replaySource: PoseExtractor.Clip?
    private var orientation: CGImagePropertyOrientation = .right
    private let stature: Double
    private let arm: Side
    /// The activity's id rather than the activity. `Activity` is not
    /// Sendable and its `update`/`end` are nonisolated, so holding one here
    /// and calling either is a send the compiler refuses. Holding the id and
    /// looking the activity up inside the nonisolated call keeps it in one
    /// isolation domain throughout.
    private var activityID: String?

    init(arm: Side, statureCM: Double) {
        self.arm = arm
        self.detector = DeliveryDetector(arm: arm)
        self.stature = statureCM / 100
        super.init()
    }

    // MARK: - Camera

    func prepareCamera() async {
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            problem = "BowlIQ needs the camera for Nets Mode."
            return
        }
        guard session.inputs.isEmpty else { cameraReady = true; return }

        session.beginConfiguration()
        session.sessionPreset = .high
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                   for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            session.commitConfiguration()
            problem = "No camera available."
            return
        }
        session.addInput(input)
        if session.canAddOutput(movieOutput) { session.addOutput(movieOutput) }

        // Vision runs off this one while the recorder writes the file. Frames
        // are dropped rather than queued: a late pose is worth nothing.
        frameOutput.alwaysDiscardsLateVideoFrames = true
        frameOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ]
        frameOutput.setSampleBufferDelegate(self, queue: frameQueue)
        if session.canAddOutput(frameOutput) { session.addOutput(frameOutput) }
        session.commitConfiguration()

        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            Task.detached { [session] in
                session.startRunning()
                c.resume()
            }
        }
        cameraReady = true
    }

    func start() {
        guard stage == .ready, cameraReady else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("nets-\(UUID().uuidString).mov")
        sessionURL = url
        startedAt = .now
        frameIndex = 0
        detector = DeliveryDetector(arm: arm)
        balls = []
        stage = .running
        startActivity()
        movieOutput.startRecording(to: url, recordingDelegate: self)
    }

    // MARK: - Live Activity
    //
    // The phone is propped at the side of the net and the bowler is at their
    // mark. The Lock Screen is the only part of it they can see from there.

    private func startActivity() {
        guard activityID == nil else { return }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            activityNote = "Live Activities are switched off for BowlIQ."
            noteForTests()
            return
        }
        let attributes = NetsAttributes(club: "the nets")
        let state = NetsAttributes.ContentState(balls: 0, lastMPH: nil, fastestMPH: nil)
        do {
            activityID = try Activity.request(attributes: attributes,
                                              content: .init(state: state, staleDate: nil)).id
            activityNote = "Live Activity running"
        } catch {
            activityNote = "Live Activity refused: \(error.localizedDescription)"
        }
        noteForTests()
    }

    /// Tell both second screens — the Lock Screen and the wrist — where the
    /// session is. They want the same three numbers, so they are sent from
    /// one place and cannot drift apart.
    private func updateActivity(finished: Bool = false) {
        WatchBridge.shared.send(NetsSnapshot(balls: balls.count,
                                             lastMPH: lastSpeedMPH,
                                             fastestMPH: fastestMPH,
                                             finished: finished))

        guard let id = activityID else { return }
        let state = NetsAttributes.ContentState(balls: balls.count,
                                                lastMPH: lastSpeedMPH,
                                                fastestMPH: fastestMPH,
                                                finished: finished)
        if finished { activityID = nil }
        Task { await Self.push(id: id, state: state, finished: finished) }
    }

    /// Leave the activity's status somewhere a test can read it, since the
    /// live screen is only up for as long as the session is.
    private func noteForTests() {
        guard ProcessInfo.processInfo.arguments.contains("-nets") else { return }
        try? (activityNote ?? "none").write(
            to: FileManager.default.temporaryDirectory.appendingPathComponent("activity.txt"),
            atomically: true, encoding: .utf8)
    }

    nonisolated private static func push(id: String,
                                         state: NetsAttributes.ContentState,
                                         finished: Bool) async {
        guard let activity = Activity<NetsAttributes>.activities
            .first(where: { $0.id == id }) else { return }
        if finished {
            // Leave the summary up for ten minutes: long enough to read
            // walking off, short enough not to linger all evening.
            await activity.end(.init(state: state, staleDate: nil),
                               dismissalPolicy: .after(.now.addingTimeInterval(600)))
        } else {
            await activity.update(.init(state: state, staleDate: nil))
        }
    }

    func stop() {
        guard stage == .running else { return }
        stage = .finishing
        if let last = detector.finish() { note(last) }
        movieOutput.stopRecording()
    }

    func teardown() {
        let session = self.session
        Task.detached { session.stopRunning() }
    }

    private func track(_ frame: PoseFrame) {
        livePose = frame
        if let wrist = frame.point(arm.wrist(), minConfidence: 0.3) {
            handTrail.append(wrist)
            if handTrail.count > PoseTelestration.trailFrames { handTrail.removeFirst() }
        }
    }

    // MARK: - Detection

    private func note(_ delivery: DeliveryDetector.Delivery) {
        let ball = NetsBall(number: delivery.number, releaseTime: delivery.releaseTime)
        balls.append(ball)
        updateActivity()
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { justDetected = true }
        Task {
            try? await Task.sleep(for: .milliseconds(900))
            withAnimation(.easeOut(duration: 0.3)) { justDetected = false }
        }
    }

    /// Cut each delivery out of the session recording and measure it.
    private func processRecording(_ url: URL) async {
        for ball in balls {
            guard let clip = await Clipper.cut(url, around: ball.releaseTime) else {
                ball.problem = "Couldn't cut this delivery out of the recording."
                continue
            }
            ball.clipURL = clip
            await measure(ball)
        }
        updateActivity(finished: true)
        stage = .done
    }

    private func measure(_ ball: NetsBall) async {
        guard let clip = ball.clipURL else { return }

        // On the replay path the landmarks for the whole clip are already in
        // hand, so the slice that became this delivery is measured straight
        // from them. That is not just faster — it is the only way any of this
        // runs in the Simulator, where Vision's body pose does not exist.
        let extracted: PoseExtractor.Clip?
        if let source = replaySource {
            extracted = Self.slice(source, around: ball.releaseTime)
        } else {
            extracted = try? await PoseExtractor().extract(url: clip, progress: { _ in })
        }

        guard let extracted,
              let analysis = Analyser.analyse(clip: extracted, url: clip,
                                              name: "Ball \(ball.number)",
                                              statureMetres: stature),
              let mph = analysis.releaseSpeedMPH else {
            ball.problem = "Nothing measurable in this one."
            return
        }
        ball.analysis = analysis
        ball.speedMPH = Int(mph.rounded())
        lastSpeedMPH = ball.speedMPH
        updateActivity()
    }

    // MARK: - Replay, for testing without bowling

    /// Run the whole pipeline over a clip instead of the camera.
    ///
    /// Vision's body pose does not run in the Simulator at all, so a sample
    /// whose landmarks were extracted earlier is replayed frame by frame
    /// through the same detector the camera feeds. The detection, the cutting,
    /// the measuring, the speaking and the screen are all the real ones.
    func replay(url: URL, archiveName: String?) async {
        stage = .running
        balls = []
        detector = DeliveryDetector(arm: arm)
        // A replayed session is still a session: it gets the Live Activity
        // too, which is also the only way to see one without going to the nets.
        startActivity()

        let clip: PoseExtractor.Clip
        if let archived = archiveName.flatMap(ClipArchive.bundled)?.clip {
            clip = archived
        } else if let live = try? await PoseExtractor().extract(url: url, progress: { _ in }) {
            clip = live
        } else {
            problem = "Couldn't read that clip."
            stage = .done
            return
        }

        replaySource = clip
        for frame in clip.frames {
            track(frame)
            if let delivery = detector.observe(frame) { note(delivery) }
            // Loosely real time, so the overlay and the flash are watchable.
            try? await Task.sleep(for: .milliseconds(8))
        }
        if let last = detector.finish() { note(last) }

        stage = .finishing
        await processRecordingForReplay(url)
    }

    private func processRecordingForReplay(_ url: URL) async {
        for ball in balls {
            guard let clip = await Clipper.cut(url, around: ball.releaseTime) else {
                ball.problem = "Couldn't cut this delivery out."
                continue
            }
            ball.clipURL = clip
            await measure(ball)
        }
        updateActivity(finished: true)
        stage = .done
    }
}

// MARK: - Capture delegates

extension NetsSession: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(_ output: AVCaptureOutput,
                                   didOutput sampleBuffer: CMSampleBuffer,
                                   from connection: AVCaptureConnection) {
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds

        // Every second frame. Pose is the expensive part and a delivery lasts
        // long enough that half the frames still describe it completely.
        let index = OSAtomicCounter.next()
        guard index % 2 == 0 else { return }

        let request = VNDetectHumanBodyPoseRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .right)
        try? handler.perform([request])

        var points: [Joint: CGPoint] = [:]
        var confidence: [Joint: Float] = [:]
        if let observation = request.results?.first,
           let recognised = try? observation.recognizedPoints(.all) {
            for joint in Joint.allCases {
                guard let p = recognised[joint.visionName], p.confidence > 0.05 else { continue }
                points[joint] = CGPoint(x: p.location.x, y: p.location.y)
                confidence[joint] = p.confidence
            }
        }
        let frame = PoseFrame(index: index, time: time, points: points, confidence: confidence)

        Task { @MainActor [weak self] in
            guard let self, self.stage == .running else { return }
            self.track(frame)
            if let delivery = self.detector.observe(frame) { self.note(delivery) }
        }
    }
}

extension NetsSession: AVCaptureFileOutputRecordingDelegate {
    nonisolated func fileOutput(_ output: AVCaptureFileOutput,
                                didFinishRecordingTo fileURL: URL,
                                from connections: [AVCaptureConnection],
                                error: (any Error)?) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            guard error == nil else {
                self.problem = "The recording failed."
                self.stage = .done
                return
            }
            await self.processRecording(fileURL)
        }
    }
}

/// A frame counter the capture queue can bump without touching the actor.
nonisolated private enum OSAtomicCounter {
    nonisolated(unsafe) private static var value = 0
    private static let lock = NSLock()
    static func next() -> Int {
        lock.lock(); defer { lock.unlock() }
        value += 1
        return value
    }
}

extension NetsSession {
    /// The part of a clip's landmarks that became one delivery, re-timed to
    /// start at zero so it matches the cut-out video exactly.
    nonisolated static func slice(_ clip: PoseExtractor.Clip,
                                  around release: Double) -> PoseExtractor.Clip? {
        let start = max(release - Clipper.before, 0)
        let end = release + Clipper.after
        let frames = clip.frames
            .filter { $0.time >= start && $0.time <= end }
            .enumerated()
            .map { index, frame in
                PoseFrame(index: index, time: frame.time - start,
                          points: frame.points, confidence: frame.confidence)
            }
        guard frames.count > 4 else { return nil }
        return PoseExtractor.Clip(frames: frames, fps: clip.fps, size: clip.size,
                                  duration: end - start)
    }
}

/// Cuts one delivery out of a longer recording.
nonisolated enum Clipper {
    /// Two seconds before release to one after — the run-up's last strides
    /// through the follow-through, which is everything the measurement reads.
    static let before = 2.0
    static let after = 1.0

    static func cut(_ source: URL, around release: Double) async -> URL? {
        let asset = AVURLAsset(url: source)
        guard let duration = try? await asset.load(.duration).seconds else { return nil }
        let start = max(release - before, 0)
        let end = min(release + after, duration)
        guard end > start else { return nil }

        guard let export = AVAssetExportSession(asset: asset,
                                                presetName: AVAssetExportPresetHighestQuality)
        else { return nil }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("ball-\(UUID().uuidString).mov")
        export.outputURL = url
        export.outputFileType = .mov
        export.timeRange = CMTimeRange(
            start: CMTime(seconds: start, preferredTimescale: 600),
            duration: CMTime(seconds: end - start, preferredTimescale: 600))
        await export.export()
        return export.status == .completed ? url : nil
    }
}
