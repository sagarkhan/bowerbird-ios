import ImageIO
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Entry point for both the share extension ("Bowerbird" in the app row) and
/// the action extension ("Save to Bowerbird" in the action list). Accepts
/// links, text, photos, videos, audio, PDFs and any file, several at once.
/// Copies them into the shared drop box and closes; the app reads them next
/// time it opens. The action saves in one tap (`BowerbirdQuickSave` in its
/// Info.plist); the share sheet lets the person add a note first.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        preferredContentSize = CGSize(width: 540, height: 420)
        model.close = { [weak self] saved in
            guard let context = self?.extensionContext else { return }
            if saved {
                context.completeRequest(returningItems: nil)
            } else {
                context.cancelRequest(withError: NSError(domain: "Bowerbird", code: NSUserCancelledError))
            }
        }
        let host = UIHostingController(rootView: ShareView(model: model))
        host.view.backgroundColor = .clear
        addChild(host)
        view.addSubview(host.view)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)

        model.load(extensionContext?.inputItems as? [NSExtensionItem] ?? [])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        // iPhone shows the extension over the whole screen; the unfolded
        // iPhone Duo and iPad put it in a sheet narrower than the screen.
        if let screen = view.window?.windowScene?.screen {
            let inSheet = view.bounds.width < screen.bounds.width - 1
            if model.inSheet != inSheet { model.inSheet = inSheet }
        }
    }
}

@MainActor
@Observable
final class ShareModel {
    enum Phase { case loading, ready, saving, saved, failed }

    var phase: Phase = .loading
    var note = ""
    var summary = ""
    var preview: UIImage?
    var title = ""
    /// The page's own description, for a shared link.
    var detail = ""
    /// Shown inside a system sheet rather than over the whole screen.
    var inSheet = false
    /// What the sharing app offered, shown when nothing could be read.
    var offeredTypes: [String] = []
    let quickSave = Bundle.main.object(forInfoDictionaryKey: "BowerbirdQuickSave") as? Bool ?? false
    /// Apple Intelligence is writing a suggested note.
    var drafting = false
    /// What Apple Intelligence wrote about the share. Saved as the item's
    /// description, never into the person's own note.
    var draftedNote = ""
    private var draftTask: Task<Void, Never>?
    private var previewTask: Task<Void, Never>?
    var close: (Bool) -> Void = { _ in }

    private var drop = ShareDrop()
    private var folder: URL?

    func load(_ items: [NSExtensionItem]) {
        let providers = items.flatMap { $0.attachments ?? [] }
        // Some apps (YouTube among them) put the link in the item's own text
        // rather than in an attachment, or only there.
        let itemTexts = items.flatMap { [$0.attributedContentText?.string, $0.attributedTitle?.string] }
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        offeredTypes = providers.flatMap(\.registeredTypeIdentifiers)
        Task {
            do {
                let folder = try DropBox.makeFolder(for: drop)
                self.folder = folder
                for provider in providers {
                    if let part = await read(provider, into: folder) { add(part) }
                }
                if !drop.parts.contains(where: { $0.kind != .text }) {
                    for text in itemTexts { add(textPart(text)) }
                }
                summary = describe(drop.parts)
                phase = drop.parts.isEmpty ? .failed : .ready
                if quickSave, phase == .ready { save() }
                else if phase == .ready {
                    showLinkPreview()
                    draftNote(in: folder)
                }
            } catch {
                phase = .failed
            }
        }
    }

    /// Skips a link or text the share already holds; apps often send the same
    /// link as an attachment and again as text.
    private func add(_ part: ShareDrop.Part) {
        let duplicate = drop.parts.contains { existing in
            if let a = part.url, let b = existing.url { return Self.sameLink(a, b) }
            return part.text != nil && existing.text == part.text
        }
        if !duplicate { drop.parts.append(part) }
    }

    /// youtube.com/watch?v=1 and m.youtube.com/watch?v=1&ra=m are one page:
    /// same site and path, and no shared query key with a different value.
    static func sameLink(_ a: String, _ b: String) -> Bool {
        guard let x = URLComponents(string: a), let y = URLComponents(string: b) else { return a == b }
        func host(_ c: URLComponents) -> String {
            var h = (c.host ?? "").lowercased()
            for prefix in ["www.", "m.", "mobile."] where h.hasPrefix(prefix) { h.removeFirst(prefix.count) }
            return h
        }
        func path(_ c: URLComponents) -> String { c.path.hasSuffix("/") ? String(c.path.dropLast()) : c.path }
        guard host(x) == host(y), path(x) == path(y) else { return false }
        let left = Dictionary((x.queryItems ?? []).map { ($0.name, $0.value) }, uniquingKeysWith: { first, _ in first })
        return (y.queryItems ?? []).allSatisfy { item in left[item.name].map { $0 == item.value } ?? true }
    }

