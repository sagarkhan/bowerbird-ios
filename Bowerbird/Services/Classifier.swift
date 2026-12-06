import Foundation

/// Simple, explainable rules that suggest tags, a collection and whether an
/// item looks like an ID. Runs on every device; Apple Intelligence refines
/// titles and tags where it is available.
enum Classifier {
    struct Suggestion {
        var tags: [String] = []
        var collection: String = ""
        var looksSensitive = false
    }

    private struct Rule {
        let collection: String
        let tag: String
        let words: [String]
        var sensitive = false
    }

    private static let rules: [Rule] = [
        Rule(collection: "IDs and docs", tag: "id", words: ["passport", "driver's licen", "driving licen", "identity card", "id card", "national id", "residence permit", "visa ", "social security"], sensitive: true),
        Rule(collection: "Warranties", tag: "warranty", words: ["warranty", "guarantee", "serial", "s/n", "model no"]),
        Rule(collection: "Receipts", tag: "receipt", words: ["receipt", "subtotal", "total", "invoice", "order number", "vat", "paid", "amount due"]),
        Rule(collection: "Travel", tag: "travel", words: ["boarding", "flight", "gate ", "itinerary", "hotel", "check-in", "reservation", "booking ref", "parking", "car park"]),
        Rule(collection: "Recipes", tag: "recipe", words: ["ingredients", "tbsp", "tsp", "preheat", "recipe", "serves "]),
        Rule(collection: "Manuals", tag: "manual", words: ["user manual", "instructions", "quick start", "installation guide"]),
        Rule(collection: "Health", tag: "health", words: ["prescription", "dosage", "vaccin", "clinic", "patient", "blood test"]),
    ]

    static func suggest(for item: Item, text: String) -> Suggestion {
        let blob = (item.title + "\n" + item.note + "\n" + text + "\n" + item.urlString).lowercased()
        var suggestion = Suggestion()
        // The collection with the most matching words wins; list order breaks ties.
        // A receipt that mentions a warranty is still a receipt.
        var bestHits = 0
        for rule in rules {
            let hits = rule.words.filter { blob.contains($0) }.count
            guard hits > 0 else { continue }
            suggestion.tags.append(rule.tag)
            if hits > bestHits { bestHits = hits; suggestion.collection = rule.collection }
            if rule.sensitive { suggestion.looksSensitive = true }
        }
        if item.kind == .link {
            let site = item.siteName.lowercased()
            if ["youtube", "tiktok", "instagram", "facebook"].contains(site) { suggestion.tags.append("video") }
            if !site.isEmpty, !site.contains(".") { suggestion.tags.append(site) }
        }
        suggestion.tags = Array(suggestion.tags.prefix(4))
        return suggestion
    }

    /// A title when the person didn't give one.
    static func title(for item: Item, text: String) -> String {
        let lines = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.count >= 3 && $0.rangeOfCharacter(from: .letters) != nil }
        switch item.kind {
        case .note:
            return item.note.isEmpty ? "Note" : item.note.headline()
        case .link:
            return item.url?.host() ?? "Link"
        default:
            if let first = item.sortedAttachments.first?.filename, !first.isEmpty, !first.hasPrefix("IMG_"), !first.hasPrefix("Photo") {
                return (first as NSString).deletingPathExtension
            }
            if let line = lines.first { return String(line.prefix(60)).capitalized(with: .current) }
            return item.kind.label + ", " + item.createdAt.formatted(.dateTime.day().month(.abbreviated))
        }
    }
}
