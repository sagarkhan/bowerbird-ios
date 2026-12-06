import Foundation
import NaturalLanguage
import SwiftData

/// Answers plain-language questions from the vault, on this device.
/// Keyword matching with light stemming and synonyms, a sentence-embedding
/// boost for meaning, and Apple Intelligence for a written answer where
/// available.
@MainActor
enum AskEngine {
    struct Match: Identifiable {
        let item: Item
        let score: Double
        let snippet: String
        var id: PersistentIdentifier { item.persistentModelID }
    }

    struct Answer {
        var text: String
        var sources: [Match]
        var written: Bool      // true when Apple Intelligence wrote the sentence
    }

    private static let stopwords: Set<String> = [
        "a", "an", "the", "is", "are", "was", "were", "my", "me", "i", "did", "do", "does", "what", "where",
        "when", "which", "who", "how", "of", "for", "to", "in", "on", "at", "it", "that", "this", "and",
        "or", "with", "about", "from", "can", "you", "find", "show", "please", "have", "has", "had", "s",
    ]

    private static let synonyms: [String: [String]] = [
        "park": ["parking", "car park", "level", "bay"],
        "parked": ["parking", "car park", "level", "bay"],
        "wifi": ["wi-fi", "wifi", "password", "network"],
        "password": ["password", "pin", "code"],
        "return": ["return", "refund", "exchange"],
        "warranty": ["warranty", "guarantee", "serial"],
        "receipt": ["receipt", "total", "invoice", "paid"],
        "passport": ["passport"],
        "expire": ["expir", "expiry", "valid until"],
        "recipe": ["recipe", "ingredients"],
        "flight": ["flight", "boarding", "gate"],
    ]

    static func terms(for query: String) -> [String] {
        let words = query.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-")).inverted)
            .filter { !$0.isEmpty && !stopwords.contains($0) }
        var result: [String] = []
        for word in words {
            result.append(stem(word))
            result.append(contentsOf: synonyms[word] ?? synonyms[stem(word)] ?? [])
        }
        return Array(NSOrderedSet(array: result)).compactMap { $0 as? String }
    }

    private static func stem(_ word: String) -> String {
        for suffix in ["ing", "ed", "es", "s"] where word.count > suffix.count + 3 && word.hasSuffix(suffix) {
            return String(word.dropLast(suffix.count))
        }
        return word
    }

    static func search(_ query: String, in items: [Item], limit: Int = 30) -> [Match] {
        let terms = terms(for: query)
        guard !terms.isEmpty else { return [] }
        let embedding = NLEmbedding.sentenceEmbedding(for: .english)
        let q = query.lowercased()

        var matches: [Match] = []
        for item in items {
            let title = item.title.lowercased()
            let blob = item.searchBlob
            var score = 0.0
            for term in terms {
                if title.contains(term) { score += 3 }
                if item.tagsRaw.contains(term) { score += 2 }
                if item.collection?.name.lowercased().contains(term) == true { score += 2 }
                let count = blob.components(separatedBy: term).count - 1
                score += min(Double(count), 3)
            }
            if let embedding, score > 0 || items.count < 400 {
                let distance = embedding.distance(between: q, and: (item.title + ". " + item.summary).lowercased())
                if distance < 1.2 { score += (1.2 - distance) * 2 }
            }
            guard score > 0.4 else { continue }
            // a light preference for recent saves
            let ageDays = Date().timeIntervalSince(item.createdAt) / 86_400
            score += max(0, 0.5 - ageDays / 365)
            matches.append(Match(item: item, score: score, snippet: snippet(for: item, terms: terms)))
        }
        return Array(matches.sorted { $0.score > $1.score }.prefix(limit))
    }

    /// The sentence around the first matched word.
    /// Hidden items (IDs and documents) only ever show the person's own note,
    /// never the text read from the scan.
    static func snippet(for item: Item, terms: [String]) -> String {
        let sources = (item.isSensitive ? [item.note] : [item.note, item.extractedText, item.summary]).filter { !$0.isEmpty }
        for source in sources {
            let lower = source.lowercased()
            for term in terms {
                guard let range = lower.range(of: term) else { continue }
                let start = lower.index(range.lowerBound, offsetBy: -70, limitedBy: lower.startIndex) ?? lower.startIndex
                let end = lower.index(range.upperBound, offsetBy: 90, limitedBy: lower.endIndex) ?? lower.endIndex
                let startOffset = lower.distance(from: lower.startIndex, to: start)
                let endOffset = lower.distance(from: lower.startIndex, to: end)
                let s = source.index(source.startIndex, offsetBy: startOffset)
                let e = source.index(source.startIndex, offsetBy: endOffset)
                let body = source[s..<e].replacingOccurrences(of: "\n", with: " ")
                return (start > lower.startIndex ? "…" : "") + body + (end < lower.endIndex ? "…" : "")
            }
        }
        return String((sources.first ?? "").prefix(140)).replacingOccurrences(of: "\n", with: " ")
    }

    static func answer(_ query: String, matches: [Match]) async -> Answer? {
        guard let top = matches.first else { return nil }
        let sources = Array(matches.prefix(3))
        if SmartAssist.isAvailable {
            let texts = sources.map { match in
                let item = match.item
                var parts = ["Title: \(item.displayTitle)", "Saved: \(item.createdAt.formatted(date: .abbreviated, time: .omitted))"]
                if !item.note.isEmpty { parts.append("Note: \(item.note.prefix(600))") }
                if !item.extractedText.isEmpty, !item.isSensitive { parts.append("Text: \(item.extractedText.prefix(900))") }
                for reminder in item.activeReminders { parts.append("\(reminder.eventLabel): \(reminder.eventDate?.formatted(date: .abbreviated, time: .omitted) ?? "")") }
                return parts.joined(separator: "\n")
            }
            if let written = await SmartAssist.answer(question: query, sources: texts) {
                return Answer(text: written, sources: sources, written: true)
            }
        }
        // Without a language model: point at the best match and show why.
        let reason = top.snippet.isEmpty ? top.item.subtitle : top.snippet
        return Answer(text: "Best match: \(top.item.displayTitle). \(reason)", sources: sources, written: false)
    }
}
