import Foundation
import SwiftData

/// Writes parsed cards into SwiftData — either as a new set or into an existing one.
enum StudySetImporter {
    @MainActor
    @discardableResult
    static func createStudySet(
        title: String,
        summary: String = "",
        parsedCards: [ParsedCard],
        in context: ModelContext
    ) -> StudySet {
        let studySet = StudySet(title: title, summary: summary)
        context.insert(studySet)
        for (index, parsedCard) in parsedCards.enumerated() {
            let card = Flashcard(term: parsedCard.term, definition: parsedCard.definition, position: index)
            card.studySet = studySet
        }
        return studySet
    }

    @MainActor
    @discardableResult
    static func apply(
        _ parsedCards: [ParsedCard],
        to studySet: StudySet,
        strategy: ImportStrategy,
        in context: ModelContext
    ) -> ImportSummary {
        var summary = ImportSummary()

        switch strategy {
        case .append:
            summary.addedCount = appendCards(parsedCards, to: studySet)

        case .merge:
            var existingCardsByTerm: [String: Flashcard] = [:]
            for card in studySet.cardList {
                existingCardsByTerm[normalizedKey(card.term)] = card
            }
            var newCards: [ParsedCard] = []
            for parsedCard in parsedCards {
                if let existingCard = existingCardsByTerm[normalizedKey(parsedCard.term)] {
                    if existingCard.definition != parsedCard.definition {
                        existingCard.definition = parsedCard.definition
                        summary.updatedCount += 1
                    }
                } else {
                    newCards.append(parsedCard)
                }
            }
            summary.addedCount = appendCards(newCards, to: studySet)

        case .replaceAll:
            summary.removedCount = studySet.cardList.count
            for card in studySet.cardList {
                context.delete(card)
            }
            studySet.cards?.removeAll()
            summary.addedCount = appendCards(parsedCards, to: studySet)
        }

        studySet.markAsUpdated()
        return summary
    }

    private static func appendCards(_ parsedCards: [ParsedCard], to studySet: StudySet) -> Int {
        let startPosition = studySet.nextCardPosition
        for (offset, parsedCard) in parsedCards.enumerated() {
            let card = Flashcard(
                term: parsedCard.term,
                definition: parsedCard.definition,
                position: startPosition + offset
            )
            card.studySet = studySet
        }
        return parsedCards.count
    }

    private static func normalizedKey(_ term: String) -> String {
        term.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
