import Foundation
import NaturalLanguage
import SwiftData

/// Finds items for a plain-language question, on this device. Keyword
/// matching with light stemming and synonyms, plus a sentence-embedding boost
/// for meaning. Scoring runs off the main thread so typing stays smooth.
/// After a search, Apple Intelligence writes a short answer from the best
/// matches.
@MainActor
enum AskEngine {
    struct Match: Identifiable {
        let item: Item
        let score: Double
        let snippet: String
        var id: PersistentIdentifier { item.persistentModelID }
    }

    /// The words a match is highlighted with.
    static func terms(for query: String) -> [String] { SearchText.terms(for: query) }

    /// Copies what search needs from each item here, scores the copies in the
    /// background, then maps the results back to items.
    static func search(_ query: String, in items: [Item], limit: Int = 30) async -> [Match] {
        guard !SearchText.terms(for: query).isEmpty else { return [] }
        let docs = items.map(SearchDoc.init)
        let scored = await scorer.score(query, docs: docs, limit: limit)
        let byID = Dictionary(items.map { ($0.persistentModelID, $0) }, uniquingKeysWith: { first, _ in first })
        return scored.compactMap { result in
            byID[result.id].map { Match(item: $0, score: result.score, snippet: result.snippet) }
        }
    }

    private static let scorer = SearchScorer()

    /// A short answer to the question, with the matches it came from.
    struct Answer {
        var text: String
        var sources: [Match]
        /// True when Apple Intelligence wrote it, false for a date read off an item.
        var written: Bool
    }

    /// Answers from the best matches only. `progress` gets the answer as it
    /// is written. Nil when the matches don't answer the question, or when
    /// the written answer has a number the sources don't.
    static func answer(_ query: String, matches: [Match],
                       progress: @MainActor (Answer) -> Void) async -> Answer? {
        guard let top = matches.first else { return nil }
        // Only sources close to the best one: weak matches lead the model astray.
        var sources = Array(matches.prefix(3).filter { $0.score >= top.score * 0.6 })
        if sources.count > 1, top.score >= sources[1].score * 2 { sources = [top] }

        // "When…" about an item with a known date: answer from the date itself.
        if let direct = dateAnswer(query, top: top) {
            return Answer(text: direct, sources: [top], written: false)
        }

        let texts = sources.map(sourceText)
        func cited(_ numbers: [Int]) -> [Match] {
            let picked = numbers.compactMap { $0 >= 1 && $0 <= sources.count ? sources[$0 - 1] : nil }
            return picked.isEmpty ? sources : picked
        }
        var last: SmartAssist.PartialAnswer?
        for await partial in SmartAssist.streamAnswer(question: query, sources: texts) {
            if Task.isCancelled { return nil }
            if partial.found == false { return nil }
            last = partial
            if partial.found == true, !partial.text.isEmpty {
                progress(Answer(text: partial.text, sources: cited(partial.sources), written: true))
            }
        }
        guard !Task.isCancelled, let last, last.found == true, !last.text.isEmpty,
              Grounding.numbersAppear(in: last.text, facts: texts.joined(separator: "\n") + query)
        else { return nil }
        return Answer(text: last.text, sources: cited(last.sources), written: true)
    }

