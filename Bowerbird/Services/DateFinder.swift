import Foundation

/// Finds dates worth a reminder in saved text: return windows, warranties,
/// expiry, renewals, due dates and trips. Suggestions only; the person
/// confirms each one.
enum DateFinder {
    struct Found: Equatable {
        var eventDate: Date
        var label: String          // "Return by", "Expires", ...
        var remindDaysBefore: Int
    }

    private struct Rule {
        let label: String
        let words: [String]
        let daysBefore: Int
    }

    private static let rules: [Rule] = [
        Rule(label: "Return by", words: ["return", "refund", "exchange"], daysBefore: 3),
        Rule(label: "Warranty ends", words: ["warranty", "guarantee"], daysBefore: 30),
        Rule(label: "Expires", words: ["expir", "valid until", "valid thru", "exp.", "exp ", "best before", "use by"], daysBefore: 30),
        Rule(label: "Renews", words: ["renew", "subscription", "policy"], daysBefore: 7),
        Rule(label: "Due", words: ["due", "pay by", "payment date", "deadline"], daysBefore: 2),
        Rule(label: "Trip", words: ["flight", "depart", "check-in", "check in", "boarding", "reservation", "booking"], daysBefore: 1),
        Rule(label: "Appointment", words: ["appointment", "booked for", "meeting"], daysBefore: 1),
    ]

    static func find(in text: String, savedAt: Date = Date(), now: Date = Date()) -> [Found] {
        guard !text.isEmpty,
              let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return [] }
        let ns = text as NSString
        let lower = text.lowercased() as NSString
        var found: [Found] = []
        var pastDates: [Date] = []

        for match in detector.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            guard var date = match.date else { continue }
            // "until 20 November 2028" comes back as a range from now; the end is the date meant.
            if match.duration > 0 { date = date.addingTimeInterval(match.duration) }
            let start = max(0, match.range.location - 60)
            let end = min(lower.length, match.range.location + match.range.length + 30)
            let context = lower.substring(with: NSRange(location: start, length: end - start))
            if date < now {
                pastDates.append(date)
                continue
            }
            guard date < now.addingTimeInterval(60 * 60 * 24 * 365 * 12),
                  let rule = rules.first(where: { rule in rule.words.contains { context.contains($0) } }) else { continue }
            found.append(Found(eventDate: date, label: rule.label, remindDaysBefore: rule.daysBefore))
        }

        // "Returns within 30 days": count from the purchase date, or from when it was saved.
        let all = lower as String
        if all.contains("return") || all.contains("refund"),
           let days = firstNumber(before: " day", in: all, after: "within") {
            let base = pastDates.max() ?? savedAt
            if let date = Calendar.current.date(byAdding: .day, value: days, to: base), date > now {
                found.append(Found(eventDate: date, label: "Return by", remindDaysBefore: 3))
            }
        }
        // "24 months warranty" from the purchase date.
        // Only when the text doesn't already say when the warranty ends.
        if all.contains("warranty"), !found.contains(where: { $0.label == "Warranty ends" }),
           let months = firstNumber(before: " month", in: all, after: nil) {
            let base = pastDates.max() ?? savedAt
            if let date = Calendar.current.date(byAdding: .month, value: months, to: base), date > now {
                found.append(Found(eventDate: date, label: "Warranty ends", remindDaysBefore: 30))
            }
        }

        // One suggestion per day and label, soonest first.
        var seen = Set<String>()
        return found
            .sorted { $0.eventDate < $1.eventDate }
            .filter { seen.insert($0.label + Calendar.current.startOfDay(for: $0.eventDate).description).inserted }
            .prefix(3)
            .map { $0 }
    }

    /// The reminder date for a found date: N days before, at 9:00.
    static func reminderDate(for found: Found, now: Date = Date()) -> Date {
        let calendar = Calendar.current
        let before = calendar.date(byAdding: .day, value: -found.remindDaysBefore, to: found.eventDate) ?? found.eventDate
        var day = max(before, now.addingTimeInterval(60 * 60))
        if let nine = calendar.date(bySettingHour: 9, minute: 0, second: 0, of: day), nine > now { day = nine }
        return day
    }

    private static func firstNumber(before unit: String, in text: String, after keyword: String?) -> Int? {
        let pattern = (keyword.map { "\($0)\\s+" } ?? "") + "(\\d{1,3})\\s*\(unit.trimmingCharacters(in: .whitespaces))"
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return Int(text[range])
    }
}
