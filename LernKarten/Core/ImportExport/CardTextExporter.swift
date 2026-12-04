import Foundation

/// Converts cards back into Quizlet-compatible plain text.
enum CardTextExporter {
    static func exportText(for cards: [Flashcard], separators: CardSeparators) -> String {
        let parsedCards = cards.map { ParsedCard(term: $0.term, definition: $0.definition) }
        return exportText(for: parsedCards, separators: separators)
    }

    static func exportText(for cards: [ParsedCard], separators: CardSeparators) -> String {
        cards
            .map { card in "\(card.term)\(separators.termSeparator)\(card.definition)" }
            .joined(separator: separators.cardSeparator)
    }

    /// A file-system friendly name derived from the set title.
    static func suggestedFileName(for title: String) -> String {
        let forbiddenCharacters = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let cleanedTitle = title.components(separatedBy: forbiddenCharacters).joined(separator: "-")
        return cleanedTitle.isEmpty ? "LernKarten" : cleanedTitle
    }
}
