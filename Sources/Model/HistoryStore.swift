import Foundation

/// One delivery, kept.
nonisolated struct HistoryEntry: Identifiable, Codable, Hashable, Sendable {
    let id: String
    /// File name inside the app's own clips folder. A full path is not stored
    /// because the container's path changes between installs and every saved
    /// clip would point at nothing.
    let file: String
    let speedMPH: Int
    let date: Date
    let title: String
    var club: String?

    var url: URL { HistoryStore.folder.appendingPathComponent(file) }
}

/// Where measured deliveries live between launches.
nonisolated enum HistoryStore {
    static var folder: URL {
        let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("clips", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    private static var index: URL { folder.appendingPathComponent("history.json") }

    static func load() -> [HistoryEntry] {
        guard let data = try? Data(contentsOf: index),
              let entries = try? JSONDecoder().decode([HistoryEntry].self, from: data)
        else { return [] }
        // Drop anything whose clip has gone; an entry you cannot play is noise.
        return entries.filter { FileManager.default.fileExists(atPath: $0.url.path) }
    }

    static func save(_ entries: [HistoryEntry]) {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: index)
    }

    /// Copy a clip somewhere permanent. Clips analysed straight from the
    /// bundle or a temporary import would otherwise be gone by the next launch.
    static func keep(_ source: URL) -> String? {
        let name = "\(UUID().uuidString).\(source.pathExtension.isEmpty ? "mov" : source.pathExtension)"
        let destination = folder.appendingPathComponent(name)
        do {
            try FileManager.default.copyItem(at: source, to: destination)
            return name
        } catch {
            return nil
        }
    }
}
