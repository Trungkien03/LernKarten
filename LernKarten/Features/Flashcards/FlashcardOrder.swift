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
        self.cardIndex = cardIndex
        self.totalCardCount = orderedCards.count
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
