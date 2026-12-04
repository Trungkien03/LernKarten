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

    @Relationship(deleteRule: .cascade, inverse: \Flashcard.studySet)
    var cards: [Flashcard]? = []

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

    func resetLearningProgress() {
        cardList.forEach { $0.resetProgress() }
        markAsUpdated()
    }
}
