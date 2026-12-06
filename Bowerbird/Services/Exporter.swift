import Foundation
import SwiftData

/// "Yours to keep": every original plus its text, in a ZIP.
@MainActor
enum Exporter {
    static func exportAll(in context: ModelContext) throws -> URL {
        let fm = FileManager.default
        let stamp = Date().formatted(.iso8601.year().month().day())
        let root = fm.temporaryDirectory.appendingPathComponent("Bowerbird export \(stamp)", isDirectory: true)
        try? fm.removeItem(at: root)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)

        let items = try context.fetch(FetchDescriptor<Item>(sortBy: [SortDescriptor(\.createdAt)]))
        var csv = "title,kind,collection,saved,url,tags\n"
        for item in items {
            let date = item.createdAt.formatted(.iso8601.year().month().day())
            let folderName = DropBox.uniqueName("\(date) \(item.displayTitle.prefix(60))", in: root)
            let folder = root.appendingPathComponent(folderName, isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
            for attachment in item.sortedAttachments {
                guard let data = attachment.data else { continue }
                let name = DropBox.uniqueName(attachment.filename.isEmpty ? "File" : attachment.filename, in: folder)
                try data.write(to: folder.appendingPathComponent(name))
            }
            try markdown(for: item).write(to: folder.appendingPathComponent("Item.md"), atomically: true, encoding: .utf8)
            let fields = [item.displayTitle, item.kind.label, item.collection?.name ?? "", date, item.urlString, item.tags.joined(separator: " ")]
            csv += fields.map { "\"" + $0.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }.joined(separator: ",") + "\n"
        }
        try csv.write(to: root.appendingPathComponent("Index.csv"), atomically: true, encoding: .utf8)
        return try zip(root)
    }

    private static func markdown(for item: Item) -> String {
        var lines = ["# \(item.displayTitle)", "", "- Kind: \(item.kind.label)",
                     "- Saved: \(item.createdAt.formatted(date: .long, time: .shortened))"]
        if let name = item.collection?.name { lines.append("- Collection: \(name)") }
        if !item.urlString.isEmpty { lines.append("- Link: \(item.urlString)") }
        if !item.tags.isEmpty { lines.append("- Tags: \(item.tags.joined(separator: ", "))") }
        for reminder in item.activeReminders {
            lines.append("- Reminder: \(reminder.title), \(reminder.dueDate.formatted(date: .abbreviated, time: .shortened))")
        }
        if !item.note.isEmpty { lines += ["", "## Note", "", item.note] }
        if !item.summary.isEmpty { lines += ["", "## Summary", "", item.summary] }
        if !item.extractedText.isEmpty { lines += ["", "## Text read on device", "", item.extractedText] }
        return lines.joined(separator: "\n") + "\n"
    }

    /// Zips a folder with the system's own archiver (no third-party code).
    private static func zip(_ folder: URL) throws -> URL {
        var result: URL?
        var copyError: Error?
        var coordinatorError: NSError?
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading, error: &coordinatorError) { zipped in
            let destination = folder.deletingLastPathComponent().appendingPathComponent(folder.lastPathComponent + ".zip")
            try? FileManager.default.removeItem(at: destination)
            do {
                try FileManager.default.copyItem(at: zipped, to: destination)
                result = destination
            } catch {
                copyError = error
            }
        }
        if let error = coordinatorError ?? copyError { throw error }
        try? FileManager.default.removeItem(at: folder)
        guard let result else { throw CocoaError(.fileWriteUnknown) }
        return result
    }
}
