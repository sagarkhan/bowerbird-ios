import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple Intelligence on-device model, where the device has it (iOS 26+).
/// Everything here is optional: the app works the same without it.
enum SmartAssist {
    struct Insight {
        var title: String
        var summary: String
        var tags: [String]
    }

    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }

    static func insight(kind: String, title: String, text: String) async -> Insight? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            return await ModelBridge.insight(kind: kind, title: title, text: text)
        }
        #endif
        return nil
    }

    /// The best collection for an item from the given names: "" for none of
    /// them, nil when the model can't say.
    static func collection(for item: String, choices: [String]) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            return await ModelBridge.collection(for: item, choices: choices)
        }
        #endif
        return nil
    }

    struct WrittenAnswer {
        var text: String
        /// False when the sources don't answer the question.
        var found: Bool
        /// 1-based numbers of the sources the answer used.
        var sources: [Int]
    }

    /// One or two sentences answering the question from the sources only.
    static func answer(question: String, sources: [String]) async -> WrittenAnswer? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            return await ModelBridge.answer(question: question, sources: sources)
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GeneratedInsight {
    @Guide(description: "A short, specific title of 2 to 6 words naming what this saved item is")
    var title: String
    @Guide(description: "One sentence with the key facts, such as amounts, dates, names or places")
    var summary: String
    @Guide(description: "Up to four lowercase one-word tags", .maximumCount(4))
    var tags: [String]
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GeneratedAnswer {
    @Guide(description: "True only if the sources clearly answer the question")
    var found: Bool
    @Guide(description: "One or two short sentences answering the question, copying names, dates, amounts and codes exactly from the sources")
    var answer: String
    @Guide(description: "Numbers of the sources the answer comes from, such as [1]")
    var sources: [Int]
}

@available(iOS 26.0, macOS 26.0, *)
@Generable
struct ChosenCollection {
    @Guide(description: "The one collection name from the list that fits best, copied exactly, or None")
    var collection: String
}

@available(iOS 26.0, macOS 26.0, *)
private enum ModelBridge {
    static func collection(for item: String, choices: [String]) async -> String? {
        guard SystemLanguageModel.default.isAvailable, !choices.isEmpty else { return nil }
        let session = LanguageModelSession(instructions: """
            You file a person's saved items into their collections. Pick the single collection \
            the item clearly belongs in, from the list only. If none clearly fits, answer None. \
            Receipts are proofs of purchase. Warranties are guarantees and product registrations. \
            IDs and docs are passports, licences and official documents.
            """)
        let prompt = "Collections: \(choices.joined(separator: ", "))\n\nItem:\n\(item)"
        guard let response = try? await session.respond(to: prompt, generating: ChosenCollection.self,
                                                        options: GenerationOptions(sampling: .greedy)) else { return nil }
        let picked = response.content.collection.trimmingCharacters(in: .whitespacesAndNewlines)
        // Anything not on the list, "None" included, files nowhere.
        return choices.first { $0.caseInsensitiveCompare(picked) == .orderedSame } ?? ""
    }

    static func insight(kind: String, title: String, text: String) async -> SmartAssist.Insight? {
        guard SystemLanguageModel.default.isAvailable, !text.isEmpty || !title.isEmpty else { return nil }
        let session = LanguageModelSession(instructions: """
            You label items in a person's private vault. Use only facts that appear in the text. \
            Never invent details. Keep titles plain, like "Headphones receipt" or "Passport scan".
            """)
        let prompt = "Kind: \(kind)\nCurrent title: \(title)\nText:\n\(text.prefix(3000))"
        guard let response = try? await session.respond(to: prompt, generating: GeneratedInsight.self) else { return nil }
        let value = response.content
        return SmartAssist.Insight(title: value.title, summary: value.summary, tags: value.tags)
    }

    static func answer(question: String, sources: [String]) async -> SmartAssist.WrittenAnswer? {
        guard SystemLanguageModel.default.isAvailable, !sources.isEmpty else { return nil }
        let session = LanguageModelSession(instructions: """
            Answer the person's question about their own saved items, using only the numbered sources. \
            Copy names, dates, amounts, codes and places exactly as written. Never guess or add facts. \
            "Saved on" is when they saved it, not a date from the item. \
            If the sources don't clearly answer the question, set found to false.
            """)
        let numbered = sources.enumerated().map { "[\($0.offset + 1)] \($0.element)" }.joined(separator: "\n\n")
        let prompt = "Question: \(question)\n\nSources:\n\(numbered)"
        guard let response = try? await session.respond(to: prompt, generating: GeneratedAnswer.self,
                                                        options: GenerationOptions(sampling: .greedy)) else { return nil }
        let value = response.content
        let text = value.answer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        return SmartAssist.WrittenAnswer(text: text, found: value.found, sources: value.sources)
    }
}
#endif
