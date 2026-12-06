import Foundation
import Observation

/// Spelling practice: type the answer for every card, then retry the ones you missed.
/// An unfinished round is remembered, so leaving and coming back continues at the same card.
@MainActor
@Observable
final class WriteSession {
    enum Phase: Equatable {
        case answering
        case showingFeedback
        case roundSummary
    }

    private let allCards: [Flashcard]
    private let resumeKey: String?

    var direction: StudyDirection { didSet { restartUnlessRestoring() } }
    var isShuffled: Bool { didSet { restartUnlessRestoring() } }
    var isStarredOnly = false { didSet { restartUnlessRestoring() } }
    /// Counts a small typo as correct right away (set in Settings).
    let acceptsAlmostCorrect: Bool
    var answerText = ""

    private(set) var roundCards: [Flashcard] = []
    private(set) var currentIndex = 0
    private(set) var correctCards: [Flashcard] = []
    private(set) var incorrectCards: [Flashcard] = []
    private(set) var feedback: AnswerFeedback?
    private(set) var phase: Phase = .answering
    private(set) var roundNumber = 0
    /// Card number the session resumed at, for a "continuing…" notice.
    private(set) var resumedCardNumber: Int?

    init(
        cards: [Flashcard],
        direction: StudyDirection = AppSettings.defaultStudyDirection,
        isShuffled: Bool = AppSettings.isShuffleByDefaultEnabled,
        acceptsAlmostCorrect: Bool = false,
        resumeKey: String? = nil
    ) {
        allCards = cards
        self.direction = direction
        self.isShuffled = isShuffled
        self.acceptsAlmostCorrect = acceptsAlmostCorrect
        self.resumeKey = resumeKey
        if !resumeSavedRound() {
            restart()
        }
    }

    /// Starts from the defaults in Settings and continues an unfinished round of this source.
    convenience init(source: StudySource) {
        self.init(
            cards: source.cards,
            direction: StudyModeSettings.writeDirection,
            isShuffled: StudyModeSettings.isWriteShuffled,
            acceptsAlmostCorrect: StudyModeSettings.writeAcceptsAlmostCorrect,
            resumeKey: source.resumeKey
        )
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
        let isCorrect = verdict == .correct || (acceptsAlmostCorrect && verdict == .almostCorrect)
        record(isCorrect: isCorrect, for: currentCard, canOverride: !isCorrect && verdict == .almostCorrect)
    }

    func skipCurrentCard() {
        guard phase == .answering, let currentCard else { return }
        record(isCorrect: false, for: currentCard, canOverride: false, userAnswer: nil)
    }

    func overrideAsCorrect() {
        guard phase == .showingFeedback, let lastIncorrectCard = incorrectCards.popLast() else { return }
        lastIncorrectCard.convertLastAnswerToCorrect(in: .write)
        correctCards.append(lastIncorrectCard)
        continueToNextCard()
    }

    func continueToNextCard() {
        guard phase == .showingFeedback else { return }
        feedback = nil
        answerText = ""
        currentIndex += 1
        phase = currentIndex < roundCards.count ? .answering : .roundSummary
        saveProgress()
    }

    func dismissResumeNotice() {
        resumedCardNumber = nil
    }

    private func startRound(with cards: [Flashcard]) {
        roundCards = isShuffled ? cards.shuffled() : cards
        currentIndex = 0
        correctCards = []
        incorrectCards = []
        feedback = nil
        answerText = ""
        roundNumber += 1
        resumedCardNumber = nil
        phase = roundCards.isEmpty ? .roundSummary : .answering
        saveProgress()
    }

    private func record(isCorrect: Bool, for card: Flashcard, canOverride: Bool, userAnswer: String? = nil) {
        card.recordAnswer(isCorrect: isCorrect, in: .write)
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
        saveProgress()
    }

    // MARK: - Resume

    private struct Snapshot: Codable {
        var direction: String
        var isShuffled: Bool
        var isStarredOnly: Bool
        var roundNumber: Int
        var roundCardIDs: [String]
        var correctCardIDs: [String]
        var incorrectCardIDs: [String]
    }

    private func saveProgress() {
        guard let resumeKey else { return }
        // A finished round (or an empty one) starts fresh next time.
        guard phase != .roundSummary, !roundCards.isEmpty else {
            StudyResumeStore.clear(mode: .write, sourceKey: resumeKey)
            return
        }
        let snapshot = Snapshot(
            direction: direction.rawValue,
            isShuffled: isShuffled,
            isStarredOnly: isStarredOnly,
            roundNumber: roundNumber,
            roundCardIDs: CardLookup.identifiers(of: roundCards),
            correctCardIDs: CardLookup.identifiers(of: correctCards),
            incorrectCardIDs: CardLookup.identifiers(of: incorrectCards)
        )
        StudyResumeStore.save(snapshot, mode: .write, sourceKey: resumeKey)
    }

    /// Position in the unfinished round saved for a source, if any.
    static func savedProgress(resumeKey: String) -> (answered: Int, total: Int)? {
        guard let snapshot = StudyResumeStore.load(Snapshot.self, mode: .write, sourceKey: resumeKey) else { return nil }
        return (snapshot.correctCardIDs.count + snapshot.incorrectCardIDs.count, snapshot.roundCardIDs.count)
    }

    /// The cards already answered are those before the first unanswered one in the saved round.
    private func resumeSavedRound() -> Bool {
        guard let resumeKey, let snapshot = StudyResumeStore.load(Snapshot.self, mode: .write, sourceKey: resumeKey) else { return false }
        let lookup = CardLookup(allCards)
        let savedRound = lookup.cards(for: snapshot.roundCardIDs)
        let savedCorrect = lookup.cards(for: snapshot.correctCardIDs)
        let savedIncorrect = lookup.cards(for: snapshot.incorrectCardIDs)
        let answeredCount = savedCorrect.count + savedIncorrect.count
        guard !savedRound.isEmpty, answeredCount < savedRound.count else { return false }

        // Setting these through the properties would restart the round, so use the backing values.
        withoutRestarting {
            direction = StudyDirection(rawValue: snapshot.direction) ?? direction
            isShuffled = snapshot.isShuffled
            isStarredOnly = snapshot.isStarredOnly
        }
        roundNumber = snapshot.roundNumber
        roundCards = savedRound
        correctCards = savedCorrect
        incorrectCards = savedIncorrect
        currentIndex = answeredCount
        phase = .answering
        resumedCardNumber = answeredCount > 0 ? answeredCount + 1 : nil
        return true
    }

    private var isRestoring = false

    private func restartUnlessRestoring() {
        guard !isRestoring else { return }
        restart()
    }

    private func withoutRestarting(_ changes: () -> Void) {
        isRestoring = true
        changes()
        isRestoring = false
    }
}
