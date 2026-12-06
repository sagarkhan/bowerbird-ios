import Foundation

/// Checks model output against what it was given. A sentence with an invented
/// price, date or code is worse than no sentence.
enum Grounding {
    /// True when every number in the text also appears in the facts.
    static func numbersAppear(in text: String, facts: String) -> Bool {
        let plainFacts = facts.replacingOccurrences(of: ",", with: "")
        return text.split(whereSeparator: { !$0.isNumber && $0 != "." && $0 != "," })
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".,")) }
            .filter { $0.contains(where: \.isNumber) }
            .allSatisfy { facts.contains($0) || plainFacts.contains($0.replacingOccurrences(of: ",", with: "")) }
    }
}
