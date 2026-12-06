import Foundation
import SwiftData

/// The cards a study mode works on: one study set, or the Review list
/// (every starred card from every study set).
///
/// Study views take a source instead of a `StudySet`, so all five modes work for both.
@MainActor
final class StudySource {
    enum Kind {
        case studySet(StudySet)
        case review
    }

    let kind: Kind
    /// Cards in display order.
    let cards: [Flashcard]

    private init(kind: Kind, cards: [Flashcard]) {
        self.kind = kind
        self.cards = cards
    }

    /// New cards only get permanent identifiers once saved, and resume snapshots need those.
    /// Called when a study mode is opened (not while rendering).
    static func savePendingChanges(_ context: ModelContext?) {
        guard let context, context.hasChanges else { return }
        try? context.save()
    }

    static func studySet(_ studySet: StudySet) -> StudySource {
        StudySource(kind: .studySet(studySet), cards: studySet.orderedCards)
    }

    /// Every starred card, grouped by study set (sets in title order, cards in their own order).
    static func review(in context: ModelContext) -> StudySource {
        StudySource(kind: .review, cards: ReviewList.cards(in: context))
    }

    var studySet: StudySet? {
        if case .studySet(let studySet) = kind { return studySet }
        return nil
    }

    var isReview: Bool { studySet == nil }

    /// Stable name for remembering unfinished sessions of this source on this device.
    var resumeKey: String {
        switch kind {
        case .studySet(let studySet): "set-" + StableID.string(for: studySet.persistentModelID)
        case .review: "review"
        }
    }

    /// "Starred only" makes no sense in the Review list, where every card is starred.
    var offersStarredOnly: Bool { !isReview }

    var bestMatchDuration: Double? {
        get {
            switch kind {
            case .studySet(let studySet): studySet.bestMatchDuration
            case .review: UserDefaults.standard.object(forKey: Self.reviewBestMatchKey) as? Double
            }
        }
        set {
            switch kind {
            case .studySet(let studySet): studySet.bestMatchDuration = newValue
            case .review: UserDefaults.standard.set(newValue, forKey: Self.reviewBestMatchKey)
            }
        }
    }

    static let reviewBestMatchKey = "review.bestMatchDuration"
}

/// The Review list: cards the user starred to practise again, from every study set.
enum ReviewList {
    @MainActor
    static func cards(in context: ModelContext) -> [Flashcard] {
        let descriptor = FetchDescriptor<Flashcard>(predicate: #Predicate { $0.isStarred })
        let starredCards = ((try? context.fetch(descriptor)) ?? []).filter { $0.studySet != nil }
        return starredCards.sorted { first, second in
            let firstTitle = first.studySet?.title ?? ""
            let secondTitle = second.studySet?.title ?? ""
            if firstTitle != secondTitle {
                return firstTitle.localizedStandardCompare(secondTitle) == .orderedAscending
            }
            return first.position < second.position
        }
    }

    @MainActor
    static func count(in context: ModelContext) -> Int {
        (try? context.fetchCount(FetchDescriptor<Flashcard>(predicate: #Predicate { $0.isStarred }))) ?? 0
    }
}

/// Turns a SwiftData identifier into a short string that stays the same across launches.
///
/// Only saved models have a permanent identifier; a model that was never saved gets a
/// temporary one that changes on its first save (`StudySource` saves before a session starts).
enum StableID {
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        // Without sorted keys the identifier's fields come out in a different order each time.
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    static func string(for identifier: PersistentIdentifier) -> String {
        guard let data = try? encoder.encode(identifier) else { return "unknown" }
        // FNV-1a, 64-bit: short, deterministic file-name-safe key.
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in data {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        return String(hash, radix: 16)
    }
}
