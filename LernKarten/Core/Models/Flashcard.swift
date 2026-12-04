import Foundation
import SwiftData

/// A single term / definition pair that belongs to a `StudySet`.
@Model
final class Flashcard {
    var term: String
    var definition: String
    /// Sort order inside the owning study set.
    var position: Int
    var isStarred: Bool
    var learnStageRawValue: Int
    var correctAnswerCount: Int
    var incorrectAnswerCount: Int
    var lastStudiedAt: Date?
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

    func recordAnswer(isCorrect: Bool) {
        if isCorrect {
            correctAnswerCount += 1
        } else {
            incorrectAnswerCount += 1
        }
        lastStudiedAt = .now
    }

    func resetProgress() {
        learnStage = .notStudied
        correctAnswerCount = 0
        incorrectAnswerCount = 0
        lastStudiedAt = nil
    }
}
