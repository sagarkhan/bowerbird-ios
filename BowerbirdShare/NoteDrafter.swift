import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers
import Vision

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Writes a suggested note for the share window with the on-device Apple
/// Intelligence model. Everything is read on this iPhone; links are only
/// fetched from the site they point to. Returns nil when the model isn't
/// available, the content says too little, or it takes too long.
enum NoteDrafter {
    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) { return SystemLanguageModel.default.isAvailable }
        #endif
        return false
    }

    static func draft(for parts: [ShareDrop.Part], in folder: URL) async -> String? {
        guard isAvailable else { return nil }
        let facts = await describe(parts, in: folder)
        guard !facts.isEmpty else { return nil }
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            guard let note = await withTimeout(seconds: 15, { await ModelNote.write(from: facts) }) else { return nil }
            // The model sometimes adds prices, years or model numbers it
            // wasn't given. A note with an invented fact is worse than none.
            return Grounding.numbersAppear(in: note, facts: facts) ? note : nil
        }
        #endif
        return nil
    }

    // MARK: Reading what was shared

    /// A plain-text account of each part, for the model to read.
    private static func describe(_ parts: [ShareDrop.Part], in folder: URL) async -> String {
        var sections: [String] = []
        for part in parts.prefix(4) {
            switch part.kind {
            case .url:
                if let string = part.url, let url = URL(string: string) { sections.append(await describeLink(url)) }
            case .text:
                if let text = part.text { sections.append("Shared text:\n" + text.prefix(2000)) }
            case .file:
                guard let name = part.filename else { continue }
                let url = folder.appendingPathComponent(name)
                let type = part.typeIdentifier.flatMap(UTType.init) ?? UTType(filenameExtension: url.pathExtension) ?? .data
                sections.append(await describeFile(url, name: name, type: type))
            }
        }
        if parts.count > 4 { sections.append("And \(parts.count - 4) more items.") }
        return sections.filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    private static func describeLink(_ url: URL) async -> String {
        // No raw URL: the model copies IDs from it instead of using the title.
        let details = await LinkFacts.details(for: url)
        let (embedded, summary, site) = (details.embed, details.page, details.site)
        var lines: [String] = []
        if let embedded, !embedded.title.isEmpty {
            lines = ["Video on \(site)", "Title: \(embedded.title)"]
            if !embedded.author.isEmpty { lines.append("Posted by: \(embedded.author)") }
            // Video pages' own descriptions are the site's generic blurb.
        } else {
            lines = ["Link on \(site)"]
            if !summary.title.isEmpty { lines.append("Title: \(summary.title)") }
            if !summary.description.isEmpty { lines.append("Description: \(summary.description.prefix(800))") }
        }
        return lines.joined(separator: "\n")
    }

    private static func describeFile(_ url: URL, name: String, type: UTType) async -> String {
        var lines = ["File: \(name)"]
        if type.conforms(to: .image) {
            let seen = await Task.detached(priority: .userInitiated) { readImage(url) }.value
            lines[0] = "Photo: \(name)"
            if !seen.labels.isEmpty { lines.append("Shows: " + seen.labels.joined(separator: ", ")) }
            if !seen.text.isEmpty { lines.append("Text in the photo:\n" + seen.text.prefix(2000)) }
        } else if type.conforms(to: .pdf), let document = PDFDocument(url: url) {
            let text = (0..<min(document.pageCount, 3)).compactMap { document.page(at: $0)?.string }.joined(separator: "\n")
            lines[0] = "PDF: \(name), \(document.pageCount) pages"
            if !text.isEmpty { lines.append("Text:\n" + text.prefix(2500)) }
        } else if type.conforms(to: .plainText), let text = try? String(contentsOf: url, encoding: .utf8) {
            lines.append("Text:\n" + text.prefix(2000))
        } else if type.conforms(to: .movie) {
            lines[0] = "Video: \(name)"
        }
        return lines.joined(separator: "\n")
    }

    /// Text and a few labels for what a photo shows, from a downscaled copy to
    /// stay within the share extension's memory.
    private static func readImage(_ url: URL) -> (text: String, labels: [String]) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 1600,
                kCGImageSourceCreateThumbnailWithTransform: true,
              ] as CFDictionary) else { return ("", []) }
        let textRequest = VNRecognizeTextRequest()
        textRequest.recognitionLevel = .accurate
        textRequest.usesLanguageCorrection = true
        let labelRequest = VNClassifyImageRequest()
        try? VNImageRequestHandler(cgImage: image).perform([textRequest, labelRequest])
        let text = (textRequest.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
        let labels = (labelRequest.results ?? [])
            .filter { $0.confidence > 0.3 }
            .prefix(5)
            .map { $0.identifier.replacingOccurrences(of: "_", with: " ") }
        return (text, Array(labels))
    }

    private static func withTimeout<T: Sendable>(seconds: Double, _ work: @escaping @Sendable () async -> T?) async -> T? {
        await withTaskGroup(of: T?.self) { group in
            group.addTask { await work() }
            group.addTask { try? await Task.sleep(for: .seconds(seconds)); return nil }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
@Generable
private struct DraftNote {
    @Guide(description: "One sentence, 8 to 20 words, using only facts from the input")
    var note: String
}

@available(iOS 26.0, macOS 26.0, *)
private enum ModelNote {
    static func write(from facts: String) async -> String? {
        let session = LanguageModelSession(instructions: """
            You write the note a person keeps with something they saved, so they can recognise it later. \
            The note is one natural sentence of 8 to 20 words saying what the item is and its most useful details. \
            Use only facts written in the input. Copy any names, prices, dates and codes exactly. \
            Never add prices, dates, years, model numbers or other facts that are not in the input. \
            Don't start with "This is" or "Saved". No quotes, hashtags or emoji. Write in the language of the content.

            Example input: Link on BBC\nTitle: Lemon drizzle cake\nDescription: A zesty sponge soaked in lemon syrup.
            Example note: BBC Food recipe for lemon drizzle cake, a sponge soaked in lemon syrup.

            Example input: Photo: IMG_2231.jpg\nShows: dog, beach
            Example note: Photo of a dog on the beach.
            """)
        guard let response = try? await session.respond(to: facts, generating: DraftNote.self,
                                                        options: GenerationOptions(sampling: .greedy)) else { return nil }
        var note = response.content.note
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'"))
        guard !note.isEmpty else { return nil }
        if let last = note.last, !".!?".contains(last) { note += "." }
        return note
    }
}
#endif
