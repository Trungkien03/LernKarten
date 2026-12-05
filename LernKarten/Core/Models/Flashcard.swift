import Foundation
import SwiftData

/// A single term / definition pair that belongs to a `StudySet`.
/// Every stored property has a default value so the model can sync through CloudKit.
@Model
final class Flashcard {
    var term: String = ""
    var definition: String = ""
    /// Sort order inside the owning study set.
    var position: Int = 0
    var isStarred: Bool = false
    var learnStageRawValue: Int = LearnStage.notStudied.rawValue
    var correctAnswerCount: Int = 0
    var incorrectAnswerCount: Int = 0
    var lastStudiedAt: Date?
    /// First / latest time the card was shown in Flashcards.
    var flashcardViewedAt: Date?
    /// How many times the card was shown in Flashcards.
    var flashcardViewCount: Int = 0
    /// Consecutive correct answers; a mistake resets it.
    var correctStreak: Int = 0
    var firstStudiedAt: Date?
    // Answers given per study mode (Flashcards uses Know / Still learning).
    var flashcardAnswerCount: Int = 0
    var learnAnswerCount: Int = 0
    var writeAnswerCount: Int = 0
    var matchAnswerCount: Int = 0
    var testAnswerCount: Int = 0
    var studySet: StudySet?

    init(term: String, definition: String, position: Int, isStarred: Bool = false) {
        self.term = term
        self.definition = definition
        self.position = position
        self.isStarred = isStarred
        self.learnStageRawValue = LearnStage.notStudied.rawValue
        self.correctAnswerCount = 0
        self.incorrectAnswerCount = 0
    }
}

extension Flashcard {
    var learnStage: LearnStage {
        get { LearnStage(rawValue: learnStageRawValue) ?? .notStudied }
        set { learnStageRawValue = newValue.rawValue }
    }

    /// The definition split into its meaning and the optional example sentence.
    var definitionComponents: DefinitionComponents {
        DefinitionComponents(rawDefinition: definition)
    }

    /// The definition without the example sentence — safe to show as a prompt or answer
    /// because the example usually contains the term itself.
    var meaning: String { definitionComponents.meaning }

    var exampleSentence: String? { definitionComponents.exampleSentence }

    func resetProgress() {
        learnStage = .notStudied
        correctAnswerCount = 0
        incorrectAnswerCount = 0
        lastStudiedAt = nil
        firstStudiedAt = nil
        correctStreak = 0
        flashcardViewCount = 0
        flashcardAnswerCount = 0
        learnAnswerCount = 0
        writeAnswerCount = 0
        matchAnswerCount = 0
        testAnswerCount = 0
    }
}
