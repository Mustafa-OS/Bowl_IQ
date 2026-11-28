import AVFoundation
import SwiftUI

/// Film a delivery.
///
/// Picks the fastest format the camera has, because everything downstream is a
/// difference between two frames: at 30 fps a bowling hand crosses most of a
/// body between them and the measurement has nothing to work with. At 120 or
/// 240 it has plenty. This is the part that cannot be a web app.
struct CaptureView: View {
    var onFinish: (URL) -> Void
    var onCancel: () -> Void

    @State private var camera = CameraController()
    @State private var elapsed: Double = 0

    var body: some View {
        ZStack {
            Color.backdrop.ignoresSafeArea()
            CameraPreview(controller: camera).ignoresSafeArea()

            VStack {
                topBar
                Spacer()
                guideText
                shutter
            }
            .screenPadding()
            .padding(.bottom, Space.xxl)
        }
        .task { await camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: camera.outputURL) { _, url in
            if let url { onFinish(url) }
        }
    }

    private var topBar: some View {
        HStack {
            Button { camera.stop(); onCancel() } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.textPrimary)
                    .frame(width: 38, height: 38)
                    .background(Color.backdrop.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            Spacer()
            if let label = camera.formatLabel {
                Text(label)
                    .font(.figure(TypeSize.caption))
                    .foregroundStyle(Color.flame)
                    .padding(.horizontal, Space.md).padding(.vertical, Space.sm)
                    .background(Color.backdrop.opacity(0.55), in: Capsule())
            }
        }
        .padding(.top, Space.sm)
    }

    private var guideText: some View {
        Text(camera.recording
             ? "Recording"
             : "Stand side-on to the bowler, whole body in frame.")
            .font(.caption)
            .foregroundStyle(camera.recording ? Color.seam : Color.textPrimary)
            .padding(.horizontal, Space.md).padding(.vertical, Space.sm)
            .background(Color.backdrop.opacity(0.55), in: Capsule())
            .padding(.bottom, Space.lg)
    }

    private var shutter: some View {
        Button {
            if camera.recording { camera.stopRecording() } else { camera.startRecording() }
        } label: {
            ZStack {
                Circle().stroke(Color.textPrimary, lineWidth: 4).frame(width: 76, height: 76)
                RoundedRectangle(cornerRadius: camera.recording ? 6 : 30, style: .continuous)
                    .fill(Color.seam)
                    .frame(width: camera.recording ? 30 : 60,
                           height: camera.recording ? 30 : 60)
            }
            .animation(.snappy(duration: 0.2), value: camera.recording)
        }
        .buttonStyle(.plain)
    }
}

@Observable
final class CameraController: NSObject, AVCaptureFileOutputRecordingDelegate {
    let session = AVCaptureSession()
    private let movieOutput = AVCaptureMovieFileOutput()
    private(set) var recording = false
    private(set) var outputURL: URL?
    private(set) var formatLabel: String?

    func start() async {
        guard await AVCaptureDevice.requestAccess(for: .video) else { return }
        guard session.inputs.isEmpty else { return }

        session.beginConfiguration()
        session.sessionPreset = .high

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera,
                                                   for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        if session.canAddOutput(movieOutput) { session.addOutput(movieOutput) }
        session.commitConfiguration()

        selectFastestFormat(on: device)

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.global(qos: .userInitiated).async { [session] in
                session.startRunning()
                continuation.resume()
            }
        }
    }

    /// The highest frame rate the camera offers at a sensible resolution.
    /// A 240 fps clip of a delivery has eight times the evidence a 30 fps one
    /// does, and that is the difference between a measurement and a guess.
    private func selectFastestFormat(on device: AVCaptureDevice) {
        var best: (format: AVCaptureDevice.Format, rate: Double)?
        for format in device.formats {
            let dims = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            guard dims.width >= 1280, dims.width <= 1920 else { continue }
            for range in format.videoSupportedFrameRateRanges {
                if best == nil || range.maxFrameRate > best!.rate {
                    best = (format, range.maxFrameRate)
                }
            }
        }
        guard let best, (try? device.lockForConfiguration()) != nil else { return }
        device.activeFormat = best.format
        let duration = CMTime(value: 1, timescale: CMTimeScale(best.rate))
        device.activeVideoMinFrameDuration = duration
        device.activeVideoMaxFrameDuration = duration
        device.unlockForConfiguration()
        let dims = CMVideoFormatDescriptionGetDimensions(best.format.formatDescription)
        formatLabel = "\(dims.height)p · \(Int(best.rate)) fps"
    }

    func startRecording() {
        guard !recording else { return }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("delivery-\(UUID().uuidString).mov")
        movieOutput.startRecording(to: url, recordingDelegate: self)
        recording = true
    }

    func stopRecording() {
        guard recording else { return }
        movieOutput.stopRecording()
        recording = false
    }

    func stop() {
        let session = self.session
        DispatchQueue.global(qos: .userInitiated).async { session.stopRunning() }
    }

    nonisolated func fileOutput(_ output: AVCaptureFileOutput,
                                didFinishRecordingTo fileURL: URL,
                                from connections: [AVCaptureConnection],
                                error: (any Error)?) {
        Task { @MainActor in
            self.recording = false
            if error == nil { self.outputURL = fileURL }
        }
    }
}

struct CameraPreview: UIViewRepresentable {
    let controller: CameraController

    func makeUIView(context: Context) -> PreviewHostView {
        let view = PreviewHostView()
        view.previewLayer.session = controller.session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewHostView, context: Context) {}
}

final class PreviewHostView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}
