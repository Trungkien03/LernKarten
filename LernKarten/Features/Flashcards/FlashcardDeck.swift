import Foundation
import Observation

enum FlashcardFrontSide: String, CaseIterable, Identifiable {
    case term
    case definition

    var id: String { rawValue }

    var title: String {
        switch self {
        case .term: String(localized: "Thuật ngữ", bundle: .appLanguage)
        case .definition: String(localized: "Định nghĩa", bundle: .appLanguage)
        }
    }
}

/// State of a Flashcards session: order, current card, flip state and know / still-learning tracking.
///
/// The position in the full deck is remembered on the `StudySet` (and synced through iCloud),
/// so leaving and coming back — even on another device — continues at the same card.
@MainActor
@Observable
final class FlashcardDeck {
    private let studySet: StudySet

    private(set) var cards: [Flashcard] = []
    private(set) var currentIndex = 0
    private(set) var knownCardCount = 0
    private(set) var stillLearningCards: [Flashcard] = []
    /// Card number the session resumed at, used to show a "continuing from…" banner.
    private(set) var resumedCardNumber: Int?
    /// When Flashcards was last opened for this set before the current session.
    let previousSessionDate: Date?
    var isShowingBack = false

    /// Only the full deck in its saved order is remembered — not starred-only or review passes.
    private var isRememberedPass = true

    var isShuffled: Bool {
        didSet {
            guard isShuffled != oldValue else { return }
            studySet.flashcardShuffleSeed = isShuffled ? FlashcardOrder.makeShuffleSeed() : nil
            restart()
        }
    }
    var isStarredOnly = false { didSet { restart() } }
    var isTrackingProgress = false { didSet { resetTrackingCounters() } }
    var frontSide: FlashcardFrontSide = AppSettings.flashcardFrontSide { didSet { isShowingBack = false } }
    /// Reads the term aloud whenever it comes into view.
    var isAutoSpeaking = AppSettings.isFlashcardAutoSpeakEnabled

    init(studySet: StudySet) {
        self.studySet = studySet
        previousSessionDate = studySet.flashcardLastStudiedAt

        let isFirstSession = studySet.flashcardLastStudiedAt == nil
        if isFirstSession, AppSettings.isShuffleByDefaultEnabled, studySet.flashcardShuffleSeed == nil {
            studySet.flashcardShuffleSeed = FlashcardOrder.makeShuffleSeed()
        }
        isShuffled = studySet.flashcardShuffleSeed != nil

        cards = FlashcardOrder.cards(for: studySet)
        if let resumePoint = FlashcardResumePoint(studySet: studySet) {
            currentIndex = resumePoint.cardIndex
            resumedCardNumber = resumePoint.cardNumber
        }
        rememberCurrentPosition()
    }

    // MARK: - Derived state

    var currentCard: Flashcard? {
        cards.indices.contains(currentIndex) ? cards[currentIndex] : nil
    }

    var isFinished: Bool { !cards.isEmpty && currentIndex >= cards.count }
    var canGoBack: Bool { currentIndex > 0 }

    /// True when the side currently facing the user is the term side.
    var isTermSideVisible: Bool {
        (frontSide == .term) != isShowingBack
    }

    var remainingCardCount: Int { max(cards.count - currentIndex - 1, 0) }
    var viewedCardCount: Int { studySet.flashcardViewedCount }
    var totalCardCount: Int { studySet.cardList.count }

    // MARK: - Navigation

    func flip() {
        isShowingBack.toggle()
        if isShowingBack { currentCard?.recordFlashcardFlip() }
    }

    func goToNextCard() {
        guard currentIndex < cards.count else { return }
        moveCurrentIndex(by: 1)
    }

    func goToPreviousCard() {
        guard canGoBack else { return }
        moveCurrentIndex(by: -1)
    }

    func markCurrentCard(asKnown isKnown: Bool) {
        guard let currentCard else { return }
        currentCard.recordAnswer(isCorrect: isKnown, in: .flashcards)
        if isKnown {
            knownCardCount += 1
        } else {
            stillLearningCards.append(currentCard)
        }
        moveCurrentIndex(by: 1)
    }

    /// Starts a new pass containing only the cards marked "still learning".
    func reviewStillLearningCards() {
        let cardsToReview = stillLearningCards
        startPass(with: cardsToReview, isRemembered: false)
    }

    /// Back to the first card of the full (or starred) deck.
    func restart() {
        let deckCards = FlashcardOrder.cards(for: studySet)
        startPass(with: isStarredOnly ? deckCards.filter(\.isStarred) : deckCards, isRemembered: !isStarredOnly)
    }

    /// Forgets which cards were seen and where the user stopped.
    func clearHistory() {
        studySet.resetFlashcardMemory()
        isShuffled = false
        restart()
    }

    func dismissResumeNotice() {
        resumedCardNumber = nil
    }

    // MARK: - Private

    private func startPass(with passCards: [Flashcard], isRemembered: Bool) {
        cards = passCards
        currentIndex = 0
        isRememberedPass = isRemembered
        resumedCardNumber = nil
        isShowingBack = false
        resetTrackingCounters()
        rememberCurrentPosition()
    }

    private func resetTrackingCounters() {
        knownCardCount = 0
        stillLearningCards = []
    }

    private func moveCurrentIndex(by offset: Int) {
        isShowingBack = false
        currentIndex = min(max(currentIndex + offset, 0), cards.count)
        rememberCurrentPosition()
    }

    private func rememberCurrentPosition() {
        guard let currentCard else {
            // Finished the deck: next time starts from the beginning.
            if isRememberedPass, isFinished { studySet.flashcardLastPosition = nil }
            return
        }
        currentCard.recordFlashcardView()
        guard isRememberedPass else { return }
        studySet.flashcardLastPosition = currentCard.position
        studySet.flashcardLastStudiedAt = .now
    }
}
