import Foundation
import Observation

enum LearnQuestion {
    case multipleChoice(MultipleChoiceQuestion)
    case written(WrittenQuestion)

    var id: UUID {
        switch self {
        case .multipleChoice(let question): question.id
        case .written(let question): question.id
        }
    }

    var card: Flashcard {
        switch self {
        case .multipleChoice(let question): question.card
        case .written(let question): question.card
        }
    }
}

enum LearnPhase: Equatable {
    case answering
    case showingFeedback
    case roundSummary
    case completed
}

/// Adaptive Learn mode, modelled on Quizlet:
/// cards are studied in small rounds, first as multiple choice, then as written questions,
/// until every card is mastered. Progress is stored on each `Flashcard`.
@MainActor
@Observable
final class LearnSession {
    private let allCards: [Flashcard]

    private(set) var options: LearnOptions
    private(set) var studyCards: [Flashcard] = []
    private(set) var roundNumber = 0
    private(set) var roundCards: [Flashcard] = []
    private(set) var currentQuestion: LearnQuestion?
    private(set) var phase: LearnPhase = .answering
    private(set) var feedback: AnswerFeedback?
    private(set) var selectedOptionIndex: Int?
    var writtenAnswer = ""

    private var remainingRoundQueue: [Flashcard] = []

    init(cards: [Flashcard], options: LearnOptions = LearnOptions()) {
        allCards = cards
        self.options = options
        restart()
    }

    // MARK: - Progress

    var masteredCount: Int { studyCards.filter { $0.learnStage == .mastered }.count }
    var learningCount: Int { studyCards.filter { $0.learnStage == .learning }.count }
    var totalCount: Int { studyCards.count }

    // MARK: - Session control

    func update(options newOptions: LearnOptions) {
        guard newOptions != options, newOptions.hasAnyQuestionType else { return }
        options = newOptions
        restart()
    }

    func restart() {
        studyCards = options.isStarredOnly ? allCards.filter(\.isStarred) : allCards
        roundNumber = 0
        startNextRound()
    }

    func resetProgressAndRestart() {
        studyCards.forEach { $0.resetProgress() }
        restart()
    }

    func startNextRound() {
        let unmasteredCards = studyCards.filter { $0.learnStage != .mastered }
        guard !unmasteredCards.isEmpty else {
            currentQuestion = nil
            phase = .completed
            return
        }

        // Cards already in progress come first so they get finished before new ones start.
        let prioritizedCards = unmasteredCards
            .filter { $0.learnStage == .learning }
            .shuffled()
            + unmasteredCards.filter { $0.learnStage == .notStudied }

        roundCards = Array(prioritizedCards.prefix(options.roundSize))
        remainingRoundQueue = roundCards.shuffled()
        roundNumber += 1
        askNextQuestion()
    }

    // MARK: - Answering

    func selectOption(at optionIndex: Int) {
        guard phase == .answering, case .multipleChoice(let question) = currentQuestion else { return }
        selectedOptionIndex = optionIndex
        let isCorrect = optionIndex == question.correctOptionIndex
        handleAnswer(
            isCorrect: isCorrect,
            userAnswer: question.options[optionIndex],
            correctAnswer: question.correctAnswer,
            canOverride: false
        )
    }

    func submitWrittenAnswer() {
        guard phase == .answering, case .written(let question) = currentQuestion else { return }
        let verdict = AnswerEvaluator.evaluate(writtenAnswer, expected: question.expectedAnswer)
        handleAnswer(
            isCorrect: verdict == .correct,
            userAnswer: writtenAnswer,
            correctAnswer: question.expectedAnswer,
            canOverride: verdict == .almostCorrect
        )
    }

    func skipWrittenQuestion() {
        guard phase == .answering, case .written(let question) = currentQuestion else { return }
        handleAnswer(isCorrect: false, userAnswer: nil, correctAnswer: question.expectedAnswer, canOverride: false)
    }

    /// "I was right": counts an almost-correct typed answer as correct.
    func overrideLastAnswerAsCorrect() {
        guard phase == .showingFeedback, let currentQuestion, let feedback, !feedback.isCorrect else { return }
        let card = currentQuestion.card
        card.incorrectAnswerCount = max(0, card.incorrectAnswerCount - 1)
        card.correctAnswerCount += 1
        if let requeuedIndex = remainingRoundQueue.lastIndex(where: { $0 === card }) {
            remainingRoundQueue.remove(at: requeuedIndex)
        }
        promote(card, after: currentQuestion)
        continueAfterFeedback()
    }

    func continueAfterFeedback() {
        guard phase == .showingFeedback else { return }
        askNextQuestion()
    }

    // MARK: - Private

    private func askNextQuestion() {
        feedback = nil
        selectedOptionIndex = nil
        writtenAnswer = ""

        guard !remainingRoundQueue.isEmpty else {
            currentQuestion = nil
            phase = studyCards.allSatisfy { $0.learnStage == .mastered } ? .completed : .roundSummary
            return
        }

        let card = remainingRoundQueue.removeFirst()
        currentQuestion = makeQuestion(for: card)
        phase = .answering
    }

    private func makeQuestion(for card: Flashcard) -> LearnQuestion {
        let shouldAskMultipleChoice = options.isMultipleChoiceEnabled
            && (card.learnStage == .notStudied || !options.isWrittenEnabled)
        if shouldAskMultipleChoice {
            return .multipleChoice(QuestionFactory.makeMultipleChoice(
                for: card,
                direction: options.direction,
                distractorPool: allCards
            ))
        }
        return .written(QuestionFactory.makeWritten(for: card, direction: options.direction))
    }

    private func handleAnswer(isCorrect: Bool, userAnswer: String?, correctAnswer: String, canOverride: Bool) {
        guard let currentQuestion else { return }
        let card = currentQuestion.card
        card.recordAnswer(isCorrect: isCorrect)

        if isCorrect {
            promote(card, after: currentQuestion)
        } else {
            // Missed cards come back later in the same round.
            remainingRoundQueue.append(card)
        }

        feedback = AnswerFeedback(
            isCorrect: isCorrect,
            correctAnswer: correctAnswer,
            userAnswer: userAnswer,
            exampleSentence: card.exampleSentence,
            canOverride: canOverride
        )
        phase = .showingFeedback
    }

    private func promote(_ card: Flashcard, after question: LearnQuestion) {
        switch question {
        case .multipleChoice:
            card.learnStage = options.isWrittenEnabled ? max(card.learnStage, .learning) : .mastered
        case .written:
            card.learnStage = .mastered
        }
    }
}
