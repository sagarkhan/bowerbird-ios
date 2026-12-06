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
        "should", "will", "would", "could", "need", "get", "there", "any", "all", "some", "our",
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

    /// The words a question asks about, before synonyms are added.
    private static func queryWords(_ query: String) -> [String] {
        let words = query.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-")).inverted)
            .filter { !$0.isEmpty && !stopwords.contains($0) }
        return Array(NSOrderedSet(array: words.map(stem))).compactMap { $0 as? String }
    }

    /// Words in a text, for matching at word starts ("car" finds "cars", not "card").
    private static func words(in text: String) -> [Substring] {
        text.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" })
    }

    private static func hits(_ term: String, in words: [Substring], text: String) -> Int {
        if term.contains(" ") { return text.components(separatedBy: term).count - 1 }
        // Short words must match whole; longer stems match the start of a word.
        return words.lazy.filter { term.count <= 3 ? $0 == term : $0.hasPrefix(term) }.count
    }

    static func search(_ query: String, in items: [Item], limit: Int = 30) -> [Match] {
        let asked = queryWords(query)
        let terms = terms(for: query)
        guard !terms.isEmpty else { return [] }
        let embedding = NLEmbedding.sentenceEmbedding(for: .english)
        let q = query.lowercased()
        let synonymsOf: [String: [String]] = Dictionary(uniqueKeysWithValues: asked.map { word in
            (word, [word] + (synonyms[word] ?? []))
        })

        var matches: [Match] = []
        for item in items {
            let title = item.title.lowercased()
            let titleWords = words(in: title)
            let blob = item.searchBlob
            let blobWords = words(in: blob)
            let collection = item.collection?.name.lowercased() ?? item.suggestedCollection.lowercased()
            var score = 0.0
            var covered = 0
            for word in asked {
                // Each asked word counts once, through itself or its best synonym.
                var best = 0.0
                for term in synonymsOf[word] ?? [word] {
                    var s = 0.0
                    if hits(term, in: titleWords, text: title) > 0 { s += 3 }
                    if item.tags.contains(where: { $0.hasPrefix(term) }) { s += 2 }
                    if !collection.isEmpty, collection.contains(term) { s += 2 }
                    s += min(Double(hits(term, in: blobWords, text: blob)), 3)
                    if term != word { s *= 0.7 }
                    best = max(best, s)
                }
                if best > 0 { covered += 1 }
                score += best
            }
            // Items that match every asked word beat ones that match one.
            let coverage = asked.isEmpty ? 0 : Double(covered) / Double(asked.count)
            score *= 0.4 + 0.6 * coverage
            var close = false
            if let embedding {
                let distance = embedding.distance(between: q, and: (item.title + ". " + item.summary).lowercased())
                close = distance < 0.8
                if distance < 1.1 { score += (1.1 - distance) * 2 }
            }
            // Meaning alone only counts when it's very close.
            guard covered > 0 || close else { continue }
            let ageDays = Date().timeIntervalSince(item.createdAt) / 86_400
            score += max(0, 0.3 - ageDays / 365)
            matches.append(Match(item: item, score: score, snippet: snippet(for: item, terms: terms)))
        }
        matches.sort { $0.score > $1.score }
        // Drop the long tail that matched one passing word.
        guard let best = matches.first?.score else { return [] }
        return Array(matches.filter { $0.score >= best * 0.3 }.prefix(limit))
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
        // Only sources close to the best one: weak matches lead the model astray.
        var sources = Array(matches.prefix(3).filter { $0.score >= top.score * 0.6 })
        if sources.count > 1, top.score >= sources[1].score * 2 { sources = [top] }

        // "When…" about an item with a known date: answer from the date itself.
        if let direct = dateAnswer(query, top: top) {
            return Answer(text: direct, sources: [top], written: false)
        }

        if SmartAssist.isAvailable {
            let texts = sources.map { match in
                let item = match.item
                var parts = ["Title: \(item.displayTitle)", "Kind: \(item.kind.label)",
                             "Saved on: \(item.createdAt.formatted(date: .abbreviated, time: .omitted))"]
                if let collection = item.collection?.name { parts.append("Collection: \(collection)") }
                if !item.siteName.isEmpty { parts.append("From: \(item.siteName)") }
                if !item.summary.isEmpty { parts.append("Summary: \(item.summary)") }
                if !item.note.isEmpty { parts.append("Note: \(item.note.prefix(600))") }
                if !item.extractedText.isEmpty, !item.isSensitive { parts.append("Text: \(item.extractedText.prefix(1200))") }
                for reminder in item.activeReminders + item.suggestedReminders {
                    parts.append("\(reminder.eventLabel): \((reminder.eventDate ?? reminder.dueDate).formatted(date: .abbreviated, time: .omitted))")
                }
                return parts.joined(separator: "\n")
            }
            if let written = await SmartAssist.answer(question: query, sources: texts),
               Grounding.numbersAppear(in: written.text, facts: texts.joined(separator: "\n") + query) {
                let cited = written.sources.compactMap { $0 >= 1 && $0 <= sources.count ? sources[$0 - 1] : nil }
                if written.found {
                    return Answer(text: written.text, sources: cited.isEmpty ? sources : cited, written: true)
                }
            }
        }
        // Without a language model, or when it found nothing: point at the
        // best match and show why.
        let reason = top.snippet.isEmpty ? top.item.subtitle : top.snippet
        return Answer(text: "Best match: \(top.item.displayTitle). \(reason)", sources: [top], written: false)
    }

    /// "When does the warranty end?" with a date the reader found on the item.
    private static func dateAnswer(_ query: String, top: Match) -> String? {
        let q = query.lowercased()
        guard q.hasPrefix("when") || q.contains("what date") || q.contains("how long") else { return nil }
        let reminders = top.item.activeReminders + top.item.suggestedReminders
        let asked = Set(queryWords(query))
        // Prefer the date whose label fits the question ("return" for "Return by").
        let reminder = reminders.first { reminder in
            words(in: reminder.eventLabel.lowercased()).contains { asked.contains(stem(String($0))) }
        } ?? (reminders.count == 1 ? reminders.first : nil)
        guard let reminder else { return nil }
        let date = reminder.eventDate ?? reminder.dueDate
        let when = date.formatted(.dateTime.weekday(.abbreviated).day().month(.wide).year())
        let days = Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: .now),
                                                   to: Calendar.current.startOfDay(for: date)).day ?? 0
        let relative = days == 0 ? "today" : days == 1 ? "tomorrow" : days > 1 ? "in \(days) days" : "\(-days) days ago"
        return "\(top.item.displayTitle): \(reminder.eventLabel.lowercased()) \(when), \(relative)."
    }
}
