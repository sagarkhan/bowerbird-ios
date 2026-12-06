import Foundation

/// One share from the share extension, waiting for the app to import it.
/// The extension never opens the vault database: it writes a small folder
/// (drop.json plus copied files) and the app turns it into items on launch.
struct ShareDrop: Codable, Identifiable {
    struct Part: Codable {
        enum Kind: String, Codable { case text, url, file }
        var kind: Kind
        var text: String?
        var url: String?
        var filename: String?
        var typeIdentifier: String?
    }

    var id = UUID()
    var createdAt = Date()
    var note = ""
    /// A description Apple Intelligence wrote on this device. Kept apart
    /// from the person's own note. Optional so older drops still decode.
    var aiNote: String?
    var parts: [Part] = []
}

enum DropBox {
    static var folder: URL {
        let url = AppConfig.sharedFolder.appendingPathComponent("Drops", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// A new, empty folder for one drop. Copy files into it, then call `seal`.
    static func makeFolder(for drop: ShareDrop) throws -> URL {
        let dir = folder.appendingPathComponent(drop.id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Writes drop.json last, so the app only sees complete drops.
    static func seal(_ drop: ShareDrop, in dir: URL) throws {
        let data = try JSONEncoder().encode(drop)
        try data.write(to: dir.appendingPathComponent("drop.json"), options: .atomic)
    }

    /// Complete drops, oldest first.
    static func pending() -> [(drop: ShareDrop, folder: URL)] {
        let fm = FileManager.default
        guard let dirs = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else { return [] }
        return dirs.compactMap { dir in
            guard let data = try? Data(contentsOf: dir.appendingPathComponent("drop.json")),
                  let drop = try? JSONDecoder().decode(ShareDrop.self, from: data) else { return nil }
            return (drop, dir)
        }
        .sorted { $0.drop.createdAt < $1.drop.createdAt }
    }

    static func remove(_ dir: URL) {
        try? FileManager.default.removeItem(at: dir)
    }

    /// Picks a file name that is safe on disk and unique inside `dir`.
    static func uniqueName(_ proposed: String, in dir: URL) -> String {
        let cleaned = proposed.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespaces)
        let base = cleaned.isEmpty ? "File" : cleaned
        var name = base
        var n = 2
        while FileManager.default.fileExists(atPath: dir.appendingPathComponent(name).path) {
            let ext = (base as NSString).pathExtension
            let stem = (base as NSString).deletingPathExtension
            name = ext.isEmpty ? "\(stem) \(n)" : "\(stem) \(n).\(ext)"
            n += 1
        }
        return name
    }
}
