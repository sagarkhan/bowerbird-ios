import Foundation
import SwiftData
import UniformTypeIdentifiers

enum ItemKind: String, Codable, CaseIterable, Identifiable {
    case note, link, photo, document, video, audio, file

    var id: String { rawValue }

    var label: String {
        switch self {
        case .note: "Note"
        case .link: "Link"
        case .photo: "Photo"
        case .document: "Document"
        case .video: "Video"
        case .audio: "Audio"
        case .file: "File"
        }
    }

    var pluralLabel: String {
        switch self {
        case .note: "Notes"
        case .link: "Links"
        case .photo: "Photos"
        case .document: "Documents"
        case .video: "Videos"
        case .audio: "Audio"
        case .file: "Files"
        }
    }

    var symbol: String {
        switch self {
        case .note: "note.text"
        case .link: "link"
        case .photo: "photo"
        case .document: "doc.text"
        case .video: "play.rectangle"
        case .audio: "waveform"
        case .file: "doc"
        }
    }

    static func from(_ type: UTType) -> ItemKind {
        if type.conforms(to: .image) { return .photo }
        if type.conforms(to: .pdf) { return .document }
        if type.conforms(to: .movie) || type.conforms(to: .video) { return .video }
        if type.conforms(to: .audio) { return .audio }
        if type.conforms(to: .url) { return .link }
        return .file
    }
}

// CloudKit rules for SwiftData: every property has a default, relationships
// are optional, and nothing is marked unique.

@Model
final class Item {
    var id: UUID = UUID()
    var kindRaw: String = ItemKind.note.rawValue
    var title: String = ""
    /// The person's own words: the body of a note, or a note added to anything else.
    var note: String = ""
    /// Text read on this device: OCR, PDF text, link description.
    var extractedText: String = ""
    var summary: String = ""
    var urlString: String = ""
    var siteName: String = ""
    var tagsRaw: String = ""
    /// Collection the on-device reader suggests, shown in the Inbox to confirm.
    var suggestedCollection: String = ""
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var isInInbox: Bool = true
    var isSensitive: Bool = false
    var isPinned: Bool = false
    /// When it was moved to Archived because it expired. Set once, so an
    /// item the person moves back out isn't archived again.
    var archivedAt: Date?
    /// 0 until the background reader has run. Raise `Processor.version` to re-run.
    var processedVersion: Int = 0
    @Attribute(.externalStorage) var thumbnailData: Data?

    @Relationship(deleteRule: .cascade, inverse: \Attachment.item) var attachments: [Attachment]? = []
    @Relationship(deleteRule: .cascade, inverse: \Reminder.item) var reminders: [Reminder]? = []
    var collection: VaultCollection?

    init(kind: ItemKind, title: String = "", note: String = "", url: String = "") {
        self.kindRaw = kind.rawValue
        self.title = title
        self.note = note
        self.urlString = url
    }

    var kind: ItemKind {
        get { ItemKind(rawValue: kindRaw) ?? .file }
        set { kindRaw = newValue.rawValue }
    }

    var url: URL? { urlString.isEmpty ? nil : URL(string: urlString) }

    var tags: [String] {
        get { tagsRaw.split(separator: ",").map { String($0) }.filter { !$0.isEmpty } }
        set { tagsRaw = Array(NSOrderedSet(array: newValue.map { $0.lowercased() })).compactMap { $0 as? String }.joined(separator: ",") }
    }

    var sortedAttachments: [Attachment] {
        (attachments ?? []).sorted { $0.order < $1.order }
    }

    var displayTitle: String {
        if !title.isEmpty { return title }
        if kind == .note, !note.isEmpty { return note.headline() }
        if let host = url?.host() { return host }
        return kind.label
    }

    var subtitle: String {
        var parts = [kind.label]
        if !siteName.isEmpty { parts.append(siteName) }
        parts.append(createdAt.formatted(.dateTime.day().month(.abbreviated)))
        return parts.joined(separator: ", ")
    }

    var suggestedReminders: [Reminder] {
        (reminders ?? []).filter { !$0.isConfirmed && !$0.isDismissed && !$0.isDone }.sorted { $0.dueDate < $1.dueDate }
    }

    var activeReminders: [Reminder] {
        (reminders ?? []).filter { $0.isConfirmed && !$0.isDone }.sorted { $0.dueDate < $1.dueDate }
    }

