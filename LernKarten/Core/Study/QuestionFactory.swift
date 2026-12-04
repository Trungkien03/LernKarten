import Foundation

/// Builds study questions from cards, picking distractors from the rest of the set.
enum QuestionFactory {
    static let defaultOptionCount = 4

    static func makeMultipleChoice(
        for card: Flashcard,
        direction: StudyDirection,
        distractorPool: [Flashcard],
        optionCount: Int = defaultOptionCount
    ) -> MultipleChoiceQuestion {
        let correctAnswer = direction.answer(for: card)
        let distractors = uniqueDistractors(
            excluding: correctAnswer,
            from: distractorPool,
            direction: direction,
            limit: optionCount - 1
        )
        let options = ([correctAnswer] + distractors).shuffled()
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
        distractorPool: [Flashcard]
    ) -> TrueFalseQuestion {
        let correctAnswer = direction.answer(for: card)
        let shouldShowCorrectAnswer = Bool.random()
        let wrongAnswer = uniqueDistractors(
            excluding: correctAnswer,
            from: distractorPool,
            direction: direction,
            limit: 1
        ).first
        return TrueFalseQuestion(
            card: card,
            prompt: direction.prompt(for: card),
            proposedAnswer: shouldShowCorrectAnswer ? correctAnswer : (wrongAnswer ?? correctAnswer),
            correctAnswer: correctAnswer
        )
    }

    static func makeMatching(for cards: [Flashcard], direction: StudyDirection) -> MatchingQuestion {
        let pairs = cards.map { card in
            MatchingQuestion.Pair(
                card: card,
                prompt: direction.prompt(for: card),
                answer: direction.answer(for: card)
            )
        }
        return MatchingQuestion(pairs: pairs, shuffledAnswers: pairs.map(\.answer).shuffled())
    }

    private static func uniqueDistractors(
        excluding correctAnswer: String,
        from distractorPool: [Flashcard],
        direction: StudyDirection,
        limit: Int
    ) -> [String] {
        var distractors: [String] = []
        for candidateCard in distractorPool.shuffled() {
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
