// A small macOS tool that does on a Mac exactly what the phone does on a
// clip: read the landmarks, find the release, measure the speed. It writes
// the archive the app bundles — so a sample clip opens instantly and so the
// Simulator, where Vision's body pose does not run at all, has something to
// replay — and prints the numbers to paste into Club.swift.
//
//   ./Tools/ingest.sh <video> <name> [left|right]
//
// It exists because bowling into a phone for every demo clip is not a
// workflow, and because a number in the feed should be one this code
// measured rather than one somebody typed.

import AVFoundation
import Foundation

@main
struct Ingest {
    static func main() async {
        let args = CommandLine.arguments
        guard args.count >= 3 else {
            FileHandle.standardError.write(Data("usage: ingest <video> <name> [arm]\n".utf8))
            exit(2)
        }
        let url = URL(fileURLWithPath: args[1])
        let name = args[2]
        let arm: Side = args.count > 3 && args[3] == "left" ? .left : .right
        let stature = 1.78

        do {
            let clip = try await PoseExtractor().extract(url: url) { _ in }
            let seen = clip.frames.filter { !$0.isEmpty }.count
            print("\(name): \(clip.frames.count) frames, \(seen) with a body, "
                  + "\(Int(clip.fps.rounded())) fps, "
                  + "\(Int(clip.size.width))x\(Int(clip.size.height))")

            guard seen > 0 else {
                print("  nobody found — not usable for a measurement")
                exit(1)
            }

            // Every release the live detector would call, in order.
            var detector = DeliveryDetector(arm: arm)
            var releases: [Double] = []
            for frame in clip.frames {
                if let hit = detector.observe(frame) { releases.append(hit.releaseTime) }
            }
            if let last = detector.finish() { releases.append(last.releaseTime) }

            let archive = ClipArchive.make(from: clip)
            let data = try JSONEncoder().encode(archive)
            try data.write(to: URL(fileURLWithPath: "Resources/clips/\(name).json"))
            print("  archive \(data.count / 1024) KB → Resources/clips/\(name).json")
            print("  detector: \(releases.isEmpty ? "no delivery" : releases.map { String(format: "%.2fs", $0) }.joined(separator: ", "))")

            guard let analysis = Analyser.analyse(clip: clip, url: url, name: name,
                                                  statureMetres: stature) else {
                print("  analyser: could not read an action")
                exit(0)
            }
            let mph = analysis.releaseSpeedMPH.map { Int($0.rounded()) }
            print("  analyser: \(mph.map(String.init) ?? "—") mph, "
                  + "release \(String(format: "%.2f", analysis.releaseTime))s, "
                  + "\(analysis.bowlingSide.label.lowercased())-arm, "
                  + "front leg \(analysis.frontSide.label.lowercased())")
            for m in analysis.measurements {
                print("    \(m.label): \(m.formatted) \(m.unit)")
            }
        } catch {
            print("\(name): \(error.localizedDescription)")
            exit(1)
        }
    }
}
