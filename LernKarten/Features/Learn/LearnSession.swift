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
    /// Where an unfinished round is remembered; `nil` keeps nothing (tests, previews).
    private let resumeKey: String?
    /// Round number the session resumed at, for a "continuing…" notice.
    private(set) var resumedRoundNumber: Int?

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

    init(cards: [Flashcard], options: LearnOptions = LearnOptions(), resumeKey: String? = nil) {
        allCards = cards
        self.options = options
        self.resumeKey = resumeKey
        if !resumeSavedRound() {
            restart()
        }
    }

    /// Starts from the defaults in Settings and continues an unfinished round of this source.
    convenience init(source: StudySource) {
        self.init(cards: source.cards, options: StudyModeSettings.learnOptions, resumeKey: source.resumeKey)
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
        resumedRoundNumber = nil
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

    func dismissResumeNotice() {
        resumedRoundNumber = nil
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
        card.convertLastAnswerToCorrect(in: .learn, updatesStage: false)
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
            saveProgress()
            return
        }

        let card = remainingRoundQueue.removeFirst()
        currentQuestion = makeQuestion(for: card)
        phase = .answering
        saveProgress()
    }

    // MARK: - Resume

    private struct Snapshot: Codable {
        var direction: String
        var isMultipleChoiceEnabled: Bool
        var isWrittenEnabled: Bool
        var roundSize: Int
        var isStarredOnly: Bool
        var roundNumber: Int
        var roundCardIDs: [String]
        /// Cards still to ask in this round, the one on screen first.
        var queueCardIDs: [String]
    }

    private func saveProgress() {
        guard let resumeKey else { return }
        guard phase != .completed else {
            StudyResumeStore.clear(mode: .learn, sourceKey: resumeKey)
            return
        }
        var queue = remainingRoundQueue
        if phase == .answering, let currentQuestion { queue.insert(currentQuestion.card, at: 0) }
        let snapshot = Snapshot(
            direction: options.direction.rawValue,
            isMultipleChoiceEnabled: options.isMultipleChoiceEnabled,
            isWrittenEnabled: options.isWrittenEnabled,
            roundSize: options.roundSize,
            isStarredOnly: options.isStarredOnly,
            roundNumber: roundNumber,
            roundCardIDs: CardLookup.identifiers(of: roundCards),
            queueCardIDs: CardLookup.identifiers(of: queue)
        )
        StudyResumeStore.save(snapshot, mode: .learn, sourceKey: resumeKey)
    }

    /// Round number of the unfinished session saved for a source, if any.
    static func savedRoundNumber(resumeKey: String) -> Int? {
        StudyResumeStore.load(Snapshot.self, mode: .learn, sourceKey: resumeKey)?.roundNumber
    }

    /// Restores the round saved last time. Returns `false` when there is nothing usable to resume.
    private func resumeSavedRound() -> Bool {
        guard let resumeKey, let snapshot = StudyResumeStore.load(Snapshot.self, mode: .learn, sourceKey: resumeKey) else { return false }
        let lookup = CardLookup(allCards)
        let savedRoundCards = lookup.cards(for: snapshot.roundCardIDs)
        let savedQueue = lookup.cards(for: snapshot.queueCardIDs).filter { $0.learnStage != .mastered }
        guard !savedRoundCards.isEmpty, !savedQueue.isEmpty else { return false }

        options.direction = StudyDirection(rawValue: snapshot.direction) ?? options.direction
        options.isMultipleChoiceEnabled = snapshot.isMultipleChoiceEnabled
        options.isWrittenEnabled = snapshot.isWrittenEnabled
        options.roundSize = snapshot.roundSize
        options.isStarredOnly = snapshot.isStarredOnly
        guard options.hasAnyQuestionType else { return false }

        studyCards = options.isStarredOnly ? allCards.filter(\.isStarred) : allCards
        roundNumber = snapshot.roundNumber
        roundCards = savedRoundCards
        remainingRoundQueue = savedQueue
        resumedRoundNumber = roundNumber
        askNextQuestion()
        return true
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
        card.recordAnswer(isCorrect: isCorrect, in: .learn, updatesStage: false)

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