    /// For a single shared link, shows the page's title, site and picture the
    /// way Messages does, in place of the bare host name.
    private func showLinkPreview() {
        guard drop.parts.count == 1, let string = drop.parts.first?.url, let url = URL(string: string) else { return }
        previewTask = Task {
            let details = await LinkFacts.details(for: url)
            guard !Task.isCancelled else { return }
            if !details.title.isEmpty { title = details.title }
            if !details.site.isEmpty { summary = details.site }
            let description = details.page.description
            if !description.isEmpty, !details.title.contains(description.prefix(40)) { detail = description }
            if let image = details.image, let thumbnail = await Self.thumbnail(from: image), !Task.isCancelled {
                preview = thumbnail
            }
        }
    }

    /// A small copy of a page's preview image, never decoded at full size.
    private static func thumbnail(from url: URL) async -> UIImage? {
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.setValue("image/*", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200, data.count < 10_000_000,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceThumbnailMaxPixelSize: 240,
                  kCGImageSourceCreateThumbnailWithTransform: true,
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    /// Writes a short description of the share. It's shown under the note
    /// field and saved apart from it, so the note stays the person's own.
    /// The one-tap action skips this to stay instant.
    private func draftNote(in folder: URL) {
        guard AppConfig.draftsShareNotes, NoteDrafter.isAvailable else { return }
        drafting = true
        let parts = drop.parts
        draftTask = Task {
            let note = await NoteDrafter.draft(for: parts, in: folder)
            drafting = false
            guard let note, !Task.isCancelled, phase == .ready else { return }
            draftedNote = note
        }
    }

    func clearDraft() {
        draftedNote = ""
    }

    func save() {
        guard let folder else { return }
        draftTask?.cancel()
        previewTask?.cancel()
        drafting = false
        phase = .saving
        drop.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        drop.aiNote = draftedNote.isEmpty ? nil : draftedNote
        do {
            try DropBox.seal(drop, in: folder)
            phase = .saved
            Task {
                try? await Task.sleep(for: .milliseconds(700))
                close(true)
            }
        } catch {
            phase = .failed
        }
    }

    func cancel() {
        draftTask?.cancel()
        previewTask?.cancel()
        if let folder { DropBox.remove(folder) }
        close(false)
    }

    // MARK: Reading providers

    private func read(_ provider: NSItemProvider, into folder: URL) async -> ShareDrop.Part? {
        let types = provider.registeredContentTypes
        // Files first (photos, videos, PDFs, documents), so a shared photo
        // isn't reduced to its file URL.
        if let fileType = types.first(where: { isFile($0) }) {
            if let part = await copyFile(provider, type: fileType, into: folder) { return part }
        }
        if types.contains(where: { $0.conforms(to: .url) && !$0.conforms(to: .fileURL) }),
           let url = await loadURL(provider), isWeb(url) {
            return linkPart(url)
        }
        if types.contains(where: { $0.conforms(to: .plainText) }), let text = await loadText(provider),
           !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return textPart(text)
        }
        // Some apps share an image object rather than a file.
        if provider.canLoadObject(ofClass: UIImage.self), let image = await loadImage(provider),
           let data = image.jpegData(compressionQuality: 0.9) {
            let name = DropBox.uniqueName("Image.jpg", in: folder)
            try? data.write(to: folder.appendingPathComponent(name))
            if preview == nil { preview = image }
            return ShareDrop.Part(kind: .file, filename: name, typeIdentifier: UTType.jpeg.identifier)
        }
        // Last try: ask for each type the old way and take whatever comes back.
        // Catches apps that register a plain string as "public.url".
        for identifier in provider.registeredTypeIdentifiers {
            switch await loadItem(provider, type: identifier) {
            case let url as URL where isWeb(url):
                return linkPart(url)
            case let string as String where !string.isEmpty:
                return textPart(string)
            case let data as Data:
                if let string = String(data: data, encoding: .utf8), !string.isEmpty,
                   string.count < 10_000, !string.contains("\0") {
                    return textPart(string)
                }
            default:
                continue
            }
        }
        return nil
    }

    private func isWeb(_ url: URL) -> Bool {
        url.scheme?.lowercased().hasPrefix("http") == true
    }

    private func linkPart(_ url: URL) -> ShareDrop.Part {
        if title.isEmpty { title = url.host() ?? "Link" }
        return ShareDrop.Part(kind: .url, url: url.absoluteString)
    }

    /// A shared text that is a link, or a short line around one ("Watch this:
    /// https://youtu.be/…"), is saved as the link. Longer text stays a note.
    private func textPart(_ text: String) -> ShareDrop.Part {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let links = detector.matches(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed))
                .filter { $0.url.map(isWeb) == true }
            if links.count == 1, let match = links.first, let url = match.url {
                let rest = (trimmed as NSString).replacingCharacters(in: match.range, with: "")
                if rest.trimmingCharacters(in: .whitespacesAndNewlines).count <= 140 { return linkPart(url) }
            }
        }
        if title.isEmpty { title = String(trimmed.prefix(60)) }
        return ShareDrop.Part(kind: .text, text: trimmed)
    }

    private func isFile(_ type: UTType) -> Bool {
        if type.isDynamic || type.conforms(to: .url) || type.conforms(to: .plainText) || type == .text { return false }
        return type.conforms(to: .image) || type.conforms(to: .audiovisualContent) || type.conforms(to: .pdf)
            || type.conforms(to: .data) || type.conforms(to: .package) || type.conforms(to: .archive)
    }

    private func copyFile(_ provider: NSItemProvider, type: UTType, into folder: URL) async -> ShareDrop.Part? {
        let suggestedName = provider.suggestedName
        let copied: (name: String, url: URL)? = await withCheckedContinuation { continuation in
            _ = provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, _ in
                guard let url else { return continuation.resume(returning: nil) }
                let suggested = suggestedName.map { name in
                    (name as NSString).pathExtension.isEmpty ? name + "." + (type.preferredFilenameExtension ?? "") : name
                } ?? url.lastPathComponent
                let name = DropBox.uniqueName(suggested, in: folder)
                let destination = folder.appendingPathComponent(name)
                do {
                    try FileManager.default.copyItem(at: url, to: destination)
                    continuation.resume(returning: (name, destination))
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
        guard let copied else { return nil }
        if preview == nil, type.conforms(to: .image), let image = UIImage(contentsOfFile: copied.url.path) {
            preview = image.preparingThumbnail(of: CGSize(width: 300, height: 300)) ?? image
        }
        if title.isEmpty { title = (copied.name as NSString).deletingPathExtension }
        return ShareDrop.Part(kind: .file, filename: copied.name, typeIdentifier: type.identifier)
    }

    private func loadURL(_ provider: NSItemProvider) async -> URL? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { url, _ in continuation.resume(returning: url) }
        }
    }

    private func loadText(_ provider: NSItemProvider) async -> String? {
        await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: String.self) { text, _ in continuation.resume(returning: text) }
        }
    }

    private func loadItem(_ provider: NSItemProvider, type: String) async -> Any? {
        await withCheckedContinuation { continuation in
            provider.loadItem(forTypeIdentifier: type, options: nil) { item, _ in
                switch item {
                case let url as URL: continuation.resume(returning: url)
                case let string as String: continuation.resume(returning: string)
                case let data as Data: continuation.resume(returning: data)
                default: continuation.resume(returning: nil)
                }
            }
        }
    }

    private func loadImage(_ provider: NSItemProvider) async -> UIImage? {
        await withCheckedContinuation { continuation in
            provider.loadObject(ofClass: UIImage.self) { image, _ in continuation.resume(returning: image as? UIImage) }
        }
    }

    private func describe(_ parts: [ShareDrop.Part]) -> String {
        var counts: [String: Int] = [:]
        for part in parts {
            let label: String
            switch part.kind {
            case .url: label = "link"
            case .text: label = "note"
            case .file:
                let type = part.typeIdentifier.flatMap(UTType.init) ?? .data
                if type.conforms(to: .image) { label = "photo" }
                else if type.conforms(to: .movie) { label = "video" }
                else if type.conforms(to: .audio) { label = "audio file" }
                else if type.conforms(to: .pdf) { label = "PDF" }
                else { label = "file" }
            }
            counts[label, default: 0] += 1
        }
        return counts.sorted { $0.key < $1.key }
            .map { $0.value == 1 ? "1 \($0.key)" : "\($0.value) \($0.key)s" }
            .joined(separator: ", ")
    }
}
