import Foundation
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// Questions to try in Ask, made from what this person has actually saved:
/// dates coming up, IDs, notes, receipts and recent links. Every question
/// names a saved item, so tapping it always finds something.
enum AskSuggestions {
    /// Shown only before anything is saved.
    static let starters = ["Where's my passport?", "When does my warranty end?", "Wi-Fi password", "Where did I park?"]

    static func questions(from items: [Item], limit: Int = 6) -> [String] {
        guard !items.isEmpty else { return starters }
        var result: [String] = []
        var used = Set<UUID>()
        func add(_ question: String?, for item: Item) {
            guard let question, result.count < limit, used.insert(item.id).inserted,
                  !result.contains(where: { $0.caseInsensitiveCompare(question) == .orderedSame }) else { return }
            result.append(question)
        }
        let recent = items.prefix(300)

        // What's coming up: the dates the person confirmed, soonest first.
        let dated = recent.compactMap { item in item.activeReminders.first.map { (item, $0) } }
            .sorted { ($0.1.eventDate ?? $0.1.dueDate) < ($1.1.eventDate ?? $1.1.dueDate) }
        for (item, reminder) in dated.prefix(2) {
            add(name(of: item).map { dateQuestion(label: reminder.eventLabel, name: inSentence($0)) }, for: item)
        }

        // IDs and documents people go looking for.
        for item in recent where item.isSensitive || item.collection?.name == "IDs and docs" {
            add(name(of: item).map { "Where's my \(inSentence($0))?" }, for: item)
            if result.count >= 3 { break }
        }

        // Then the most recent of each kind, so the list isn't all links.
        var kindsSeen = Set<ItemKind>()
        for item in recent where !kindsSeen.contains(item.kind) {
            guard let name = name(of: item) else { continue }
            kindsSeen.insert(item.kind)
            add(question(about: item, name: name), for: item)
        }
        for item in recent where result.count < limit {
            if let name = name(of: item) { add(question(about: item, name: name), for: item) }
        }
        return result
    }

    private static func dateQuestion(label: String, name: String) -> String {
        let lower = name.lowercased()
        switch label {
        case "Return by": return "When do I return the \(name)?"
        case "Warranty ends": return lower.contains("warranty") ? "When does the \(name) end?" : "When does the \(name) warranty end?"
        case "Expires": return "When does my \(name) expire?"
        case "Renews": return "When does \(name) renew?"
        case "Due": return "When is \(name) due?"
        default: return "When is my \(name)?"
        }
    }

    private static func question(about item: Item, name: String) -> String {
        let lower = name.lowercased()
        switch item.collection?.name ?? item.suggestedCollection {
        case "Receipts" where !lower.contains("receipt"): return "\(name) receipt"
        case "Recipes" where !lower.contains("recipe"): return "\(name) recipe"
        case "Manuals" where !lower.contains("manual"): return "\(name) manual"
        default: break
        }
        if item.kind == .link, ["YouTube", "TikTok", "Instagram", "Vimeo"].contains(item.siteName) {
            return lower.contains("video") ? name : "\(name) video"
        }
        return name
    }

    /// "Passport" reads as "passport" inside a question; names like
    /// "Netflix" or "AirPods" keep their capitals.
    private static func inSentence(_ name: String) -> String {
        guard let first = name.split(separator: " ").first, first.count > 1,
              first.dropFirst().allSatisfy(\.isLowercase), first.first?.isUppercase == true else { return name }
        let word = first.lowercased()
        let code = Locale.current.language.languageCode?.identifier ?? "en"
        // Without a dictionary for the language, leave the name as written.
        guard isDictionaryWord(word, languageCode: code) else { return name }
        return word + name.dropFirst(first.count)
    }

    private static func isDictionaryWord(_ word: String, languageCode code: String) -> Bool {
        #if os(iOS)
        guard let language = UITextChecker.availableLanguages.first(where: { $0 == code || $0.hasPrefix(code + "_") }) else { return false }
        let miss = UITextChecker().rangeOfMisspelledWord(in: word, range: NSRange(location: 0, length: word.utf16.count),
                                                         startingAt: 0, wrap: false, language: language)
        return miss.location == NSNotFound
        #else
        let checker = NSSpellChecker.shared
        guard let language = checker.availableLanguages.first(where: { $0 == code || $0.hasPrefix(code + "_") }) else { return false }
        let miss = checker.checkSpelling(of: word, startingAt: 0, language: language, wrap: false,
                                         inSpellDocumentWithTag: 0, wordCount: nil)
        return miss.location == NSNotFound
        #endif
    }

    /// A short, specific name for the item, or nil when it only has a
    /// placeholder title like "Photo, 6 Dec" or a web address.
    private static func name(of item: Item) -> String? {
        var title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        if title.isEmpty, item.kind == .note { title = item.note.headline() }
        let lower = title.lowercased()
        guard title.count >= 3, title.rangeOfCharacter(from: .letters) != nil,
              lower != item.kind.label.lowercased(), !lower.hasPrefix(item.kind.label.lowercased() + ","),
              !lower.hasPrefix("img_"), !lower.hasPrefix("image"), !lower.contains("://"),
              lower != item.url?.host()?.lowercased(), lower != "note", lower != "link" else { return nil }
        // Keep it chip-sized: the first few words, without trailing punctuation.
        var words = title.split(separator: " ").prefix(6).joined(separator: " ")
        if words.count > 40 { words = String(words.prefix(40)).components(separatedBy: " ").dropLast().joined(separator: " ") }
        return words.trimmingCharacters(in: CharacterSet.punctuationCharacters.union(.whitespaces)).nilIfEmpty
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
