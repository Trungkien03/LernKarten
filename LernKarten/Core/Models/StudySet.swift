import Foundation
import SwiftData

/// A named collection of flashcards — the equivalent of a Quizlet "study set".
@Model
final class StudySet {
    var title: String
    var summary: String
    var createdAt: Date
    var updatedAt: Date
    /// Fastest completion time of the Match game, in seconds.
    var bestMatchDuration: Double?

    @Relationship(deleteRule: .cascade, inverse: \Flashcard.studySet)
    var cards: [Flashcard] = []

    init(title: String, summary: String = "", createdAt: Date = .now) {
        self.title = title
        self.summary = summary
        self.createdAt = createdAt
        self.updatedAt = createdAt
    }
}

extension StudySet {
    /// Cards in the order the user created / imported them.
    var orderedCards: [Flashcard] {
        cards.sorted { $0.position < $1.position }
    }

    var masteredCardCount: Int {
        cards.filter { $0.learnStage == .mastered }.count
    }

    var masteryProgress: Double {
        guard !cards.isEmpty else { return 0 }
        return Double(masteredCardCount) / Double(cards.count)
    }

    /// The position a newly appended card should receive.
    var nextCardPosition: Int {
        (cards.map(\.position).max() ?? -1) + 1
    }

    func markAsUpdated() {
        updatedAt = .now
    }

    func resetLearningProgress() {
        cards.forEach { $0.resetProgress() }
        markAsUpdated()
    }
}
