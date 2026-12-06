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
///
/// Games work through the whole deck: each new game takes cards that were not played yet,
/// and that progress is remembered between visits.
@MainActor
@Observable
final class MatchGame {
    enum Phase: Equatable {
        case ready
        case playing
        case finished
    }

    static let mismatchPenalty: TimeInterval = 1

    private let allCards: [Flashcard]
    private let resumeKey: String?
    let pairCount: Int
    let hasPenalty: Bool
    private var cardsByPairID: [ObjectIdentifier: Flashcard] = [:]
    /// Cards used in earlier games of the current pass through the deck.
    private(set) var playedCardIDs: Set<String> = []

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

    init(cards: [Flashcard], pairCount: Int = 6, hasPenalty: Bool = true, resumeKey: String? = nil) {
        allCards = cards.filter { !$0.term.isEmpty && !$0.meaning.isEmpty }
        self.pairCount = pairCount
        self.hasPenalty = hasPenalty
        self.resumeKey = resumeKey
        if let resumeKey, let snapshot = StudyResumeStore.load(Snapshot.self, mode: .match, sourceKey: resumeKey) {
            let existingIDs = Set(CardLookup.identifiers(of: allCards))
            playedCardIDs = Set(snapshot.playedCardIDs).intersection(existingIDs)
        }
    }

    /// Uses the pair count and penalty from Settings and continues this source's pass through the deck.
    convenience init(source: StudySource) {
        self.init(
            cards: source.cards,
            pairCount: StudyModeSettings.matchPairCount,
            hasPenalty: StudyModeSettings.matchHasPenalty,
            resumeKey: source.resumeKey
        )
    }

    var hasEnoughCards: Bool { allCards.count >= 2 }
    var totalCardCount: Int { allCards.count }
    var playedCardCount: Int { min(playedCardIDs.count, allCards.count) }

    /// Starts the pass through the deck over (all cards count as not played).
    func resetDeckProgress() {
        playedCardIDs = []
        saveProgress()
    }

    func start() {
        var unplayedCards = allCards.filter { !playedCardIDs.contains(StableID.string(for: $0.persistentModelID)) }
        if unplayedCards.count < 2 {
            // Every card was played: begin a new pass.
            playedCardIDs = []
            unplayedCards = allCards
        }
        var chosenCards = Array(unplayedCards.shuffled().prefix(pairCount))
        if chosenCards.count < min(pairCount, allCards.count) {
            // Fill the last game of a pass with already-played cards.
            let chosenIDs = Set(chosenCards.map(\.persistentModelID))
            chosenCards += allCards.filter { !chosenIDs.contains($0.persistentModelID) }.shuffled().prefix(pairCount - chosenCards.count)
        }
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
            if hasPenalty { penaltyDuration += Self.mismatchPenalty }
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
        playedCardIDs.formUnion(cardsByPairID.values.map { StableID.string(for: $0.persistentModelID) })
        saveProgress()
    }

    private struct Snapshot: Codable {
        var playedCardIDs: [String]
    }

    /// Number of cards played in the current pass through the deck of a source.
    static func savedPlayedCardCount(resumeKey: String) -> Int {
        StudyResumeStore.load(Snapshot.self, mode: .match, sourceKey: resumeKey)?.playedCardIDs.count ?? 0
    }

    private func saveProgress() {
        guard let resumeKey else { return }
        StudyResumeStore.save(Snapshot(playedCardIDs: playedCardIDs.sorted()), mode: .match, sourceKey: resumeKey)
    }
}
