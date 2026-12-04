import Foundation

/// Converts Quizlet-style plain text into `ParsedCard`s.
enum CardTextParser {
    static func parse(_ rawText: String, separators: CardSeparators) -> [ParsedCard] {
        parse(rawText, termSeparator: separators.termSeparator, cardSeparator: separators.cardSeparator)
    }

    static func parse(_ rawText: String, termSeparator: String, cardSeparator: String) -> [ParsedCard] {
        guard !termSeparator.isEmpty, !cardSeparator.isEmpty else { return [] }

        let normalizedText = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        return normalizedText
            .components(separatedBy: cardSeparator)
            .compactMap { cardText in parseCard(cardText, termSeparator: termSeparator) }
    }

    /// Splits on the *first* term separator only, so definitions may contain the separator.
    private static func parseCard(_ cardText: String, termSeparator: String) -> ParsedCard? {
        let trimmedCardText = cardText.trimmingCharacters(in: .newlines)
        guard !trimmedCardText.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }

        guard let separatorRange = trimmedCardText.range(of: termSeparator) else {
            return ParsedCard(term: trimmedCardText.trimmingCharacters(in: .whitespaces), definition: "")
        }

        let term = trimmedCardText[..<separatorRange.lowerBound]
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let definition = trimmedCardText[separatorRange.upperBound...]
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !term.isEmpty || !definition.isEmpty else { return nil }
        return ParsedCard(term: term, definition: definition)
    }
}
