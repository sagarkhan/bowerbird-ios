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

    /// The answer as the model writes it: each value is the whole answer so
    /// far. `found` is nil until the model has decided it. Ends early, with
    /// no error, if the model can't answer.
    static func streamAnswer(question: String, sources: [String]) -> AsyncStream<PartialAnswer> {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            return ModelBridge.streamAnswer(question: question, sources: sources)
        }
        #endif
        return AsyncStream { $0.finish() }
    }

    /// Loads the model ahead of a question, so the first answer starts sooner.
    static func prewarmAnswers() {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *) {
            ModelBridge.prewarmAnswers()
        }
        #endif
    }

    struct PartialAnswer: Sendable {
        var found: Bool?
        var text: String
        var sources: [Int]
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
    @Guide(description: "One plain, complete sentence that answers only what was asked, copying names, dates, amounts and codes exactly from the sources")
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

    private static let answerInstructions = """
        Answer the person's question about their own saved items, using only the numbered sources. \
        Reply with one plain, complete sentence that answers only what was asked, such as \
        "The spare key is in the kitchen drawer." or "The jacket cost 85.00." \
        Leave out every other detail (the shop, card numbers, the item's kind or collection, \
        when it was saved) unless the question asks for it. \
        Copy names, dates, amounts, codes and places exactly as written. Never guess or add facts. \
        "Saved on" is when they saved it, not a date from the item. \
        If the sources don't clearly answer the question, set found to false.
        """

    private static func answerPrompt(question: String, sources: [String]) -> String {
        let numbered = sources.enumerated().map { "[\($0.offset + 1)] \($0.element)" }.joined(separator: "\n\n")
        return "Question: \(question)\n\nSources:\n\(numbered)"
    }

    static func prewarmAnswers() {
        guard SystemLanguageModel.default.isAvailable else { return }
        LanguageModelSession(instructions: answerInstructions).prewarm()
    }

    static func streamAnswer(question: String, sources: [String]) -> AsyncStream<SmartAssist.PartialAnswer> {
        AsyncStream { continuation in
            let task = Task {
                defer { continuation.finish() }
                guard SystemLanguageModel.default.isAvailable, !sources.isEmpty else { return }
                let session = LanguageModelSession(instructions: answerInstructions)
                let stream = session.streamResponse(to: answerPrompt(question: question, sources: sources),
                                                    generating: GeneratedAnswer.self,
                                                    options: GenerationOptions(sampling: .greedy))
                do {
                    for try await snapshot in stream {
                        let partial = snapshot.content
                        continuation.yield(SmartAssist.PartialAnswer(
                            found: partial.found,
                            text: (partial.answer ?? "").trimmingCharacters(in: .whitespacesAndNewlines),
                            sources: partial.sources ?? []))
                    }
                } catch {
                    // Guardrails, context size, cancellation: no answer.
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
#endif
