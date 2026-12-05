import Foundation
import Observation

struct MatchTile: Identifiable, Equatable {
    let id = UUID()
    /// Tiles with the same `pairID` belong to the same card.
    let pairID: ObjectIdentifier
    let text: String
    let isTerm: Bool
}

/// Match game: pair terms with their definitions as fast as possible.
/// Every wrong pair adds a time penalty, like Quizlet's Match.
@MainActor
@Observable
final class MatchGame {
    enum Phase: Equatable {
        case ready
        case playing
        case finished
    }

    static let pairCount = 6
    static let mismatchPenalty: TimeInterval = 1

    private let allCards: [Flashcard]
    private var cardsByPairID: [ObjectIdentifier: Flashcard] = [:]

    private(set) var tiles: [MatchTile] = []
    private(set) var matchedTileIDs: Set<UUID> = []
    private(set) var mismatchedTileIDs: Set<UUID> = []
    private(set) var selectedTileID: UUID?
    private(set) var phase: Phase = .ready
    private(set) var startDate: Date?
    private(set) var finalDuration: TimeInterval?
    private(set) var penaltyDuration: TimeInterval = 0
    /// Increments on every correct pair — drives success haptics.
    private(set) var matchCount = 0
    /// Term of the pair matched most recently — read aloud after each correct pair.
    private(set) var lastMatchedTerm: String?
    /// Increments on every wrong pair — drives error haptics and the shake animation.
    private(set) var mismatchCount = 0

    init(cards: [Flashcard]) {
        allCards = cards.filter { !$0.term.isEmpty && !$0.meaning.isEmpty }
    }

    var hasEnoughCards: Bool { allCards.count >= 2 }

    func start() {
        let chosenCards = Array(allCards.shuffled().prefix(Self.pairCount))
        cardsByPairID = Dictionary(uniqueKeysWithValues: chosenCards.map { (ObjectIdentifier($0), $0) })
        tiles = chosenCards.flatMap { card in
            [
                MatchTile(pairID: ObjectIdentifier(card), text: card.term, isTerm: true),
                MatchTile(pairID: ObjectIdentifier(card), text: card.meaning, isTerm: false),
            ]
        }
        .shuffled()
        matchedTileIDs = []
        mismatchedTileIDs = []
        selectedTileID = nil
        penaltyDuration = 0
        matchCount = 0
        mismatchCount = 0
        finalDuration = nil
        startDate = .now
        phase = .playing
    }

    func elapsedDuration(at date: Date) -> TimeInterval {
        if let finalDuration { return finalDuration }
        guard let startDate else { return 0 }
        return date.timeIntervalSince(startDate) + penaltyDuration
    }

    func select(_ tile: MatchTile) {
        guard phase == .playing, !matchedTileIDs.contains(tile.id) else { return }
        mismatchedTileIDs = []

        guard let selectedTileID, let selectedTile = tiles.first(where: { $0.id == selectedTileID }) else {
            self.selectedTileID = tile.id
            return
        }

        if selectedTile.id == tile.id {
            self.selectedTileID = nil
            return
        }

        if selectedTile.pairID == tile.pairID {
            matchedTileIDs.formUnion([selectedTile.id, tile.id])
            lastMatchedTerm = cardsByPairID[tile.pairID]?.term
            matchCount += 1
            cardsByPairID[tile.pairID]?.recordAnswer(isCorrect: true, in: .match)
            self.selectedTileID = nil
            if matchedTileIDs.count == tiles.count {
                finish()
            }
        } else {
            mismatchedTileIDs = [selectedTile.id, tile.id]
            penaltyDuration += Self.mismatchPenalty
            mismatchCount += 1
            // A quick mis-tap should not demote a card, so only the counts change.
            cardsByPairID[selectedTile.pairID]?.recordAnswer(isCorrect: false, in: .match, updatesStage: false)
            self.selectedTileID = nil
        }
    }

    func clearMismatchHighlight() {
        mismatchedTileIDs = []
    }

    private func finish() {
        finalDuration = elapsedDuration(at: .now)
        phase = .finished
    }
}
