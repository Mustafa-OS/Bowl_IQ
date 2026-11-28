import Foundation

/// The footage that ships with the app.
///
/// Two jobs. It is what the Film sheet offers when there is nothing in your
/// camera roll — a brand new phone should still be able to run the whole
/// pipeline — and it is the source the Discover feed draws on, so the feed
/// is real cricket rather than six copies of one clip.
nonisolated struct SampleClip: Identifiable, Hashable, Sendable {
    let id: String
    let ext: String
    let title: String
    let detail: String
    /// Whether a landmark archive shipped with it. Without one the card
    /// cannot draw a skeleton, and says nothing rather than drawing a guess.
    let hasArchive: Bool

    var url: URL? { Bundle.main.url(forResource: id, withExtension: ext) }

    static let all: [SampleClip] = [
        .init(id: "nets", ext: "mov", title: "Indoor nets",
              detail: "Portrait, 60 fps, side-on", hasArchive: true),
        .init(id: "astro", ext: "mp4", title: "Outdoor net",
              detail: "Astroturf, handheld", hasArchive: true),
        .init(id: "garden", ext: "mp4", title: "Garden cricket",
              detail: "Full run-up, filmed from behind", hasArchive: true),
        .init(id: "hatfield", ext: "mp4", title: "Saturday league",
              detail: "Filmed from square", hasArchive: true),
        .init(id: "floodlit", ext: "mp4", title: "Under lights",
              detail: "Wide, from the boundary", hasArchive: false),
        .init(id: "parry", ext: "mp4", title: "Left-arm spin",
              detail: "County T20", hasArchive: true),
    ]

    static func clip(_ id: String) -> SampleClip? { all.first { $0.id == id } }
}
