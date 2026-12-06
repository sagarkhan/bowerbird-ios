import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Share sheet entry point. Accepts links, text, photos, videos, audio, PDFs
/// and any file, several at once. Copies them into the shared drop box and
/// closes; the app reads them next time it opens.
final class ShareViewController: UIViewController {
    private let model = ShareModel()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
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

        let providers = (extensionContext?.inputItems as? [NSExtensionItem] ?? [])
            .flatMap { $0.attachments ?? [] }
        model.load(providers)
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
    var close: (Bool) -> Void = { _ in }

    private var drop = ShareDrop()
    private var folder: URL?

    func load(_ providers: [NSItemProvider]) {
        Task {
            do {
                let folder = try DropBox.makeFolder(for: drop)
                self.folder = folder
                for provider in providers {
                    if let part = await read(provider, into: folder) { drop.parts.append(part) }
                }
                summary = describe(drop.parts)
                phase = drop.parts.isEmpty ? .failed : .ready
            } catch {
                phase = .failed
            }
        }
    }

    func save() {
        guard let folder else { return }
        phase = .saving
        drop.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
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
           let url = await loadURL(provider), url.scheme?.hasPrefix("http") == true {
            if title.isEmpty { title = url.host() ?? "Link" }
            return ShareDrop.Part(kind: .url, url: url.absoluteString)
        }
        if types.contains(where: { $0.conforms(to: .plainText) }), let text = await loadText(provider) {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            if let url = URL(string: trimmed), url.scheme?.hasPrefix("http") == true, !trimmed.contains(" ") {
                if title.isEmpty { title = url.host() ?? "Link" }
                return ShareDrop.Part(kind: .url, url: trimmed)
            }
            if title.isEmpty { title = String(trimmed.prefix(60)) }
            return ShareDrop.Part(kind: .text, text: trimmed)
        }
        // Some apps share an image object rather than a file.
        if provider.canLoadObject(ofClass: UIImage.self), let image = await loadImage(provider),
           let data = image.jpegData(compressionQuality: 0.9) {
            let name = DropBox.uniqueName("Image.jpg", in: folder)
            try? data.write(to: folder.appendingPathComponent(name))
            if preview == nil { preview = image }
            return ShareDrop.Part(kind: .file, filename: name, typeIdentifier: UTType.jpeg.identifier)
        }
        return nil
    }

    private func isFile(_ type: UTType) -> Bool {
        if type.conforms(to: .url) || type.conforms(to: .plainText) || type == .text { return false }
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
