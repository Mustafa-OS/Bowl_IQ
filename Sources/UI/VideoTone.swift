import AVFoundation
import CoreMedia

/// Brings HDR phone footage back to Rec. 709 for playback.
///
/// A clip filmed on a recent iPhone is 10-bit HLG in BT.2020, and played as
/// it is against a dark interface it blooms to white. A video composition
/// with the colour properties overridden fixes that.
///
/// It is applied only to clips that need it. A composition is a second
/// render pass over every frame, and on an SDR clip it buys nothing while
/// costing a decode path that does not always produce a picture — a plain
/// h264 clip handed through one can come back as a black rectangle, which is
/// exactly what it did here.
nonisolated enum VideoTone {

    static func composition(for url: URL) async -> AVVideoComposition? {
        let asset = AVURLAsset(url: url)
        guard await isHDR(asset) else { return nil }
        guard let composition = try? await AVMutableVideoComposition
            .videoComposition(withPropertiesOf: asset) else { return nil }
        composition.colorPrimaries = AVVideoColorPrimaries_ITU_R_709_2
        composition.colorTransferFunction = AVVideoTransferFunction_ITU_R_709_2
        composition.colorYCbCrMatrix = AVVideoYCbCrMatrix_ITU_R_709_2
        return composition
    }

    /// Whether the track says it is HLG or PQ — the two transfer functions
    /// that mean "this was shot for a brighter screen than Rec. 709".
    private static func isHDR(_ asset: AVURLAsset) async -> Bool {
        guard let track = try? await asset.loadTracks(withMediaType: .video).first,
              let formats = try? await track.load(.formatDescriptions) else { return false }
        for format in formats {
            let transfer = CMFormatDescriptionGetExtension(
                format, extensionKey: kCMFormatDescriptionExtension_TransferFunction)
            guard let name = transfer as? String else { continue }
            if name == (kCMFormatDescriptionTransferFunction_ITU_R_2100_HLG as String)
                || name == (kCMFormatDescriptionTransferFunction_SMPTE_ST_2084_PQ as String) {
                return true
            }
        }
        return false
    }
}
