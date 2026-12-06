import Foundation

/// Reproducible card order for Flashcards: the same seed always gives the same shuffle,
/// so a shuffled deck can be resumed exactly where it was left — on any device.
enum FlashcardOrder {
    static func cards(for studySet: StudySet) -> [Flashcard] {
        cards(studySet.orderedCards, shuffleSeed: studySet.flashcardShuffleSeed)
    }

    static func cards(_ orderedCards: [Flashcard], shuffleSeed: Int?) -> [Flashcard] {
        guard let shuffleSeed else { return orderedCards }
        var generator = SeededRandomNumberGenerator(seed: UInt64(bitPattern: Int64(shuffleSeed)))
        return orderedCards.shuffled(using: &generator)
    }

    static func makeShuffleSeed() -> Int {
        Int.random(in: 1...Int(Int32.max))
    }
}

/// Where Flashcards will resume for a study set, for the deck itself and the study-set screen.
struct FlashcardResumePoint: Equatable {
    /// Zero-based index in the (possibly shuffled) order.
    let cardIndex: Int
    let totalCardCount: Int

    var cardNumber: Int { cardIndex + 1 }

    init?(studySet: StudySet) {
        guard let lastPosition = studySet.flashcardLastPosition else { return nil }
        let orderedCards = FlashcardOrder.cards(for: studySet)
        guard let cardIndex = orderedCards.firstIndex(where: { $0.position == lastPosition }), cardIndex > 0 else { return nil }
        self.init(cardIndex: cardIndex, totalCardCount: orderedCards.count)
    }

    init(cardIndex: Int, totalCardCount: Int) {
        self.cardIndex = cardIndex
        self.totalCardCount = totalCardCount
    }

    @MainActor
    init?(source: StudySource) {
        if let studySet = source.studySet {
            self.init(studySet: studySet)
            return
        }
        let memory = FlashcardMemory(source: source)
        let orderedCards = memory.orderedCards
        guard let cardIndex = memory.resumeIndex(in: orderedCards), cardIndex > 0 else { return nil }
        self.init(cardIndex: cardIndex, totalCardCount: orderedCards.count)
    }
}

/// Where Flashcards stopped and in which order, for any study source.
/// A study set keeps this on the set itself (synced through iCloud); the Review list keeps it on this device.
@MainActor
struct FlashcardMemory {
    let source: StudySource

    private enum ReviewKeys {
        static let lastCardID = "review.flashcards.lastCardID"
        static let shuffleSeed = "review.flashcards.shuffleSeed"
        static let lastStudiedAt = "review.flashcards.lastStudiedAt"
    }

    private var defaults: UserDefaults { .standard }

    var shuffleSeed: Int? {
        get { source.studySet.map { $0.flashcardShuffleSeed } ?? (defaults.object(forKey: ReviewKeys.shuffleSeed) as? Int) }
        nonmutating set {
            if let studySet = source.studySet { studySet.flashcardShuffleSeed = newValue } else { defaults.set(newValue, forKey: ReviewKeys.shuffleSeed) }
        }
    }

    var lastStudiedAt: Date? {
        source.studySet.map { $0.flashcardLastStudiedAt } ?? (defaults.object(forKey: ReviewKeys.lastStudiedAt) as? Date)
    }

    var orderedCards: [Flashcard] {
        FlashcardOrder.cards(source.cards, shuffleSeed: shuffleSeed)
    }

    func resumeIndex(in cards: [Flashcard]) -> Int? {
        if let studySet = source.studySet {
            guard let lastPosition = studySet.flashcardLastPosition else { return nil }
            return cards.firstIndex { $0.position == lastPosition }
        }
        guard let lastCardID = defaults.string(forKey: ReviewKeys.lastCardID) else { return nil }
        return cards.firstIndex { StableID.string(for: $0.persistentModelID) == lastCardID }
    }

    func remember(_ card: Flashcard) {
        if let studySet = source.studySet {
            studySet.flashcardLastPosition = card.position
            studySet.flashcardLastStudiedAt = .now
        } else {
            defaults.set(StableID.string(for: card.persistentModelID), forKey: ReviewKeys.lastCardID)
            defaults.set(Date.now, forKey: ReviewKeys.lastStudiedAt)
        }
    }

    func forgetPosition() {
        if let studySet = source.studySet { studySet.flashcardLastPosition = nil } else { defaults.removeObject(forKey: ReviewKeys.lastCardID) }
    }

    /// Forgets the position, the order and which cards were seen.
    func reset() {
        if let studySet = source.studySet {
            studySet.resetFlashcardMemory()
        } else {
            [ReviewKeys.lastCardID, ReviewKeys.shuffleSeed, ReviewKeys.lastStudiedAt].forEach(defaults.removeObject(forKey:))
            source.cards.forEach { $0.flashcardViewedAt = nil }
        }
    }
}

/// SplitMix64 — tiny, fast and deterministic across platforms.
struct SeededRandomNumberGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var mixedValue = state
        mixedValue = (mixedValue ^ (mixedValue >> 30)) &* 0xBF58_476D_1CE4_E5B9
        mixedValue = (mixedValue ^ (mixedValue >> 27)) &* 0x94D0_49BB_1331_11EB
        return mixedValue ^ (mixedValue >> 31)
    }
}
