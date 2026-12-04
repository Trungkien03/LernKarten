import Foundation

struct MultipleChoiceQuestion: Identifiable {
    let id = UUID()
    let card: Flashcard
    let prompt: String
    let options: [String]
    let correctOptionIndex: Int

    var correctAnswer: String { options[correctOptionIndex] }
}

struct WrittenQuestion: Identifiable {
    let id = UUID()
    let card: Flashcard
    let prompt: String
    let expectedAnswer: String
}

struct TrueFalseQuestion: Identifiable {
    let id = UUID()
    let card: Flashcard
    let prompt: String
    let proposedAnswer: String
    let correctAnswer: String

    var isProposedAnswerCorrect: Bool { proposedAnswer == correctAnswer }
}

struct MatchingQuestion: Identifiable {
    struct Pair: Identifiable {
        let id = UUID()
        let card: Flashcard
        let prompt: String
        let answer: String
    }

    let id = UUID()
    let pairs: [Pair]
    /// Answers in shuffled order, shown as the choices for every prompt.
    let shuffledAnswers: [String]
}
