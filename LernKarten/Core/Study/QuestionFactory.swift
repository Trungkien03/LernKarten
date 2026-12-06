import Foundation

/// Builds study questions from cards, picking distractors from the rest of the set.
///
/// Every builder can take a random number generator, so a seeded generator rebuilds
/// exactly the same questions (used to resume an unfinished test).
enum QuestionFactory {
    static let defaultOptionCount = 4

    static func makeMultipleChoice(
        for card: Flashcard,
        direction: StudyDirection,
        distractorPool: [Flashcard],
        optionCount: Int = defaultOptionCount
    ) -> MultipleChoiceQuestion {
        var generator = SystemRandomNumberGenerator()
        return makeMultipleChoice(for: card, direction: direction, distractorPool: distractorPool, optionCount: optionCount, using: &generator)
    }

    static func makeMultipleChoice(
        for card: Flashcard,
        direction: StudyDirection,
        distractorPool: [Flashcard],
        optionCount: Int = defaultOptionCount,
        using generator: inout some RandomNumberGenerator
    ) -> MultipleChoiceQuestion {
        let correctAnswer = direction.answer(for: card)
        let distractors = uniqueDistractors(
            excluding: correctAnswer,
            from: distractorPool,
            direction: direction,
            limit: optionCount - 1,
            using: &generator
        )
        let options = ([correctAnswer] + distractors).shuffled(using: &generator)
        return MultipleChoiceQuestion(
            card: card,
            prompt: direction.prompt(for: card),
            options: options,
            correctOptionIndex: options.firstIndex(of: correctAnswer) ?? 0
        )
    }

    static func makeWritten(for card: Flashcard, direction: StudyDirection) -> WrittenQuestion {
        WrittenQuestion(
            card: card,
            prompt: direction.prompt(for: card),
            expectedAnswer: direction.answer(for: card)
        )
    }

    static func makeTrueFalse(
        for card: Flashcard,
        direction: StudyDirection,
        distractorPool: [Flashcard],
        using generator: inout some RandomNumberGenerator
    ) -> TrueFalseQuestion {
        let correctAnswer = direction.answer(for: card)
        let shouldShowCorrectAnswer = Bool.random(using: &generator)
        let wrongAnswer = uniqueDistractors(
            excluding: correctAnswer,
            from: distractorPool,
            direction: direction,
            limit: 1,
            using: &generator
        ).first
        return TrueFalseQuestion(
            card: card,
            prompt: direction.prompt(for: card),
            proposedAnswer: shouldShowCorrectAnswer ? correctAnswer : (wrongAnswer ?? correctAnswer),
            correctAnswer: correctAnswer
        )
    }

    static func makeMatching(
        for cards: [Flashcard],
        direction: StudyDirection,
        using generator: inout some RandomNumberGenerator
    ) -> MatchingQuestion {
        let pairs = cards.map { card in
            MatchingQuestion.Pair(
                card: card,
                prompt: direction.prompt(for: card),
                answer: direction.answer(for: card)
            )
        }
        return MatchingQuestion(pairs: pairs, shuffledAnswers: pairs.map(\.answer).shuffled(using: &generator))
    }

    private static func uniqueDistractors(
        excluding correctAnswer: String,
        from distractorPool: [Flashcard],
        direction: StudyDirection,
        limit: Int,
        using generator: inout some RandomNumberGenerator
    ) -> [String] {
        var distractors: [String] = []
        for candidateCard in distractorPool.shuffled(using: &generator) {
            guard distractors.count < limit else { break }
            let candidateAnswer = direction.answer(for: candidateCard)
            let isUsable = !candidateAnswer.isEmpty
                && candidateAnswer != correctAnswer
                && !distractors.contains(candidateAnswer)
            if isUsable {
                distractors.append(candidateAnswer)
            }
        }
        return distractors
    }
}
