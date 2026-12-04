import Foundation
import Observation

enum FlashcardFrontSide: String, CaseIterable, Identifiable {
    case term
    case definition

    var id: String { rawValue }

    var title: String {
        switch self {
        case .term: "Thuật ngữ"
        case .definition: "Định nghĩa"
        }
    }
}

/// State of a Flashcards session: order, current card, flip state and know / still-learning tracking.
@MainActor
@Observable
final class FlashcardDeck {
    private let sourceCards: [Flashcard]

    private(set) var cards: [Flashcard] = []
    private(set) var currentIndex = 0
    private(set) var knownCardCount = 0
    private(set) var stillLearningCards: [Flashcard] = []
    var isShowingBack = false

    var isShuffled = AppSettings.isShuffleByDefaultEnabled { didSet { restart() } }
    var isStarredOnly = false { didSet { restart() } }
    var isTrackingProgress = false { didSet { restart() } }
    var frontSide: FlashcardFrontSide = AppSettings.flashcardFrontSide { didSet { isShowingBack = false } }
    /// Reads the term aloud whenever it comes into view.
    var isAutoSpeaking = AppSettings.isFlashcardAutoSpeakEnabled

    /// True when the side currently facing the user is the term side.
    var isTermSideVisible: Bool {
        (frontSide == .term) != isShowingBack
    }

    init(cards: [Flashcard]) {
        sourceCards = cards
        restart()
    }

    var currentCard: Flashcard? {
        cards.indices.contains(currentIndex) ? cards[currentIndex] : nil
    }

    var isFinished: Bool { !cards.isEmpty && currentIndex >= cards.count }
    var canGoBack: Bool { currentIndex > 0 }

    func flip() {
        isShowingBack.toggle()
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
        resetPass(with: isShuffled ? cardsToReview.shuffled() : cardsToReview)
    }

    func restart() {
        let filteredCards = isStarredOnly ? sourceCards.filter(\.isStarred) : sourceCards
        resetPass(with: isShuffled ? filteredCards.shuffled() : filteredCards)
    }

    private func resetPass(with passCards: [Flashcard]) {
        cards = passCards
        currentIndex = 0
        knownCardCount = 0
        stillLearningCards = []
        isShowingBack = false
    }

    private func moveCurrentIndex(by offset: Int) {
        isShowingBack = false
        currentIndex = min(max(currentIndex + offset, 0), cards.count)
    }
}
