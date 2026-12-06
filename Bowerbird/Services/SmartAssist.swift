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
        if #available(iOS 26.0, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }

    static func insight(kind: String, title: String, text: String) async -> Insight? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return await ModelBridge.insight(kind: kind, title: title, text: text)
        }
        #endif
        return nil
    }

    /// One or two sentences answering the question from the sources only,
    /// citing them as [1], [2].
    static func answer(question: String, sources: [String]) async -> String? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            return await ModelBridge.answer(question: question, sources: sources)
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable
struct GeneratedInsight {
    @Guide(description: "A short, specific title of 2 to 6 words naming what this saved item is")
    var title: String
    @Guide(description: "One sentence with the key facts, such as amounts, dates, names or places")
    var summary: String
    @Guide(description: "Up to four lowercase one-word tags", .maximumCount(4))
    var tags: [String]
}

@available(iOS 26.0, *)
private enum ModelBridge {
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

    static func answer(question: String, sources: [String]) async -> String? {
        guard SystemLanguageModel.default.isAvailable, !sources.isEmpty else { return nil }
        let session = LanguageModelSession(instructions: """
            Answer the person's question using only the numbered sources from their own vault. \
            Reply in one or two short sentences and cite sources like [1]. \
            If the sources don't contain the answer, say you couldn't find it.
            """)
        let numbered = sources.enumerated().map { "[\($0.offset + 1)] \($0.element)" }.joined(separator: "\n\n")
        let prompt = "Question: \(question)\n\nSources:\n\(numbered)"
        return try? await session.respond(to: prompt).content
    }
}
#endif