    /// Everything searchable, lowercased.
    var searchBlob: String {
        [title, note, extractedText, summary, siteName, tagsRaw, urlString, collection?.name ?? ""]
            .joined(separator: "\n").lowercased()
    }

    func touch() { updatedAt = Date() }
}

@Model
final class Attachment {
    var id: UUID = UUID()
    var filename: String = ""
    var typeIdentifier: String = ""
    var byteCount: Int = 0
    var order: Int = 0
    @Attribute(.externalStorage) var data: Data?
    var item: Item?

    init(filename: String, typeIdentifier: String, data: Data, order: Int = 0) {
        self.filename = filename
        self.typeIdentifier = typeIdentifier
        self.data = data
        self.byteCount = data.count
        self.order = order
    }

    var type: UTType { UTType(typeIdentifier) ?? .data }

    /// Writes the bytes to a temporary file, for Quick Look and sharing.
    func temporaryFileURL() -> URL? {
        guard let data else { return nil }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(id.uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        var name = filename.isEmpty ? "File" : filename
        if (name as NSString).pathExtension.isEmpty, let ext = type.preferredFilenameExtension {
            name += "." + ext
        }
        let url = dir.appendingPathComponent(name)
        if !FileManager.default.fileExists(atPath: url.path) {
            try? data.write(to: url)
        }
        return url
    }
}

@Model
final class Reminder {
    var id: UUID = UUID()
    var title: String = ""
    /// When to notify.
    var dueDate: Date = Date()
    /// The date found in the item, such as "Return by 12 Dec".
    var eventDate: Date?
    var eventLabel: String = ""
    /// Suggested by the reader until the person confirms it.
    var isConfirmed: Bool = false
    var isDismissed: Bool = false
    var isDone: Bool = false
    var createdAt: Date = Date()
    var item: Item?

    init(title: String, dueDate: Date, eventDate: Date? = nil, eventLabel: String = "", confirmed: Bool = false) {
        self.title = title
        self.dueDate = dueDate
        self.eventDate = eventDate
        self.eventLabel = eventLabel
        self.isConfirmed = confirmed
    }
}

extension Reminder {
    /// The date the person cares about: the one found in the item, else when
    /// the reminder fires.
    var whenDate: Date { eventDate ?? dueDate }

    /// The date found in the item is behind us.
    var hasPassed: Bool { whenDate < Calendar.current.startOfDay(for: Date()) }

    /// "Expires 30 Nov", or once it's gone by, "Expired 30 Nov".
    var eventLine: String? {
        guard let eventDate else { return nil }
        let day = eventDate.formatted(.dateTime.day().month(.abbreviated))
        guard hasPassed else { return "\(eventLabel) \(day)" }
        let past = switch eventLabel {
        case "Expires": "Expired"
        case "Renews": "Renewed"
        case "Return by": "Return was due"
        case "Warranty ends": "Warranty ended"
        case "Due": "Was due"
        default: eventLabel
        }
        return "\(past) \(day)"
    }

    /// The one-line date for rows and pills: `eventLine`, else when it fires.
    var shortLine: String {
        eventLine ?? "\(eventLabel) \(dueDate.formatted(.dateTime.day().month(.abbreviated)))"
            .trimmingCharacters(in: .whitespaces)
    }

    /// "in 3 days", "12 days ago", "today": always about `whenDate`, so it
    /// agrees with `eventLine` beside it.
    var relativeWhen: String {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: Date()),
                                           to: calendar.startOfDay(for: whenDate)).day ?? 0
        switch days {
        case 0: return "today"
        case 1: return "tomorrow"
        case -1: return "yesterday"
        case 2..<30: return "in \(days) days"
        case -29 ... -2: return "\(-days) days ago"
        default: return whenDate.formatted(.relative(presentation: .named))
        }
    }
}

extension String {
    /// A short title from free text: the first sentence of the first line,
    /// cut at a word boundary.
    func headline(max: Int = 48) -> String {
        let line = split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        var text = line.trimmingCharacters(in: .whitespaces)
        if let end = text.range(of: ". ") ?? text.range(of: "? ") ?? text.range(of: "! ") {
            text = String(text[..<end.lowerBound])
        }
        if text.hasSuffix(".") { text.removeLast() }
        guard text.count > max else { return text }
        let cut = text.prefix(max)
        let words = cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut
        return words.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces)) + "…"
    }
}