    /// What the model reads about one item.
    private static func sourceText(_ match: Match) -> String {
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

    /// "When does the warranty end?" with a date the reader found on the item.
    private static func dateAnswer(_ query: String, top: Match) -> String? {
        let q = query.lowercased()
        guard q.hasPrefix("when") || q.contains("what date") || q.contains("how long") else { return nil }
        let reminders = top.item.activeReminders + top.item.suggestedReminders
        let asked = Set(SearchText.queryWords(query))
        // Prefer the date whose label fits the question ("return" for "Return by").
        let reminder = reminders.first { reminder in
            SearchText.words(in: reminder.eventLabel.lowercased()).contains { asked.contains(SearchText.stem(String($0))) }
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

/// What search reads from an item, copied so it can leave the main thread.
struct SearchDoc: Sendable {
    let id: PersistentIdentifier
    let title: String
    let summary: String
    let blob: String
    let collection: String
    let tags: [String]
    let note: String
    let extractedText: String
    let isSensitive: Bool
    let createdAt: Date

    @MainActor
    init(_ item: Item) {
        id = item.persistentModelID
        title = item.title
        summary = item.summary
        blob = item.searchBlob
        collection = item.collection?.name.lowercased() ?? item.suggestedCollection.lowercased()
        tags = item.tags
        note = item.note
        extractedText = item.extractedText
        isSensitive = item.isSensitive
        createdAt = item.createdAt
    }
}

/// Scores documents one search at a time. Keeps the sentence embedding
/// loaded between searches instead of loading it for every keystroke.
actor SearchScorer {
    struct Scored: Sendable {
        let id: PersistentIdentifier
        let score: Double
        let snippet: String
    }

    private lazy var embedding = NLEmbedding.sentenceEmbedding(for: .english)

    func score(_ query: String, docs: [SearchDoc], limit: Int) -> [Scored] {
        let asked = SearchText.queryWords(query)
        let terms = SearchText.terms(for: query)
        guard !terms.isEmpty else { return [] }
        let q = query.lowercased()
        let synonymsOf: [String: [String]] = Dictionary(uniqueKeysWithValues: asked.map { word in
            (word, [word] + (SearchText.synonyms[word] ?? []))
        })

        var results: [Scored] = []
        for doc in docs {
            // A newer keystroke replaced this search.
            if Task.isCancelled { return [] }
            let title = doc.title.lowercased()
            let titleWords = SearchText.words(in: title)
            let blobWords = SearchText.words(in: doc.blob)
            var score = 0.0
            var covered = 0
            for word in asked {
                // Each asked word counts once, through itself or its best synonym.
                var best = 0.0
                for term in synonymsOf[word] ?? [word] {
                    var s = 0.0
                    if SearchText.hits(term, in: titleWords, text: title) > 0 { s += 3 }
                    if doc.tags.contains(where: { $0.hasPrefix(term) }) { s += 2 }
                    if !doc.collection.isEmpty, doc.collection.contains(term) { s += 2 }
                    s += min(Double(SearchText.hits(term, in: blobWords, text: doc.blob)), 3)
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
                let distance = embedding.distance(between: q, and: (doc.title + ". " + doc.summary).lowercased())
                close = distance < 0.8
                if distance < 1.1 { score += (1.1 - distance) * 2 }
            }
            // Meaning alone only counts when it's very close.
            guard covered > 0 || close else { continue }
            let ageDays = Date().timeIntervalSince(doc.createdAt) / 86_400
            score += max(0, 0.3 - ageDays / 365)
            results.append(Scored(id: doc.id, score: score, snippet: SearchText.snippet(for: doc, terms: terms)))
        }
        results.sort { $0.score > $1.score }
        // Drop the long tail that matched one passing word.
        guard let best = results.first?.score else { return [] }
        return Array(results.filter { $0.score >= best * 0.3 }.prefix(limit))
    }
}

/// Splitting, stemming and synonyms for search. No state, safe anywhere.
enum SearchText {
    static let stopwords: Set<String> = [
        "a", "an", "the", "is", "are", "was", "were", "my", "me", "i", "did", "do", "does", "what", "where",
        "when", "which", "who", "how", "of", "for", "to", "in", "on", "at", "it", "that", "this", "and",
        "or", "with", "about", "from", "can", "you", "find", "show", "please", "have", "has", "had", "s",
        "should", "will", "would", "could", "need", "get", "there", "any", "all", "some", "our",
    ]

    static let synonyms: [String: [String]] = [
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

    static func stem(_ word: String) -> String {
        for suffix in ["ing", "ed", "es", "s"] where word.count > suffix.count + 3 && word.hasSuffix(suffix) {
            return String(word.dropLast(suffix.count))
        }
        return word
    }

    /// The words a question asks about, before synonyms are added.
    static func queryWords(_ query: String) -> [String] {
        let words = query.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-")).inverted)
            .filter { !$0.isEmpty && !stopwords.contains($0) }
        return Array(NSOrderedSet(array: words.map(stem))).compactMap { $0 as? String }
    }

    /// Words in a text, for matching at word starts ("car" finds "cars", not "card").
    static func words(in text: String) -> [Substring] {
        text.split(whereSeparator: { !$0.isLetter && !$0.isNumber && $0 != "-" })
    }

    static func hits(_ term: String, in words: [Substring], text: String) -> Int {
        if term.contains(" ") { return text.components(separatedBy: term).count - 1 }
        // Short words must match whole; longer stems match the start of a word.
        return words.lazy.filter { term.count <= 3 ? $0 == term : $0.hasPrefix(term) }.count
    }

    /// The sentence around the first matched word.
    /// Hidden items (IDs and documents) only ever show the person's own note,
    /// never the text read from the scan.
    static func snippet(for doc: SearchDoc, terms: [String]) -> String {
        let sources = (doc.isSensitive ? [doc.note] : [doc.note, doc.extractedText, doc.summary]).filter { !$0.isEmpty }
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
}
