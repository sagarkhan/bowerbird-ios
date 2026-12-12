import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// Turns anything the person gives us into an Item in the Inbox. Fast on
/// purpose: reading happens later in `Processor`.
@MainActor
enum Importer {
    static let maxFileBytes = 250 * 1024 * 1024

    @discardableResult
    static func note(_ text: String, title: String = "", in context: ModelContext) -> Item {
        let item = Item(kind: .note, title: title, note: text)
        context.insert(item)
        LocalOrigin.mark(item.id)
        return item
    }

    @discardableResult
    static func link(_ url: URL, note: String = "", in context: ModelContext) -> Item {
        let item = Item(kind: .link, note: note, url: url.absoluteString)
        item.siteName = LinkInspector.siteName(for: url)
        context.insert(item)
        LocalOrigin.mark(item.id)
        return item
    }

    @discardableResult
    static func data(_ data: Data, filename: String, type: UTType, note: String = "", in context: ModelContext) -> Item {
        let item = Item(kind: ItemKind.from(type), note: note)
        context.insert(item)
        LocalOrigin.mark(item.id)
        let attachment = Attachment(filename: filename, typeIdentifier: type.identifier, data: data)
        context.insert(attachment)
        attachment.item = item
        if type.conforms(to: .image) { item.thumbnailData = TextReader.thumbnail(fromImage: data) }
        return item
    }

    /// Files from the Files app or a drop. Handles security-scoped URLs.
    @discardableResult
    static func file(at url: URL, note: String = "", in context: ModelContext) -> Item? {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let values = try? url.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey])
        if let size = values?.fileSize, size > maxFileBytes { return nil }
        guard let data = try? Data(contentsOf: url) else { return nil }
        let type = values?.contentType ?? UTType(filenameExtension: url.pathExtension) ?? .data
        return self.data(data, filename: url.lastPathComponent, type: type, note: note, in: context)
    }

    static func photos(_ selection: [PhotosPickerItem], in context: ModelContext) async -> Int {
        var count = 0
        for (index, picked) in selection.enumerated() {
            guard let data = try? await picked.loadTransferable(type: Data.self) else { continue }
            let type = picked.supportedContentTypes.first ?? .jpeg
            let ext = type.preferredFilenameExtension ?? "jpg"
            self.data(data, filename: "Photo \(index + 1).\(ext)", type: type, in: context)
            count += 1
        }
        return count
    }

    #if os(iOS)
    /// Several scanned pages become one PDF.
    @discardableResult
    static func scan(_ pages: [UIImage], in context: ModelContext) -> Item? {
        guard let first = pages.first else { return nil }
        let bounds = CGRect(origin: .zero, size: first.size)
        let pdf = UIGraphicsPDFRenderer(bounds: bounds).pdfData { ctx in
            for page in pages {
                ctx.beginPage(withBounds: CGRect(origin: .zero, size: page.size), pageInfo: [:])
                page.draw(at: .zero)
            }
        }
        let item = data(pdf, filename: "Scan.pdf", type: .pdf, in: context)
        item.kind = .document
        item.thumbnailData = first.jpegData(compressionQuality: 0.6).flatMap { TextReader.thumbnail(fromImage: $0) }
        return item
    }

    static func camera(_ image: UIImage, in context: ModelContext) -> Item? {
        guard let jpeg = image.jpegData(compressionQuality: 0.9) else { return nil }
        return data(jpeg, filename: "Photo.jpg", type: .jpeg, in: context)
    }
    #endif

    /// Whatever is on the clipboard: links, text or images.
    static func pasteboard(in context: ModelContext) -> Int {
        #if os(iOS)
        let board = UIPasteboard.general
        let boardURL = board.url
        let boardImages = board.images
        let boardString = board.string
        #else
        let board = NSPasteboard.general
        let boardURL = (board.readObjects(forClasses: [NSURL.self]) as? [URL])?.first
        let boardImages = board.readObjects(forClasses: [NSImage.self]) as? [NSImage]
        let boardString = board.string(forType: .string)
        #endif
        if let url = boardURL, url.scheme?.hasPrefix("http") == true {
            link(url, in: context)
            return 1
        }
        if let images = boardImages, !images.isEmpty {
            var count = 0
            for image in images {
                if let jpeg = image.jpegData(compressionQuality: 0.9) {
                    data(jpeg, filename: "Pasted image.jpg", type: .jpeg, in: context)
                    count += 1
                }
            }
            return count
        }
        if let text = boardString?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty {
            if let url = URL(string: text), url.scheme?.hasPrefix("http") == true, !text.contains(" ") {
                link(url, in: context)
            } else {
                note(text, in: context)
            }
            return 1
        }
        return 0
    }

    /// Imports everything the share extension left. Returns the number of new items.
    @discardableResult
    static func importDrops(in context: ModelContext) -> Int {
        var count = 0
        let keep = AppConfig.autoKeepShares
        for (drop, dir) in DropBox.pending() {
            for part in drop.parts {
                switch part.kind {
                case .url:
                    if let string = part.url, let url = URL(string: string) {
                        let item = link(url, note: drop.note, in: context)
                        item.createdAt = drop.createdAt
                        if keep { item.isInInbox = false }
                        if let title = part.text { item.title = title }
                        if let aiNote = drop.aiNote { item.summary = aiNote }
                        count += 1
                    }
                case .text:
                    if let text = part.text, !text.isEmpty {
                        let item = note(text, in: context)
                        item.createdAt = drop.createdAt
                        if keep { item.isInInbox = false }
                        if !drop.note.isEmpty { item.note = drop.note + "\n\n" + text }
                        if let aiNote = drop.aiNote { item.summary = aiNote }
                        count += 1
                    }
                case .file:
                    guard let name = part.filename else { continue }
                    let url = dir.appendingPathComponent(name)
                    guard let data = try? Data(contentsOf: url) else { continue }
                    let type = part.typeIdentifier.flatMap { UTType($0) } ?? UTType(filenameExtension: url.pathExtension) ?? .data
                    let item = self.data(data, filename: name, type: type, note: drop.note, in: context)
                    item.createdAt = drop.createdAt
                    if keep { item.isInInbox = false }
                    if let aiNote = drop.aiNote { item.summary = aiNote }
                    count += 1
                }
            }
            DropBox.remove(dir)
        }
        if count > 0 { try? context.save() }
        return count
    }
}
