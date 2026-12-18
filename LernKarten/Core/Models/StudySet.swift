import Foundation
import SwiftData

/// A named collection of flashcards — the equivalent of a Quizlet "study set".
///
/// Synced through iCloud (CloudKit), so every stored property has a default value
/// and the relationship is optional, as CloudKit requires.
@Model
final class StudySet {
    var title: String = ""
    var summary: String = ""
    var createdAt: Date = Date.now
    var updatedAt: Date = Date.now
    /// Fastest completion time of the Match game, in seconds.
    var bestMatchDuration: Double?
    /// Identifies bundled content (e.g. the sample vocabulary) so copies created
    /// on different devices before they synced can be merged into one.
    var sourceIdentifier: String?
    /// The folder this set lives in; `nil` means the top of the library.
    var folder: StudyFolder?

    // Flashcards memory — where the user stopped, synced across devices.
    /// `Flashcard.position` of the card on screen when Flashcards was last left; `nil` = start over.
    var flashcardLastPosition: Int?
    /// Seed of the shuffled order, so a shuffled deck resumes in the same order. `nil` = not shuffled.
    var flashcardShuffleSeed: Int?
    var flashcardLastStudiedAt: Date?

    @Relationship(deleteRule: .cascade, inverse: \Flashcard.studySet)
    var cards: [Flashcard]? = []

    /// Pages of notes linked to this set.
    @Relationship(deleteRule: .nullify, inverse: \NotePage.linkedStudySet)
    var linkedPages: [NotePage]? = []

    init(title: String, summary: String = "", createdAt: Date = .now, sourceIdentifier: String? = nil) {
        self.title = title
        self.summary = summary
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.sourceIdentifier = sourceIdentifier
    }
}

extension StudySet {
    /// All cards, unordered. Use `orderedCards` for display.
    var cardList: [Flashcard] {
        cards ?? []
    }

    /// Cards in the order the user created / imported them.
    var orderedCards: [Flashcard] {
        cardList.sorted { $0.position < $1.position }
    }

    /// Card counts for progress bars, in one pass over the cards.
    var progressCounts: (total: Int, mastered: Int, learning: Int) {
        var mastered = 0
        var learning = 0
        let cards = cardList
        for card in cards {
            switch card.learnStage {
            case .mastered: mastered += 1
            case .learning: learning += 1
            default: break
            }
        }
        return (cards.count, mastered, learning)
    }

    var masteredCardCount: Int {
        cardList.filter { $0.learnStage == .mastered }.count
    }

    var masteryProgress: Double {
        guard !cardList.isEmpty else { return 0 }
        return Double(masteredCardCount) / Double(cardList.count)
    }

    /// The position a newly appended card should receive.
    var nextCardPosition: Int {
        (cardList.map(\.position).max() ?? -1) + 1
    }

    func markAsUpdated() {
        updatedAt = .now
    }

    /// Cards seen at least once in Flashcards.
    var flashcardViewedCount: Int {
        cardList.filter { $0.flashcardViewedAt != nil }.count
    }

    func resetFlashcardMemory() {
        flashcardLastPosition = nil
        flashcardShuffleSeed = nil
        flashcardLastStudiedAt = nil
        cardList.forEach { $0.flashcardViewedAt = nil }
    }

    func resetLearningProgress() {
        cardList.forEach { $0.resetProgress() }
        resetFlashcardMemory()
        markAsUpdated()
    }
}
