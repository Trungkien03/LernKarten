import Foundation
import Observation

/// Spelling practice: type the answer for every card, then retry the ones you missed.
@MainActor
@Observable
final class WriteSession {
    enum Phase: Equatable {
        case answering
        case showingFeedback
        case roundSummary
    }

    private let allCards: [Flashcard]

    var direction: StudyDirection = AppSettings.defaultStudyDirection { didSet { restart() } }
    var isShuffled = AppSettings.isShuffleByDefaultEnabled { didSet { restart() } }
    var isStarredOnly = false { didSet { restart() } }
    var answerText = ""

    private(set) var roundCards: [Flashcard] = []
    private(set) var currentIndex = 0
    private(set) var correctCards: [Flashcard] = []
    private(set) var incorrectCards: [Flashcard] = []
    private(set) var feedback: AnswerFeedback?
    private(set) var phase: Phase = .answering
    private(set) var roundNumber = 0

    init(cards: [Flashcard]) {
        allCards = cards
        restart()
    }

    var currentCard: Flashcard? {
        roundCards.indices.contains(currentIndex) ? roundCards[currentIndex] : nil
    }

    var answeredCount: Int { correctCards.count + incorrectCards.count }

    var scorePercent: Int {
        guard !roundCards.isEmpty else { return 0 }
        return Int((Double(correctCards.count) / Double(roundCards.count) * 100).rounded())
    }

    func restart() {
        roundNumber = 0
        let scopedCards = isStarredOnly ? allCards.filter(\.isStarred) : allCards
        startRound(with: scopedCards)
    }

    func retryIncorrectCards() {
        startRound(with: incorrectCards)
    }

    func submitAnswer() {
        guard phase == .answering, let currentCard else { return }
        let expectedAnswer = direction.answer(for: currentCard)
        let verdict = AnswerEvaluator.evaluate(answerText, expected: expectedAnswer)
        record(isCorrect: verdict == .correct, for: currentCard, canOverride: verdict == .almostCorrect)
    }

    func skipCurrentCard() {
        guard phase == .answering, let currentCard else { return }
        record(isCorrect: false, for: currentCard, canOverride: false, userAnswer: nil)
    }

    func overrideAsCorrect() {
        guard phase == .showingFeedback, let lastIncorrectCard = incorrectCards.popLast() else { return }
        lastIncorrectCard.incorrectAnswerCount = max(0, lastIncorrectCard.incorrectAnswerCount - 1)
        lastIncorrectCard.correctAnswerCount += 1
        correctCards.append(lastIncorrectCard)
        continueToNextCard()
    }

    func continueToNextCard() {
        guard phase == .showingFeedback else { return }
        feedback = nil
        answerText = ""
        currentIndex += 1
        phase = currentIndex < roundCards.count ? .answering : .roundSummary
    }

    private func startRound(with cards: [Flashcard]) {
        roundCards = isShuffled ? cards.shuffled() : cards
        currentIndex = 0
        correctCards = []
        incorrectCards = []
        feedback = nil
        answerText = ""
        roundNumber += 1
        phase = roundCards.isEmpty ? .roundSummary : .answering
    }

    private func record(isCorrect: Bool, for card: Flashcard, canOverride: Bool, userAnswer: String? = nil) {
        card.recordAnswer(isCorrect: isCorrect)
        if isCorrect {
            correctCards.append(card)
        } else {
            incorrectCards.append(card)
        }
        feedback = AnswerFeedback(
            isCorrect: isCorrect,
            correctAnswer: direction.answer(for: card),
            userAnswer: userAnswer ?? answerText,
            exampleSentence: card.exampleSentence,
            canOverride: canOverride
        )
        phase = .showingFeedback
    }
}
